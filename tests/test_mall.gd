extends TestCase
## The mall rules: the blueprint tests (T01-T04 here; T05 and T06 go through
## the real screens in test_flow.gd) and the everyday rules around them -
## buying, placing, lights, staff, upgrades, doors, the monsters' traits,
## helpers, nights, save repair, and random play that must never break them.


func _fresh() -> Mall:
	return Mall.new(GameData.db(), (Progress.DEFAULTS["mall"] as Dictionary).duplicate(true))


func _rich(cash: int = 5000) -> Mall:
	var m := _fresh()
	m.s["cash"] = cash
	return m


## Every invariant of a mall at rest ("" when sound).
func _broken(m: Mall) -> String:
	if m.cash() < 0:
		return "negative cash"
	var units := {}
	var staff := 0
	for sh in m.shops():
		var u := str(sh["unit"])
		if units.has(u):
			return "two shops on %s" % u
		units[u] = true
		if not m.owns_unit(u):
			return "a shop on unowned %s" % u
		if int(sh["staff"]) < 0 or int(sh["staff"]) > int(m.db["shops"]["staff"]["max_per_shop"]):
			return "bad staff at %s" % u
		staff += int(sh["staff"])
		if int(sh["level"]) < 1 or int(sh["level"]) > 3:
			return "bad level at %s" % u
	if staff > int(m.s["staff"]):
		return "more staff placed than hired"
	if not bool(m.s["escalator"]):
		for u in m.s["units"]:
			if Mall.floor_of(str(u)) == "upper":
				return "an upper unit with no escalator"
	return ""


## Every invariant of a rush in progress ("" when sound).
func _rush_broken(r: Rush) -> String:
	var where := {}
	for unit in r.shops:
		var sh: Dictionary = r.shops[unit]
		var cap := int(r.mall.type_def(str(sh["def"]["type"]))["capacity"])
		if (sh["inside"] as Array).size() > cap:
			return "%s over capacity" % unit
		for id in sh["queue"]:
			if where.has(int(id)):
				return "customer %d in two places" % int(id)
			where[int(id)] = "queue"
		for id in sh["inside"]:
			if where.has(int(id)):
				return "customer %d in two places" % int(id)
			where[int(id)] = "inside"
	for c in r.customers:
		var st := str(c["state"])
		if st == "queue" or st == "inside":
			if str(where.get(int(c["id"]), "")) != st:
				return "customer %d says %s but is not there" % [int(c["id"]), st]
		elif where.has(int(c["id"])):
			return "customer %d is %s but still in a shop list" % [int(c["id"]), st]
	return ""


func test_the_content_matches_the_blueprint() -> void:
	var db := GameData.db()
	eq((db["mall"]["floors"] as Array).size(), 2, "two floors")
	eq((db["shops"]["shops"] as Array).size(), 4, "four shop types to upgrade")
	eq((db["monsters"]["species"] as Array).size(), 5, "five monster species to discover")
	eq((db["nights"]["nights"] as Array).size(), 3, "three night challenges")
	eq(float(db["nights"]["rush_seconds"]), 60.0, "a 60-second rush")
	ok((db["shops"]["decorations"] as Array).size() >= 3, "decorations")
	var traits := {}
	for sp in db["monsters"]["species"]:
		traits[str(sp["trait"])] = true
	ok(traits.has("phase") and traits.has("no_light") and traits.has("giant"), "ghosts phase, vampires shun light, ogres are giants")
	var ghost_shop := false
	var vamp_shop := false
	var m := _fresh()
	for t in m.type_ids():
		var probe := {"unit": "g0", "type": t, "level": 1, "tall_door": false, "lights": "dim", "staff": 1}
		ghost_shop = ghost_shop or bool(m.welcome("ghost", probe)["ok"])
		vamp_shop = vamp_shop or bool(m.welcome("vampire", probe)["ok"])
	ok(ghost_shop and vamp_shop, "there are ghost-compatible and vampire-compatible shops")


func test_a_new_mall() -> void:
	var m := _fresh()
	eq(m.cash(), int(GameData.db()["mall"]["start_cash"]), "starting cash")
	eq((m.s["units"] as Array).size(), 4, "four ground-floor units to start")
	eq(m.shops().size(), 2, "a cafe and an arcade")
	eq(str(m.shop_at("g0")["type"]), "cafe", "the cafe in the first unit")
	eq(str(m.shop_at("g0")["lights"]), "bright", "with bright lights")
	no(bool(m.s["escalator"]), "no escalator yet")
	eq(m.staff_free(), 1, "three staff, two at work")
	eq(m.night_index(), 0, "Opening Night next")
	eq(_broken(m), "", "a new mall is sound")


