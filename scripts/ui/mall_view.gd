class_name MallView
extends Control
## Draws the mall - two floors, each a row of three units over a walkway and
## a second row over a second walkway, the escalator up the right-hand side,
## the entrance on the left - and, during a rush, every customer where the
## rules say it is: walking, riding the escalator, queueing at a door
## (ghosts hover at the wall instead), inside a shop, or leaving with a
## heart or a storm cloud. Also answers "what is under this finger?".

const PAD := 8.0
const ENTRANCE_W := 16.0

var mall: Mall
var rush: Rush
var area: Rect2 = Rect2(0, 0, 390, 600)
var alerts: Array = []
var drag_type: String = ""
var drag_pos: Vector2 = Vector2.ZERO
var selected_unit: String = ""
var flash: Dictionary = {}          # unit -> seconds left of a red outline (a refused action)

var _t: float = 0.0
var _x0: float = 0.0                # left edge of the units
var _unit_w: float = 100.0
var _esc_w: float = 44.0
var _floor: Dictionary = {}         # fid -> Rect2
var _row_y: Dictionary = {}         # "fid:row" -> top y of that row of units
var _lane_y: Dictionary = {}        # "fid:row" -> centre y of that row's walkway
var _unit_h: float = 90.0
var _lane_h: float = 40.0
var _plaza: Rect2


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	for k in flash.keys():
		flash[k] = float(flash[k]) - delta
		if float(flash[k]) <= 0.0:
			flash.erase(k)
	queue_redraw()


# ---- layout -----------------------------------------------------------------------------------
func _layout() -> void:
	var w := minf(area.size.x, 560.0)
	var left := area.position.x + (area.size.x - w) * 0.5
	_esc_w = clampf(w * 0.12, 38.0, 64.0)
	_unit_w = (w - PAD * 2.0 - ENTRANCE_W - _esc_w - 4.0) / 3.0
	_x0 = left + PAD + ENTRANCE_W
	var plaza_h := clampf(area.size.y * 0.06, 24.0, 40.0)
	var floor_h := minf((area.size.y - plaza_h - PAD) * 0.5, _unit_w * 3.3)
	var total := floor_h * 2.0 + plaza_h
	var top := area.position.y + maxf(0.0, (area.size.y - total) * 0.5)
	var head := clampf(floor_h * 0.07, 14.0, 20.0)
	_lane_h = clampf(floor_h * 0.17, 26.0, 60.0)
	_unit_h = (floor_h - head - _lane_h * 2.0 - 4.0) * 0.5
	for i in 2:
		var fid := "upper" if i == 0 else "ground"
		var fr := Rect2(left + PAD * 0.5, top + floor_h * float(i), w - PAD, floor_h - 4.0)
		_floor[fid] = fr
		var y := fr.position.y + head
		for row in 2:
			_row_y["%s:%d" % [fid, row]] = y
			y += _unit_h
			_lane_y["%s:%d" % [fid, row]] = y + _lane_h * 0.5
			y += _lane_h
	_plaza = Rect2(left + PAD * 0.5, top + floor_h * 2.0, w - PAD, plaza_h)


func unit_rect(unit: String) -> Rect2:
	_layout()
	var fid := Mall.floor_of(unit)
	var i := Mall.index_of(unit)
	var row := i / 3
	var col := i % 3
	return Rect2(_x0 + float(col) * _unit_w + 3.0, float(_row_y["%s:%d" % [fid, row]]) + 2.0, _unit_w - 6.0, _unit_h - 4.0)


func window_rect(unit: String) -> Rect2:
	var r := unit_rect(unit)
	var depth := r.size.y * 0.12
	var face := Rect2(r.position + Vector2(0, depth), r.size - Vector2(0, depth))
	return Rect2(face.position + Vector2(face.size.x * 0.07, face.size.y * 0.3), Vector2(face.size.x * 0.86, face.size.y * 0.62))


## Where a unit's door meets its walkway.
func door(unit: String) -> Vector2:
	var r := unit_rect(unit)
	var fid := Mall.floor_of(unit)
	return Vector2(r.get_center().x, float(_lane_y["%s:%d" % [fid, Mall.index_of(unit) / 3]]))


