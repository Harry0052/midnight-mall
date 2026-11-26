class_name MallHud
extends Control
## The mall's fixed controls. Between rushes - top: cash, tonight's night (tap
## for its briefing), the monster book, pause; bottom: the tray of shops to
## drag onto empty units, decorations, and OPEN THE DOORS. During a rush -
## top: the clock, the satisfaction bar with tonight's target marked on it,
## the takings and the helpers left; bottom: one line saying what to do.

signal pause_pressed
signal night_pressed
signal book_pressed
signal decor_pressed
signal open_pressed

var cards: Dictionary = {}

var _top: Control
var _bottom: Control
var _plan_top: Control
var _rush_top: Control
var _plan_bottom: Control
var _rush_bottom: Control
var _cash: Label
var _night: Label
var _clock_label: Label
var _sales: Label
var _helpers: Control
var _helpers_left: int = 0
var _sat_bar: Control
var _sat_label: Label
var _hint: Label
var _sat: float = 1.0
var _target: float = 0.65
var _float_host: Control
var _clock: float = 0.0
var _banner_at: float = -100.0
var _banner_slot: int = 0
var _shown: Dictionary = {}
var _rush_mode: bool = false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func build(mall: Mall) -> void:
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)
	var safe := UI.safe_area(10.0, 560.0)
	add_child(safe)
	var col := UI.vbox(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)
	_top = UI.vbox(6)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_top)

	# ---- planning: top - cash, the monster book and pause; under them, tonight's night
	_plan_top = UI.vbox(6)
	_plan_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_plan_top)
	var prow := UI.hbox(6)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan_top.add_child(prow)
	_cash = _chip(prow, "CashChip", Callable())
	var book := UI.button("Monsters", "secondary")
	book.name = "BookButton"
	book.custom_minimum_size = Vector2(0, 52)
	book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	book.pressed.connect(func() -> void: book_pressed.emit())
	var bg := MallPanels.Glyph.new("ghost", 34.0)
	bg.position = Vector2(8, 9)
	book.add_child(bg)
	book.add_theme_constant_override("h_separation", 0)
	book.alignment = HORIZONTAL_ALIGNMENT_CENTER
	prow.add_child(book)
	var pause := UI.icon_button("pause", 52.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	prow.add_child(pause)
	var night := UI.button(" ", "secondary", "flag")
	night.name = "NightButton"
	night.custom_minimum_size = Vector2(0, 56.0 + 10.0 * (UI.text_scale - 1.0) / 0.15)
	night.pressed.connect(func() -> void: night_pressed.emit())
	_plan_top.add_child(night)
	_night = UI.label("", 14, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	_night.name = "NightLabel"
	_night.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_night.max_lines_visible = 2
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.offset_left = 50
	_night.offset_right = -10
	_night.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	night.add_child(_night)

	# ---- rush: top
	_rush_top = UI.vbox(6)
	_rush_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_rush_top)
	var r1 := UI.hbox(6)
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rush_top.add_child(r1)
	var clock_card := UI.card(8.0, Pal.PLUM, false)
	clock_card.name = "ClockCard"
	clock_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_card.custom_minimum_size = Vector2(0, 52)
	clock_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clock_label = UI.fit(UI.label("1:00", 20, Pal.INK, true))
	_clock_label.name = "ClockLabel"
	clock_card.add_child(_clock_label)
	r1.add_child(clock_card)
	_sales = _chip(r1, "SalesChip", Callable())
	_helpers = Control.new()
	_helpers.name = "HelpersChip"
	_helpers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_helpers.custom_minimum_size = Vector2(96, 52)
	_helpers.draw.connect(_draw_helpers)
	r1.add_child(_helpers)
	var pause2 := UI.icon_button("pause", 52.0, "secondary")
	pause2.name = "RushPauseButton"
	pause2.pressed.connect(func() -> void: pause_pressed.emit())
	r1.add_child(pause2)
	var sat_card := UI.card(8.0, Pal.PLUM, false)
	sat_card.name = "SatisfactionCard"
	sat_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rush_top.add_child(sat_card)
	var sc := UI.vbox(4)
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sat_card.add_child(sc)
	_sat_label = UI.label("", 14, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	_sat_label.name = "SatisfactionLabel"
	UI.fit(_sat_label, 10)
	sc.add_child(_sat_label)
	_sat_bar = Control.new()
	_sat_bar.name = "SatisfactionBar"
	_sat_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sat_bar.custom_minimum_size = Vector2(0, 18)
	_sat_bar.draw.connect(_draw_sat)
	sc.add_child(_sat_bar)

	col.add_child(UI.spacer(true))

	_bottom = UI.vbox(8)
	_bottom.name = "BottomBar"
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_bottom)
	# ---- planning: bottom
	_plan_bottom = UI.vbox(8)
	_plan_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_plan_bottom)
	var tray := UI.hbox(6)
	tray.name = "ShopTray"
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan_bottom.add_child(tray)
	for t in mall.type_ids():
		var card := ShopCard.new(str(t), mall)
		card.name = "%sCard" % str(t).to_pascal_case()
		tray.add_child(card)
		cards[str(t)] = card
	var r2 := UI.hbox(8)
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan_bottom.add_child(r2)
	var decor := UI.button("Decor", "secondary", "star")
	decor.name = "DecorButton"
	decor.custom_minimum_size.y = 60
	decor.pressed.connect(func() -> void: decor_pressed.emit())
	r2.add_child(decor)
	var open := UI.button("OPEN THE DOORS", "primary", "play")
	open.name = "OpenButton"
	open.custom_minimum_size.y = 60
	open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open.pressed.connect(func() -> void: open_pressed.emit())
	r2.add_child(open)
	# ---- rush: bottom
	_rush_bottom = UI.card(10.0, Draw.alpha(Pal.PLUM, 0.95), false)
	_rush_bottom.name = "RushHint"
	_rush_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_rush_bottom)
	_hint = UI.label("", 14, Pal.INK, true)
	_hint.name = "RushHintLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rush_bottom.add_child(_hint)
	set_rush(false)


