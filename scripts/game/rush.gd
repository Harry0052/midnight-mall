class_name Rush
extends RefCounted
## One 60-second shopping rush, stepped at a fixed 1/60 s. Customers arrive at
## the entrance in a fixed order, each picks the best shop it is willing and
## able to use (the visible rules: vampires never enter a bright shop, nobody
## reaches the upper floor without the escalator - blueprint T01, T02),
## walks there, waits at the door (ghosts drift through the wall instead),
## is served (ogres duck under a normal door and take longer), and leaves
## happy - or gives up when the wait outlasts its patience. Satisfaction
## from a wait is a fixed function of the wait (T03).

const DT := 1.0 / 60.0

var db: Dictionary
var mall: Mall
var night_index: int
var night: Dictionary
var rush_seconds: float
var time: float = 0.0
var customers: Array[Dictionary] = []
var shops: Dictionary = {}          # unit -> {"def", "queue": [ids], "inside": [ids], "boost": s, "served": n, "sales": n}
var helpers_left: int = 0
var sales: int = 0
var done: bool = false
var steps: int = 0
var tick: int = 0
var events: Array[Dictionary] = []
var seen: Array = []

var _schedule: Array = []           # [{"t", "species"}], sorted
var _next: int = 0
var _sat_cfg: Dictionary


func _init(p_mall: Mall, p_night_index: int) -> void:
	mall = p_mall
	db = mall.db
	night_index = p_night_index
	night = mall.night_def(night_index)
	rush_seconds = float(db["nights"]["rush_seconds"])
	helpers_left = int(db["nights"]["helpers"])
	_sat_cfg = db["tuning"]["satisfaction"]
	# the shops as they are when the doors open
	for sh in mall.shops():
		shops[str(sh["unit"])] = {"def": (sh as Dictionary).duplicate(), "queue": [], "inside": [], "boost": 0.0, "served": 0, "sales": 0}
	# the arrival order: every customer of the night, spread over the arrival window, shuffled by the night's seed
	var rng := RandomNumberGenerator.new()
	rng.seed = int(night["seed"])
	var list: Array = []
	for sp in night["crowd"]:
		for i in int(night["crowd"][sp]):
			list.append(str(sp))
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = list[i]
		list[i] = list[j]
		list[j] = tmp
	# they come in waves (a bus, a coven, a stampede), a few seconds apart
	var window := float(db["nights"]["arrive_seconds"])
	var wave := int(db["nights"]["wave_size"])
	var waves := int(ceil(float(list.size()) / float(wave)))
	for i in list.size():
		var w := i / wave
		var t := 0.8 + window * float(w) / float(maxi(1, waves)) + float(i % wave) * 0.35
		_schedule.append({"t": t, "species": list[i]})


# ---- the map: where things are, in metres of corridor -----------------------------------------
## How far a customer walks from the entrance to a unit's door (and whether the escalator is on the way).
func route(unit: String) -> Dictionary:
	var col := float(Mall.index_of(unit) % 3)
	var door_x := 1.2 + col * 2.4
	if Mall.floor_of(unit) == "ground":
		return {"walk": door_x, "escalator": false}
	var esc_x := 8.4
	return {"walk": esc_x + (esc_x - door_x), "escalator": true}


func travel_seconds(unit: String, species_id: String) -> float:
	var r := route(unit)
	var v := float(db["mall"]["walk_speed"]) * float(mall.species(species_id)["speed"])
	return float(r["walk"]) / v + (float(db["mall"]["escalator_seconds"]) if bool(r["escalator"]) else 0.0)


## How long a new arrival would expect to wait at a shop's door.
func expected_wait(unit: String, species_id: String) -> float:
	var sh: Dictionary = shops[unit]
	var cap := int(mall.type_def(str(sh["def"]["type"]))["capacity"])
	var ahead := (sh["queue"] as Array).size() + maxi(0, (sh["inside"] as Array).size() - cap + 1)
	if str(mall.species(species_id)["trait"]) == "phase":
		ahead = maxi(0, (sh["inside"] as Array).size() - cap + 1)
	return float(ahead) * mall.service_seconds(sh["def"]) / float(cap)


## The shop a customer of this species picks: willing (the visible rules) and quickest to get served at.
func choose(species_id: String) -> String:
	var best := ""
	var best_cost := INF
	var units := shops.keys()
	units.sort()
	for unit in units:
		var sh: Dictionary = shops[unit]
		if not bool(mall.welcome(species_id, sh["def"])["ok"]):
			continue
		var cost := expected_wait(str(unit), species_id) + travel_seconds(str(unit), species_id) * 0.5
		if cost < best_cost:
			best_cost = cost
			best = str(unit)
	return best


