class_name HomeParade
extends Control
## Behind the home screen: a neon shop row at night with the monsters the
## player has met strolling past (a ghost and a vampire before the first night).

var species: Array = ["ghost", "vampire"]
var area: Rect2 = Rect2(0, 0, 390, 300)
var _t: float = 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var vp := App.viewport_size()
	Draw.v_gradient(self, Rect2(Vector2.ZERO, vp), [Pal.MIDNIGHT_DEEP, Pal.MIDNIGHT, Pal.MIDNIGHT_SOFT])
	# stars
	for i in 40:
		var p := Vector2(fmod(float(i * 97), vp.x), fmod(float(i * 53), vp.y * 0.55))
		draw_circle(p, 1.0 + float(i % 3) * 0.5, Draw.alpha(Pal.VIOLET_PALE, 0.25 + 0.25 * sin(_t * 1.3 + float(i))))
	if area.size.y < 80.0:
		return
	# a row of three shopfronts and the walkway in front of them
	var w := minf(area.size.x - 24.0, 520.0)
	var x0 := area.position.x + (area.size.x - w) * 0.5
	var sh := minf(area.size.y * 0.58, w / 3.0 * 0.95)
	var top := area.end.y - sh - area.size.y * 0.24
	var types := ["cafe", "arcade", "boutique"]
	for i in 3:
		var r := Rect2(x0 + float(i) * w / 3.0 + 4.0, top, w / 3.0 - 8.0, sh)
		MallArt.shop_front(self, r, str(types[i]), {"lights": "dim" if i == 2 else "bright", "level": 1, "staff": 1, "t": _t})
	var lane := Rect2(x0 - 8.0, top + sh, w + 16.0, area.size.y * 0.2)
	Draw.rounded_rect(self, lane, Pal.PLUM.darkened(0.15), 10.0)
	# the parade
	var h := clampf(lane.size.y * 0.9, 26.0, 56.0)
	var n := species.size()
	for i in n:
		var span := w + 120.0
		var k := fmod(_t * 26.0 + float(i) * span / float(n), span)
		var sp := str(species[i])
		var feet := Vector2(x0 - 60.0 + k, lane.get_center().y + h * 0.35)
		MallArt.monster(self, feet, h * (1.2 if sp == "ogre" else 1.0), sp, {"t": _t + float(i), "face": "happy", "walk": true})