# ---- T01 -------------------------------------------------------------------------------------
func test_t01_vampires_avoid_lit_shops() -> void:
	var m := _fresh()
	for sh in m.shops():
		var w := m.welcome("vampire", sh)
		if str(sh["type"]) == "cafe":
			no(bool(w["ok"]), "a vampire will not enter the bright cafe")
			eq(str(w["why"]), "bright", "because it is bright")
	# a whole night with every shop bright: not one vampire is served
	var r := Rush.new(m, 0)
	r.run_to_end(true)
	var vamps := 0
	for c in r.customers:
		if str(c["species"]) == "vampire":
			vamps += 1
			eq(str(c["outcome"]), "no_shop", "vampire %d found nowhere" % int(c["id"]))
	eq(vamps, 10, "all ten vampires came")
	ok(r.why_nowhere("vampire").contains("bright"), "and the reason given is the light: %s" % r.why_nowhere("vampire"))
	# each one is reported once, with that reason (the screen tells the player)
	var r2 := Rush.new(m, 0)
	var reported := 0
	while not r2.done:
		r2.step()
		for e in r2.events:
			if str(e["type"]) == "no_shop":
				reported += 1
				ok(str(e.get("reason", "")).contains("bright"), "the no-shop event says why")
		r2.events.clear()
	eq(reported, 10, "one no-shop event per vampire")
	# dim the cafe: vampires shop there, and only in dim shops
	m.set_lights("g0", "dim")
	r = Rush.new(m, 0)
	var entered := 0
	while not r.done:
		r.step()
		for e in r.events:
			if str(e["type"]) == "enter" and str(r.customers[int(e["id"])]["species"]) == "vampire":
				entered += 1
				eq(str(r.shops[str(e["unit"])]["def"]["lights"]), "dim", "a vampire only ever enters a dim shop")
		r.events.clear()
	gt(entered, 5, "with the lights down the vampires come in (%d)" % entered)


func test_t01_the_rule_follows_the_lights_not_the_shop() -> void:
	var m := _rich()
	m.place_shop("boutique", "g2")
	for lights in ["bright", "dim", "bright"]:
		m.set_lights("g2", lights)
		eq(bool(m.welcome("vampire", m.shop_at("g2"))["ok"]), lights == "dim", "boutique %s: vampires %s" % [lights, "welcome" if lights == "dim" else "stay out"])
	m.set_lights("g2", "dim")
	ok(bool(m.welcome("ghost", m.shop_at("g0"))["ok"]), "ghosts do not mind bright lights")


# ---- T02 -----------------------------------------------------------------------------------------
func test_t02_inaccessible_stores_make_no_sales() -> void:
	var m := _rich()
	ok(bool(m.build_escalator()["ok"]), "escalator built")
	ok(bool(m.buy_unit("u0")["ok"]), "an upper unit bought")
	ok(bool(m.place_shop("arcade", "u0")["ok"]), "an arcade upstairs")
	# the escalator breaks (as if it were never built): the upstairs arcade cannot be reached
	m.s["escalator"] = false
	no(m.reachable("u0"), "u0 is out of reach")
	var r := Rush.new(m, 1)
	r.run_to_end(true)
	eq(int(r.shops["u0"]["served"]), 0, "nobody was served upstairs")
	eq(int(r.shops["u0"]["sales"]), 0, "it sold nothing")
	for c in r.customers:
		ne(str(c["shop"]), "u0", "customer %d never chose it" % int(c["id"]))
	# a shop with no staff is closed too
	m.s["escalator"] = true
	m.set_staff("g1", 0)
	m.set_staff("g0", 0)
	r = Rush.new(m, 0)
	r.run_to_end(true)
	eq(int(r.shops["g1"]["sales"]), 0, "a shop with no staff sells nothing")
	gt(int(r.shops["u0"]["sales"]), 0, "and with the escalator back, upstairs sells (the ghosts go up)")


