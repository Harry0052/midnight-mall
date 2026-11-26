class_name MallArt
extends RefCounted
## Everything Midnight Mall draws, as plain functions on a CanvasItem: the
## five monsters (each its own silhouette, not just its own colour), the
## shopfronts with their sign, lights and door, and the little symbols used
## in the HUD and the panels.

const SHOP_SHORT := {"cafe": "CAFE", "arcade": "ARCADE", "boutique": "BOUTIQUE", "pharmacy": "PHARMACY"}


# ---- monsters ---------------------------------------------------------------------------------
## A monster standing with its feet at `feet`, `h` tall. opts: "t" (seconds, for bobbing),
## "alpha", "face" (happy / wait / cross / sad / calm), "duck" (0..1: hunched under a low door),
## "facing" (1 right, -1 left), "walk" (bool: a little step bounce).
static func monster(ci: CanvasItem, feet: Vector2, h: float, species: String, opts: Dictionary = {}) -> void:
	var t := float(opts.get("t", 0.0))
	var a := float(opts.get("alpha", 1.0))
	var duck := float(opts.get("duck", 0.0))
	var facing := float(opts.get("facing", 1.0))
	var bounce := 0.0
	if bool(opts.get("walk", false)):
		bounce = absf(sin(t * 9.0)) * h * 0.06
	var f := feet - Vector2(0, bounce)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match species:
		"ghost":
			_ghost(ci, f - Vector2(0, h * 0.12 + sin(t * 3.0) * h * 0.05), h, a, opts)
		"vampire":
			_vampire(ci, f, h, a, opts, facing)
		"ogre":
			_ogre(ci, f, h, a, opts, duck)
		"werewolf":
			_werewolf(ci, f, h, a, opts, facing)
		"mummy":
			_mummy(ci, f, h, a, opts, t)
		_:
			Draw.ellipse(ci, f - Vector2(0, h * 0.5), Vector2(h * 0.3, h * 0.5), Draw.alpha(Pal.INK, a))


static func _shadow(ci: CanvasItem, feet: Vector2, w: float, a: float) -> void:
	Draw.ellipse(ci, feet, Vector2(w, w * 0.28), Draw.alpha(Pal.SHADOW, 0.35 * a), 18)


static func _eyes(ci: CanvasItem, c: Vector2, gap: float, r: float, a: float, face: String, col: Color = Pal.MIDNIGHT_DEEP) -> void:
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(gap * sx, 0)
		match face:
			"happy":
				Draw.arc(ci, e + Vector2(0, r * 0.4), r, PI * 1.1, PI * 1.9, Draw.alpha(col, a), maxf(1.5, r * 0.55))
			"cross":
				ci.draw_line(e + Vector2(-r, -r * 0.9 - r * 0.4 * sx), e + Vector2(r, -r * 0.9 + r * 0.4 * sx), Draw.alpha(col, a), maxf(1.5, r * 0.5))
				Draw.ellipse(ci, e, Vector2(r * 0.7, r * 0.8), Draw.alpha(col, a), 12)
			"sad":
				Draw.ellipse(ci, e, Vector2(r * 0.7, r * 0.9), Draw.alpha(col, a), 12)
				ci.draw_line(e + Vector2(-r, -r * 1.1 + r * 0.4 * sx), e + Vector2(r, -r * 1.1 - r * 0.4 * sx), Draw.alpha(col, a), maxf(1.2, r * 0.4))
			_:
				Draw.ellipse(ci, e, Vector2(r * 0.75, r * 0.95), Draw.alpha(col, a), 12)


static func _mouth(ci: CanvasItem, c: Vector2, w: float, a: float, face: String, col: Color = Pal.MIDNIGHT_DEEP) -> void:
	var lw := maxf(1.5, w * 0.18)
	match face:
		"happy":
			Draw.arc(ci, c - Vector2(0, w * 0.3), w * 0.6, PI * 0.15, PI * 0.85, Draw.alpha(col, a), lw)
		"cross", "sad":
			Draw.arc(ci, c + Vector2(0, w * 0.45), w * 0.5, PI * 1.2, PI * 1.8, Draw.alpha(col, a), lw)
		"wait":
			ci.draw_line(c + Vector2(-w * 0.35, 0), c + Vector2(w * 0.35, 0), Draw.alpha(col, a), lw)
		_:
			Draw.ellipse(ci, c, Vector2(w * 0.22, w * 0.16), Draw.alpha(col, a), 10)