func escalator_rect() -> Rect2:
	_layout()
	var top := float(_lane_y["upper:1"]) - _lane_h * 0.5
	var bottom := float(_lane_y["ground:0"]) + _lane_h * 0.5
	return Rect2(_x0 + _unit_w * 3.0 + 2.0, top, _esc_w, bottom - top)


func floor_rect(fid: String) -> Rect2:
	_layout()
	return _floor[fid]


## The corridor position (metres from the entrance, as the rules measure it) as an x on screen.
func mx(m: float) -> float:
	if m <= 7.2:
		return _x0 + m / 2.4 * _unit_w
	var er := escalator_rect()
	return lerpf(_x0 + _unit_w * 3.0, er.get_center().x, clampf((m - 7.2) / 1.2, 0.0, 1.0))


func alert_center(unit: String) -> Vector2:
	return window_rect(unit).get_center() + Vector2(0, -4.0)


# ---- what is under a finger --------------------------------------------------------------------
## {"kind": "alert" | "shop" | "unit" | "escalator" | "upper" | "", "unit"}
func pick(p: Vector2) -> Dictionary:
	_layout()
	for unit in alerts:
		if p.distance_to(alert_center(str(unit))) <= 34.0:
			return {"kind": "alert", "unit": str(unit)}
	var upper_open := mall != null and bool(mall.s["escalator"])
	if not upper_open and (_floor["upper"] as Rect2).has_point(p):
		return {"kind": "upper", "unit": ""}
	if escalator_rect().grow(4.0).has_point(p):
		return {"kind": "escalator", "unit": ""}
	if mall != null:
		for unit in mall.all_units():
			if unit_rect(str(unit)).grow(3.0).has_point(p):
				if not mall.shop_at(str(unit)).is_empty():
					return {"kind": "shop", "unit": str(unit)}
				return {"kind": "unit", "unit": str(unit)}
	return {"kind": "", "unit": ""}


## The unit a dragged card would land on ("" when over none).
func unit_at(p: Vector2) -> String:
	if mall == null:
		return ""
	for unit in mall.all_units():
		if unit_rect(str(unit)).grow(6.0).has_point(p):
			return str(unit)
	return ""


# ---- drawing -----------------------------------------------------------------------------------
func _draw() -> void:
	if mall == null:
		return
	_layout()
	var upper_open := bool(mall.s["escalator"])
	for fid in ["upper", "ground"]:
		_draw_floor(fid)
	_draw_plaza()
	_draw_escalator(upper_open)
	var drop := unit_at(drag_pos + Vector2(0, -30.0)) if not drag_type.is_empty() else ""
	for unit in mall.all_units():
		_draw_unit(str(unit), drop)
	_draw_decorations()
	if not upper_open:
		_draw_locked_upper()
	if rush != null:
		_draw_customers()
		for unit in alerts:
			_draw_alert(str(unit))
	if not drag_type.is_empty():
		_draw_drag()


