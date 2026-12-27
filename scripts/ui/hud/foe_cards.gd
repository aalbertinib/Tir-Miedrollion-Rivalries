class_name FoeCards
extends VBoxContainer
## Right of the map: the companies that are not yours in the place chosen, by house, and
## the forces face to face when you can fight there.

var main: Main
var _level := 0   # 1: the foreign heroes on one line; 2: smaller cards too; 3: the houses' names only (no room down to the corner)


func _init(m: Main) -> void:
	main = m
	add_theme_constant_override("separation", UITheme.SP_1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func fill() -> void:
	_level = 0
	_build()


## Too tall for the room down to the corner: a tighter layout; false once at the tightest.
func tighten() -> bool:
	if _level >= 3:
		return false
	_level += 1
	_build()
	return true


func _build() -> void:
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
	if _level >= 2:
		zoom *= 0.75
	for f: String in by:
		var foe: bool = g.players.has(f) or f == "routiers"
		_word(tr("Ennemis : %s") % g.fname(f) if foe and not g.at_truce(main.acting_house, f) else g.fname(f), "NameLabel")
		if _level >= 3:
			continue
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
		var l := _word(tr("Attaque %d, Défense %d%s") % [od.A, od.Df, " avec %s" % with if with != "" and od.def_hero[2] > 0 else ""], "StrongLabel")
		main.explain.battle_brief(od, tr("Forces en présence")).hang(l)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	var others: Array = g.heroes_in(main.sel_prov).filter(func(h: Dictionary) -> bool: return h.fac != main.acting_house)
	if not others.is_empty():
		visible = true
	if _level >= 1 and others.size() > 1:
		var l := _word(tr("%d héros étrangers") % others.size(), "BodyLabel")
		l.tooltip_text = "\n".join(others.map(func(h: Dictionary) -> String: return "%s (%s de %s)" % [h.name, tr(GameData.HERO_TYPES[h.type].n), g.fname(h.fac)]))
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		return
	for h: Dictionary in others:
		var l := _word(h.name if g.fname(h.fac) in h.name else "%s, %s" % [h.name, g.fname(h.fac)], "BodyLabel")
		l.tooltip_text = tr("%s\n%s de %s. Combativité %d, %s sur %d.") % [h.name, tr(GameData.HERO_TYPES[h.type].n), g.fname(h.fac), g.comb(h), Game.pv(h.pv), g.max_pv(h)]
		l.mouse_filter = Control.MOUSE_FILTER_STOP


func _word(t: String, variation: String) -> Label:
	var l := GameScreen.line(self, t, variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	l.add_theme_stylebox_override("normal", UITheme.box(UITheme.PLATE, 6, Vector4(10, 2, 10, 2)))
	return l