static func _ghost(ci: CanvasItem, feet: Vector2, h: float, a: float, opts: Dictionary) -> void:
	var w := h * 0.62
	var t := float(opts.get("t", 0.0))
	_shadow(ci, feet + Vector2(0, h * 0.14), w * 0.42, a * 0.6)
	var top := feet.y - h
	var pts := PackedVector2Array()
	var steps := 14
	for i in steps + 1:
		var ang := PI + PI * float(i) / float(steps)
		pts.append(Vector2(feet.x + cos(ang) * w * 0.5, top + w * 0.5 + sin(ang) * w * 0.5))
	# the wavy hem
	var waves := 4
	for i in waves * 4 + 1:
		var k := float(i) / float(waves * 4)
		var x := feet.x + w * 0.5 - k * w
		var y := feet.y - h * 0.06 + sin(k * TAU * float(waves) * 0.5 + t * 6.0) * h * 0.06
		pts.append(Vector2(x, y))
	var col := Draw.alpha(Pal.GHOST, 0.92 * a)
	ci.draw_colored_polygon(pts, col)
	Draw.ellipse(ci, Vector2(feet.x - w * 0.18, top + w * 0.36), Vector2(w * 0.12, w * 0.07), Draw.alpha(Pal.WHITE, 0.7 * a), 10)
	var face := str(opts.get("face", "calm"))
	_eyes(ci, Vector2(feet.x, top + h * 0.38), w * 0.17, w * 0.085, a, face, Pal.PLUM)
	_mouth(ci, Vector2(feet.x, top + h * 0.56), w * 0.2, a, face, Pal.PLUM)


static func _vampire(ci: CanvasItem, feet: Vector2, h: float, a: float, opts: Dictionary, facing: float) -> void:
	var w := h * 0.62
	_shadow(ci, feet, w * 0.45, a)
	var head_r := h * 0.17
	var head := Vector2(feet.x, feet.y - h + head_r)
	# the cape: a tall triangle, collar points up behind the head
	var cape := PackedVector2Array([
		Vector2(feet.x - w * 0.5, feet.y), Vector2(feet.x + w * 0.5, feet.y),
		Vector2(feet.x + w * 0.26, head.y + head_r * 0.9), Vector2(feet.x + w * 0.42, head.y - head_r * 0.6),
		Vector2(feet.x, head.y + head_r * 0.5),
		Vector2(feet.x - w * 0.42, head.y - head_r * 0.6), Vector2(feet.x - w * 0.26, head.y + head_r * 0.9)])
	ci.draw_colored_polygon(cape, Draw.alpha(Pal.MIDNIGHT_DEEP, a))
	var lining := PackedVector2Array([
		Vector2(feet.x - w * 0.2, feet.y), Vector2(feet.x + w * 0.2, feet.y), Vector2(feet.x, head.y + head_r * 1.4)])
	ci.draw_colored_polygon(lining, Draw.alpha(Pal.VAMPIRE, a))
	ci.draw_polyline(cape, Draw.alpha(Pal.VAMPIRE, 0.8 * a), maxf(1.0, h * 0.025), true)
	# head and the widow's peak
	ci.draw_circle(head, head_r, Draw.alpha(Color("E4E0F0"), a))
	var hair := PackedVector2Array([
		head + Vector2(-head_r, -head_r * 0.1), head + Vector2(-head_r * 0.8, -head_r * 0.85),
		head + Vector2(0, -head_r * 1.15), head + Vector2(head_r * 0.8, -head_r * 0.85),
		head + Vector2(head_r, -head_r * 0.1), head + Vector2(0, -head_r * 0.35)])
	ci.draw_colored_polygon(hair, Draw.alpha(Pal.MIDNIGHT_DEEP, a))
	var face := str(opts.get("face", "calm"))
	_eyes(ci, head + Vector2(facing * head_r * 0.12, head_r * 0.1), head_r * 0.42, head_r * 0.2, a, face, Pal.VAMPIRE.darkened(0.3))
	var m := head + Vector2(facing * head_r * 0.12, head_r * 0.58)
	_mouth(ci, m, head_r * 0.6, a, face)
	for sx in [-1.0, 1.0]:
		Draw.triangle(ci, m + Vector2(sx * head_r * 0.2, -head_r * 0.05), m + Vector2(sx * head_r * 0.08, -head_r * 0.05), m + Vector2(sx * head_r * 0.14, head_r * 0.22), Draw.alpha(Pal.WHITE, a))


