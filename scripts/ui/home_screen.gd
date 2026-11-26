extends Screen
## Home: the title, one big PLAY / CONTINUE button, how the mall is doing, and
## the settings. The monsters the player has met stroll past the shops behind.

var _parade: HomeParade


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	var m := Progress.mall(Save.data)
	_parade = HomeParade.new()
	_parade.name = "HomeParade"
	if (m.s["seen"] as Array).size() > 0:
		_parade.species = (m.s["seen"] as Array).duplicate()
	add_child(_parade)

	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.card(0.0, Pal.PLUM, false)
	badge.name = "CashBadge"
	var bsb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	bsb.set_corner_radius_all(26)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 16
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	var brow := UI.hbox(6)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(22, 22)
	coin.draw.connect(func() -> void: MallArt.coin(coin, Vector2(11, 11), 9.0))
	brow.add_child(coin)
	var count := UI.label("%d cash" % m.cash(), 16, Pal.INK, true)
	count.name = "CashCount"
	brow.add_child(count)
	badge.add_child(brow)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)

	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var t1 := UI.fit(UI.title("MIDNIGHT", 58.0 / UI.text_scale, Pal.VIOLET))
	logo.add_child(UI.snug(t1, 0.8))
	var t2 := UI.fit(UI.title("MALL", 72.0 / UI.text_scale, Pal.MINT))
	logo.add_child(UI.snug(t2, 0.8))
	var tag := UI.label("A shopping mall for monsters. Open dusk till dawn.", 16, Pal.INK, true)
	tag.name = "Tagline"
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)
	col.add_child(UI.spacer(true))

	var next := UI.card(10.0, Pal.PLUM, false)
	next.name = "NextCard"
	var nrow := UI.hbox(8)
	nrow.add_child(KitIcon.new("flag", Pal.AMBER, 22))
	var goal := UI.label(_progress_line(m), 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	goal.name = "ProgressLine"
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nrow.add_child(goal)
	next.add_child(nrow)
	col.add_child(next)
	var play := UI.button("CONTINUE" if Progress.has_played(Save.data) else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("mall", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)


func _progress_line(m: Mall) -> String:
	if not Progress.has_played(Save.data):
		return "Two shops, three staff and a crowd of monsters on the way. Opening night!"
	var idx := m.night_index()
	var night := m.night_def(idx)
	var line := "Next: Night %d, %s. %d of %d monsters met." % [idx + 1, str(night["name"]), (m.s["seen"] as Array).size(), m.species_ids().size()]
	if idx >= 3:
		line = "All three challenge nights won! " + line
	return line


func _process(_delta: float) -> void:
	var tag := find_child("Tagline", true, false) as Control
	var next := find_child("NextCard", true, false) as Control
	if tag == null or next == null:
		return
	var top := tag.get_global_rect().end.y + 4.0
	var bottom := next.get_global_rect().position.y - 4.0
	_parade.area = Rect2(0.0, top, App.viewport_size().x, maxf(80.0, bottom - top))


func on_back() -> bool:
	return false