# ---- satisfaction (T03) --------------------------------------------------------------------------
## How pleased a served customer is after waiting `wait` seconds with this much patience.
static func served_satisfaction(wait: float, patience: float, cfg: Dictionary) -> float:
	var k := clampf(wait / maxf(0.01, patience), 0.0, 1.0)
	return lerpf(float(cfg["served_best"]), float(cfg["served_worst"]), k)


func satisfaction() -> float:
	var total := 0.0
	var n := 0
	for c in customers:
		if str(c["state"]) == "done":
			total += float(c["sat"])
			n += 1
	return total / float(n) if n > 0 else 1.0


# ---- the player -------------------------------------------------------------------------------
## Shops that need a hand: a long queue, or someone getting impatient (the warning before unhappiness).
func alerts() -> Array:
	var out: Array = []
	var warn := float(db["nights"]["warn_fraction"])
	for unit in shops:
		var sh: Dictionary = shops[unit]
		var hot := (sh["queue"] as Array).size() >= int(db["nights"]["alert_queue"])
		for id in sh["queue"]:
			var c := customers[int(id)]
			if float(c["wait"]) > warn * float(mall.species(str(c["species"]))["patience"]):
				hot = true
		if hot and float(sh["boost"]) <= 0.0:
			out.append(str(unit))
	out.sort()
	return out


## Tapping an alert sends a helper: that shop serves twice as fast for a few seconds.
func help(unit: String) -> Dictionary:
	if done:
		return {"ok": false, "text": "The rush is over."}
	if not shops.has(unit):
		return {"ok": false, "text": "There is no shop there."}
	if helpers_left <= 0:
		return {"ok": false, "text": "Every helper is already out on the floor tonight."}
	if float(shops[unit]["boost"]) > 0.0:
		return {"ok": false, "text": "A helper is already there."}
	helpers_left -= 1
	shops[unit]["boost"] = float(db["nights"]["helper_seconds"])
	events.append({"type": "help", "unit": unit})
	return {"ok": true}


# ---- one step ------------------------------------------------------------------------------------
func step() -> void:
	if done:
		return
	steps += 1
	tick += 1
	time += DT
	# arrivals
	while _next < _schedule.size() and float(_schedule[_next]["t"]) <= time:
		_arrive(str(_schedule[_next]["species"]))
		_next += 1
	# helpers wear off
	for unit in shops:
		shops[unit]["boost"] = maxf(0.0, float(shops[unit]["boost"]) - DT)
	for c in customers:
		match str(c["state"]):
			"walk":
				c["walk_left"] = float(c["walk_left"]) - DT
				if float(c["walk_left"]) <= 0.0:
					c["state"] = "queue"
					c["wait"] = 0.0
					(shops[str(c["shop"])]["queue"] as Array).append(int(c["id"]))
			"queue":
				c["wait"] = float(c["wait"]) + DT
				if float(c["wait"]) > float(mall.species(str(c["species"]))["patience"]):
					(shops[str(c["shop"])]["queue"] as Array).erase(int(c["id"]))
					_finish(c, "gave_up", float(_sat_cfg["gave_up"]))
			"inside":
				var rate := 1.0 / float(db["nights"]["helper_speed"]) if float(shops[str(c["shop"])]["boost"]) > 0.0 else 1.0
				c["service_left"] = float(c["service_left"]) - DT * rate
				if float(c["service_left"]) <= 0.0:
					var sh: Dictionary = shops[str(c["shop"])]
					(sh["inside"] as Array).erase(int(c["id"]))
					var price := mall.price_of(sh["def"])
					sh["served"] = int(sh["served"]) + 1
					sh["sales"] = int(sh["sales"]) + price
					sales += price
					_finish(c, "served", served_satisfaction(float(c["wait"]), float(mall.species(str(c["species"]))["patience"]), _sat_cfg))
	# doors: ghosts drift in first (through the wall), then the queue in order
	for unit in shops:
		var sh: Dictionary = shops[unit]
		var cap := int(mall.type_def(str(sh["def"]["type"]))["capacity"])
		var order: Array = []
		for id in sh["queue"]:
			if str(mall.species(str(customers[int(id)]["species"]))["trait"]) == "phase":
				order.append(id)
		for id in sh["queue"]:
			if not order.has(id):
				order.append(id)
		for id in order:
			if (sh["inside"] as Array).size() >= cap:
				break
			if str(mall.species(str(customers[int(id)]["species"]))["trait"]) != "phase" and (sh["queue"] as Array).find(id) != 0:
				continue    # the queue at the door is first come, first served
			(sh["queue"] as Array).erase(id)
			(sh["inside"] as Array).append(id)
			var c := customers[int(id)]
			c["state"] = "inside"
			c["t_in"] = time
			var giant := str(mall.species(str(c["species"]))["trait"]) == "giant"
			c["service_left"] = mall.service_seconds(sh["def"], giant)
			c["ducked"] = giant and not bool(sh["def"]["tall_door"])
			events.append({"type": "enter", "id": int(id), "unit": str(unit), "phase": str(mall.species(str(c["species"]))["trait"]) == "phase", "duck": bool(c["ducked"])})
	# closing time
	if time >= rush_seconds:
		for c in customers:
			if str(c["state"]) == "inside":
				var sh: Dictionary = shops[str(c["shop"])]
				var price := mall.price_of(sh["def"])
				sales += price
				sh["sales"] = int(sh["sales"]) + price
				sh["served"] = int(sh["served"]) + 1
				_finish(c, "served", served_satisfaction(float(c["wait"]), float(mall.species(str(c["species"]))["patience"]), _sat_cfg))
			elif str(c["state"]) in ["walk", "queue"]:
				_finish(c, "closing", float(db["nights"]["closing_satisfaction"]))
		done = true
		events.append({"type": "closed"})