static func _ogre(ci: CanvasItem, feet: Vector2, h: float, a: float, opts: Dictionary, duck: float) -> void:
	var w := h * 0.86
	_shadow(ci, feet, w * 0.5, a)
	# ducking under a low door: shorter and wider, the head tipped forward
	var hh := h * (1.0 - 0.28 * duck)
	var body_c := Vector2(feet.x, feet.y - hh * 0.4)
	Draw.ellipse(ci, body_c, Vector2(w * 0.5 * (1.0 + 0.1 * duck), hh * 0.42), Draw.alpha(Pal.OGRE, a), 24)
	Draw.ellipse(ci, body_c + Vector2(0, hh * 0.08), Vector2(w * 0.3, hh * 0.26), Draw.alpha(Pal.OGRE.lightened(0.3), a), 20)
	# little legs
	for sx in [-1.0, 1.0]:
		Draw.rounded_rect(ci, Rect2(feet.x + sx * w * 0.22 - w * 0.09, feet.y - hh * 0.12, w * 0.18, hh * 0.12), Draw.alpha(Pal.OGRE.darkened(0.25), a), 4.0)
	var head_r := hh * 0.2
	var head := Vector2(feet.x + duck * w * 0.14, feet.y - hh * 0.82 + duck * hh * 0.08)
	ci.draw_circle(head, head_r, Draw.alpha(Pal.OGRE.darkened(0.06), a))
	# ears
	for sx in [-1.0, 1.0]:
		Draw.ellipse(ci, head + Vector2(sx * head_r * 1.02, -head_r * 0.1), Vector2(head_r * 0.3, head_r * 0.22), Draw.alpha(Pal.OGRE.darkened(0.15), a), 10)
	var face := str(opts.get("face", "calm"))
	_eyes(ci, head + Vector2(0, -head_r * 0.15), head_r * 0.38, head_r * 0.18, a, face)
	var m := head + Vector2(0, head_r * 0.45)
	_mouth(ci, m, head_r * 0.6, a, face)
	# tusks
	for sx in [-1.0, 1.0]:
		Draw.triangle(ci, m + Vector2(sx * head_r * 0.3, head_r * 0.05), m + Vector2(sx * head_r * 0.48, head_r * 0.05), m + Vector2(sx * head_r * 0.42, -head_r * 0.3), Draw.alpha(Pal.WHITE, a))


static func _werewolf(ci: CanvasItem, feet: Vector2, h: float, a: float, opts: Dictionary, facing: float) -> void:
	var w := h * 0.6
	_shadow(ci, feet, w * 0.45, a)
	var col := Pal.WEREWOLF
	var body := Rect2(feet.x - w * 0.36, feet.y - h * 0.62, w * 0.72, h * 0.62)
	Draw.rounded_rect(ci, body, Draw.alpha(col, a), w * 0.28)
	Draw.ellipse(ci, body.get_center() + Vector2(0, h * 0.06), Vector2(w * 0.2, h * 0.18), Draw.alpha(col.lightened(0.35), a), 16)
	# a tail, flicking
	var t := float(opts.get("t", 0.0))
	var tail := feet + Vector2(-facing * w * 0.36, -h * 0.22)
	Draw.capsule(ci, tail, tail + Vector2(-facing * w * 0.32, -h * (0.18 + 0.05 * sin(t * 7.0))), w * 0.16, Draw.alpha(col.darkened(0.15), a))
	var head_r := h * 0.19
	var head := Vector2(feet.x, feet.y - h * 0.7)
	# pointed ears: the werewolf's shape
	for sx in [-1.0, 1.0]:
		Draw.triangle(ci, head + Vector2(sx * head_r * 0.25, -head_r * 0.6), head + Vector2(sx * head_r * 0.95, -head_r * 0.3), head + Vector2(sx * head_r * 0.8, -head_r * 1.55), Draw.alpha(col.darkened(0.2), a))
	ci.draw_circle(head, head_r, Draw.alpha(col, a))
	# snout
	Draw.ellipse(ci, head + Vector2(facing * head_r * 0.35, head_r * 0.35), Vector2(head_r * 0.55, head_r * 0.38), Draw.alpha(col.lightened(0.3), a), 14)
	ci.draw_circle(head + Vector2(facing * head_r * 0.7, head_r * 0.18), head_r * 0.14, Draw.alpha(Pal.MIDNIGHT_DEEP, a))
	var face := str(opts.get("face", "calm"))
	_eyes(ci, head + Vector2(facing * head_r * 0.05, -head_r * 0.2), head_r * 0.38, head_r * 0.16, a, face, Pal.AMBER_DEEP.darkened(0.4))
	_mouth(ci, head + Vector2(facing * head_r * 0.35, head_r * 0.62), head_r * 0.45, a, face)


