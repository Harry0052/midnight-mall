extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## Plays the real screens: the guided first night with real taps, then the
## reference manager sets up the later nights and the rushes run on their own.

const SIZE := Vector2i(1290, 2796)


func _mall() -> Mall:
	return App.current.get("mall")


func _rush() -> Rush:
	return App.current.get("rush")


func _view() -> MallView:
	return App.current.get("view")


## Like shot_hires, but without pausing the game (a pause lets go of the finger, and this shot is mid-drag).
func _shot_live(label: String) -> void:
	var win := get_window()
	var old_size := win.size
	win.size = SIZE
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots_dir.path_join(label + ".png"))
	steps.append("hires shot: %s.png %dx%d" % [label, img.get_width(), img.get_height()])
	win.size = old_size
	for i in 3:
		await get_tree().process_frame


func _next() -> void:
	await wait_until(func() -> bool: return find("ResultsModal") != null, 8.0)
	await wait(0.6)
	await tap_node("NextButton")
	await wait(0.6)


func _open() -> void:
	await tap_node("OpenButton")
	await wait(0.3)
	if find("WarnModal") != null:
		await tap_node("OpenButton")
		await wait(0.3)


## Lets a rush run with helpers sent on every alert, until `secs` of it have passed.
func _rush_until(secs: float) -> void:
	App.current.set("autoplay", true)
	await wait_until(func() -> bool: return _rush() == null or _rush().done or _rush().time >= secs, 90.0)
	App.current.set("autoplay", false)


func _finish_night() -> void:
	if _rush() != null:
		_rush().run_to_end(true)
	await _next()


func run() -> void:
	await wait_state("HOME")
	await wait(1.5)
	await shot_hires("01_home", SIZE)
	await tap_node("PlayButton")
	await wait_screen("mall")
	await wait(1.0)
	await tap(_view().window_rect("g0").get_center())
	await wait(1.2)
	await shot_hires("02_dim_the_lights", SIZE)
	await tap_node("LightsDimButton")
	await wait(0.5)
	await _open()
	await _rush_until(17.0)
	await shot_hires("03_opening_night", SIZE)
	await _rush_until(70.0)
	await wait_until(func() -> bool: return find("ResultsModal") != null, 8.0)
	await wait(1.6)
	await shot_hires("04_night_won", SIZE)
	await tap_node("NextButton")
	await wait(0.6)

	# drag the new pharmacy out of the tray, caught mid-drag
	var m := _mall()
	var from := find("PharmacyCard").get_global_rect().get_center()
	var to := _view().window_rect("g2").get_center() + Vector2(0, 30.0)
	touch_down(from)
	for i in 12:
		await wait_frames(2)
		touch_move(from.lerp(to, float(i + 1) / 14.0))
	await wait(0.4)
	await _shot_live("05_drag_a_shop")
	touch_move(to)
	await wait_frames(2)
	touch_up(to)
	await wait(0.6)
	m.set_lights("g2", "dim")

	# the reference manager runs the mall for a while
	var guard := 0
	while m.night_index() < 5 and guard < 10:
		guard += 1
		MallPilot.plan(m, m.night_index())
		await wait(0.2)
		await _open()
		if guard == 2:
			await _rush_until(26.0)
			await shot_hires("06_big_appetites", SIZE)
		await _finish_night()
	MallPilot.plan(m, m.night_index())
	await wait(0.4)
	await tap(_view().window_rect("g1").get_center())
	await wait(1.0)
	await shot_hires("07_set_up_a_shop", SIZE)
	await tap_node("SheetCloseButton")
	await wait(0.4)
	await _open()
	await _rush_until(24.0)
	await shot_hires("08_two_floors", SIZE)
	await _finish_night()
	await tap_node("BookButton")
	await wait_for("BookModal")
	await wait(1.0)
	await shot_hires("09_monster_book", SIZE)