func test_t02_the_upper_floor_needs_the_escalator() -> void:
	var m := _rich()
	var cash := m.cash()
	var r := m.buy_unit("u0")
	no(bool(r["ok"]), "cannot buy upstairs before the escalator")
	eq(str(r["why"]), "escalator", "and says why")
	eq(m.cash(), cash, "nothing spent")
	no(m.owns_unit("u0"), "nothing bought")


# ---- T03 ---------------------------------------------------------------------------------------------
func test_t03_queue_time_affects_satisfaction_deterministically() -> void:
	var cfg: Dictionary = GameData.db()["tuning"]["satisfaction"]
	var last := 2.0
	for i in 11:
		var wait := float(i)
		var s := Rush.served_satisfaction(wait, 8.0, cfg)
		le(s, last, "waiting %d s is never better than waiting less" % i)
		eq(Rush.served_satisfaction(wait, 8.0, cfg), s, "the same wait always gives the same score")
		last = s
	eq(Rush.served_satisfaction(0.0, 8.0, cfg), float(cfg["served_best"]), "no wait: the best score")
	eq(Rush.served_satisfaction(8.0, 8.0, cfg), float(cfg["served_worst"]), "a wait of the whole patience: the worst served score")
	# the same night played twice gives exactly the same outcome for every customer
	var a := _fresh()
	a.set_lights("g0", "dim")
	var b := _fresh()
	b.set_lights("g0", "dim")
	var ra := Rush.new(a, 0)
	var rb := Rush.new(b, 0)
	ra.run_to_end(false)
	rb.run_to_end(false)
	eq(ra.customers.size(), rb.customers.size(), "same crowd")
	var same := true
	for i in ra.customers.size():
		if str(ra.customers[i]["outcome"]) != str(rb.customers[i]["outcome"]) or absf(float(ra.customers[i]["sat"]) - float(rb.customers[i]["sat"])) > 0.000001:
			same = false
	ok(same, "every customer's outcome and score are identical")
	eq(ra.satisfaction(), rb.satisfaction(), "and so is the night's satisfaction")
	# a served customer's score is exactly the formula on its own wait
	for c in ra.customers:
		if str(c["outcome"]) == "served":
			near(float(c["sat"]), Rush.served_satisfaction(float(c["wait"]), float(a.species(str(c["species"]))["patience"]), cfg), 0.000001, "customer %d scored by its wait" % int(c["id"]))
			break


func test_t03_longer_queues_mean_lower_satisfaction() -> void:
	# one cafe for everyone versus a well-spread mall
	var tight := _rich()
	tight.remove_shop("g1")
	tight.set_lights("g0", "dim")
	var roomy := _rich()
	roomy.set_lights("g0", "dim")
	roomy.place_shop("boutique", "g2")
	roomy.set_lights("g2", "dim")
	var rt := Rush.new(tight, 0)
	var rr := Rush.new(roomy, 0)
	rt.run_to_end(false)
	rr.run_to_end(false)
	var wait_t := 0.0
	var wait_r := 0.0
	for c in rt.customers:
		wait_t += float(c["wait"])
	for c in rr.customers:
		wait_r += float(c["wait"])
	gt(wait_t, wait_r, "one shop means longer waits (%.0f s against %.0f s)" % [wait_t, wait_r])
	lt(rt.satisfaction(), rr.satisfaction(), "and lower satisfaction (%d%% against %d%%)" % [int(rt.satisfaction() * 100.0), int(rr.satisfaction() * 100.0)])


# ---- T04 ------------------------------------------------------------------------------------------
func test_t04_end_of_night_income_only_once() -> void:
	var m := _fresh()
	m.set_lights("g0", "dim")
	var r := Rush.new(m, 0)
	var result := r.run_to_end(true)
	ok(bool(result["won"]), "Opening Night won with the cafe dimmed")
	var id := Progress.begin_rush({"mall": m.s})
	var cash := m.cash()
	var paid := m.bank(id, result)
	ok(bool(paid["banked"]), "paid at closing")
	eq(m.cash(), cash + int(paid["total"]), "rent and sales added once")
	eq(int(paid["sales"]), int(result["sales"]), "the sales are what the rush took")
	eq(m.night_index(), 1, "on to night 2")
	eq(paid["unlocked"], ["pharmacy"], "the pharmacy opens")
	var after := m.cash()
	for i in 3:
		var again := m.bank(id, result)
		no(bool(again["banked"]), "banking the same night again pays nothing (try %d)" % (i + 1))
	eq(m.cash(), after, "cash unchanged")
	eq(m.night_index(), 1, "the night does not advance twice")
	eq((m.s["unlocked"] as Array).count("pharmacy"), 1, "the pharmacy is unlocked once")
	no(bool(m.bank(id - 1, result)["banked"]), "an older rush cannot be paid either")