static func _mummy(ci: CanvasItem, feet: Vector2, h: float, a: float, opts: Dictionary, t: float) -> void:
	var w := h * 0.5
	_shadow(ci, feet, w * 0.5, a)
	var col := Pal.MUMMY
	var body := Rect2(feet.x - w * 0.5, feet.y - h, w, h)
	Draw.rounded_rect(ci, body, Draw.alpha(col, a), w * 0.42)
	# the bandages: slanted stripes, the mummy's shape
	var n := 6
	for i in n:
		var y := body.position.y + h * (0.12 + 0.8 * float(i) / float(n))
		var tilt := (0.06 if i % 2 == 0 else -0.06) * h
		ci.draw_line(Vector2(body.position.x + w * 0.06, y + tilt), Vector2(body.end.x - w * 0.06, y - tilt), Draw.alpha(col.darkened(0.22), a), maxf(1.2, h * 0.03))
	# a loose end, waving
	var end := Vector2(body.end.x - w * 0.08, body.position.y + h * 0.55)
	Draw.capsule(ci, end, end + Vector2(w * 0.35, h * (0.08 + 0.04 * sin(t * 4.0))), maxf(2.0, h * 0.06), Draw.alpha(col.darkened(0.08), a))
	# one eye peeking out between the wraps
	var face := str(opts.get("face", "calm"))
	var eye := Vector2(feet.x + w * 0.1, body.position.y + h * 0.26)
	Draw.rounded_rect(ci, Rect2(eye - Vector2(w * 0.38, h * 0.06), Vector2(w * 0.56, h * 0.12)), Draw.alpha(Pal.MIDNIGHT_DEEP, a), 3.0)
	match face:
		"happy":
			Draw.arc(ci, eye + Vector2(0, h * 0.03), h * 0.035, PI * 1.1, PI * 1.9, Draw.alpha(Pal.AMBER, a), maxf(1.5, h * 0.025))
		"cross", "sad":
			ci.draw_circle(eye, h * 0.03, Draw.alpha(Pal.CORAL, a))
		_:
			ci.draw_circle(eye, h * 0.03, Draw.alpha(Pal.AMBER, a))


# ---- mood symbols over a head -------------------------------------------------------------------
## The symbols over a head: "!" (getting impatient), "heart" (served happily), "storm" (gave up),
## "?" (found nowhere to shop). Shapes, so they read without colour.
static func mood(ci: CanvasItem, c: Vector2, r: float, kind: String, a: float = 1.0) -> void:
	match kind:
		"!":
			Draw.regular_polygon(ci, c, r * 1.1, 3, Draw.alpha(Pal.AMBER, a), -PI / 2.0)
			Draw.rounded_rect(ci, Rect2(c.x - r * 0.12, c.y - r * 0.35, r * 0.24, r * 0.55), Draw.alpha(Pal.INK_DARK, a), 2.0)
			ci.draw_circle(c + Vector2(0, r * 0.38), r * 0.13, Draw.alpha(Pal.INK_DARK, a))
		"heart":
			Draw.heart(ci, c, r * 1.1, Draw.alpha(Pal.CORAL, a))
		"storm":
			Draw.ellipse(ci, c, Vector2(r * 1.0, r * 0.6), Draw.alpha(Pal.INK_SOFT, a), 16)
			Draw.ellipse(ci, c + Vector2(-r * 0.4, r * 0.1), Vector2(r * 0.55, r * 0.45), Draw.alpha(Pal.INK_SOFT, a), 14)
			var bolt := PackedVector2Array([c + Vector2(r * 0.1, r * 0.3), c + Vector2(-r * 0.25, r * 0.95), c + Vector2(r * 0.05, r * 0.9), c + Vector2(-r * 0.15, r * 1.5), c + Vector2(r * 0.35, r * 0.75), c + Vector2(r * 0.05, r * 0.8)])
			ci.draw_colored_polygon(bolt, Draw.alpha(Pal.AMBER, a))
		"?":
			ci.draw_circle(c, r, Draw.alpha(Pal.WHITE, a))
			if UI.font_bold != null:
				Draw.text(ci, UI.font_bold, c + Vector2(0, r * 0.05), "?", int(r * 1.5), Draw.alpha(Pal.INK_DARK, a))


