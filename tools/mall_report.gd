extends SceneTree
## Balance report: the reference manager plays ten nights. Shows each night's
## satisfaction against the target, what was served, the money, and what was
## bought - and checks the three challenge nights can be won.
##   godot --headless --path . --script res://tools/mall_report.gd
## Writes docs/mall_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	_say("Midnight Mall balance report. The reference manager (scripts/game/mall_pilot.gd) sets the mall up before each night and taps every alert during the rush. NO HELPERS never taps an alert. CARELESS never dims a light or fits a tall door.")
	_say("")
	var ok := true
	for style in ["WITH HELPERS", "NO HELPERS", "CARELESS"]:
		var state: Dictionary = (Progress.DEFAULTS["mall"] as Dictionary).duplicate(true)
		var m := Mall.new(GameData.db(), state)
		_say(style + ":")
		var tries := 0
		while m.night_index() < 8 and tries < (14 if style != "CARELESS" else 4):
			tries += 1
			var idx := m.night_index()
			var plan := MallPilot.plan(m, idx, style != "CARELESS")
			var rush := Rush.new(m, idx)
			var r := rush.run_to_end(style == "WITH HELPERS")
			var id := int(m.s["next_rush"])
			m.s["next_rush"] = id + 1
			var b := m.bank(id, r)
			_say("  %-16s %s  satisfaction %3d%% (target %d%%)  served %2d, gave up %d, nowhere %d, closing %d  +%d cash (%d in all)  [%s]" % [str(m.night_def(idx)["name"]), "WON " if bool(r["won"]) else "lost", int(round(float(r["satisfaction"]) * 100.0)), int(round(float(r["target"]) * 100.0)), int(r["served"]), int(r["gave_up"]), int(r["no_shop"]), int(r["closing"]), int(b["total"]), m.cash(), ", ".join(plan)])
		var won := m.night_index() >= 3
		_say("SUMMARY %s: %s after %d nights; %d shops, %d staff, escalator %s; %d of %d species met" % [style, "the three challenge nights WON" if won else "the challenge nights NOT all won", tries, m.shops().size(), int(m.s["staff"]), "yes" if bool(m.s["escalator"]) else "no", (m.s["seen"] as Array).size(), m.species_ids().size()])
		if style == "WITH HELPERS" and not won:
			ok = false
		if style == "CARELESS" and won:
			ok = false    # planning must matter: a mall set up carelessly should not win
		_say("")
	_say("RESULT: %s" % ("the reference manager wins the three challenge nights, and careless planning does not" if ok else "a challenge night could not be won"))
	var f := FileAccess.open("res://docs/mall_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	quit(0 if ok else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