func _draw_floor(fid: String) -> void:
	var fr: Rect2 = _floor[fid]
	Draw.rounded_rect(self, fr, Pal.MIDNIGHT_SOFT, 14.0)
	Draw.rounded_outline(self, fr, Draw.alpha(Pal.VIOLET, 0.35), 14.0, 1.5)
	# the walkways: chequered tiles
	for row in 2:
		var y := float(_lane_y["%s:%d" % [fid, row]])
		var lane := Rect2(fr.position.x + 4.0, y - _lane_h * 0.5, fr.size.x - 8.0 - _esc_w * (0.0 if fid == "upper" and row == 1 or fid == "ground" and row == 0 else 1.0), _lane_h)
		Draw.rounded_rect(self, lane, Pal.PLUM.darkened(0.15), 8.0)
		var tile := _lane_h * 0.5
		var x := lane.position.x
		var k := 0
		while x < lane.end.x - 1.0:
			var tw := minf(tile, lane.end.x - x)
			if k % 2 == 0:
				draw_rect(Rect2(x, lane.position.y + 3.0, tw, _lane_h * 0.5 - 3.0), Draw.alpha(Pal.PLUM_PALE, 0.25))
			else:
				draw_rect(Rect2(x, lane.position.y + _lane_h * 0.5, tw, _lane_h * 0.5 - 3.0), Draw.alpha(Pal.PLUM_PALE, 0.25))
			x += tile
			k += 1
	if UI.font_bold != null:
		var label := "UPPER FLOOR" if fid == "upper" else "GROUND FLOOR"
		draw_string(UI.font_bold, Vector2(fr.position.x + ENTRANCE_W + 6.0, fr.position.y + 13.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Draw.alpha(Pal.VIOLET_PALE, 0.8))
	# the entrance on the ground floor: an archway at the left end of both walkways
	if fid == "ground":
		var top := float(_lane_y["ground:0"]) - _lane_h * 0.5
		var bottom := float(_lane_y["ground:1"]) + _lane_h * 0.5
		var arch := Rect2(fr.position.x + 2.0, top, ENTRANCE_W + 2.0, bottom - top)
		Draw.rounded_rect(self, arch, Draw.alpha(Pal.MINT, 0.22), 8.0)
		for row in 2:
			var y := float(_lane_y["ground:%d" % row])
			Draw.triangle(self, Vector2(arch.end.x - 3.0, y), Vector2(arch.position.x + 4.0, y - 6.0), Vector2(arch.position.x + 4.0, y + 6.0), Pal.MINT)


func _draw_plaza() -> void:
	Draw.rounded_rect(self, _plaza, Pal.MIDNIGHT_DEEP, 10.0)
	if UI.font_bold != null:
		var px := int(clampf(_plaza.size.y * 0.42, 10.0, 16.0))
		var txt := "MIDNIGHT MALL  -  OPEN DUSK TILL DAWN"
		var w := UI.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while w > _plaza.size.x - 70.0 and px > 8:
			px -= 1
			w = UI.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(UI.font_bold, Vector2(_plaza.position.x + 12.0, _plaza.get_center().y + px * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Draw.alpha(Pal.VIOLET, 0.75 + 0.2 * sin(_t * 1.7)))


func _draw_escalator(open: bool) -> void:
	var er := escalator_rect()
	Draw.rounded_rect(self, er, Pal.MIDNIGHT_DEEP if open else Draw.alpha(Pal.MIDNIGHT_DEEP, 0.6), 10.0)
	if not open:
		Draw.dashed_line(self, Vector2(er.get_center().x, er.position.y + 10.0), Vector2(er.get_center().x, er.end.y - 10.0), Pal.PLUM_PALE, 2.0, 6.0, 6.0)
		return
	# moving steps
	var n := int(er.size.y / 12.0)
	var shift := fmod(_t * 18.0, 12.0)
	for i in n:
		var y := er.end.y - 6.0 - float(i) * 12.0 - shift
		if y < er.position.y + 4.0:
			continue
		draw_line(Vector2(er.position.x + 6.0, y), Vector2(er.end.x - 6.0, y), Pal.PLUM_PALE, 3.0)
	draw_line(er.position + Vector2(3, 6), Vector2(er.position.x + 3, er.end.y - 6), Pal.MINT, 3.0)
	draw_line(Vector2(er.end.x - 3, er.position.y + 6), er.end - Vector2(3, 6), Pal.MINT, 3.0)
	Draw.triangle(self, er.get_center() + Vector2(0, -10), er.get_center() + Vector2(-8, 4), er.get_center() + Vector2(8, 4), Pal.MINT)


func _draw_unit(unit: String, drop: String) -> void:
	var r := unit_rect(unit)
	var sh := mall.shop_at(unit)
	var fid := Mall.floor_of(unit)
	var hl := selected_unit == unit or (not drag_type.is_empty() and drop == unit and mall.owns_unit(unit) and sh.is_empty())
	if sh.is_empty():
		var price := int(mall.floor_def(fid)["unit_cost"])
		var owned := mall.owns_unit(unit)
		if fid == "upper" and not bool(mall.s["escalator"]):
			MallArt.empty_unit(self, r, false, 0)
		else:
			MallArt.empty_unit(self, r, owned, price, {"highlight": hl, "afford": mall.cash() >= price})
		if not drag_type.is_empty() and owned and drop != unit:
			Draw.rounded_outline(self, r.grow(1.0), Draw.alpha(Pal.MINT, 0.35 + 0.25 * sin(_t * 6.0)), 8.0, 2.0)
	else:
		var live: Dictionary = sh
		var pulse := 0.0
		if rush != null and rush.shops.has(unit):
			live = rush.shops[unit]["def"]
			if float(rush.shops[unit]["boost"]) > 0.0:
				pulse = 0.5 + 0.5 * sin(_t * 8.0)
		MallArt.shop_front(self, r, str(live["type"]), {"lights": str(live["lights"]), "level": int(live["level"]), "tall_door": bool(live["tall_door"]), "staff": int(live["staff"]),
			"t": _t, "closed": int(live["staff"]) <= 0, "far": not mall.reachable(unit), "highlight": hl, "pulse": pulse})
		if pulse > 0.0:
			MallArt.helper(self, Vector2(r.end.x - 12.0, r.position.y + r.size.y * 0.32), 9.0)
	if flash.has(unit):
		Draw.rounded_outline(self, r.grow(3.0), Draw.alpha(Pal.CORAL, clampf(float(flash[unit]), 0.0, 1.0)), 8.0, 3.5)


func _draw_locked_upper() -> void:
	var fr: Rect2 = _floor["upper"]
	Draw.rounded_rect(self, fr, Draw.alpha(Pal.MIDNIGHT_DEEP, 0.62), 14.0)
	var c := fr.get_center()
	var plate := Rect2(c - Vector2(minf(fr.size.x * 0.42, 170.0), 34.0), Vector2(minf(fr.size.x * 0.84, 340.0), 68.0))
	Draw.rounded_rect(self, plate, Pal.PLUM, 14.0)
	Draw.rounded_outline(self, plate, Pal.VIOLET, 14.0, 2.0)
	# padlock
	var lc := Vector2(plate.position.x + 30.0, c.y)
	Draw.rounded_rect(self, Rect2(lc - Vector2(11, 4), Vector2(22, 17)), Pal.AMBER, 4.0)
	Draw.arc(self, lc + Vector2(0, -4), 7.0, PI, TAU, Pal.AMBER, 3.5)
	if UI.font_bold != null:
		draw_string(UI.font_bold, Vector2(plate.position.x + 52.0, c.y - 6.0), "Upper floor closed", HORIZONTAL_ALIGNMENT_LEFT, plate.size.x - 60.0, UI.fs(15), Pal.INK)
		draw_string(UI.font, Vector2(plate.position.x + 52.0, c.y + 15.0), "Tap to build the escalator: %d" % int(mall.db["mall"]["escalator_cost"]), HORIZONTAL_ALIGNMENT_LEFT, plate.size.x - 60.0, UI.fs(13), Pal.INK_SOFT)


func _draw_decorations() -> void:
	var have: Array = mall.s["decorations"]
	var up: Rect2 = _floor["upper"]
	var gr: Rect2 = _floor["ground"]
	if have.has("cobweb"):
		for fr in [up, gr]:
			MallArt.decoration(self, "cobweb", (fr as Rect2).position + Vector2(4, 4), 20.0, _t)
			draw_set_transform((fr as Rect2).position + Vector2((fr as Rect2).size.x - 4.0, 4.0), 0.0, Vector2(-1, 1))
			MallArt.decoration(self, "cobweb", Vector2.ZERO, 20.0, _t)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if have.has("neon_bat"):
		MallArt.decoration(self, "neon_bat", Vector2(gr.end.x - _esc_w - 40.0, gr.position.y + 9.0), 22.0, _t)
	if have.has("fountain"):
		MallArt.decoration(self, "fountain", Vector2(_plaza.end.x - 26.0, _plaza.get_center().y - 2.0), _plaza.size.y * 0.8, _t)


# ---- customers ---------------------------------------------------------------------------------------
func _height(species: String) -> float:
	var base := clampf(_lane_h * 0.95, 24.0, 54.0)
	match species:
		"ogre":
			return base * 1.25
		"ghost":
			return base * 0.92
		"werewolf":
			return base * 1.05
	return base


func _jitter(id: int) -> float:
	return (float((id * 37) % 11) / 10.0 - 0.5) * _lane_h * 0.3


func _draw_customers() -> void:
	var list: Array = []
	for c in rush.customers:
		var d := _place(c)
		if not d.is_empty():
			list.append(d)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["pos"] as Vector2).y < (b["pos"] as Vector2).y)
	for d in list:
		var sp := str(d["species"])
		MallArt.monster(self, d["pos"], float(d["h"]), sp, {"t": _t + float(d["id"]) * 0.37, "alpha": float(d["alpha"]), "face": str(d["face"]), "duck": float(d["duck"]), "facing": float(d["facing"]), "walk": bool(d["walk"])})
		if not str(d["mood"]).is_empty():
			MallArt.mood(self, (d["pos"] as Vector2) + Vector2(0, -float(d["h"]) - 10.0), 7.0, str(d["mood"]), float(d["alpha"]))