# ---- shops ---------------------------------------------------------------------------------------
## A shop's own picture, drawn around `c` in a box `s` wide.
static func shop_icon(ci: CanvasItem, c: Vector2, s: float, type: String, col: Color) -> void:
	match type:
		"cafe":
			# a cup with steam
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.3, c.y - s * 0.12, s * 0.5, s * 0.42), col, s * 0.1)
			Draw.ring(ci, c + Vector2(s * 0.24, s * 0.06), s * 0.11, col, maxf(1.5, s * 0.07))
			for i in 2:
				var x := c.x - s * 0.14 + float(i) * s * 0.18
				Draw.arc(ci, Vector2(x, c.y - s * 0.28), s * 0.07, PI * 0.5, PI * 1.5, col, maxf(1.2, s * 0.05))
		"arcade":
			# a joystick on its base
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.36, c.y + s * 0.08, s * 0.72, s * 0.24), col, s * 0.08)
			ci.draw_line(c + Vector2(0, s * 0.1), c + Vector2(s * 0.08, -s * 0.2), col, maxf(2.0, s * 0.09))
			ci.draw_circle(c + Vector2(s * 0.08, -s * 0.24), s * 0.13, col)
			ci.draw_circle(c + Vector2(-s * 0.2, s * 0.02), s * 0.07, col)
		"boutique":
			# a coat hanger
			Draw.arc(ci, c + Vector2(0, -s * 0.24), s * 0.08, PI, PI * 2.3, col, maxf(1.5, s * 0.06))
			var tri := PackedVector2Array([c + Vector2(0, -s * 0.15), c + Vector2(s * 0.4, s * 0.2), c + Vector2(-s * 0.4, s * 0.2)])
			tri.append(tri[0])
			ci.draw_polyline(tri, col, maxf(2.0, s * 0.08), true)
		"pharmacy":
			# a cross
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.11, c.y - s * 0.34, s * 0.22, s * 0.68), col, s * 0.05)
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.34, c.y - s * 0.11, s * 0.68, s * 0.22), col, s * 0.05)


## The light symbol: a sun for bright, a crescent moon for dim. The shape carries the rule.
static func light_icon(ci: CanvasItem, c: Vector2, r: float, lights: String) -> void:
	if lights == "bright":
		for i in 8:
			var ang := TAU * float(i) / 8.0
			ci.draw_line(c + Vector2(cos(ang), sin(ang)) * r * 0.72, c + Vector2(cos(ang), sin(ang)) * r * 1.05, Pal.AMBER, maxf(1.5, r * 0.18))
		ci.draw_circle(c, r * 0.5, Pal.AMBER)
	else:
		ci.draw_circle(c, r * 0.8, Pal.VIOLET_PALE)
		ci.draw_circle(c + Vector2(r * 0.38, -r * 0.24), r * 0.66, Pal.MIDNIGHT_DEEP)


