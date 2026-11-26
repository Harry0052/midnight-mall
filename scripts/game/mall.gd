class_name Mall
extends RefCounted
## The mall between rushes: units, the escalator, shops and how they are set
## up (lights, staff, level, door), decorations, cash, which nights are won.
## Plain data in, plain data out: `s` is the saved mall (Save.data["mall"]),
## changed in place. Every action returns {"ok", "why", "text"}; a refused
## action changes nothing and spends nothing.

const FLOORS: PackedStringArray = ["ground", "upper"]
const PREFIX := {"ground": "g", "upper": "u"}

var db: Dictionary
var s: Dictionary
var events: Array[Dictionary] = []

var _types: Dictionary = {}
var _species: Dictionary = {}


func _init(p_db: Dictionary, state: Dictionary) -> void:
	db = p_db
	s = state
	for t in db["shops"]["shops"]:
		_types[str(t["id"])] = t
	for m in db["monsters"]["species"]:
		_species[str(m["id"])] = m
	repair()
	events.clear()


# ---- content -------------------------------------------------------------------------------
func type_def(type: String) -> Dictionary:
	return _types.get(type, {})


func type_ids() -> Array:
	return _types.keys()


func species(id: String) -> Dictionary:
	return _species.get(id, {})


func species_ids() -> Array:
	return _species.keys()


func plural(species_id: String) -> String:
	return str(species(species_id).get("plural", str(species(species_id).get("name", species_id)) + "s"))


func floor_def(fid: String) -> Dictionary:
	for f in db["mall"]["floors"]:
		if str(f["id"]) == fid:
			return f
	return {}


static func unit_id(fid: String, index: int) -> String:
	return "%s%d" % [str(PREFIX[fid]), index]


static func floor_of(unit: String) -> String:
	return "upper" if unit.begins_with("u") else "ground"


static func index_of(unit: String) -> int:
	return int(unit.substr(1))


func all_units() -> Array:
	var out: Array = []
	for f in db["mall"]["floors"]:
		for i in int(f["units"]):
			out.append(unit_id(str(f["id"]), i))
	return out


# ---- state ------------------------------------------------------------------------------------
func cash() -> int:
	return int(s["cash"])


func owns_unit(unit: String) -> bool:
	return (s["units"] as Array).has(unit)


func shop_at(unit: String) -> Dictionary:
	for sh in s["shops"]:
		if str(sh["unit"]) == unit:
			return sh
	return {}


func shops() -> Array:
	return s["shops"]


func reachable(unit: String) -> bool:
	return floor_of(unit) == "ground" or bool(s["escalator"])


func staff_free() -> int:
	var used := 0
	for sh in s["shops"]:
		used += int(sh["staff"])
	return int(s["staff"]) - used


func is_unlocked(type: String) -> bool:
	return (s["unlocked"] as Array).has(type)


func service_seconds(sh: Dictionary, giant: bool = false) -> float:
	var def := type_def(str(sh["type"]))
	var staff_speed: Array = db["shops"]["staff"]["speed"]
	var t := float(def["service"]) * pow(float(db["tuning"]["level_service"]), float(int(sh["level"]) - 1))
	t *= float(staff_speed[clampi(int(sh["staff"]) - 1, 0, staff_speed.size() - 1)])
	if giant and not bool(sh["tall_door"]):
		t *= float(db["tuning"]["giant_low_door"])
	return t


func price_of(sh: Dictionary) -> int:
	return int(type_def(str(sh["type"]))["price"]) + int(db["tuning"]["level_price"]) * (int(sh["level"]) - 1)


## Would this species shop here? {"ok", "why", "text"} - the visible rules (T01, T02).
func welcome(species_id: String, sh: Dictionary) -> Dictionary:
	var m := species(species_id)
	if not (m["wants"] as Array).has(str(sh["type"])):
		return _no("wants", "%ss do not come for this shop." % str(m["name"]))
	if not reachable(str(sh["unit"])):
		return _no("unreachable", "Nobody can reach the upper floor without the escalator.")
	if int(sh["staff"]) <= 0:
		return _no("closed", "A shop with no staff is closed.")
	if str(m["trait"]) == "no_light" and str(sh["lights"]) == "bright":
		return _no("bright", "Vampires never go into a bright shop.")
	return {"ok": true, "why": "", "text": ""}


# ---- planning actions -------------------------------------------------------------------------
func buy_unit(unit: String) -> Dictionary:
	if not all_units().has(unit):
		return _no("unknown", "There is no such unit.")
	if owns_unit(unit):
		return _no("owned", "That unit is already yours.")
	if floor_of(unit) == "upper" and not bool(s["escalator"]):
		return _no("escalator", "Build the escalator first: the upper floor cannot be reached.")
	var cost := int(floor_def(floor_of(unit))["unit_cost"])
	if cash() < cost:
		return _no("cash", "A unit here costs %d. You have %d." % [cost, cash()])
	s["cash"] = cash() - cost
	(s["units"] as Array).append(unit)
	events.append({"type": "unit", "unit": unit, "cost": cost})
	return {"ok": true, "cost": cost}


