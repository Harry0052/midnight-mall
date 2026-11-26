class_name MallPanels
extends RefCounted
## The dialogs: tonight's briefing, the monster book, the results of a night
## and the decorations shop. Each is built from the rules' own words, so what
## the panel says is what the rules do.


## A little picture of a monster (or a shop) for a panel row. `silhouette`: a dark silhouette.
class Glyph extends Control:
	var species: String = ""
	var shop: String = ""
	var silhouette: bool = false
	var _t: float = 0.0

	func _init(p_species: String, p_size: float = 48.0, p_hidden: bool = false, p_shop: String = "") -> void:
		species = p_species
		shop = p_shop
		silhouette = p_hidden
		if silhouette:
			# the whole picture goes dark; the question mark is a child, so it keeps its colour
			self_modulate = Color(0.16, 0.13, 0.26)
			var q := UI.label("?", p_size * 0.4, Pal.VIOLET_PALE, true)
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(q)
		custom_minimum_size = Vector2(p_size, p_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		if not App.reduced_motion():
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		Draw.rounded_rect(self, Rect2(Vector2.ZERO, size), Pal.MIDNIGHT_SOFT, s * 0.25)
		if not shop.is_empty():
			MallArt.shop_icon(self, size * 0.5, s * 0.6, shop, Pal.SHOP.get(shop, Pal.VIOLET))
			return
		MallArt.monster(self, Vector2(size.x * 0.5, size.y * 0.88), s * 0.72, species, {"t": _t, "face": "happy"})


static func crowd_text(m: Mall, crowd: Dictionary) -> String:
	var parts: PackedStringArray = []
	for sp in crowd:
		var name := (str(m.species(str(sp))["name"]) if int(crowd[sp]) == 1 else m.plural(str(sp))).to_lower()
		parts.append("%d %s" % [int(crowd[sp]), name])
	return ", ".join(parts)


## Problems with the mall as it stands for tonight's crowd: a species that will find nowhere to shop.
static func warnings(m: Mall, index: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var crowd: Dictionary = m.night_def(index)["crowd"]
	var open := 0
	for sh in m.shops():
		if int(sh["staff"]) > 0 and m.reachable(str(sh["unit"])):
			open += 1
	if open == 0:
		out.append("No shop is open: every shop needs at least one member of staff.")
		return out
	for sp in crowd:
		var any := false
		var reason := ""
		for sh in m.shops():
			var w := m.welcome(str(sp), sh)
			if bool(w["ok"]):
				any = true
				break
			if str(w["why"]) != "wants" and reason.is_empty():
				reason = str(w["text"])
		if not any:
			var name := str(m.species(str(sp))["name"])
			if reason.is_empty():
				var wants: PackedStringArray = []
				for t in m.species(str(sp))["wants"]:
					wants.append(str(m.type_def(str(t))["name"]))
				reason = "%s come for: %s." % [m.plural(str(sp)).capitalize(), ", ".join(wants)]
			out.append("%s will find nowhere to shop. %s" % [m.plural(str(sp)).capitalize(), reason])
	return out


static func briefing(m: Mall, index: int) -> KitModal:
	var night := m.night_def(index)
	var md := KitModal.new("Night %d: %s" % [index + 1, str(night["name"])], true, 380.0)
	md.name = "BriefingModal"
	var crowd: Dictionary = night["crowd"]
	var row := UI.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for sp in crowd:
		var cell := UI.vbox(2)
		cell.add_child(Glyph.new(str(sp), 52.0, not (m.s["seen"] as Array).has(str(sp))))
		cell.add_child(UI.label("x%d" % int(crowd[sp]), 14, Pal.INK, true))
		row.add_child(cell)
	md.add(row)
	md.add_text("Tonight: %s. Beat %d%% satisfaction to win the night and full rent: %d for every open shop." % [crowd_text(m, crowd), int(round(float(night["target"]) * 100.0)), int(night["rent"])], 15.0)
	for sp in crowd:
		var def := m.species(str(sp))
		var l := UI.label("%s: %s" % [str(def["name"]), str(def["rule"])], 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add(l)
	for w in warnings(m, index):
		var l := UI.label(w, 14, Pal.CORAL, true, HORIZONTAL_ALIGNMENT_LEFT)
		l.name = "BriefingWarning"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add(l)
	md.add_button("Got it", "primary", "ok")
	return md


static func book(m: Mall) -> KitModal:
	var md := KitModal.new("Monster Book", true, 400.0)
	md.name = "BookModal"
	var seen: Array = m.s["seen"]
	md.add_text("%d of %d species met." % [seen.size(), m.species_ids().size()], 15.0)
	var list := UI.vbox(10)
	list.name = "BookList"
	for sp in m.species_ids():
		var def := m.species(str(sp))
		var met := seen.has(str(sp))
		var row := UI.hbox(10)
		row.name = "Book%sRow" % str(sp).to_pascal_case()
		row.add_child(Glyph.new(str(sp), 60.0, not met))
		var col := UI.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UI.label(str(def["name"]) if met else "???", 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT))
		var text := ""
		if met:
			var wants: PackedStringArray = []
			for t in def["wants"]:
				wants.append(str(m.type_def(str(t))["name"]))
			text = "%s %s Shops at: %s. Waits up to %d s." % [str(def["entry"]), str(def["rule"]), ", ".join(wants), int(def["patience"])]
		else:
			text = "Not met yet. %s" % _first_night_text(m, str(sp))
		var l := UI.label(text, 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
		list.add_child(row)
	var scroll := UI.scroll(list)
	scroll.name = "BookScroll"
	scroll.custom_minimum_size = Vector2(0, minf(App.viewport_size().y * 0.55, 460.0))
	md.add(scroll)
	md.add_button("Close", "secondary", "ok")
	return md


static func _first_night_text(m: Mall, sp: String) -> String:
	for i in 12:
		if (m.night_def(i)["crowd"] as Dictionary).has(sp):
			return "First comes on Night %d." % (i + 1)
	return ""


static func results(m: Mall, r: Dictionary, paid: Dictionary, rush: Rush) -> KitModal:
	var won := bool(r["won"])
	var night := m.night_def(int(r["night"]))
	var md := KitModal.new("Night won!" if won else "Not quite tonight", false, 380.0)
	md.name = "ResultsModal"
	var sat := int(round(float(r["satisfaction"]) * 100.0))
	var target := int(round(float(r["target"]) * 100.0))
	var big := UI.label("%d%% satisfied" % sat, 30, Pal.MINT if won else Pal.AMBER, true)
	big.name = "ResultsSatisfaction"
	UI.fit(big, 16)
	md.add(big)
	md.add_text("%s needed %d%%. %s" % [str(night["name"]), target, "You beat it!" if won else "So close: here is why."], 15.0)
	# why: the numbers behind the score, worst first
	var why := UI.vbox(4)
	why.name = "ResultsWhy"
	var lines: Array = []
	lines.append(["heart", "%d served happily" % int(r["served"]), Pal.INK])
	if int(r["gave_up"]) > 0:
		var where := {}
		for c in rush.customers:
			if str(c["outcome"]) == "gave_up":
				where[str(c["shop"])] = int(where.get(str(c["shop"]), 0)) + 1
		var worst := ""
		for u in where:
			if worst.is_empty() or int(where[u]) > int(where[worst]):
				worst = str(u)
		var wname := str(m.type_def(str(rush.shops[worst]["def"]["type"]))["name"]) if not worst.is_empty() else "the door"
		lines.append(["storm", "%d gave up waiting (most at %s). More shops, upgrades or helpers cut queues." % [int(r["gave_up"]), wname], Pal.CORAL])
	if int(r["no_shop"]) > 0:
		var by := {}
		var reason := {}
		for c in rush.customers:
			if str(c["outcome"]) == "no_shop":
				by[str(c["species"])] = int(by.get(str(c["species"]), 0)) + 1
				if not reason.has(str(c["species"])):
					reason[str(c["species"])] = rush.why_nowhere(str(c["species"]))
		for sp in by:
			lines.append(["?", "%d %s found nowhere to shop. %s" % [int(by[sp]), (str(m.species(str(sp))["name"]) if int(by[sp]) == 1 else m.plural(str(sp))).to_lower(), str(reason[sp])], Pal.CORAL])
	if int(r["closing"]) > 0:
		lines.append(["storm", "%d were still waiting at closing time." % int(r["closing"]), Pal.AMBER])
	for ln in lines:
		var row := UI.hbox(8)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(22, 22)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind := str(ln[0])
		ic.draw.connect(func() -> void: MallArt.mood(ic, Vector2(11, 11), 8.0, kind))
		row.add_child(ic)
		var l := UI.label(str(ln[1]), 14, ln[2], false, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		why.add_child(row)
	md.add(why)
	# the money - only what was actually paid
	if bool(paid["banked"]):
		var money := "Rent %d%s + sales %d = %d cash." % [int(paid["rent"]), "" if won else " (half: target missed)", int(paid["sales"]), int(paid["total"])]
		var ml := UI.label(money, 15, Pal.AMBER, true)
		ml.name = "ResultsMoney"
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add(ml)
	for u in paid.get("unlocked", []):
		var ul := UI.label("New shop: %s! Find it in the tray." % str(m.type_def(str(u))["name"]), 15, Pal.MINT, true)
		ul.name = "ResultsUnlocked"
		ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add(ul)
	for sp in paid.get("met", []):
		var sl := UI.label("New in the Monster Book: the %s!" % str(m.species(str(sp))["name"]), 15, Pal.VIOLET_PALE, true)
		sl.name = "ResultsMet"
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		md.add(sl)
	md.add_button("Next night" if won else "Try again", "primary", "next", Callable(), "play")
	md.add_button("Home", "ghost", "home", Callable(), "home")
	return md


static func decor(m: Mall) -> KitModal:
	var md := KitModal.new("Decorations", true, 360.0)
	md.name = "DecorModal"
	md.add_text("Just for looks: the monsters like a mall with character. Each goes up once.", 15.0)
	for d in m.db["shops"]["decorations"]:
		var id := str(d["id"])
		var have := (m.s["decorations"] as Array).has(id)
		var b := UI.button("%s  -  %s" % [str(d["name"]), "up" if have else str(int(d["cost"]))], "secondary" if have else ("primary" if m.cash() >= int(d["cost"]) else "secondary"), "check" if have else "plus")
		b.name = "Decor%sButton" % id.to_pascal_case()
		md.add(b)
		b.pressed.connect(func() -> void: md.close("buy_" + id))
	md.add_button("Close", "ghost", "ok")
	return md
