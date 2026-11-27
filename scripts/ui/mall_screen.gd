extends Screen
## The mall: Midnight Mall's game screen. Between rushes the player sets the
## mall up - drag a shop from the tray onto an empty unit, tap a shop to set
## its lights, staff, level and door, tap a shutter to buy the unit - then
## opens the doors. The 60-second rush runs on a fixed 1/60 s step; tapping a
## HELP bubble sends a helper. At closing time the night is paid once and the
## results say why it went the way it did. All the rules live in Mall and Rush.

const DRAG_START := 12.0
const TAP_SLOP := 22.0

var mall: Mall
var rush: Rush
## The rules again, under the name the shared soak bot looks for.
var sim: Variant
var view: MallView
var hud: MallHud
var sheet: MallSheet
var autoplay: bool = false

var rush_id: int = 0
var ended: bool = false
var last_result: Dictionary = {}
var last_paid: Dictionary = {}

var _clock: SimClock = SimClock.new()
var _coach: Coach
var _burst: Burst
var _note: PanelContainer
var _note_label: Label
var _note_left: float = 0.0
var _sheet_kind: String = ""
var _sheet_unit: String = ""
var _live: Array[Callable] = []
var _status: Label
var _status_left: float = 0.0
var _press: Dictionary = {}
var _card_press: Dictionary = {}
var _save_wait: float = 0.0
var _leaving: bool = false
var _known_alerts: Array = []
var _told_nowhere: Dictionary = {}
var _pop_wait: float = 0.0
var _end_wait: float = -1.0
var _pilot_wait: float = 0.0


func _enter() -> void:
	mall = Progress.mall(Save.data)
	sim = mall
	view = MallView.new()
	view.name = "MallView"
	view.mall = mall
	add_child(view)
	_burst = Burst.new()
	add_child(_burst)
	hud = MallHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.build(mall)
	hud.pause_pressed.connect(func() -> void: App.pause())
	hud.night_pressed.connect(_open_briefing)
	hud.book_pressed.connect(_open_book)
	hud.decor_pressed.connect(_open_decor)
	hud.open_pressed.connect(_on_open)
	for t in hud.cards:
		var type := str(t)
		(hud.cards[t] as ShopCard).pressed.connect(func() -> void: _on_card(type))
	sheet = MallSheet.new()
	sheet.name = "SheetLayer"
	add_child(sheet)
	sheet.closed.connect(_on_sheet_closed)
	_build_note()
	_coach = Coach.new()
	_coach.max_width = 260.0
	_coach.font_size = 16.0
	add_child(_coach)
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	_layout()
	_refresh_hud.call_deferred()
	Save.commit()


# ---- every frame ------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _leaving:
		return
	if rush != null and not ended:
		var n := _clock.advance(delta)
		for i in n:
			if autoplay:
				for unit in rush.alerts():
					rush.help(str(unit))
			rush.step()
			if rush.done:
				break
		for e in rush.events:
			_on_rush_event(e)
		rush.events.clear()
		view.alerts = rush.alerts() if not rush.done else []
		_watch_alerts()
		if rush.done:
			_finish_rush()
	elif autoplay and rush == null and App.state == "PLAYING" and App.modal_count() == 0:
		_pilot_wait -= delta
		if _pilot_wait <= 0.0:
			_pilot_wait = 0.6
			MallPilot.plan(mall, mall.night_index())
			mall.events.clear()
			_start_rush()
	if _end_wait >= 0.0:
		_end_wait -= delta
		if _end_wait < 0.0:
			_show_results()
	for e in mall.events:
		_on_mall_event(e)
	mall.events.clear()
	_layout()
	_refresh_hud()
	for fn in _live:
		fn.call()
	if _status_left > 0.0:
		_status_left -= delta
	_pop_wait -= delta
	_update_note(delta)
	_update_tutorial()
	_save_wait -= delta
	if _save_wait <= 0.0 and rush == null:
		_save_wait = 15.0
		Save.commit()


func _layout() -> void:
	var vp := App.viewport_size()
	hud.set_bottom_visible(not sheet.showing)
	var top := hud.top_reserved()
	var bottom := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	view.area = Rect2(0.0, top, vp.x, maxf(200.0, bottom - top))
	view.selected_unit = _sheet_unit if _sheet_kind == "shop" or _sheet_kind == "unit" else ""


