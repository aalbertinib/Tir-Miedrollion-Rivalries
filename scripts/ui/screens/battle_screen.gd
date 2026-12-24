class_name BattleScreen
extends GameScreen
## Before the assault: your cards on the left, theirs on the right, who commands, the two
## forces and what the die can bring. arg: {prov, foe}. The seal throws the die.

var _in := {}          # company id -> true: engaged
var _hero := -1        # hero who declares, -1: none
var _detail := false   # the calculation is unfolded


func build() -> void:
	_in.clear()
	_hero = -1
	_detail = false
	var here := main.sel_here()
	for u: Dictionary in _able():
		if here.is_empty() or here.has(u.id):
			_in[u.id] = true
	if _in.is_empty():
		for u: Dictionary in _able():
			_in[u.id] = true


## Companies of yours that may attack there.
func _able() -> Array:
	return main.game.attackers(main.acting_house, arg.prov, [])


func fill() -> void:
	var g := main.game
	var me := main.acting_house
	var p: int = arg.prov
	var foe: String = arg.foe
	if not g.battle_targets(me, p).has(foe):
		main.windows.close.call_deferred()
		return
	wipe()
	var able := _able().map(func(u: Dictionary) -> int: return u.id)
	for id: int in _in.keys():
		if not able.has(id):
			_in.erase(id)
	var od := g.battle_odds(me, p, _in.keys(), foe, _hero)
	_hang(me, Control.PRESET_TOP_LEFT)
	_hang(foe, Control.PRESET_TOP_RIGHT)
	var v := page(56.0, 24.0, UITheme.SP_2 if compact() else UITheme.SP_3)
	title_centred(v, "Bataille à %s" % g.provinces[p].name)
	var field := row(v, UITheme.SP_5)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_own_side(field, able)
	_foe_side(field, od)
	_forces(v, od)
	var why := g.battle_reason(me, p, foe)
	if why == "" and _in.is_empty():
		why = "Engagez au moins une carte."
	var seal := WaxSeal.make("Donner l'assaut", _assault, "Lance le dé : la bataille ne se reprend pas.", why)
	seal.house = me
	var calc := CommandTile.make("info", "Calcul", func() -> void:
		_detail = not _detail
		fill(), main.explain.battle(od)).toggled_on(_detail)
	foot(v, [CommandTile.make("close", "Retenir", main.windows.close, "Renonce à attaquer. Rien n'est joué.\nRaccourci : Échap"), rule_tile("Bataille"), calc], seal,
		"1 Action. Chaque compagnie engagée perd 1 Cohésion ; celles qui restent hors de la bataille ne risquent rien.")


func _hang(f: String, where: Control.LayoutPreset) -> void:
	var b := HouseBanner.make(f, 84.0 if compact() else 104.0, 96.0 if compact() else 146.0)
	b.top_pad = 12.0 if compact() else 24.0
	b.say("Maison %s" % main.game.fname(f), main.explain.house(f) if main.game.players.has(f) else "")
	b.focus_mode = Control.FOCUS_NONE
	root.add_child(b)
	b.set_anchors_and_offsets_preset(where)
	b.position.x += 60.0 if where == Control.PRESET_TOP_LEFT else -60.0


# --- The two sides ---------------------------------------------------------------------------

func _own_side(parent: Node, able: Array) -> void:
	var g := main.game
	var me := main.acting_house
	var col := column(parent, UITheme.SP_3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.alignment = BoxContainer.ALIGNMENT_END
	var line_up := row(col, UITheme.SP_4)
	line_up.size_flags_horizontal = Control.SIZE_FILL
	_figure(line_up, g.hero(_hero), false)
	var cards := CardRow.make(line_up)
	var ours := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == me)
	for u: Dictionary in ours:
		var id: int = u.id
		var c := UnitCard.of(g, u, minf(_zoom(ours.size()), maxf(0.7, _own_tall() / UnitCard.FULL.y)))
		c.chosen = _in.has(id)
		c.dim = not c.chosen
		var ok := able.has(id)
		c.say(GameData.UNITS[u.type].n, "Attaque %d. Cohésion %d : %s\nClic : %s." % [GameData.UNITS[u.type].a, c.cohesion,
			"elle se dispersera après ce combat." if c.cohesion <= 1 else "elle en perdra 1, davantage si vous reculez.", "la garder hors de la bataille" if c.chosen else "l'engager"])
		c.refuse("" if ok else ("Immobilisée : un héros doit d'abord la rejoindre." if u.get("stuck", false) else "Sans héros, elle n'attaque pas."))
		c.pressed.connect(func() -> void:
			if _in.has(id):
				_in.erase(id)
			else:
				_in[id] = true
			main.sfx.play("select")
			main.windows.refresh())
		cards.add_child(c)
	var mine := g.heroes_in(arg.prov).filter(func(h: Dictionary) -> bool: return h.fac == me)
	if mine.is_empty():
		text(col, "Cliquez une carte pour l'engager ou la garder hors de la bataille.", "MutedLabel")
		return
	if not compact():
		text(col, "Cliquez une carte pour l'engager ou la retirer. Un héros qui commande ajoute sa force, mais perd 1 point de vie si vous reculez.", "MutedLabel")
	var who := row(col, UITheme.SP_4)
	_commander(who, {})
	for h: Dictionary in mine:
		_commander(who, h)