func build_escalator() -> Dictionary:
	if bool(s["escalator"]):
		return _no("built", "The escalator is already running.")
	var cost := int(db["mall"]["escalator_cost"])
	if cash() < cost:
		return _no("cash", "The escalator costs %d. You have %d." % [cost, cash()])
	s["cash"] = cash() - cost
	s["escalator"] = true
	events.append({"type": "escalator", "cost": cost})
	return {"ok": true, "cost": cost}


func place_shop(type: String, unit: String) -> Dictionary:
	var def := type_def(type)
	if def.is_empty():
		return _no("unknown", "There is no such shop.")
	if not is_unlocked(type):
		return _no("locked", "%s opens after Opening Night." % str(def["name"]))
	if not owns_unit(unit):
		return _no("unit", "That unit is not yours yet. Tap it to buy it.")
	if not shop_at(unit).is_empty():
		return _no("taken", "There is already a shop there.")
	if cash() < int(def["cost"]):
		return _no("cash", "A %s costs %d. You have %d." % [str(def["name"]), int(def["cost"]), cash()])
	s["cash"] = cash() - int(def["cost"])
	var staff := 1 if staff_free() > 0 else 0
	var sh := {"unit": unit, "type": type, "level": 1, "tall_door": false, "lights": "bright", "staff": staff}
	(s["shops"] as Array).append(sh)
	events.append({"type": "shop", "unit": unit, "shop": type, "cost": int(def["cost"])})
	return {"ok": true, "cost": int(def["cost"])}


func remove_shop(unit: String) -> Dictionary:
	var sh := shop_at(unit)
	if sh.is_empty():
		return _no("none", "There is no shop there.")
	var back := int(type_def(str(sh["type"]))["cost"]) / 2
	(s["shops"] as Array).erase(sh)
	s["cash"] = cash() + back
	events.append({"type": "removed", "unit": unit, "cash": back})
	return {"ok": true, "cash": back}


func set_lights(unit: String, lights: String) -> Dictionary:
	var sh := shop_at(unit)
	if sh.is_empty() or not ["bright", "dim"].has(lights):
		return _no("none", "There is no shop there.")
	sh["lights"] = lights
	events.append({"type": "lights", "unit": unit, "lights": lights})
	return {"ok": true}


func set_staff(unit: String, n: int) -> Dictionary:
	var sh := shop_at(unit)
	if sh.is_empty():
		return _no("none", "There is no shop there.")
	var most := int(db["shops"]["staff"]["max_per_shop"])
	if n < 0 or n > most:
		return _no("max", "A shop takes up to %d staff." % most)
	if n - int(sh["staff"]) > staff_free():
		return _no("staff", "Everyone is busy. Take staff from another shop first.")
	sh["staff"] = n
	events.append({"type": "staff", "unit": unit, "staff": n})
	return {"ok": true}


func upgrade(unit: String) -> Dictionary:
	var sh := shop_at(unit)
	if sh.is_empty():
		return _no("none", "There is no shop there.")
	var costs: Array = type_def(str(sh["type"]))["level_costs"]
	var lvl := int(sh["level"])
	if lvl > costs.size():
		return _no("max", "This shop is fully upgraded.")
	var cost := int(costs[lvl - 1])
	if cash() < cost:
		return _no("cash", "The next level costs %d. You have %d." % [cost, cash()])
	s["cash"] = cash() - cost
	sh["level"] = lvl + 1
	events.append({"type": "upgrade", "unit": unit, "level": lvl + 1, "cost": cost})
	return {"ok": true, "cost": cost}


func tall_door(unit: String) -> Dictionary:
	var sh := shop_at(unit)
	if sh.is_empty():
		return _no("none", "There is no shop there.")
	if bool(sh["tall_door"]):
		return _no("built", "This shop already has a tall door.")
	var cost := int(type_def(str(sh["type"]))["door_cost"])
	if cash() < cost:
		return _no("cash", "A tall door costs %d. You have %d." % [cost, cash()])
	s["cash"] = cash() - cost
	sh["tall_door"] = true
	events.append({"type": "door", "unit": unit, "cost": cost})
	return {"ok": true, "cost": cost}


func hire_cost() -> int:
	var st: Dictionary = db["shops"]["staff"]
	return int(st["hire_cost"]) + int(st["hire_step"]) * maxi(0, int(s["staff"]) - int(st["start"]))