func _refresh_hud() -> void:
	if rush != null:
		hud.refresh_rush(rush, _rush_hint())
	else:
		var night := mall.night_def(mall.night_index())
		hud.refresh_plan(mall, "Night %d: %s - need %d%%\n%s" % [mall.night_index() + 1, str(night["name"]), int(round(float(night["target"]) * 100.0)), MallPanels.crowd_text(mall, night["crowd"])])


func _rush_hint() -> String:
	if rush.done:
		return "Closing time!"
	if not view.alerts.is_empty() and rush.helpers_left > 0:
		return "A queue is building! Tap HELP to send a helper (%d left)." % rush.helpers_left
	if rush.helpers_left <= 0:
		return "Every helper is out on the floor. Hold on till closing!"
	return "%d of %d customers in so far. Watch for queues." % [rush.customers.size(), _crowd_total()]


func _crowd_total() -> int:
	var n := 0
	for sp in rush.night["crowd"]:
		n += int(rush.night["crowd"][sp])
	return n


# ---- touches ------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _leaving or App.state == "PAUSED" or App.modal_count() > 0 or rush != null:
		return
	# a finger on a tray card: a tap is the card's own button press; a drag carries the shop out
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _card_press.is_empty() and _press.is_empty():
			var type := hud.card_at(touch.position)
			if not type.is_empty():
				_card_press = {"index": touch.index, "type": type, "from": touch.position, "dragging": false}
		elif not touch.pressed and not _card_press.is_empty() and touch.index == int(_card_press["index"]):
			var press := _card_press
			_card_press = {}
			if bool(press["dragging"]):
				view.drag_type = ""
				_drop_card(str(press["type"]), touch.position)
				# the release still goes on to the card's button so it lets go of the finger
	elif event is InputEventScreenDrag and not _card_press.is_empty():
		var drag := event as InputEventScreenDrag
		if drag.index != int(_card_press["index"]):
			return
		if not bool(_card_press["dragging"]) and drag.position.distance_to(_card_press["from"]) > DRAG_START:
			var type := str(_card_press["type"])
			if not mall.is_unlocked(type):
				_card_press = {}
				_refuse("%s opens after Opening Night is won." % str(mall.type_def(type)["name"]))
				return
			_card_press["dragging"] = true
			view.drag_type = type
			Audio.play("pick")
			App.haptic(8)
			if sheet.showing:
				sheet.close_sheet()
		if bool(_card_press["dragging"]):
			view.drag_pos = drag.position
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or App.state == "PAUSED" or not _card_press.is_empty():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _press.is_empty() and view.area.has_point(touch.position):
				_press = {"index": touch.index, "from": touch.position}
		elif not _press.is_empty() and touch.index == int(_press["index"]):
			var press := _press
			_press = {}
			if touch.position.distance_to(press["from"]) <= TAP_SLOP:
				_tap(view.pick(press["from"]))


func _cancel_touch() -> void:
	_press = {}
	_card_press = {}
	if view != null:
		view.drag_type = ""


func _tap(hit: Dictionary) -> void:
	var unit := str(hit["unit"])
	if rush != null:
		match str(hit["kind"]):
			"alert":
				_send_help(unit)
			"shop":
				if view.alerts.has(unit):
					_send_help(unit)
				elif not rush.done:
					var sh: Dictionary = rush.shops[unit]
					say("%s: %d inside, %d waiting." % [str(mall.type_def(str(sh["def"]["type"]))["name"]), (sh["inside"] as Array).size(), (sh["queue"] as Array).size()], false)
		return
	match str(hit["kind"]):
		"shop":
			_open_shop(unit)
		"unit":
			if mall.owns_unit(unit):
				_open_place(unit)
			else:
				_open_buy(unit)
		"upper", "escalator":
			_open_escalator()
		_:
			if sheet.showing:
				Audio.play("back")
				sheet.close_sheet()


func _on_card(type: String) -> void:
	if rush != null:
		return
	if not mall.is_unlocked(type):
		_refuse("%s opens after Opening Night is won." % str(mall.type_def(type)["name"]))
		return
	Audio.play("tap")
	var def := mall.type_def(type)
	say("%s (%d): %s Drag it onto an empty unit." % [str(def["name"]), int(def["cost"]), str(def["blurb"])], false)


