class_name FoeCards
extends VBoxContainer
## Right of the map: the companies that are not yours in the place chosen, by house, and
## the forces face to face when you can fight there.

var main: Main


func _init(m: Main) -> void:
	main = m
	add_theme_constant_override("separation", UITheme.SP_1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func fill() -> void:
	main.clear_children(self)
	visible = false
	var g := main.game
	if main.sel_prov < 0 or (main.sel_kind == "hero" and not main.hud.stage.shows()):
		return
	var by := {}
	for u: Dictionary in g.units_in(main.sel_prov):
		if g.ctrl(u.fac) != main.acting_house:
			if not by.has(u.fac):
				by[u.fac] = []
			by[u.fac].append(u)
	visible = not by.is_empty()
	var zoom := 0.6 if main.hud.small or by.size() > 1 else 0.86
	var crowd := by.size() > (1 if main.hud.phone else 2)   # kept clear of the seal: the orders tell the odds
	if crowd:
		zoom = 0.36 if main.hud.phone else 0.42 if main.hud.small else 0.5
	elif main.hud.phone:
		zoom = 0.5
	for f: String in by:
		var foe: bool = g.players.has(f) or f == "routiers"
		_word(("Ennemis : " if foe and not g.at_truce(main.acting_house, f) else "") + g.fname(f), "NameLabel")
		var row := GameScreen.row(self, 8, BoxContainer.ALIGNMENT_END)
		var units: Array = by[f]
		if units.size() > 4:
			row.add_theme_constant_override("separation", int(-60.0 * zoom))
		for u: Dictionary in units:
			var c := UnitCard.of(g, u, zoom)
			c.mirrored = true
			c.focus_mode = Control.FOCUS_NONE
			c.mouse_default_cursor_shape = Control.CURSOR_ARROW
			row.add_child(c)
	for t: String in g.battle_targets(main.acting_house, main.sel_prov) if not crowd else []:
		var od := g.battle_odds(main.acting_house, main.sel_prov, main.sel_here(), t, -1)
		var with: String = od.def_hero[0]
		var l := _word("Attaque %d, Défense %d%s" % [od.A, od.Df, " avec %s" % with if with != "" and od.def_hero[2] > 0 else ""], "StrongLabel")
		l.tooltip_text = "Forces en présence\n" + main.explain.battle(od)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	for h: Dictionary in g.heroes_in(main.sel_prov):
		if h.fac != main.acting_house:
			visible = true
			var l := _word(h.name if g.fname(h.fac) in h.name else "%s, %s" % [h.name, g.fname(h.fac)], "BodyLabel")
			l.tooltip_text = "%s\n%s de %s. Combativité %d, %d points de vie sur %d." % [h.name, GameData.HERO_TYPES[h.type].n, g.fname(h.fac), g.comb(h), h.pv, g.max_pv(h)]
			l.mouse_filter = Control.MOUSE_FILTER_STOP


func _word(t: String, variation: String) -> Label:
	var l := GameScreen.line(self, t, variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	l.add_theme_stylebox_override("normal", UITheme.box(UITheme.PLATE, 6, Vector4(10, 2, 10, 2)))
	return l