func hire_staff() -> Dictionary:
	if int(s["staff"]) >= int(db["shops"]["staff"]["most"]):
		return _no("max", "The staff room is full: %d is the most the mall can keep." % int(db["shops"]["staff"]["most"]))
	var cost := hire_cost()
	if cash() < cost:
		return _no("cash", "Hiring costs %d. You have %d." % [cost, cash()])
	s["cash"] = cash() - cost
	s["staff"] = int(s["staff"]) + 1
	events.append({"type": "hired", "cost": cost})
	return {"ok": true, "cost": cost}


func buy_decoration(id: String) -> Dictionary:
	var def := {}
	for d in db["shops"]["decorations"]:
		if str(d["id"]) == id:
			def = d
	if def.is_empty():
		return _no("unknown", "There is no such decoration.")
	if (s["decorations"] as Array).has(id):
		return _no("owned", "It is already up.")
	if cash() < int(def["cost"]):
		return _no("cash", "%s costs %d. You have %d." % [str(def["name"]), int(def["cost"]), cash()])
	s["cash"] = cash() - int(def["cost"])
	(s["decorations"] as Array).append(id)
	events.append({"type": "decoration", "id": id})
	return {"ok": true}


# ---- nights ---------------------------------------------------------------------------------------
## The night to play next (index from 0); nights after the three challenges grow by themselves.
func night_def(index: int) -> Dictionary:
	var list: Array = db["nights"]["nights"]
	if index < list.size():
		return list[index]
	var last: Dictionary = list[list.size() - 1]
	var after: Dictionary = db["nights"]["after"]
	var extra := index - list.size() + 1
	var crowd := {}
	for sp in last["crowd"]:
		crowd[sp] = int(last["crowd"][sp]) + int(after["grow"]) * extra
	for nc in after.get("newcomers", []):
		var from := int(nc["night"])
		if index + 1 >= from:
			crowd[str(nc["species"])] = int(nc["count"]) + int(after["grow"]) * (index + 1 - from)
	return {"id": "n%d" % (index + 1), "name": str(after["name"]), "crowd": crowd, "target": float(after["target"]), "rent": int(after["rent"]), "seed": 33 + 11 * extra, "unlocks": []}


func night_index() -> int:
	return int(s["night"])


## Pays for a finished rush, once (T04): rent for every open shop (half when the target was
## missed: progress is never taken away) plus the sales.
func bank(rush_id: int, result: Dictionary) -> Dictionary:
	var out := {"banked": false, "rent": 0, "sales": 0, "total": 0, "unlocked": [], "met": [], "next": false}
	if rush_id <= int(s["last_banked"]):
		return out
	s["last_banked"] = rush_id
	out["banked"] = true
	var night := night_def(int(result["night"]))
	var open := 0
	for sh in s["shops"]:
		if int(sh["staff"]) > 0 and reachable(str(sh["unit"])):
			open += 1
	var rent := int(night["rent"]) * open
	if not bool(result["won"]):
		rent = int(floor(float(rent) * float(db["tuning"]["failed_rent"])))
	var sales := int(result["sales"])
	s["cash"] = cash() + rent + sales
	out["rent"] = rent
	out["sales"] = sales
	out["total"] = rent + sales
	for sp in result.get("seen", []):
		if not (s["seen"] as Array).has(sp):
			(s["seen"] as Array).append(sp)
			(out["met"] as Array).append(sp)
	var best: Dictionary = s["best"]
	best[str(night["id"])] = maxf(float(best.get(str(night["id"]), 0.0)), float(result["satisfaction"]))
	if bool(result["won"]) and int(result["night"]) == night_index():
		s["night"] = night_index() + 1
		out["next"] = true
		for u in night.get("unlocks", []):
			if not is_unlocked(str(u)):
				(s["unlocked"] as Array).append(str(u))
				(out["unlocked"] as Array).append(str(u))
	events.append({"type": "banked", "total": rent + sales})
	return out