func _drop_card(type: String, at: Vector2) -> void:
	var unit := view.unit_at(at + Vector2(0, -30.0))
	if unit.is_empty():
		Audio.play("back")
		return
	_place(type, unit)


func _place(type: String, unit: String) -> void:
	var r := mall.place_shop(type, unit)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))
		view.flash[unit] = 1.0
		return
	if sheet.showing:
		sheet.close_sheet()
	_after_action()


func _after_action() -> void:
	_save_wait = minf(_save_wait, 0.4)


func _refuse(text: String) -> void:
	Audio.play("nope")
	App.haptic(20)
	if sheet.showing and _status != null and is_instance_valid(_status):
		_status_left = 3.0
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.CORAL)
		Fx.punch(_status, 0.06, 0.2)
	else:
		say(text, false)


func say(text: String, with_sound: bool = true) -> void:
	if with_sound:
		Audio.play("nope")
	_note_label.text = text
	_note_left = 3.6
	_note.visible = true
	_note.modulate.a = 1.0


# ---- what the rules report -----------------------------------------------------------------------
func _on_mall_event(e: Dictionary) -> void:
	match str(e["type"]):
		"shop":
			Audio.play("place")
			App.haptic(20)
			var r := view.unit_rect(str(e["unit"]))
			_burst.sparkle(r.get_center(), Pal.SHOP.get(str(e["shop"]), Pal.VIOLET), 12)
			hud.pop(r.get_center() + Vector2(0, -20), "-%d" % int(e["cost"]), Pal.AMBER)
			Fx.punch(view, 0.0, 0.1)
		"unit":
			Audio.play("buy")
			App.haptic(15)
			var r := view.unit_rect(str(e["unit"]))
			_burst.dust(r.get_center(), Pal.PLUM_PALE, 10)
			hud.pop(r.get_center(), "-%d" % int(e["cost"]), Pal.AMBER)
		"escalator":
			Audio.play("upgrade")
			App.haptic(30)
			_burst.confetti(view.escalator_rect().get_center(), [Pal.MINT, Pal.VIOLET, Pal.AMBER], 40)
			hud.banner("The upper floor is open!", Pal.MINT, 22.0)
		"lights":
			Audio.play("lights")
		"staff":
			Audio.play("tap")
		"hired":
			Audio.play("buy")
			App.haptic(15)
			hud.banner("A new member of staff!", Pal.MINT, 20.0)
		"upgrade":
			Audio.play("upgrade")
			App.haptic(20)
			_burst.sparkle(view.unit_rect(str(e["unit"])).get_center(), Pal.AMBER, 14)
		"door":
			Audio.play("place")
			_burst.sparkle(view.unit_rect(str(e["unit"])).get_center(), Pal.MINT, 10)
		"removed":
			Audio.play("back")
			hud.pop(view.unit_rect(str(e["unit"])).get_center(), "+%d" % int(e["cash"]), Pal.AMBER)
		"decoration":
			Audio.play("upgrade")
			_burst.confetti(Vector2(App.viewport_size().x * 0.5, view.area.get_center().y), [Pal.VIOLET, Pal.MINT, Pal.AMBER], 30)
		"banked":
			pass


func _on_rush_event(e: Dictionary) -> void:
	match str(e["type"]):
		"served":
			if _pop_wait <= 0.0:
				_pop_wait = 0.25
				Audio.play("coin", 0.0, 1.0, 0.1)
			var d := view.door(str(e["unit"]))
			hud.pop(d + Vector2(0, -30), "+%d" % mall.price_of(rush.shops[str(e["unit"])]["def"]), Pal.AMBER, 15.0)
		"gave_up":
			Audio.play("gave_up")
			App.haptic(10)
		"no_shop":
			var sp := str(e["species"])
			if not _told_nowhere.has(sp):
				_told_nowhere[sp] = true
				Audio.play("nope")
				say("A %s found nowhere to shop! %s" % [str(mall.species(sp)["name"]).to_lower(), str(e.get("reason", rush.why_nowhere(sp)))], false)
		"enter":
			if bool(e["phase"]) and not App.reduced_motion():
				_burst.sparkle(view.window_rect(str(e["unit"])).get_center() + Vector2(view.window_rect(str(e["unit"])).size.x * 0.4, 0), Pal.GHOST, 5)
				if _pop_wait <= 0.0:
					Audio.play("phase")
			elif bool(e["duck"]):
				Audio.play("duck")
				hud.pop(view.door(str(e["unit"])) + Vector2(0, -40), "duck!", Pal.OGRE.lightened(0.3), 14.0)
		"help":
			Audio.play("help")
			App.haptic(15)
			_burst.sparkle(view.alert_center(str(e["unit"])), Pal.MINT, 14)
		"closed":
			Audio.play("closing")


