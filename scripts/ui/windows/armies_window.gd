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
	box.add_child(Widgets.label("Chaque héros commande des compagnies ; sans héros, une compagnie ne bouge pas.", "MutedLabel"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", UITheme.SP_3)
	row.add_theme_constant_override("v_separation", UITheme.SP_3)
	box.add_child(row)
	var loose: Array = g.units.filter(func(u: Variant) -> bool: return g.ctrl(u.fac) == me and not u.has("hero"))
	for h: Variant in g.heroes:
		if h.fac != me:
			continue
		var col := _column(row, h.name, "à %s · PV %d/%d · %d/%d compagnies" % [g.provinces[h.prov].name, h.pv, g.max_pv(h), g.attached_to(h.id).size(), g.hero_cmd(h)])
		if g.attached_to(h.id).is_empty():
			col.add_child(Widgets.label("Aucune compagnie.", "MutedLabel"))
		for u: Variant in g.attached_to(h.id):
			col.add_child(_unit_row(_unit_text(u), Widgets.btn("Détacher", func() -> void: main.act("detach_company", [u.id]); main.refresh(), g.detach_reason(me, u.id), "Retire la compagnie du commandement de ce héros.", "FlatButton")))
	var col2 := _column(row, "Sans héros", Game.nb(loose.size(), "compagnie"))
	for u: Variant in loose:
		var line: String = "%s · %s%s" % [_unit_text(u), g.provinces[u.prov].name, " · garnison" if u.get("garrison", false) else ""]
		var b: Button = null
		if not u.get("garrison", false):
			for h: Variant in g.heroes_in(u.prov):
				if h.fac == me:
					b = Widgets.btn("→ %s" % h.name, func() -> void: main.act("assign_company", [u.id, h.id]); main.refresh(), g.assign_reason(me, u.id, h.id), "Rattacher la compagnie à ce héros.", "FlatButton")
					break
		col2.add_child(_unit_row(line, b))


func _unit_text(u: Dictionary) -> String:
	return "%s · Cohésion %d" % [GameData.UNITS[u.type].s, main.game.coh_of(u)]


func _unit_row(t: String, b: Button) -> Control:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", UITheme.SP_2)
	var l := Widgets.label(t, "BodyLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 150
	r.add_child(l)
	if b != null:
		r.add_child(b)
	return r


func _column(row: Container, title: String, sub: String) -> VBoxContainer:
	var col := Widgets.card(row)
	col.get_parent().custom_minimum_size = Vector2(280, 0)
	col.add_theme_constant_override("separation", UITheme.SP_1)
	col.add_child(Widgets.nowrap(Widgets.label(title, "HeadingLabel")))
	var s := Widgets.label(sub, "MutedLabel")
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = 240
	col.add_child(s)
	return col
