class_name MallPilot
extends RefCounted
## The reference manager: before each night it makes sure every species that
## is coming has somewhere it can and will shop (dim lights for vampires, tall
## doors for ogres, more shops where queues were long), and during the rush it
## taps every alert. Used by the tests and the balance report; it only does
## what a player could, through the same actions.

## Spends what it sensibly can before the night `index`. Returns the actions it took.
static func plan(m: Mall, index: int, careful: bool = true) -> Array:
	var done: Array = []
	var night := m.night_def(index)
	var crowd: Dictionary = night["crowd"]
	# vampires are coming: one shop they want, dimmed
	if crowd.has("vampire") and careful:
		var dim := false
		for sh in m.shops():
			if bool(m.welcome("vampire", sh)["ok"]):
				dim = true
		if not dim:
			for sh in m.shops():
				if (m.species("vampire")["wants"] as Array).has(str(sh["type"])) and str(sh["type"]) != "arcade":
					m.set_lights(str(sh["unit"]), "dim")
					done.append("dim %s" % str(sh["unit"]))
					break
	# shops: aim for roughly one shop per seven customers, of the types the crowd wants
	var total := 0
	for sp in crowd:
		total += int(crowd[sp])
	var want_shops := clampi(int(ceil(float(total) / 6.0)), 2, 12)
	var order := ["boutique", "cafe", "arcade", "pharmacy", "cafe", "arcade", "boutique", "pharmacy", "cafe", "arcade", "pharmacy", "boutique"]
	var guard := 0
	while m.shops().size() < want_shops and guard < 12:
		guard += 1
		# a new shop needs someone to run it: hire first, or stop building
		if m.staff_free() <= 0:
			if m.cash() >= m.hire_cost() + 40 and bool(m.hire_staff()["ok"]):
				done.append("hire")
			else:
				break
		var unit := _free_unit(m)
		if unit.is_empty():
			var to_buy := _unit_to_buy(m)
			if to_buy.is_empty():
				if not bool(m.s["escalator"]) and m.cash() >= int(m.db["mall"]["escalator_cost"]):
					m.build_escalator()
					done.append("escalator")
					continue
				break
			if not bool(m.buy_unit(to_buy)["ok"]):
				break
			done.append("unit %s" % to_buy)
			continue
		var type := ""
		for t in order:
			if m.is_unlocked(str(t)) and m.cash() >= int(m.type_def(str(t))["cost"]) and _count(m, str(t)) <= _count_min(m):
				type = str(t)
				break
		if type.is_empty() or not bool(m.place_shop(type, unit)["ok"]):
			break
		done.append("%s at %s" % [type, unit])
		# a new boutique or pharmacy goes dim for the vampires
		if careful and crowd.has("vampire") and (type == "boutique" or type == "pharmacy"):
			m.set_lights(unit, "dim")
	# ogres: tall doors on the shops they use
	if crowd.has("ogre") and careful:
		for sh in m.shops():
			if (m.species("ogre")["wants"] as Array).has(str(sh["type"])) and not bool(sh["tall_door"]) and m.cash() >= 30:
				m.tall_door(str(sh["unit"]))
				done.append("door %s" % str(sh["unit"]))
	# staff: hire for any shop standing closed, then everyone placed
	for sh in m.shops():
		if int(sh["staff"]) == 0 and m.staff_free() <= 0 and m.cash() >= m.hire_cost():
			m.hire_staff()
			done.append("hire")
	for sh in m.shops():
		if int(sh["staff"]) == 0 and m.staff_free() > 0:
			m.set_staff(str(sh["unit"]), 1)
	# with cash to spare, upgrade
	for sh in m.shops():
		var costs: Array = m.type_def(str(sh["type"]))["level_costs"]
		if int(sh["level"]) <= costs.size() and m.cash() >= int(costs[int(sh["level"]) - 1]) + 60:
			m.upgrade(str(sh["unit"]))
			done.append("upgrade %s" % str(sh["unit"]))
	return done


static func _count(m: Mall, type: String) -> int:
	var n := 0
	for sh in m.shops():
		if str(sh["type"]) == type:
			n += 1
	return n


static func _count_min(m: Mall) -> int:
	var low := 99
	for t in ["cafe", "arcade", "boutique", "pharmacy"]:
		if m.is_unlocked(t):
			low = mini(low, _count(m, t))
	return low


static func _free_unit(m: Mall) -> String:
	for u in m.s["units"]:
		if m.shop_at(str(u)).is_empty() and m.reachable(str(u)):
			return str(u)
	return ""


static func _unit_to_buy(m: Mall) -> String:
	for u in m.all_units():
		if not m.owns_unit(str(u)) and (Mall.floor_of(str(u)) == "ground" or bool(m.s["escalator"])):
			return str(u)
	return ""


## Plays night `index` (planning first), pays it, and returns the result.
static func play_night(m: Mall, index: int, helper: bool = true) -> Dictionary:
	plan(m, index)
	var rush := Rush.new(m, index)
	var r := rush.run_to_end(helper)
	var id := int(m.s["next_rush"])
	m.s["next_rush"] = id + 1
	r["bank"] = m.bank(id, r)
	return r