func _watch_alerts() -> void:
	for unit in view.alerts:
		if not _known_alerts.has(unit):
			Audio.play("alert")
			App.haptic(12)
	_known_alerts = view.alerts.duplicate()


func _send_help(unit: String) -> void:
	if rush == null:
		return
	var r := rush.help(unit)
	if not bool(r["ok"]):
		_refuse(str(r["text"]))


# ---- the rush ------------------------------------------------------------------------------------------
func _on_open() -> void:
	if rush != null:
		return
	var warn := MallPanels.warnings(mall, mall.night_index())
	if warn.is_empty() or App.state == "TUTORIAL":
		_start_rush()
		return
	_cancel_touch()
	var m := KitModal.new("Before you open...", true, 360.0)
	m.name = "WarnModal"
	for w in warn:
		var l := UI.label(w, 15, Pal.CORAL, true, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.add(l)
	m.add_text("Unhappy customers pull satisfaction down.", 14.0)
	m.add_button("Fix it first", "primary", "fix", Callable(), "back")
	m.add_button("Open anyway", "ghost", "open", Callable(), "play")
	m.closed.connect(func(result: String) -> void:
		if result == "open":
			_start_rush())
	App.push_modal(m)


func _start_rush() -> void:
	if rush != null or _leaving:
		return
	_cancel_touch()
	if sheet.showing:
		sheet.close_sheet()
	rush_id = Progress.begin_rush(Save.data)
	Save.flush()
	rush = Rush.new(mall, mall.night_index())
	sim = rush
	ended = false
	_end_wait = -1.0
	_known_alerts = []
	_told_nowhere = {}
	_clock.reset()
	view.rush = rush
	hud.set_rush(true)
	if App.state == "TUTORIAL":
		_finish_tutorial()
	Audio.play("doors")
	Audio.play_music("rush")
	App.haptic(25)
	hud.banner("The doors are open!", Pal.MINT, 24.0)
	_refresh_hud()


func _finish_rush() -> void:
	if ended:
		return
	ended = true
	view.alerts = []
	last_result = rush.result()
	last_paid = mall.bank(rush_id, last_result)
	mall.events.clear()
	Save.flush()
	Audio.play_music("theme")
	_end_wait = 0.9


func _show_results() -> void:
	if rush == null:
		return
	var won := bool(last_result["won"])
	Audio.play("win" if won else "lose")
	App.haptic(40 if won else 20)
	if won:
		_burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.3), [Pal.MINT, Pal.VIOLET, Pal.AMBER, Pal.GHOST], 60)
	var m := MallPanels.results(mall, last_result, last_paid, rush)
	m.closed.connect(func(result: String) -> void:
		_back_to_plan()
		if result == "home":
			leave_to_home())
	App.push_modal(m)


func _back_to_plan() -> void:
	rush = null
	sim = mall
	ended = false
	view.rush = null
	view.alerts = []
	hud.set_rush(false)
	_refresh_hud()


## Leaving in the middle of a rush abandons it: nothing paid, nothing lost (the mall is as it was).
func abandon_rush() -> void:
	if rush == null or ended:
		return
	rush = null
	sim = mall
	view.rush = null
	view.alerts = []
	hud.set_rush(false)