## A shopfront in `r`: the window (lit or dim), the sign with its picture, the door at the bottom.
## opts: "lights", "level", "tall_door", "staff", "t", "closed" (no staff), "far" (upper floor
## without the escalator), "highlight", "pulse".
static func shop_front(ci: CanvasItem, r: Rect2, type: String, opts: Dictionary) -> void:
	var t := float(opts.get("t", 0.0))
	var col: Color = Pal.SHOP.get(type, Pal.VIOLET)
	var bright := str(opts.get("lights", "bright")) == "bright"
	var depth := r.size.y * 0.12
	# the roof slab seen from above: the 2.5D top face
	var top := PackedVector2Array([r.position + Vector2(0, depth), r.position + Vector2(depth, 0), Vector2(r.end.x - depth, r.position.y), Vector2(r.end.x, r.position.y + depth)])
	Draw.shadow(ci, Rect2(r.position + Vector2(0, depth), r.size - Vector2(0, depth)), 6.0, Vector2(0, 4), 6.0, 0.4)
	ci.draw_colored_polygon(top, col.darkened(0.35))
	var face := Rect2(r.position + Vector2(0, depth), r.size - Vector2(0, depth))
	Draw.rounded_rect(ci, face, Pal.PLUM, 6.0)
	# the window: warm and bright, or low violet light
	var win := Rect2(face.position + Vector2(face.size.x * 0.07, face.size.y * 0.3), Vector2(face.size.x * 0.86, face.size.y * 0.62))
	var lit := Pal.AMBER.lerp(Pal.WHITE, 0.25) if bright else Pal.VIOLET_DEEP.darkened(0.25)
	if bright:
		Draw.glow(ci, win.get_center(), win.size.x * 0.65, Draw.alpha(Pal.AMBER, 0.22), 12)
	Draw.rounded_rect(ci, win, lit, 5.0)
	if not bright:
		# little candle glows: dim, not dark
		for i in 3:
			var cx := win.position.x + win.size.x * (0.2 + 0.3 * float(i))
			Draw.glow(ci, Vector2(cx, win.position.y + win.size.y * 0.3), win.size.y * 0.25, Draw.alpha(Pal.VIOLET_PALE, 0.25 + 0.05 * sin(t * 3.0 + float(i))), 8)
	# the door: a normal door, or the tall one
	var tall := bool(opts.get("tall_door", false))
	var dw := face.size.x * 0.24
	var dh := win.size.y * (0.98 if tall else 0.62)
	var door := Rect2(face.get_center().x - dw * 0.5, win.end.y - dh, dw, dh)
	Draw.rounded_rect(ci, door, (Pal.AMBER_DEEP if bright else Pal.MIDNIGHT_DEEP).darkened(0.15), 4.0)
	Draw.rounded_outline(ci, door, col, 4.0, 2.0)
	if tall:
		# a mark that says "tall": an arrow up over the door
		var tip := Vector2(door.get_center().x, door.position.y + 4.0)
		Draw.triangle(ci, tip, tip + Vector2(-4, 6), tip + Vector2(4, 6), Pal.MINT)
	# the sign band
	var sign_r := Rect2(face.position + Vector2(face.size.x * 0.05, face.size.y * 0.05), Vector2(face.size.x * 0.9, face.size.y * 0.21))
	Draw.rounded_rect(ci, sign_r, col.darkened(0.55), 4.0)
	Draw.rounded_outline(ci, sign_r, Draw.alpha(col, 0.75 + 0.25 * sin(t * 2.4)), 4.0, 1.5)
	var icon_s := sign_r.size.y * 0.95
	shop_icon(ci, Vector2(sign_r.position.x + icon_s * 0.6, sign_r.get_center().y), icon_s, type, col)
	if UI.font_bold != null:
		var label: String = SHOP_SHORT.get(type, type.to_upper())
		var px := int(clampf(sign_r.size.y * 0.62, 8.0, 15.0))
		var max_w := sign_r.size.x - icon_s * 1.25 - 4.0
		var w := UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while w > max_w and px > 7:
			px -= 1
			w = UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ci.draw_string(UI.font_bold, Vector2(sign_r.position.x + icon_s * 1.2, sign_r.get_center().y + px * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col.lightened(0.3))
	# the light symbol in the window corner
	light_icon(ci, win.position + Vector2(win.size.x - 10.0, 10.0), clampf(win.size.y * 0.13, 5.0, 9.0), "bright" if bright else "dim")
	# level stars, bottom left of the window
	var lvl := int(opts.get("level", 1))
	for i in lvl:
		Draw.star(ci, win.position + Vector2(8.0 + float(i) * 11.0, win.size.y - 7.0), 5.0, Pal.AMBER if bright else Pal.VIOLET_PALE)
	# staff: little badges at the bottom right
	var staff := int(opts.get("staff", 1))
	for i in staff:
		var p := Vector2(win.end.x - 7.0 - float(i) * 11.0, win.end.y - 7.0)
		ci.draw_circle(p, 4.5, Pal.MINT)
		ci.draw_circle(p + Vector2(0, -1.0), 2.0, Pal.MIDNIGHT_DEEP)
	if bool(opts.get("closed", false)) or bool(opts.get("far", false)):
		Draw.rounded_rect(ci, face, Draw.alpha(Pal.MIDNIGHT_DEEP, 0.55), 6.0)
		var plate := Rect2(face.get_center() - Vector2(face.size.x * 0.36, 9.0), Vector2(face.size.x * 0.72, 18.0))
		Draw.rounded_rect(ci, plate, Pal.CORAL, 4.0)
		if UI.font_bold != null:
			Draw.text(ci, UI.font_bold, plate.get_center(), "CLOSED" if bool(opts.get("closed", false)) else "NO WAY UP", int(clampf(plate.size.y * 0.65, 8.0, 12.0)), Pal.INK_DARK)
	if bool(opts.get("highlight", false)):
		Draw.rounded_outline(ci, face.grow(3.0), Pal.MINT, 8.0, 3.0)
	var pulse := float(opts.get("pulse", 0.0))
	if pulse > 0.0:
		Draw.rounded_outline(ci, face.grow(2.0 + pulse * 8.0), Draw.alpha(Pal.AMBER, pulse), 8.0, 3.0)


## An empty unit: a dark shutter, with a price tag when it is for sale, a plus when it is yours.
static func empty_unit(ci: CanvasItem, r: Rect2, owned: bool, price: int, opts: Dictionary = {}) -> void:
	var depth := r.size.y * 0.12
	var face := Rect2(r.position + Vector2(0, depth), r.size - Vector2(0, depth))
	if owned:
		Draw.rounded_rect(ci, face, Pal.MIDNIGHT_SOFT, 6.0)
		Draw.dashed_line(ci, face.position + Vector2(6, 6), Vector2(face.end.x - 6, face.position.y + 6), Pal.PLUM_PALE, 2.0, 6.0, 5.0)
		Draw.dashed_line(ci, Vector2(face.position.x + 6, face.end.y - 6), face.end - Vector2(6, 6), Pal.PLUM_PALE, 2.0, 6.0, 5.0)
		Draw.dashed_line(ci, face.position + Vector2(6, 6), Vector2(face.position.x + 6, face.end.y - 6), Pal.PLUM_PALE, 2.0, 6.0, 5.0)
		Draw.dashed_line(ci, Vector2(face.end.x - 6, face.position.y + 6), face.end - Vector2(6, 6), Pal.PLUM_PALE, 2.0, 6.0, 5.0)
		var c := face.get_center()
		var s := minf(face.size.x, face.size.y) * 0.16
		ci.draw_circle(c, s * 1.4, Draw.alpha(Pal.MINT, 0.18))
		Draw.capsule(ci, c - Vector2(s * 0.7, 0), c + Vector2(s * 0.7, 0), s * 0.3, Pal.MINT)
		Draw.capsule(ci, c - Vector2(0, s * 0.7), c + Vector2(0, s * 0.7), s * 0.3, Pal.MINT)
	else:
		Draw.rounded_rect(ci, face, Draw.alpha(Pal.MIDNIGHT_DEEP, 0.85), 6.0)
		# shutter slats
		var n := 6
		for i in n:
			var y := face.position.y + face.size.y * (0.12 + 0.8 * float(i) / float(n))
			ci.draw_line(Vector2(face.position.x + 6, y), Vector2(face.end.x - 6, y), Draw.alpha(Pal.PLUM, 0.9), 2.0)
		if price > 0 and UI.font_bold != null:
			var txt := "%d" % price
			var px := int(clampf(face.size.y * 0.2, 11.0, 16.0))
			var tw := UI.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 1.6
			var tag := Rect2(face.get_center() - Vector2(tw * 0.5, px * 0.7), Vector2(tw, px * 1.4))
			Draw.rounded_rect(ci, tag, Pal.AMBER if bool(opts.get("afford", true)) else Pal.PLUM_PALE, px * 0.7)
			coin(ci, Vector2(tag.position.x + px * 0.75, tag.get_center().y), px * 0.42)
			ci.draw_string(UI.font_bold, Vector2(tag.position.x + px * 1.35, tag.get_center().y + px * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK_DARK)
	if bool(opts.get("highlight", false)):
		Draw.rounded_outline(ci, face.grow(3.0), Pal.MINT, 8.0, 3.0)


static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Pal.AMBER_DEEP)
	ci.draw_circle(c, r * 0.72, Pal.AMBER)
	Draw.rounded_rect(ci, Rect2(c.x - r * 0.12, c.y - r * 0.42, r * 0.24, r * 0.84), Pal.AMBER_DEEP, 1.0)


## A helper (sent by tapping an alert): a little mint staff badge with a hand.
static func helper(ci: CanvasItem, c: Vector2, r: float, active: bool = true) -> void:
	ci.draw_circle(c, r, Pal.MINT if active else Pal.PLUM_PALE)
	ci.draw_circle(c + Vector2(0, -r * 0.18), r * 0.36, Pal.MIDNIGHT_DEEP if active else Pal.PLUM)
	Draw.arc(ci, c + Vector2(0, r * 0.62), r * 0.55, PI * 1.15, PI * 1.85, Pal.MIDNIGHT_DEEP if active else Pal.PLUM, maxf(1.5, r * 0.22))


# ---- decorations ---------------------------------------------------------------------------------
static func decoration(ci: CanvasItem, id: String, c: Vector2, s: float, t: float) -> void:
	match id:
		"neon_bat":
			var col := Draw.alpha(Pal.VIOLET, 0.75 + 0.25 * sin(t * 5.0))
			Draw.glow(ci, c, s * 0.9, Draw.alpha(Pal.VIOLET, 0.25), 10)
			var wing := PackedVector2Array([c + Vector2(0, -s * 0.05), c + Vector2(s * 0.25, -s * 0.3), c + Vector2(s * 0.5, -s * 0.2), c + Vector2(s * 0.6, s * 0.1),
				c + Vector2(s * 0.4, 0), c + Vector2(s * 0.3, s * 0.18), c + Vector2(s * 0.15, s * 0.05), c + Vector2(0, s * 0.2),
				c + Vector2(-s * 0.15, s * 0.05), c + Vector2(-s * 0.3, s * 0.18), c + Vector2(-s * 0.4, 0), c + Vector2(-s * 0.6, s * 0.1),
				c + Vector2(-s * 0.5, -s * 0.2), c + Vector2(-s * 0.25, -s * 0.3)])
			wing.append(wing[0])
			ci.draw_polyline(wing, col, maxf(1.5, s * 0.07), true)
		"cobweb":
			for i in 6:
				var ang := PI * 0.5 + PI * 0.5 * float(i) / 5.0
				ci.draw_line(c, c + Vector2(cos(ang), sin(ang)) * s, Draw.alpha(Pal.INK_SOFT, 0.6), 1.0)
			for k in [0.35, 0.65, 0.95]:
				var pts := PackedVector2Array()
				for i in 6:
					var ang := PI * 0.5 + PI * 0.5 * float(i) / 5.0
					pts.append(c + Vector2(cos(ang), sin(ang)) * s * float(k))
				ci.draw_polyline(pts, Draw.alpha(Pal.INK_SOFT, 0.5), 1.0, true)
		"fountain":
			Draw.ellipse(ci, c + Vector2(0, s * 0.3), Vector2(s * 0.6, s * 0.2), Pal.PLUM_PALE, 20)
			Draw.ellipse(ci, c + Vector2(0, s * 0.27), Vector2(s * 0.5, s * 0.14), Pal.OGRE.lightened(0.2), 20)
			for i in 5:
				var k := fmod(t * 0.9 + float(i) * 0.2, 1.0)
				var sx := (float(i) - 2.0) * 0.12
				var p := c + Vector2(sx * s * (0.5 + k), s * 0.25 - s * 0.9 * sin(k * PI))
				ci.draw_circle(p, s * 0.07 * (1.0 - k * 0.5), Draw.alpha(Pal.OGRE.lightened(0.35), 1.0 - k * 0.6))
			Draw.capsule(ci, c + Vector2(0, s * 0.25), c + Vector2(0, -s * 0.15), s * 0.12, Pal.PLUM_PALE)