func test_t04_a_lost_night_pays_half_and_takes_nothing() -> void:
	var m := _fresh()
	var shops_before := m.shops().duplicate(true)
	var r := Rush.new(m, 0)
	var result := r.run_to_end(true)
	no(bool(result["won"]), "Opening Night lost with every shop bright")
	var paid := m.bank(Progress.begin_rush({"mall": m.s}), result)
	eq(int(paid["rent"]), int(floor(float(GameData.db()["nights"]["nights"][0]["rent"]) * 2.0 * 0.5)), "half rent for the two open shops")
	eq(m.night_index(), 0, "the night is still to win")
	eq(m.shops(), shops_before, "every shop is still there")
	eq((m.s["unlocked"] as Array).has("pharmacy"), false, "nothing unlocked by a loss")


# ---- the monsters' traits ------------------------------------------------------------------------
func test_ghosts_drift_through_the_wall_past_the_queue() -> void:
	# night 2: ogres queue at the only arcade; the ghosts drift past them
	var m := _fresh()
	m.remove_shop("g0")
	var r := Rush.new(m, 1)
	var entered_ahead := false
	while not r.done and not entered_ahead:
		r.step()
		for e in r.events:
			if str(e["type"]) == "enter" and bool(e["phase"]):
				var unit := str(e["unit"])
				for id in r.shops[unit]["queue"]:
					var c := r.customers[int(id)]
					if str(c["species"]) != "ghost" and float(c["t0"]) < float(r.customers[int(e["id"])]["t0"]):
						entered_ahead = true
		r.events.clear()
	ok(entered_ahead, "a ghost went in while an earlier non-ghost was still queueing at the door")


func test_ogres_duck_under_a_low_door_and_a_tall_door_fixes_it() -> void:
	var m := _rich()
	var sh := m.shop_at("g0")
	var low := m.service_seconds(sh, true)
	near(low, m.service_seconds(sh, false) * float(GameData.db()["tuning"]["giant_low_door"]), 0.0001, "an ogre's visit under a low door takes longer")
	ok(bool(m.tall_door("g0")["ok"]), "fit a tall door")
	near(m.service_seconds(sh, true), m.service_seconds(sh, false), 0.0001, "now it takes no longer than anyone's")
	no(bool(m.tall_door("g0")["ok"]), "a second tall door is refused")


func test_upgrades_and_staff_speed_service() -> void:
	var m := _rich()
	var sh := m.shop_at("g0")
	var base := m.service_seconds(sh)
	ok(bool(m.set_staff("g0", 2)["ok"]), "a second member of staff")
	lt(m.service_seconds(sh), base, "serves faster")
	var p := m.price_of(sh)
	ok(bool(m.upgrade("g0")["ok"]), "upgrade")
	lt(m.service_seconds(sh), base * 0.7, "faster again")
	gt(m.price_of(sh), p, "and pricier")
	ok(bool(m.upgrade("g0")["ok"]), "top level")
	var cash := m.cash()
	no(bool(m.upgrade("g0")["ok"]), "no level beyond the top")
	eq(m.cash(), cash, "nothing spent")
	no(bool(m.set_staff("g1", 2)["ok"]), "no staff left for a second at the arcade")
	no(bool(m.set_staff("g0", 3)["ok"]), "no more than two in one shop")


func test_hiring_staff() -> void:
	var m := _rich(1000)
	m.place_shop("boutique", "g2")
	m.place_shop("arcade", "g3")
	eq(int(m.shop_at("g3")["staff"]), 0, "a fourth shop opens closed: all three staff are busy")
	var c1 := m.hire_cost()
	var cash := m.cash()
	ok(bool(m.hire_staff()["ok"]), "hire one more")
	eq(m.cash(), cash - c1, "paid the hiring cost")
	eq(m.staff_free(), 1, "one free")
	ok(bool(m.set_staff("g3", 1)["ok"]), "and the fourth shop opens")
	gt(m.hire_cost(), c1, "each hire costs more than the last")
	m.s["cash"] = 100000
	var guard := 0
	while bool(m.hire_staff()["ok"]) and guard < 40:
		guard += 1
	eq(int(m.s["staff"]), int(GameData.db()["shops"]["staff"]["most"]), "up to the most the mall can keep")
	var poor := _fresh()
	poor.s["cash"] = 0
	no(bool(poor.hire_staff()["ok"]), "no hiring without the cash")
	eq(int(poor.s["staff"]), 3, "nobody hired")