## Where one customer is drawn this frame, how, and with what over its head ({} = not drawn).
func _place(c: Dictionary) -> Dictionary:
	var sp := str(c["species"])
	var id := int(c["id"])
	var out := {"id": id, "species": sp, "h": _height(sp), "alpha": 1.0, "face": "calm", "duck": 0.0, "facing": 1.0, "walk": false, "mood": ""}
	var unit := str(c["shop"])
	var state := str(c["state"])
	var now := rush.time
	if state == "done":
		var since := now - float(c["t1"])
		if since > 1.4 or float(c["t1"]) < 0.0:
			return {}
		var k := since / 1.4
		out["alpha"] = 1.0 - k
		match str(c["outcome"]):
			"served":
				out["face"] = "happy"
				out["mood"] = "heart"
				var d0 := door(unit)
				out["pos"] = Vector2(d0.x - k * _unit_w * 0.9, d0.y + _jitter(id))
				out["walk"] = true
				out["facing"] = -1.0
			"gave_up":
				out["face"] = "cross"
				out["mood"] = "storm"
				var d1 := door(unit) if not unit.is_empty() else Vector2(mx(0.0), float(_lane_y["ground:0"]))
				out["pos"] = Vector2(d1.x + 20.0 - k * _unit_w, d1.y + _jitter(id))
				out["walk"] = true
				out["facing"] = -1.0
			"no_shop":
				out["face"] = "sad"
				out["mood"] = "?"
				out["pos"] = Vector2(mx(0.0) + 10.0 + sin(since * 14.0) * 3.0, float(_lane_y["ground:%d" % (id % 2)]) + _jitter(id))
			_:
				return {}
		return out
	var v := float(rush.db["mall"]["walk_speed"]) * float(rush.mall.species(sp)["speed"])
	var row := Mall.index_of(unit) / 3
	var fid := Mall.floor_of(unit)
	match state:
		"walk":
			out["walk"] = true
			var elapsed := float(c["trip"]) - float(c["walk_left"])
			if fid == "ground":
				out["pos"] = Vector2(mx(minf(elapsed * v, 1.2 + float(Mall.index_of(unit) % 3) * 2.4)), float(_lane_y["ground:%d" % row]) + _jitter(id))
			else:
				var t1 := 8.4 / v
				var esc := float(rush.db["mall"]["escalator_seconds"])
				var er := escalator_rect()
				if elapsed < t1:
					out["pos"] = Vector2(mx(elapsed * v), float(_lane_y["ground:0"]) + _jitter(id))
				elif elapsed < t1 + esc:
					var k := (elapsed - t1) / esc
					var y0 := float(_lane_y["ground:0"])
					var y1 := float(_lane_y["upper:%d" % row])
					out["pos"] = Vector2(er.get_center().x, lerpf(y0, y1, k))
					out["walk"] = false
				else:
					var m := 8.4 - (elapsed - t1 - esc) * v
					out["pos"] = Vector2(mx(maxf(m, 1.2 + float(Mall.index_of(unit) % 3) * 2.4)), float(_lane_y["upper:%d" % row]) + _jitter(id))
					out["facing"] = -1.0
		"queue":
			var q: Array = rush.shops[unit]["queue"]
			var patience := float(rush.mall.species(sp)["patience"])
			var frac := float(c["wait"]) / maxf(0.01, patience)
			out["face"] = "cross" if frac > float(rush.db["nights"]["warn_fraction"]) else "wait"
			if frac > float(rush.db["nights"]["warn_fraction"]):
				out["mood"] = "!"
			if str(rush.mall.species(sp)["trait"]) == "phase":
				# ghosts wait by drifting at the shop wall, not in the line
				var wr := window_rect(unit)
				var gi := 0
				for other in q:
					if int(other) == id:
						break
					if str(rush.customers[int(other)]["species"]) == "ghost":
						gi += 1
				out["pos"] = Vector2(wr.end.x - 4.0 - float(gi % 3) * 9.0, wr.end.y + 4.0 - float(gi / 3) * 6.0)
				out["alpha"] = 0.6 + 0.2 * sin(_t * 4.0 + float(id))
				out["h"] = float(out["h"]) * 0.8
			else:
				var k := 0
				for other in q:
					if int(other) == id:
						break
					if str(rush.customers[int(other)]["species"]) != "ghost":
						k += 1
				var d := door(unit)
				var gap := clampf(_unit_w * 0.13, 9.0, 18.0)
				out["pos"] = Vector2(d.x + 10.0 + float(k) * gap, d.y + _jitter(id) * 0.4)
				out["facing"] = -1.0
		"inside":
			var sh: Dictionary = rush.shops[unit]
			var inside: Array = sh["inside"]
			var cap := maxi(1, int(rush.mall.type_def(str(sh["def"]["type"]))["capacity"]))
			var slot := inside.find(id)
			var wr := window_rect(unit)
			var target := Vector2(wr.position.x + wr.size.x * (float(slot) + 0.5) / float(cap), wr.end.y - 2.0)
			out["h"] = clampf(wr.size.y * 0.72, 16.0, 40.0) * (1.2 if sp == "ogre" else 1.0)
			out["face"] = "happy"
			var since := now - float(c["t_in"])
			if bool(c["ducked"]):
				out["duck"] = 1.0
			if since < 0.6 and float(c["t_in"]) >= 0.0:
				var k := since / 0.6
				if str(rush.mall.species(sp)["trait"]) == "phase":
					# through the wall: in from the side, flickering
					out["pos"] = Vector2(lerpf(wr.end.x + 8.0, target.x, k), target.y)
					out["alpha"] = 0.4 + 0.6 * k
				else:
					var d := door(unit)
					out["pos"] = d.lerp(target, k)
					out["walk"] = true
					if bool(c["ducked"]):
						out["duck"] = sin(k * PI) * 0.5 + 0.5
			else:
				out["pos"] = target
		_:
			return {}
	return out


func _draw_alert(unit: String) -> void:
	var c := alert_center(unit)
	var r := 22.0 + 2.0 * sin(_t * 7.0)
	Draw.glow(self, c, r * 1.8, Draw.alpha(Pal.AMBER, 0.35), 12)
	draw_circle(c, r, Pal.AMBER)
	Draw.ring(self, c, r, Pal.INK_DARK, 2.5)
	MallArt.mood(self, c + Vector2(0, -3), 11.0, "!")
	if UI.font_bold != null:
		Draw.text(self, UI.font_bold, c + Vector2(0, r * 0.62), "HELP", 10, Pal.INK_DARK)


func _draw_drag() -> void:
	var p := drag_pos + Vector2(0, -30.0)
	var r := Rect2(p - Vector2(_unit_w * 0.45, _unit_h * 0.45), Vector2(_unit_w * 0.9, _unit_h * 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	modulate = Color.WHITE
	MallArt.shop_front(self, r, drag_type, {"lights": "bright", "level": 1, "staff": 1, "t": _t})
	Draw.rounded_outline(self, r.grow(2.0), Pal.MINT, 8.0, 2.5)