# ---- repair --------------------------------------------------------------------------------------------
func repair() -> void:
	var m: Dictionary = db["mall"]
	var fresh := not (typeof(s.get("started")) == TYPE_BOOL and bool(s["started"]))
	s["started"] = true
	s["cash"] = int(m["start_cash"]) if fresh else maxi(0, int(_num(s.get("cash"), 0.0)))
	s["night"] = maxi(0, int(_num(s.get("night"), 0.0)))
	s["last_banked"] = maxi(0, int(_num(s.get("last_banked"), 0.0)))
	s["next_rush"] = maxi(int(s["last_banked"]) + 1, int(_num(s.get("next_rush"), 1.0)))
	s["escalator"] = typeof(s.get("escalator")) == TYPE_BOOL and bool(s["escalator"])
	s["staff"] = clampi(int(_num(s.get("staff"), 0.0)), int(db["shops"]["staff"]["start"]), int(db["shops"]["staff"]["most"]))
	var valid := all_units()
	var units: Array = _clean(s.get("units"), valid)
	for f in m["floors"]:
		for i in int(f["start_units"]):
			var u := unit_id(str(f["id"]), i)
			if not units.has(u):
				units.append(u)
	if not bool(s["escalator"]):
		for u in units.duplicate():
			if floor_of(str(u)) == "upper":
				units.erase(u)
	s["units"] = units
	var unlocked: Array = _clean(s.get("unlocked"), PackedStringArray(_types.keys()))
	for t in _types:
		if bool(_types[t].get("start", false)) and not unlocked.has(t):
			unlocked.append(t)
	var nights: Array = db["nights"]["nights"]
	for i in mini(int(s["night"]), nights.size()):
		for u in nights[i].get("unlocks", []):
			if not unlocked.has(str(u)):
				unlocked.append(str(u))
	s["unlocked"] = unlocked
	s["seen"] = _clean(s.get("seen"), PackedStringArray(_species.keys()))
	s["decorations"] = _clean(s.get("decorations"), PackedStringArray(_deco_ids()))
	var best: Dictionary = s["best"] if typeof(s.get("best")) == TYPE_DICTIONARY else {}
	for k in best.keys():
		var v := clampf(_num(best[k], 0.0), 0.0, 1.0)
		if typeof(best[k]) != TYPE_FLOAT or float(best[k]) != v:
			best[k] = v
	s["best"] = best
	# shops: on an owned unit, once per unit, of a known type, with sane settings; staff within the total
	var list: Array = s["shops"] if typeof(s.get("shops")) == TYPE_ARRAY else []
	if fresh and list.is_empty():
		for st in m["start_shops"]:
			list.append({"unit": unit_id("ground", int(st["unit"])), "type": str(st["type"]), "level": 1, "tall_door": false, "lights": "bright", "staff": 1})
	var seen := {}
	var staff_left := int(s["staff"])
	for sh in list.duplicate():
		var keep := typeof(sh) == TYPE_DICTIONARY and _types.has(str(sh.get("type", ""))) and owns_unit(str(sh.get("unit", ""))) and not seen.has(str(sh.get("unit", "")))
		if keep:
			seen[str(sh["unit"])] = true
			var lv := clampi(int(_num(sh.get("level"), 1.0)), 1, (type_def(str(sh["type"]))["level_costs"] as Array).size() + 1)
			if typeof(sh.get("level")) != TYPE_INT or int(sh["level"]) != lv:
				sh["level"] = lv
			var td := typeof(sh.get("tall_door")) == TYPE_BOOL and bool(sh["tall_door"])
			if typeof(sh.get("tall_door")) != TYPE_BOOL or bool(sh["tall_door"]) != td:
				sh["tall_door"] = td
			var li := str(sh.get("lights", "bright")) if ["bright", "dim"].has(str(sh.get("lights", ""))) else "bright"
			if typeof(sh.get("lights")) != TYPE_STRING or str(sh["lights"]) != li:
				sh["lights"] = li
			var st := clampi(int(_num(sh.get("staff"), 1.0)), 0, mini(int(db["shops"]["staff"]["max_per_shop"]), staff_left))
			staff_left -= st
			if typeof(sh.get("staff")) != TYPE_INT or int(sh["staff"]) != st:
				sh["staff"] = st
			for k in (sh as Dictionary).keys():
				if not ["unit", "type", "level", "tall_door", "lights", "staff"].has(k):
					sh.erase(k)
		if not keep:
			list.erase(sh)
	s["shops"] = list
	for k in s.keys():
		if not ["started", "cash", "night", "last_banked", "next_rush", "escalator", "staff", "units", "unlocked", "seen", "decorations", "best", "shops"].has(k):
			s.erase(k)


func _deco_ids() -> Array:
	var out: Array = []
	for d in db["shops"]["decorations"]:
		out.append(str(d["id"]))
	return out


## A list of known ids, each once, in the order it was saved (cleaned in place).
static func _clean(v: Variant, known: Variant) -> Array:
	var allowed: Array = Array(known)
	var out: Array = v if typeof(v) == TYPE_ARRAY else []
	var seen := {}
	for item in out.duplicate():
		var id := str(item)
		if typeof(item) != TYPE_STRING or not allowed.has(id) or seen.has(id):
			out.erase(item)
		else:
			seen[id] = true
	return out


static func _num(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v) if is_finite(float(v)) else fallback
	return fallback


func _no(why: String, text: String) -> Dictionary:
	return {"ok": false, "why": why, "text": text}