func test_helpers() -> void:
	var m := _fresh()
	m.set_lights("g0", "dim")
	var r := Rush.new(m, 0)
	ok(bool(r.help("g0")["ok"]), "a helper to the cafe")
	ok(bool(r.help("g1")["ok"]), "a helper to the arcade")
	no(bool(r.help("g0")["ok"]), "a second helper to the same shop is refused while the first is there")
	eq(r.helpers_left, 1, "one helper left")
	for i in 60 * 9:
		r.step()
	ok(bool(r.help("g0")["ok"]), "after the first helper finishes, the third can go")
	eq(r.helpers_left, 0, "all three used")
	no(bool(r.help("g1")["ok"]), "no fourth helper")
	no(bool(r.help("g9")["ok"]), "no helper to a shop that is not there")


func test_alerts_warn_before_anyone_gives_up() -> void:
	var m := _fresh()
	m.remove_shop("g1")
	m.set_lights("g0", "dim")
	var r := Rush.new(m, 0)
	var first_alert := -1.0
	var first_give_up := -1.0
	while not r.done:
		r.step()
		if first_alert < 0.0 and not r.alerts().is_empty():
			first_alert = r.time
		for e in r.events:
			if str(e["type"]) == "gave_up" and first_give_up < 0.0:
				first_give_up = r.time
		r.events.clear()
	gt(first_give_up, 0.0, "a lone cafe makes someone give up")
	ok(first_alert >= 0.0 and first_alert < first_give_up, "the alert came first (%.1f s before)" % (first_give_up - first_alert))


# ---- planning refusals change nothing ------------------------------------------------------------------
func test_refusals_change_nothing() -> void:
	var m := _fresh()
	m.s["cash"] = 10
	var before := m.s.duplicate(true)
	for r in [m.place_shop("boutique", "g2"), m.place_shop("pharmacy", "g2"), m.place_shop("cafe", "g4"), m.place_shop("cafe", "g0"),
			m.buy_unit("g4"), m.buy_unit("g0"), m.build_escalator(), m.upgrade("g0"), m.tall_door("g0"), m.buy_decoration("fountain"),
			m.set_lights("g3", "dim"), m.remove_shop("g3"), m.set_staff("g0", 5)]:
		no(bool(r["ok"]), "refused: %s" % str(r["text"]))
		ok(not str(r["text"]).is_empty(), "with a reason")
	eq(m.s, before, "the mall is exactly as it was")


# ---- nights ------------------------------------------------------------------------------------
func test_the_nights_grow_and_bring_new_species() -> void:
	var m := _fresh()
	var seen := {}
	var last := 0
	for i in 8:
		var n := m.night_def(i)
		var total := 0
		for sp in n["crowd"]:
			total += int(n["crowd"][sp])
			seen[str(sp)] = true
		ge(total, last, "night %d is no smaller than the one before" % (i + 1))
		last = total
		ok(float(n["target"]) > 0.0 and float(n["target"]) < 1.0, "night %d has a sensible target" % (i + 1))
	eq(seen.size(), 5, "all five species come by night 8")


func test_the_reference_manager_wins_the_three_challenges() -> void:
	var m := _fresh()
	var tries := 0
	while m.night_index() < 3 and tries < 8:
		tries += 1
		MallPilot.plan(m, m.night_index())
		var r := Rush.new(m, m.night_index())
		m.bank(Progress.begin_rush({"mall": m.s}), r.run_to_end(true))
		eq(_broken(m), "", "the mall stays sound after night %d" % tries)
	ge(m.night_index(), 3, "all three challenge nights won (%d attempts)" % tries)
	ge((m.s["seen"] as Array).size(), 3, "three species met")