## Tile that names who commands the assault ({}: nobody).
func _commander(parent: Node, h: Dictionary) -> void:
	var g := main.game
	var id: int = h.get("id", -1)
	var bonus: int = 0 if h.is_empty() else g.hero_bonus(main.acting_house, arg.prov, id, "a").b
	var t := CommandTile.make("close" if h.is_empty() else "helm", "Sans héros" if h.is_empty() else "%s\n+%d" % [h.name, bonus], func() -> void:
		_hero = id
		main.windows.refresh(), "Aucun de vos héros ne s'expose." if h.is_empty() else "%s commande : +%d en attaque. Il perd 1 point de vie si vous reculez." % [h.name, bonus],
		"" if h.is_empty() or bonus > 0 else "Sans compagnie, un héros n'apporte rien en bataille.")
	parent.add_child(t.toggled_on(_hero == id))


func _foe_side(parent: Node, od: Dictionary) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.alignment = BoxContainer.ALIGNMENT_END
	var line_up := row(col, UITheme.SP_4)
	var cards := CardRow.make(line_up, true)
	var theirs := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == arg.foe)
	for u: Dictionary in theirs:
		var c := UnitCard.of(g, u, _zoom(theirs.size()))
		c.mirrored = true
		c.focus_mode = Control.FOCUS_NONE
		c.mouse_default_cursor_shape = Control.CURSOR_ARROW
		c.say(GameData.UNITS[u.type].n, "Défense %d. Cohésion %d sur %d." % [GameData.UNITS[u.type].d, c.cohesion, UnitCard.PIPS])
		cards.add_child(c)
	var boss: Dictionary = g.hero_bonus(arg.foe, arg.prov, -2, "d").h
	_figure(line_up, boss, true)
	var l := text(col, "%s défend avec +%d." % [boss.name, od.def_hero[2]] if not boss.is_empty() else "Aucun héros ne commande en face.", "MutedLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _figure(parent: Node, h: Dictionary, theirs: bool) -> void:
	if h.is_empty():
		return
	var px := 106.0 if compact() else (220.0 if theirs else clampf(_own_tall() - 26.0, 120.0, 220.0))
	var col := column(parent, 0)
	col.size_flags_vertical = Control.SIZE_SHRINK_END
	col.custom_minimum_size.x = px * 0.8
	var m := Mark.figure(Look.hero_tex(h), px, "%s\nCombativité %d, %d points de vie." % [h.name, main.game.comb(h), h.pv], theirs)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(m)
	line(col, h.name, "NameLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Height left for your cards between the banner and the lines under them (150 px in a 900 px window).
func _own_tall() -> float:
	return root.get_viewport_rect().size.y - 750.0


## Cards shrink so that n of them stay side by side.
func _zoom(n: int) -> float:
	var room := root.get_viewport_rect().size.x / 2.0 - (190.0 if compact() else 300.0)
	return clampf(room / n / (UnitCard.FULL.x + CardRow.GAP), 0.7 if compact() else 0.8, 0.7 if compact() else 1.0)


# --- Forces and outcomes ---------------------------------------------------------------------

func _forces(parent: Node, od: Dictionary) -> void:
	var h := row(parent, UITheme.SP_4, BoxContainer.ALIGNMENT_CENTER)
	h.tooltip_text = "Le calcul\n" + main.explain.battle(od)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(Mark.sign("attack", 40.0, "", UITheme.GOLD))
	line(h, str(od.A) if not _in.is_empty() else "0", "GameLabel")
	line(h, "contre", "MutedLabel")
	line(h, str(od.Df), "GameLabel")
	h.add_child(Mark.sign("defense", 40.0, "", UITheme.PRESTIGE))
	var out := OutcomeDice.new()
	out.show_odds(od if not _in.is_empty() else {})
	out.tooltip_text = "Un dé de 1 à 10\nIl s'ajoute à l'écart des forces. Rouge : vous reculez. Doré : personne ne cède. Vert : vous gagnez."
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(out)
	if _detail:
		var box := Vellum.make(760.0, 16.0)
		box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		text(box.col, main.explain.battle(od), "MutedLabel")
		parent.add_child(box)


func _assault() -> void:
	var ids := _in.keys()
	var hid := _hero
	main.windows.close()
	main.orders.do_attack(arg.prov, ids, arg.foe, hid)
