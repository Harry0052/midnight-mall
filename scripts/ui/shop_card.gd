class_name ShopCard
extends Button
## One shop type in the tray under the mall: its sign, name and price. Drag it
## onto an empty unit you own (or tap it to be told how). A locked type shows
## a padlock and when it opens; one you cannot afford shows its price in coral.

var type: String
var mall: Mall
var _t: float = 0.0


func _init(p_type: String, p_mall: Mall) -> void:
	type = p_type
	mall = p_mall
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(64.0, 82.0 + 12.0 * (UI.text_scale - 1.0) / 0.15)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_t += delta
	if not App.reduced_motion():
		queue_redraw()


func _draw() -> void:
	var def := mall.type_def(type)
	var open := mall.is_unlocked(type)
	var afford := mall.cash() >= int(def["cost"])
	var col: Color = Pal.SHOP.get(type, Pal.VIOLET)
	var r := Rect2(Vector2.ZERO, size)
	Draw.shadow(self, r, 14.0, Vector2(0, 3), 5.0, 0.3)
	Draw.rounded_rect(self, r, Pal.PLUM if open else Pal.MIDNIGHT_SOFT, 14.0)
	Draw.rounded_outline(self, r.grow(-1.0), Draw.alpha(col, 0.8 if open else 0.3), 13.0, 2.0)
	if button_pressed:
		Draw.rounded_rect(self, r, Draw.alpha(Pal.WHITE, 0.08), 14.0)
	var s := minf(size.x * 0.5, 36.0)
	var ic := Vector2(size.x * 0.5, size.y * 0.36)
	Draw.glow(self, ic, s * 0.9, Draw.alpha(col, 0.18 + 0.06 * sin(_t * 2.0)), 10)
	MallArt.shop_icon(self, ic, s, type, col if open else Pal.PLUM_PALE)
	if UI.font_bold == null:
		return
	var label := str(def["name"]).split(" ")[-1] if str(def["name"]).split(" ").size() > 1 else str(def["name"])
	var px := UI.fs(12)
	var w := UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > size.x - 6.0 and px > 9:
		px -= 1
		w = UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UI.font_bold, Vector2((size.x - w) * 0.5, size.y - 23.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK if open else Pal.INK_SOFT)
	var ppx := UI.fs(12)
	if open:
		var price := "%d" % int(def["cost"])
		var pw := UI.font_bold.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx).x + 14.0
		var x0 := (size.x - pw) * 0.5
		MallArt.coin(self, Vector2(x0 + 5.0, size.y - 10.0), 5.0)
		draw_string(UI.font_bold, Vector2(x0 + 14.0, size.y - 5.0), price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx, Pal.AMBER if afford else Pal.CORAL)
	else:
		var c := Vector2(size.x * 0.5, size.y - 11.0)
		Draw.rounded_rect(self, Rect2(c - Vector2(6, 2), Vector2(12, 9)), Pal.INK_SOFT, 2.0)
		Draw.arc(self, c + Vector2(0, -2), 4.0, PI, TAU, Pal.INK_SOFT, 2.0)