# ---- the tutorial: three touches ------------------------------------------------------------------
func _update_tutorial() -> void:
	if App.state != "TUTORIAL":
		_coach.hide_hint()
		return
	if not _card_press.is_empty() or not _press.is_empty() or App.modal_count() > 0:
		_coach.hide_hint()
		return
	var vampire_ok := false
	for sh in mall.shops():
		if bool(mall.welcome("vampire", sh)["ok"]):
			vampire_ok = true
	if vampire_ok:
		if sheet.showing:
			var close := find_child("SheetCloseButton", true, false) as Control
			if close != null:
				_coach.gap = 50.0
				_coach.show_hint("Lights down. Close this, then open the doors!", close.get_global_rect().get_center(), "tap", "below")
			return
		var open := find_child("OpenButton", true, false) as Control
		if open != null:
			_coach.gap = 60.0
			_coach.show_hint("The vampires have a dim shop now. Open the doors!", open.get_global_rect().get_center(), "tap", "above")
		return
	if sheet.showing and _sheet_kind == "shop" and (mall.species("vampire")["wants"] as Array).has(str(mall.shop_at(_sheet_unit).get("type", ""))):
		var dim := find_child("LightsDimButton", true, false) as Control
		if dim != null:
			_coach.gap = 50.0
			_coach.show_hint("Vampires never go into a bright shop. Turn the lights down", dim.get_global_rect().get_center(), "tap", "above")
		return
	if sheet.showing:
		_coach.hide_hint()
		return
	_coach.gap = 70.0
	_coach.show_hint("Vampires are coming tonight. Tap the Fang Cafe", view.window_rect("g0").get_center(), "tap", "below")


func _finish_tutorial() -> void:
	_coach.hide_hint()
	Save.data["tutorial_complete"] = true
	App.set_state("PLAYING")
	Save.flush()


# ---- sheets -------------------------------------------------------------------------------------
func _start_sheet(kind: String, unit: String, title: String, subtitle: String, icon: Control) -> VBoxContainer:
	_sheet_kind = kind
	_sheet_unit = unit
	_live.clear()
	_status = null
	_status_left = 0.0
	return sheet.begin(title, subtitle, icon)


func _on_sheet_closed() -> void:
	_sheet_kind = ""
	_sheet_unit = ""
	_live.clear()
	_status = null


