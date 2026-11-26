extends Bot
## Play-test bot: starts the real game and plays it with real touch events -
## the three guided touches (timed), a rush with HELP taps and a pause in the
## middle (T05), the results, dragging a new shop out of the tray, the shop
## sheet (lights, staff, tall door, upgrade), buying a unit, the escalator
## refusal, the briefing, the monster book, decorations, the app sent to the
## background mid-rush (T06), and the reference manager winning the three
## challenge nights.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844


func _mall() -> Mall:
	return App.current.get("mall")


func _rush() -> Rush:
	return App.current.get("rush")


func _view() -> MallView:
	return App.current.get("view")


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _coach_text() -> String:
	var coach: Array = App.current.find_children("*", "Coach", true, false)
	if coach.is_empty() or not (coach[0] as Coach).is_showing():
		return ""
	return (coach[0] as Coach).text


func _tap_unit(unit: String) -> void:
	await tap(_view().window_rect(unit).get_center())
	await wait(0.4)


func _close_sheet() -> void:
	if find("SheetCloseButton") != null:
		await tap_node("SheetCloseButton")
		await wait(0.3)


## Plays the rest of a rush with real taps on every HELP bubble; returns how many it sent.
func _play_rush() -> int:
	var sent := 0
	var guard := 0
	while _rush() != null and not bool(App.current.get("ended")) and guard < 4000:
		guard += 1
		var alerts := _view().alerts
		if not alerts.is_empty() and _rush().helpers_left > 0:
			var before := _rush().helpers_left
			await tap(_view().alert_center(str(alerts[0])))
			if _rush() != null and _rush().helpers_left < before:
				sent += 1
		await wait_frames(6)
	await wait_until(func() -> bool: return find("ResultsModal") != null, 4.0)
	await wait(0.6)
	return sent