func _chip(row: HBoxContainer, node_name: String, on_press: Callable) -> Label:
	var b := UI.button(" ", "secondary")
	b.name = node_name
	b.custom_minimum_size = Vector2(92, 52.0)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(b)
	var ic := Control.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(8, 12)
	ic.size = Vector2(28, 28)
	ic.draw.connect(func() -> void: MallArt.coin(ic, Vector2(14, 14), 10.0))
	b.add_child(ic)
	var l := UI.label("", 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	l.name = node_name.replace("Chip", "") + "Count"
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 38
	l.offset_right = -4
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.fit(l, 11)
	b.add_child(l)
	return l


func set_rush(on: bool) -> void:
	_rush_mode = on
	_plan_top.visible = not on
	_plan_bottom.visible = not on
	_rush_top.visible = on
	_rush_bottom.visible = on


func _process(delta: float) -> void:
	_clock += delta
	if _rush_mode:
		_sat_bar.queue_redraw()
		_helpers.queue_redraw()


func top_reserved() -> float:
	return _top.get_global_rect().end.y + 4.0 if _top != null else 130.0


func bottom_reserved() -> float:
	if _bottom != null and _bottom.visible:
		return _bottom.get_global_rect().position.y - 4.0
	return App.viewport_size().y - float(App.safe_margins()["bottom"]) - 10.0


func set_bottom_visible(on: bool) -> void:
	if _bottom != null and _bottom.visible != on:
		_bottom.visible = on


## The tray card under a point ("" = none).
func card_at(p: Vector2) -> String:
	if not _plan_bottom.is_visible_in_tree():
		return ""
	for t in cards:
		var c: ShopCard = cards[t]
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return str(t)
	return ""


func refresh_plan(mall: Mall, night_text: String) -> void:
	_show(_cash, "cash", str(mall.cash()))
	if _night.text != night_text:
		_night.text = night_text


func refresh_rush(rush: Rush, hint: String) -> void:
	_sat = rush.satisfaction()
	_target = float(rush.night["target"])
	var left := maxf(0.0, rush.rush_seconds - rush.time)
	var clock := "%d:%02d" % [int(ceil(left)) / 60, int(ceil(left)) % 60]
	if _clock_label.text != clock:
		_clock_label.text = clock
		_clock_label.add_theme_color_override("font_color", Pal.CORAL if left <= 10.0 else Pal.INK)
	_show(_sales, "sales", "+%d" % rush.sales)
	_helpers_left = rush.helpers_left
	var served := 0
	for c in rush.customers:
		if str(c["state"]) == "done":
			served += 1
	var st := "Satisfaction %d%%  -  tonight needs %d%%" % [int(round(_sat * 100.0)), int(round(_target * 100.0))] if served > 0 else "Satisfaction  -  tonight needs %d%%" % int(round(_target * 100.0))
	if _sat_label.text != st:
		_sat_label.text = st
		UI.refit(_sat_label)
	if _hint.text != hint:
		_hint.text = hint


func _draw_sat() -> void:
	var r := Rect2(Vector2.ZERO, _sat_bar.size)
	Draw.rounded_rect(_sat_bar, r, Pal.MIDNIGHT_DEEP, r.size.y * 0.5)
	var fill := Rect2(r.position, Vector2(r.size.x * clampf(_sat, 0.0, 1.0), r.size.y))
	if fill.size.x > 2.0:
		Draw.rounded_rect(_sat_bar, fill, Pal.MINT if _sat >= _target else Pal.AMBER, r.size.y * 0.5)
	# the target: a notch and a little flag, so the goal reads without colour
	var x := r.size.x * _target
	_sat_bar.draw_line(Vector2(x, -2.0), Vector2(x, r.size.y + 2.0), Pal.INK, 3.0)
	Draw.triangle(_sat_bar, Vector2(x, 1.0), Vector2(x + 8.0, 4.5), Vector2(x, 8.0), Pal.INK)


func _draw_helpers() -> void:
	var total := int(GameData.db()["nights"]["helpers"])
	var r := Rect2(Vector2.ZERO, _helpers.size)
	Draw.rounded_rect(_helpers, r, Pal.PLUM, 14.0)
	var gap := minf(28.0, (r.size.x - 12.0) / float(maxi(1, total)))
	for i in total:
		MallArt.helper(_helpers, Vector2(6.0 + gap * (float(i) + 0.5), r.size.y * 0.5), minf(11.0, gap * 0.42), i < _helpers_left)


func _show(l: Label, key: String, text: String) -> void:
	if str(_shown.get(key, "")) == text:
		return
	var first := not _shown.has(key)
	_shown[key] = text
	l.text = text
	UI.refit(l)
	if not first:
		Fx.punch(l.get_parent() as Control, 0.1, 0.2)


func pop(screen_pos: Vector2, text: String, color: Color, size_px: float = 18.0) -> void:
	var sz := App.viewport_size()
	var p := Vector2(clampf(screen_pos.x, 50.0, sz.x - 50.0), clampf(screen_pos.y, top_reserved() + 16.0, sz.y - 120.0))
	Fx.float_text(_float_host, p, text, color, size_px, 40.0, Pal.MIDNIGHT_DEEP)


func banner(text: String, color: Color, size_px: float = 22.0) -> void:
	var sz := App.viewport_size()
	_banner_slot = (_banner_slot + 1) % 3 if _clock - _banner_at < 1.3 else 0
	_banner_at = _clock
	Fx.float_text(_float_host, Vector2(sz.x * 0.5, top_reserved() + 30.0 + 34.0 * float(_banner_slot)), text, color, size_px, 22.0, Pal.MIDNIGHT_DEEP)