func _add_status(body: VBoxContainer, text: String) -> Label:
	_status = UI.label(text, 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	_status.name = "SheetStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = UI.fs(14) * 2.4
	body.add_child(_status)
	return _status


func _set_status(text: String) -> void:
	if _status == null or not is_instance_valid(_status) or _status_left > 0.0:
		return
	if _status.text != text:
		_status.text = text
		_status.add_theme_color_override("font_color", Pal.INK_SOFT)


func _unit_name(unit: String) -> String:
	return "%s unit %d" % ["Upper floor" if Mall.floor_of(unit) == "upper" else "Ground floor", Mall.index_of(unit) + 1]


## Who would shop here tonight, by the visible rules - so the sheet teaches them.
func _welcome_line(sh: Dictionary) -> String:
	var parts: PackedStringArray = []
	var crowd: Dictionary = mall.night_def(mall.night_index())["crowd"]
	for sp in crowd:
		var w := mall.welcome(str(sp), sh)
		var name := mall.plural(str(sp)).capitalize()
		if bool(w["ok"]):
			parts.append("%s: yes" % name)
		elif str(w["why"]) == "wants":
			parts.append("%s: not their kind of shop" % name)
		elif str(w["why"]) == "bright":
			parts.append("%s: NO, too bright" % name)
		elif str(w["why"]) == "closed":
			parts.append("%s: closed" % name)
		else:
			parts.append("%s: cannot get there" % name)
	return "Tonight - " + "; ".join(parts) + "."


func _open_shop(unit: String) -> void:
	var sh := mall.shop_at(unit)
	if sh.is_empty():
		return
	var type := str(sh["type"])
	var def := mall.type_def(type)
	var body := _start_sheet("shop", unit, str(def["name"]), "%s. Level %d. %s" % [_unit_name(unit), int(sh["level"]), str(def["blurb"])], MallPanels.Glyph.new("", 56.0, false, type))
	_add_status(body, "")
	_live.append(func() -> void:
		var s2 := mall.shop_at(unit)
		if s2.is_empty():
			return
		_set_status("%s %.1f s a visit, %d cash each, room for %d." % [_welcome_line(s2), mall.service_seconds(s2), mall.price_of(s2), int(def["capacity"])]))
	# lights
	var lights := UI.hbox(8)
	lights.name = "LightsRow"
	body.add_child(lights)
	for entry in [["bright", "Bright", "LightsBrightButton"], ["dim", "Dim", "LightsDimButton"]]:
		var b := UI.button(str(entry[1]), "accent" if str(sh["lights"]) == str(entry[0]) else "secondary", "bulb" if str(entry[0]) == "bright" else "eye")
		b.name = str(entry[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lv := str(entry[0])
		b.pressed.connect(func() -> void:
			var r := mall.set_lights(unit, lv)
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				_after_action()
				if App.state == "TUTORIAL" and lv == "dim":
					sheet.close_sheet()    # the tutorial is three touches: the shop, its lights, the doors
				else:
					_open_shop(unit))
		lights.add_child(b)
	# staff: tap to assign
	var staff := UI.hbox(8)
	staff.name = "StaffRow"
	body.add_child(staff)
	var minus := UI.icon_button("minus", 52.0, "secondary")
	minus.name = "StaffMinusButton"
	staff.add_child(minus)
	var count := UI.label("", 15, Pal.INK, true)
	count.name = "StaffLabel"
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	staff.add_child(count)
	var plus := UI.icon_button("plus", 52.0, "secondary")
	plus.name = "StaffPlusButton"
	staff.add_child(plus)
	_live.append(func() -> void:
		var s2 := mall.shop_at(unit)
		if s2.is_empty():
			return
		var text := "Staff %d of %d (%d free)" % [int(s2["staff"]), int(mall.db["shops"]["staff"]["max_per_shop"]), mall.staff_free()]
		if count.text != text:
			count.text = text)
	var hire := UI.button("Hire one more  %d" % mall.hire_cost(), "secondary", "plus")
	hire.name = "HireButton"
	hire.pressed.connect(func() -> void:
		var r := mall.hire_staff()
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			_after_action())
	body.add_child(hire)
	_live.append(func() -> void:
		var text := "Hire one more  %d" % mall.hire_cost()
		if hire.text != text:
			hire.text = text
		hire.visible = mall.staff_free() <= 0)
	for entry in [[minus, -1], [plus, 1]]:
		var d := int(entry[1])
		(entry[0] as KitButton).pressed.connect(func() -> void:
			var s2 := mall.shop_at(unit)
			var r := mall.set_staff(unit, int(s2["staff"]) + d)
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				_after_action())
	# upgrades
	var row := UI.hbox(8)
	body.add_child(row)
	var costs: Array = def["level_costs"]
	var lvl := int(sh["level"])
	var up := UI.button("Upgrade  %d" % int(costs[lvl - 1]) if lvl <= costs.size() else "Top level", "primary" if lvl <= costs.size() and mall.cash() >= int(costs[lvl - 1]) else "secondary", "arrow_up")
	up.name = "UpgradeButton"
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.pressed.connect(func() -> void:
		var r := mall.upgrade(unit)
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			_after_action()
			_open_shop(unit))
	row.add_child(up)
	var door := UI.button("Tall door  %d" % int(def["door_cost"]) if not bool(sh["tall_door"]) else "Tall door", "secondary", "arrow_up" if not bool(sh["tall_door"]) else "check")
	door.name = "DoorButton"
	door.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	door.pressed.connect(func() -> void:
		var r := mall.tall_door(unit)
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			_after_action()
			_open_shop(unit))
	row.add_child(door)
	var remove := UI.button("Close it down (+%d back)" % (int(def["cost"]) / 2), "ghost", "trash")
	remove.name = "RemoveButton"
	remove.pressed.connect(func() -> void:
		var r := mall.remove_shop(unit)
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			sheet.close_sheet()
			_after_action())
	body.add_child(remove)


func _open_place(unit: String) -> void:
	var body := _start_sheet("unit", unit, "Open a shop here", "%s is yours and empty. Pick a shop (or drag one from the tray)." % _unit_name(unit), null)
	var grid := GridContainer.new()
	grid.name = "PlaceGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for t in mall.type_ids():
		var type := str(t)
		var def := mall.type_def(type)
		var open := mall.is_unlocked(type)
		var b := UI.button("%s  %d" % [str(def["name"]).split(" ")[-1], int(def["cost"])] if open else "%s  locked" % str(def["name"]).split(" ")[-1], "primary" if open and mall.cash() >= int(def["cost"]) else "secondary")
		b.name = "Place%sButton" % type.to_pascal_case()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			if not mall.is_unlocked(type):
				_refuse("%s opens after Opening Night is won." % str(def["name"]))
				return
			_place(type, unit))
		grid.add_child(b)
	_add_status(body, "A new shop opens with bright lights and one member of staff." if mall.staff_free() > 0 else "Everyone is busy: a new shop here opens closed until you hire staff (tap any shop).")


func _open_buy(unit: String) -> void:
	var fid := Mall.floor_of(unit)
	var cost := int(mall.floor_def(fid)["unit_cost"])
	var body := _start_sheet("unit", unit, "Empty unit", "%s, shutters down. Buy it to open a shop here." % _unit_name(unit), null)
	var b := UI.button("Buy this unit  %d" % cost, "primary" if mall.cash() >= cost else "secondary", "plus")
	b.name = "BuyUnitButton"
	b.pressed.connect(func() -> void:
		var r := mall.buy_unit(unit)
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
			view.flash[unit] = 1.0
		else:
			_after_action()
			_open_place(unit))
	body.add_child(b)
	_add_status(body, "You have %d cash." % mall.cash())


func _open_escalator() -> void:
	var cost := int(mall.db["mall"]["escalator_cost"])
	if bool(mall.s["escalator"]):
		var body := _start_sheet("escalator", "", "Escalator", "Takes customers up to the upper floor in %d s." % int(mall.db["mall"]["escalator_seconds"]), null)
		_add_status(body, "Upper floor shops are a longer walk, so they suit the patient: mummies and ogres will make the trip.")
		return
	var body := _start_sheet("escalator", "", "Build the escalator", "Nobody can reach the upper floor without it. Then buy units up there for %d each." % int(mall.floor_def("upper")["unit_cost"]), null)
	var b := UI.button("Build it  %d" % cost, "primary" if mall.cash() >= cost else "secondary", "arrow_up")
	b.name = "BuildEscalatorButton"
	b.pressed.connect(func() -> void:
		var r := mall.build_escalator()
		if not bool(r["ok"]):
			_refuse(str(r["text"]))
		else:
			sheet.close_sheet()
			_after_action())
	body.add_child(b)
	_add_status(body, "You have %d cash." % mall.cash())


# ---- panels ------------------------------------------------------------------------------------------
func _open_briefing() -> void:
	_cancel_touch()
	App.push_modal(MallPanels.briefing(mall, mall.night_index()))


func _open_book() -> void:
	_cancel_touch()
	App.push_modal(MallPanels.book(mall))


func _open_decor() -> void:
	_cancel_touch()
	var m := MallPanels.decor(mall)
	m.closed.connect(func(result: String) -> void:
		if result.begins_with("buy_"):
			var r := mall.buy_decoration(result.substr(4))
			if not bool(r["ok"]):
				_refuse(str(r["text"]))
			else:
				_after_action())
	App.push_modal(m)


# ---- the note above the tray ------------------------------------------------------------------------
func _build_note() -> void:
	_note = UI.card(12.0, Pal.PLUM)
	_note.name = "Note"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_note_label = UI.label("", 15, Pal.INK, true)
	_note_label.name = "NoteLabel"
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_child(_note_label)
	add_child(_note)


func _update_note(delta: float) -> void:
	if not _note.visible:
		return
	_note_left -= delta
	if _note_left <= 0.0:
		_note.visible = false
		return
	_note.modulate.a = clampf(_note_left / 0.4, 0.0, 1.0)
	var vp := App.viewport_size()
	var w := minf(vp.x - 40.0, 340.0)
	_note.custom_minimum_size.x = w
	_note.size = Vector2(w, 0.0)
	_note.reset_size()
	var floor_y := minf(hud.bottom_reserved(), sheet.top_y() - 6.0)
	if _coach.is_showing():
		floor_y -= 64.0
	_note.position = Vector2((vp.x - _note.size.x) * 0.5, floor_y - _note.size.y - 6.0)


# ---- leaving -----------------------------------------------------------------------------------------
func leave_to(screen: String) -> void:
	if _leaving:
		return
	_leaving = true
	_cancel_touch()
	abandon_rush()
	Save.flush()
	App.go(screen, {})


func leave_to_home() -> void:
	leave_to("home")


func on_back() -> bool:
	if sheet.showing:
		Audio.play("back")
		sheet.close_sheet()
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_touch()