func run() -> void:
	step("cold start: home screen")
	await wait_state("HOME")
	await wait(0.8)
	audit_layout()
	await shot("home")
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)

	# ---- the first visit: three touches ------------------------------------------------------------
	step("the first visit: three guided touches, well inside 15 seconds")
	await tap_node("PlayButton")
	await wait_screen("mall")
	var started := App.clock.now()
	await wait(0.8)
	audit_layout()
	await shot("tutorial_start")
	var m := _mall()
	expect(App.state == "TUTORIAL", "a first visit starts in TUTORIAL state")
	expect(_coach_text().contains("Fang Cafe"), "within a second the guide points at the cafe: %s" % _coach_text())
	await tap_node("PharmacyCard")
	await wait(0.3)
	expect(_text("NoteLabel").contains("Opening Night"), "a locked shop says when it opens: %s" % _text("NoteLabel"))
	await _tap_unit("g0")
	expect(find("LightsDimButton") != null, "touch 1: the cafe's sheet")
	expect(_text("SheetStatus").contains("too bright"), "the sheet says vampires will not come in: %s" % _text("SheetStatus"))
	expect(_coach_text().contains("bright"), "the guide explains the rule: %s" % _coach_text())
	await shot("cafe_sheet")
	await tap_node("LightsDimButton")
	await wait(0.4)
	expect(str(m.shop_at("g0")["lights"]) == "dim", "touch 2: the cafe's lights are down")
	expect(find("SheetCloseButton") == null or not find("SheetCloseButton").is_visible_in_tree(), "the sheet gets out of the way")
	expect(_coach_text().contains("Open the doors"), "the guide points at the doors: %s" % _coach_text())
	await tap_node("OpenButton")
	await wait(0.3)
	expect(_rush() != null, "touch 3: the doors open")
	expect(App.state == "PLAYING", "the tutorial is over")
	var took := App.clock.now() - started
	expect(took < 15.0, "from PLAY to the doors opening in %.1f s of play (under 15)" % took)
	expect(bool(_disk()["tutorial_complete"]), "tutorial completion is saved")

	# ---- the first rush ---------------------------------------------------------------------------------
	step("the first rush: vampires only in the dim cafe, HELP when a queue builds")
	await wait(6.0)
	audit_layout()
	await shot("rush_early")
	var r := _rush()
	await wait_until(func() -> bool: return not _view().alerts.is_empty(), 30.0)
	expect(not _view().alerts.is_empty(), "a HELP bubble appears over a busy shop")
	await shot("rush_alert")
	if not _view().alerts.is_empty():
		var before := r.helpers_left
		await tap(_view().alert_center(str(_view().alerts[0])))
		await wait(0.2)
		expect(r.helpers_left == before - 1, "tapping HELP sends a helper (%d left)" % r.helpers_left)
	var bad := 0
	for c in r.customers:
		if str(c["species"]) == "vampire" and str(c["state"]) == "inside" and str(r.shops[str(c["shop"])]["def"]["lights"]) != "dim":
			bad += 1
	expect(bad == 0, "no vampire is inside a bright shop")

	step("pause in the middle of the rush freezes it (T05)")
	await tap_node("RushPauseButton")
	await wait_state("PAUSED")
	var t := r.time
	await wait(1.5)
	expect(r.time == t, "1.5 s behind the pause menu: the rush clock has not moved")
	expect(find("PauseModal") != null and _text("PauseHomeButton").contains("Leave"), "the pause menu says leaving abandons the rush")
	await shot("rush_paused")
	await tap_node("ResumeButton")
	await wait(0.5)
	expect(r.time > t, "after Resume the rush goes on")
	var sent := await _play_rush()
	expect(find("ResultsModal") != null, "closing time: the results")
	var res: Dictionary = App.current.get("last_result")
	expect(bool(res["won"]), "Opening Night won (%d%%)" % int(round(float(res["satisfaction"]) * 100.0)))
	expect(find("ResultsMoney") != null and _text("ResultsMoney").contains("Rent"), "the results show what was paid: %s" % _text("ResultsMoney"))
	expect(find("ResultsUnlocked") != null, "and that the pharmacy is open")
	expect((_disk()["mall"]["seen"] as Array).size() == 2, "ghosts and vampires are in the monster book on disk")
	print("[bot] helpers sent by tapping in the rest of the rush: %d" % sent)
	audit_layout()
	await shot("results_1")
	await tap_node("NextButton")
	await wait(0.6)

	# ---- planning night 2 ---------------------------------------------------------------------------
	step("drag the new pharmacy out of the tray onto an empty unit")
	expect(m.night_index() == 1, "night 2 is next")
	m.s["cash"] = maxi(m.cash(), 260)
	await wait(0.2)
	var card := find("PharmacyCard")
	var target := _view().window_rect("g2").get_center()
	await drag(card.get_global_rect().get_center(), target + Vector2(0, 30.0), 0.5, 16)
	await wait(0.5)
	expect(str(m.shop_at("g2").get("type", "")) == "pharmacy", "the pharmacy opened on the third unit")
	audit_layout()
	await shot("pharmacy_placed")
	await _tap_unit("g2")
	await tap_node("LightsDimButton")
	await wait(0.3)
	expect(str(m.shop_at("g2")["lights"]) == "dim", "dimmed for the vampires")
	await tap_node("StaffPlusButton")
	await wait(0.3)
	expect(_text("NoteLabel").contains("busy") or _text("SheetStatus").contains("busy"), "no free staff: the refusal says why")
	expect(find("HireButton") != null and find("HireButton").is_visible_in_tree(), "and a Hire button is offered")
	await tap_node("HireButton")
	await wait(0.3)
	expect(int(m.s["staff"]) == 4, "one more member of staff hired")
	await tap_node("StaffPlusButton")
	await wait(0.3)
	expect(int(m.shop_at("g2")["staff"]) == 2, "and put to work in the pharmacy")
	await _close_sheet()

	step("the shop sheet: staff, a tall door for the ogres, an upgrade")
	await _tap_unit("g1")
	await tap_node("StaffMinusButton")
	await wait(0.2)
	expect(int(m.shop_at("g1")["staff"]) == 0, "staff taken off the arcade")
	await tap_node("StaffPlusButton")
	await wait(0.2)
	expect(int(m.shop_at("g1")["staff"]) == 1, "and put back")
	await tap_node("DoorButton")
	await wait(0.4)
	expect(bool(m.shop_at("g1")["tall_door"]), "the arcade has a tall door")
	await tap_node("UpgradeButton")
	await wait(0.4)
	expect(int(m.shop_at("g1")["level"]) == 2, "and is level 2")
	audit_layout()
	await shot("shop_sheet")
	await _close_sheet()

	step("buy a unit; the escalator says what it costs")
	await _tap_unit("g4")
	await tap_node("BuyUnitButton")
	await wait(0.4)
	expect(m.owns_unit("g4"), "the unit is bought")
	expect(find("PlaceGrid") != null, "and the shop picker opens on it")
	m.s["cash"] = maxi(m.cash(), 120)
	await tap_node("PlaceBoutiqueButton")
	await wait(0.4)
	expect(str(m.shop_at("g4").get("type", "")) == "boutique", "a boutique opens on it")
	await tap(_view().floor_rect("upper").get_center())
	await wait(0.4)
	expect(find("BuildEscalatorButton") != null, "tapping the closed upper floor offers the escalator")
	var cash := m.cash()
	m.s["cash"] = 20
	await tap_node("BuildEscalatorButton")
	await wait(0.3)
	expect(not bool(m.s["escalator"]) and _text("SheetStatus").contains("150"), "too dear: refused with the price: %s" % _text("SheetStatus"))
	m.s["cash"] = cash
	await _close_sheet()

	step("the night's briefing, the monster book, a decoration")
	await tap_node("NightButton")
	await wait_for("BriefingModal")
	await wait(0.4)
	audit_layout()
	await shot("briefing")
	await tap_node("OkButton")
	await wait(0.3)
	await tap_node("BookButton")
	await wait_for("BookModal")
	await wait(0.4)
	audit_layout()
	await shot("monster_book")
	await tap_node("OkButton")
	await wait(0.3)
	m.s["cash"] = maxi(m.cash(), 40)
	await tap_node("DecorButton")
	await wait_for("DecorModal")
	await shot("decor")
	await tap_node("DecorCobwebButton")
	await wait(0.4)
	expect((m.s["decorations"] as Array).has("cobweb"), "a cobweb garland goes up")

	# ---- night 2, and the app sent away in the middle of it -----------------------------------------
	step("night 2: the app sent to the background mid-rush (T06)")
	await tap_node("OpenButton")
	await wait(0.4)
	if find("WarnModal") != null:
		await tap_node("OpenButton")
		await wait(0.3)
	expect(_rush() != null, "the doors are open")
	var at_doors: Dictionary = (_disk()["mall"] as Dictionary).duplicate(true)
	await wait(8.0)
	await shot("rush_night_2")
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	Save.notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_frames(4)
	expect(App.state == "PAUSED", "backgrounding the app pauses the rush")
	var now_disk: Dictionary = _disk()["mall"]
	var differ: PackedStringArray = []
	for k in at_doors:
		if str(now_disk.get(k)) != str(at_doors[k]):
			differ.append("%s: %s -> %s" % [k, str(at_doors[k]), str(now_disk.get(k))])
	expect(differ.is_empty(), "the save holds the mall as it was when the doors opened, nothing half-paid %s" % "; ".join(differ))
	await tap_node("ResumeButton")
	await wait(0.4)
	await _play_rush()
	res = App.current.get("last_result")
	print("[bot] night 2: %d%% (target %d%%)" % [int(round(float(res["satisfaction"]) * 100.0)), int(round(float(res["target"]) * 100.0))])
	expect(find("ResultsModal") != null, "night 2's results")
	audit_layout()
	await shot("results_2")
	await tap_node("NextButton")
	await wait(0.5)

	# ---- the rest: the reference manager ------------------------------------------------------------------
	step("the reference manager wins the three challenge nights")
	var guard := 0
	while m.night_index() < 3 and guard < 8:
		guard += 1
		MallPilot.plan(m, m.night_index())
		await wait(0.2)
		await tap_node("OpenButton")
		await wait(0.3)
		if find("WarnModal") != null:
			await tap_node("OpenButton")
			await wait(0.3)
		if _rush() != null:
			_rush().run_to_end(true)
		await wait_until(func() -> bool: return find("ResultsModal") != null, 4.0)
		await wait(0.5)
		if guard == 1:
			await shot("results_3")
		await tap_node("NextButton")
		await wait(0.4)
	expect(m.night_index() >= 3, "all three challenge nights won")
	expect(int(_disk()["mall"]["night"]) >= 3, "and the save file says so")
	audit_layout()
	await shot("mall_grown")

	step("the back button: pause, then home")
	while App.modal_count() > 0:
		App.handle_back()
		await wait(0.3)
	App.handle_back()
	await wait_state("PAUSED")
	await tap_node("PauseHomeButton")
	await wait_screen("home")
	await wait(0.6)
	audit_layout()
	await shot("home_end")
	expect(_text("PlayButton") == "CONTINUE", "home offers CONTINUE")
	expect(_text("ProgressLine").contains("challenge nights won"), "and says the challenges are won: %s" % _text("ProgressLine"))
	audit_touch_targets()