func _arrive(species_id: String) -> void:
	var id := customers.size()
	if not seen.has(species_id):
		seen.append(species_id)
	var unit := choose(species_id)
	var c := {"id": id, "species": species_id, "shop": unit, "state": "walk", "walk_left": 0.0, "wait": 0.0, "service_left": 0.0, "sat": 0.0, "outcome": "", "ducked": false, "t0": time, "t_in": -1.0, "t1": -1.0, "trip": 0.0}
	customers.append(c)
	if unit.is_empty():
		_finish(c, "no_shop", float(_sat_cfg["no_shop"]))
		events.append({"type": "no_shop", "species": species_id, "reason": why_nowhere(species_id)})
		return
	c["walk_left"] = travel_seconds(unit, species_id)
	c["trip"] = float(c["walk_left"])
	events.append({"type": "arrive", "id": id, "species": species_id, "unit": unit})


## Why a species found nowhere to shop: the first rule that ruled each wanted shop out.
func why_nowhere(species_id: String) -> String:
	var m := mall.species(species_id)
	var any := false
	for unit in shops:
		var w := mall.welcome(species_id, shops[unit]["def"])
		if str(w["why"]) != "wants":
			any = true
			return str(w["text"])
	if not any:
		var names: PackedStringArray = []
		for t in m["wants"]:
			names.append(str(mall.type_def(str(t)).get("name", t)))
		return "%ss come for %s - the mall has none of those." % [str(m["name"]), " or ".join(names)]
	return ""


func _finish(c: Dictionary, outcome: String, sat: float) -> void:
	c["state"] = "done"
	c["t1"] = time
	c["outcome"] = outcome
	c["sat"] = sat
	events.append({"type": outcome, "id": int(c["id"]), "unit": str(c["shop"]), "species": str(c["species"]), "sat": sat})


## Runs to closing time. `helper`: tap every alert as it appears (the reference player).
func run_to_end(helper: bool = false) -> Dictionary:
	var guard := 0
	while not done and guard < 60 * 120:
		guard += 1
		if helper:
			for unit in alerts():
				help(str(unit))
		step()
	return result()


func result() -> Dictionary:
	var counts := {"served": 0, "gave_up": 0, "no_shop": 0, "closing": 0}
	for c in customers:
		var o := str(c["outcome"])
		if counts.has(o):
			counts[o] = int(counts[o]) + 1
	var sat := satisfaction()
	return {"night": night_index, "satisfaction": sat, "target": float(night["target"]), "won": done and sat >= float(night["target"]),
		"sales": sales, "served": int(counts["served"]), "gave_up": int(counts["gave_up"]), "no_shop": int(counts["no_shop"]), "closing": int(counts["closing"]),
		"customers": customers.size(), "seen": seen.duplicate()}
