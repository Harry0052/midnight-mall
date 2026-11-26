extends TestCase
## Boots the real main scene headless and walks the whole flow:
## BOOT -> HOME -> TUTORIAL (the cafe, its lights, the doors) -> PLAYING (the
## rush) -> PAUSED -> PLAYING -> app force-closed in the middle of a rush and
## reopened -> a full night played to the results -> HOME -> reset. On the way
## it checks, through the real screens and the real save file, that pause
## freezes the rush (T05), that a force-close mid-rush leaves the save exactly
## as it was when the doors opened (T06), and that a night pays once (T04).

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


## As the OS does it: the app is told it is going away, then it is gone.
func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _mall() -> Mall:
	return App.current.get("mall")


func _rush() -> Rush:
	return App.current.get("rush")


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	App.clock.synthetic = true
	App.clock.reset()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	Save.set_setting("reduced_motion", true)
	ok(Save.flush(), "settings flushed")
	eq(bool(_disk()["settings"]["reduced_motion"]), true, "a setting survives a reload")
	Save.set_setting("reduced_motion", false)

	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("mall"), "the mall")
	eq(App.state, "TUTORIAL", "a first visit is guided")
	var m := _mall()
	# a refusal through the screen changes nothing
	var cash := m.cash()
	App.current.call("_place", "pharmacy", "g2")
	eq(m.cash(), cash, "a locked shop cannot be placed")
	eq(m.shop_at("g2"), {}, "and nothing is there")
	# the three guided touches
	App.current.call("_tap", {"kind": "shop", "unit": "g0"})
	await tree.process_frame
	ok(_button("LightsDimButton") != null, "1: the cafe's sheet is open")
	ok(await _press("LightsDimButton"), "2: lights down")
	eq(str(m.shop_at("g0")["lights"]), "dim", "the cafe is dim")
	ok(await _wait(func() -> bool: return _button("OpenButton") != null), "the sheet closed by itself and the doors are in reach")
	ok(await _press("OpenButton"), "3: open the doors")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "the tutorial is over")
	ok(bool(_disk()["tutorial_complete"]), "and that is saved at once")
	var r := _rush()
	ok(r != null, "the rush is on")
	ok(await _wait(func() -> bool: return r.time > 1.0), "and running")

	# ---- T05: pause freezes the rush
	App.handle_back()
	eq(App.state, "PAUSED", "with nothing open, the back button pauses")
	ok(tree.paused, "the scene tree is paused")
	var t := r.time
	var n := r.customers.size()
	App.clock.travel(30.0)
	for i in 120:
		await tree.process_frame
	eq(r.time, t, "two seconds of frames (and 30 s of clock) behind the pause menu: the rush clock has not moved (T05)")
	eq(r.customers.size(), n, "nobody arrived while paused")
	ok(await _press("ResumeButton"), "Resume")
	ok(await _wait(func() -> bool: return App.state == "PLAYING"), "playing again")
	ok(await _wait(func() -> bool: return r.time > t + 0.5), "the rush goes on from where it stopped")

	# ---- T06: force-closed in the middle of the rush
	var at_doors: Dictionary = (_disk()["mall"] as Dictionary).duplicate(true)
	eq(str(at_doors["shops"][0]["lights"]), "dim", "the save holds the mall as it was when the doors opened")
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened to HOME")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "CONTINUE is offered")
	eq(_disk()["mall"], at_doors, "the save is exactly as it was when the doors opened: nothing paid, nothing lost (T06)")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("mall"), "the mall again")
	m = _mall()
	eq(App.state, "PLAYING", "no tutorial the second time")
	eq(m.night_index(), 0, "Opening Night is still to play")
	eq(str(m.shop_at("g0")["lights"]), "dim", "the cafe is still dim")
	eq(_rush(), null, "no rush is running")

	# ---- a whole night, to the results; T04 through the screen
	cash = m.cash()
	ok(await _press("OpenButton"), "open the doors again")
	r = _rush()
	r.run_to_end(true)
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "ResultsModal"), "the results")
	var paid: Dictionary = App.current.get("last_paid")
	ok(bool(paid["banked"]), "the night was paid")
	eq(m.cash(), cash + int(paid["total"]), "once")
	eq(int(_disk()["mall"]["cash"]), m.cash(), "and saved")
	eq(m.night_index(), 1, "on to night 2")
	App.current.call("_finish_rush")
	eq(m.cash(), cash + int(paid["total"]), "finishing again pays nothing")
	ok(await _press("NextButton"), "Next night")
	ok(await _wait(func() -> bool: return _rush() == null and _button("OpenButton") != null), "back to planning")
	ok(m.is_unlocked("pharmacy"), "the pharmacy is open")
	ok(_button("BookButton") != null, "the monster book")
	ok(await _press("BookButton"), "open it")
	ok(await _wait(func() -> bool: return App.modal_count() > 0 and App.top_modal().name == "BookModal"), "the book is open")
	App.handle_back()
	ok(await _wait(func() -> bool: return App.modal_count() == 0), "closed with back")

	App.handle_back()
	ok(await _wait(func() -> bool: return App.state == "PAUSED"), "paused")
	ok(await _press("PauseHomeButton"), "Save & go home")
	ok(await _on("home"), "home")
	no(tree.paused, "leaving un-pauses the scene tree")

	# ---- reset
	Save.reset_progress()
	App.go("mall", {})
	ok(await _on("mall"), "the mall after a reset")
	eq(App.state, "TUTORIAL", "the tutorial is offered again")
	eq(_mall().shops().size(), 2, "a cafe and an arcade again")
	eq(_mall().cash(), int(GameData.db()["mall"]["start_cash"]), "with the starting cash")

	App.reset_for_tests()
	App.clock.synthetic = false
	App.clock.reset()
	Save.path_override = ""
