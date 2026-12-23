class_name ArmiesWindow
extends RefCounted
## « Armées » centre window: one column per hero with the companies under their command,
## then one column for the companies without a hero.

var main: Main
var box: VBoxContainer


func _init(m: Main) -> void:
	main = m


func fill() -> void:
	main.clear_children(box)
	var g: Game = main.game
	var me: String = main.acting_house
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UITheme.SP_3)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 260)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(row)
	box.add_child(Widgets.label("Chaque héros commande des compagnies ; sans héros, une compagnie ne bouge pas.", "MutedLabel"))
	box.add_child(sc)
	var loose: Array = []
	for u: Variant in g.units:
		if g.ctrl(u.fac) == me and not u.has("hero"):
			loose.append(u)
	for h: Variant in g.heroes:
		if h.fac != me:
			continue
		var col := _column(row, "%s · %s" % [h.name, g.provinces[h.prov].name], "PV %d/%d · %d/%d compagnies" % [h.pv, g.max_pv(h), g.attached_to(h.id).size(), g.hero_cmd(h)])
		for u: Variant in g.attached_to(h.id):
			var b := Widgets.btn("%s · %s · détacher" % [_unit_text(u), g.provinces[u.prov].name], func() -> void: main.act("detach_company", [u.id]); main.refresh(), g.detach_reason(me, u.id), "Retire la compagnie du commandement de ce héros.", "FlatButton")
			col.add_child(b)
	var col2 := _column(row, "Sans héros", "%d compagnies" % loose.size())
	for u: Variant in loose:
		var line: String = _unit_text(u) + " · " + g.provinces[u.prov].name + (" · garnison" if u.get("garrison", false) else "")
		col2.add_child(Widgets.label(line, "BodyLabel"))
		if u.get("garrison", false):
			continue
		for h: Variant in g.heroes_in(u.prov):
			if h.fac == me:
				col2.add_child(Widgets.btn("→ %s" % h.name, func() -> void: main.act("assign_company", [u.id, h.id]); main.refresh(), g.assign_reason(me, u.id, h.id), "Rattacher la compagnie à ce héros.", "FlatButton"))
				break


func _unit_text(u: Dictionary) -> String:
	return "%s (Cohésion %d)" % [GameData.UNITS[u.type].s, main.game.coh_of(u)]


func _column(row: HBoxContainer, title: String, sub: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(220, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UITheme.SP_1)
	card.add_child(col)
	row.add_child(card)
	col.add_child(Widgets.label(title, "HeadingLabel"))
	col.add_child(Widgets.label(sub, "MutedLabel"))
	return col