# ---- save repair --------------------------------------------------------------------------------------
func test_a_damaged_save_is_repaired() -> void:
	var junk := {"started": true, "cash": -40, "night": "x", "escalator": "yes", "staff": 99,
		"units": ["g0", "g0", "u2", 7, "zz", "g1"],
		"shops": [{"unit": "g0", "type": "cafe", "level": 9, "lights": "neon", "staff": 5, "extra": 1}, {"unit": "g0", "type": "arcade"}, {"unit": "g5", "type": "cafe"}, {"unit": "g1", "type": "spa"}, "junk"],
		"unlocked": ["pharmacy", "pharmacy", 3], "seen": ["ghost", "kraken"], "best": {"n1": 7.0, "n2": "a"}, "decorations": ["cobweb", "cobweb"], "rogue": true}
	var m := Mall.new(GameData.db(), junk)
	eq(m.cash(), 0, "negative cash becomes 0")
	eq(m.night_index(), 0, "a nonsense night becomes 0")
	eq(int(m.s["staff"]), int(GameData.db()["shops"]["staff"]["most"]), "an impossible staff count is clamped")
	no(bool(m.s["escalator"]), "a nonsense escalator is not built")
	no(m.owns_unit("u2"), "and so an upstairs unit is dropped")
	ok(m.owns_unit("g0") and m.owns_unit("g2") and m.owns_unit("g3"), "the starting units are owned")
	eq(m.shops().size(), 1, "only the one valid shop survives")
	var sh := m.shop_at("g0")
	eq(str(sh["type"]), "cafe", "the first shop on g0 is kept")
	eq(int(sh["level"]), 3, "level clamped")
	eq(str(sh["lights"]), "bright", "nonsense lights become bright")
	le(int(sh["staff"]), 2, "staff clamped")
	no(sh.has("extra"), "unknown fields dropped")
	eq(m.s["unlocked"].count("pharmacy"), 1, "a duplicate unlock removed")
	eq(m.s["seen"], ["ghost"], "an unknown species removed")
	eq(float(m.s["best"]["n1"]), 1.0, "a best score clamped")
	no(m.s.has("rogue"), "unknown keys dropped")
	eq(_broken(m), "", "the repaired mall is sound")
	# repair keeps the order and identity of good data
	var good := _rich()
	good.place_shop("boutique", "g2")
	good.place_shop("arcade", "g3")
	var copy := good.s.duplicate(true)
	Mall.new(GameData.db(), copy)
	eq(copy, good.s, "repairing a sound mall changes nothing")


# ---- random stress ---------------------------------------------------------------------------------------
func test_random_play_never_breaks_the_rules() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	var m := _rich(400)
	var nights := 0
	for round in 14:
		for i in 60:
			var unit := str(m.all_units()[rng.randi_range(0, 11)])
			var type := str(m.type_ids()[rng.randi_range(0, 3)])
			match rng.randi_range(0, 9):
				0: m.buy_unit(unit)
				1: m.place_shop(type, unit)
				2: m.remove_shop(unit)
				3: m.set_lights(unit, "dim" if rng.randf() < 0.5 else "bright")
				4: m.set_staff(unit, rng.randi_range(-1, 3))
				5: m.upgrade(unit)
				6: m.tall_door(unit)
				7: m.build_escalator()
				8: m.buy_decoration(str(["neon_bat", "cobweb", "fountain", "nope"][rng.randi_range(0, 3)]))
				9:
					if rng.randf() < 0.3:
						m.hire_staff()
					m.s["cash"] = m.cash() + rng.randi_range(0, 30)
			var why := _broken(m)
			if not why.is_empty():
				fail("round %d action %d broke the mall: %s" % [round, i, why])
				return
		var r := Rush.new(m, m.night_index())
		var guard := 0
		while not r.done and guard < 5000:
			guard += 1
			if rng.randf() < 0.02:
				r.help(str(r.shops.keys()[rng.randi_range(0, r.shops.size() - 1)]) if not r.shops.is_empty() else "g0")
			r.step()
			if guard % 30 == 0:
				var rb := _rush_broken(r)
				if not rb.is_empty():
					fail("round %d rush broke: %s" % [round, rb])
					return
		ok(r.done, "round %d: the rush closes" % round)
		var res := r.result()
		eq(int(res["served"]) + int(res["gave_up"]) + int(res["no_shop"]) + int(res["closing"]), r.customers.size(), "round %d: every customer accounted for" % round)
		var cash := m.cash()
		var paid := m.bank(Progress.begin_rush({"mall": m.s}), res)
		eq(m.cash(), cash + int(paid["total"]), "round %d: paid what it says" % round)
		if bool(res["won"]):
			nights += 1
	eq(_broken(m), "", "the mall is sound after 14 random nights")
