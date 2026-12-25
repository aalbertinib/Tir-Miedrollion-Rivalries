class_name BattleScreen
extends GameScreen
## Before the assault: your cards on the left, theirs on the right, who commands, the two
## forces and what the die can bring. arg: {prov, foe}. The seal throws the die.

var _in := {}          # company id -> true: engaged
var _hero := -1        # hero who declares, -1: none
var _detail := false   # the calculation is unfolded
var _zoom := 1.0       # scale of the cards, the same on both sides
var _share := Vector2.ONE   # width of each side, by its number of cards
var _lines := 1        # lines of cards: two in a large battle, who commands then stands beside them


func build() -> void:
	_in.clear()
	_hero = arg.get("hero", -1)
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
	if phone() or Platform.mobile():   # a tablet too: all in sight, no scroll
		_fill_phone(able, od)
		return
	_hang(me, Control.PRESET_TOP_LEFT)
	_hang(foe, Control.PRESET_TOP_RIGHT)
	var v := page(56.0, 24.0, UITheme.SP_2 if compact() else UITheme.SP_3)
	title_centred(v, "Bataille à %s" % g.provinces[p].name)
	if not compact():
		var under := Control.new()   # clear of the banners
		under.custom_minimum_size.y = 26.0
		v.add_child(under)
	_scale_cards(p, foe)
	var field := row(v, UITheme.SP_5)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_own_side(field, able)
	_foe_side(field, od)
	_forces(v, od)
	var why := g.battle_reason(me, p, foe)
	if why == "" and _in.is_empty():
		why = "Engagez au moins une carte."
	var cost := "Coût : 1 Action. Chaque compagnie engagée perd 1 Cohésion ; les autres ne risquent rien."
	var seal := WaxSeal.make("Donner l'assaut", _assault, "Lance le dé. Une bataille lancée ne s'annule pas.", why)
	seal.house = me
	var calc := CommandTile.make("info", "Calcul", func() -> void:
		_detail = not _detail
		fill(), main.explain.battle(od)).toggled_on(_detail)
	foot(v, [CommandTile.make("close", "Renoncer", main.windows.close, "Revient à la carte sans attaquer.\nRaccourci : Échap"), rule_tile("Bataille"), calc], seal, cost)


func _hang(f: String, where: Control.LayoutPreset) -> void:
	var b := HouseBanner.make(f, 84.0 if compact() else 104.0, 96.0 if compact() else 128.0)
	b.top_pad = 12.0 if compact() else 24.0
	b.say(main.game.house_name(f), main.explain.house(f) if main.game.players.has(f) else "")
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
	col.size_flags_stretch_ratio = _share.x
	var line_up := row(col, UITheme.SP_4)
	line_up.size_flags_horizontal = Control.SIZE_FILL
	var tray: VBoxContainer = null   # two lines of cards: hero and tiles in a column beside them
	if _lines > 1:
		tray = column(line_up, UITheme.SP_2)
	var mine := g.heroes_in(arg.prov).filter(func(h: Dictionary) -> bool: return h.fac == me)
	if _lines == 1 or mine.size() < 2 or root.get_viewport_rect().size.y >= 950.0:   # else the tiles need the room
		_figure(tray if tray else line_up, g.hero(_hero), false)
	var cards := CardRow.make(line_up, false, _lines)
	var ours := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == me)
	for u: Dictionary in ours:
		var id: int = u.id
		var c := UnitCard.of(g, u, _zoom)
		c.chosen = _in.has(id)
		c.dim = not c.chosen
		var ok := able.has(id)
		c.say(GameData.UNITS[u.type].n, "Attaque %d. Cohésion %d : %s\nClic : %s." % [c.attack, c.cohesion,
			"elle se dispersera après cette bataille." if c.cohesion <= 1 else "elle en perdra 1, ou plus en cas de défaite.", "la retirer" if c.chosen else "l'engager"])
		c.refuse("" if ok else ("Immobilisée : un héros doit d'abord la rejoindre." if u.get("stuck", false) else "Sans héros, elle n'attaque pas."))
		c.pressed.connect(func() -> void:
			if _in.has(id):
				_in.erase(id)
			else:
				_in[id] = true
			main.sfx.play("select")
			main.windows.refresh())
		cards.add_child(c)
	if mine.is_empty():
		if _lines == 1:
			text(col, "Cliquez sur une compagnie pour l'engager ou la retirer.", "MutedLabel")
		return
	var who: Container
	if tray:
		who = GridContainer.new()
		(who as GridContainer).columns = 2
		who.add_theme_constant_override("h_separation", UITheme.SP_2)
		tray.add_child(who)
	else:
		who = row(col, UITheme.SP_4)
	_commander(who, {})
	for h: Dictionary in mine:
		_commander(who, h)


## Tile that names who commands the assault ({}: nobody).
func _commander(parent: Node, h: Dictionary) -> void:
	var g := main.game
	var id: int = h.get("id", -1)
	var bonus: int = 0 if h.is_empty() else g.hero_bonus(main.acting_house, arg.prov, id, "a").b
	var t := CommandTile.make("close" if h.is_empty() else "helm", "Sans héros" if h.is_empty() else "%s\n+%d" % [_called(h), bonus], func() -> void:
		_hero = id
		main.windows.refresh(), "Attaque sans héros : aucun bonus, aucun risque pour eux." if h.is_empty() else "%s commande : +%d en Attaque. Il perd 1 point de vie si vous reculez." % [h.name, bonus],
		"" if h.is_empty() or bonus > 0 else "Sans compagnie, un héros n'apporte aucun bonus.")
	parent.add_child(t.toggled_on(_hero == id))


func _foe_side(parent: Node, od: Dictionary) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = _share.y
	var line_up := row(col, UITheme.SP_4)
	var cards := CardRow.make(line_up, true, _lines)
	var theirs := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == arg.foe)
	for u: Dictionary in theirs:
		var c := UnitCard.of(g, u, _zoom)
		c.mirrored = true
		c.focus_mode = Control.FOCUS_NONE
		c.mouse_default_cursor_shape = Control.CURSOR_ARROW
		c.say(GameData.UNITS[u.type].n, "Défense %d. Cohésion %d sur %d." % [c.defence, c.cohesion, UnitCard.PIPS])
		cards.add_child(c)
	var boss: Dictionary = g.hero_bonus(arg.foe, arg.prov, -2, "d").h
	_figure(line_up, boss, true)
	if _lines > 1:
		return   # the bonus is written under the figure
	var l := text(col, "%s défend avec +%d." % [boss.name, od.def_hero[2]] if not boss.is_empty() else "Aucun héros ne défend.", "MutedLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Short name in a large battle: the cards need the width.
func _called(h: Dictionary) -> String:
	return HeroFigure.short_name(main.game, h) if _lines > 1 else h.name


func _figure(parent: Node, h: Dictionary, theirs: bool) -> void:
	if h.is_empty():
		return
	var px := 106.0 if compact() else clampf(_tall() - 26.0, 130.0, 200.0)
	var col := column(parent, 0)
	col.size_flags_vertical = Control.SIZE_SHRINK_END if _lines == 1 else Control.SIZE_SHRINK_BEGIN
	col.custom_minimum_size.x = px * 0.8
	var m := Mark.figure(Look.hero_tex(h), px, "%s\nCombativité %d, %d points de vie." % [h.name, main.game.comb(h), h.pv], theirs)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(m)
	line(col, _called(h), "NameLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if theirs and _lines > 1:
		line(col, "+%d" % main.game.hero_bonus(arg.foe, arg.prov, -2, "d").b, "StrongLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Height left for the cards of both sides, between the banners and what lies under yours.
func _tall() -> float:
	return root.get_viewport_rect().size.y - 724.0


## Shares the width between the two sides, and shrinks the cards so that all lie side by side;
## on two lines when one would make them too small.
func _scale_cards(p: int, foe: String) -> void:
	var g := main.game
	var me := main.acting_house
	var n := Vector2.ZERO
	for u: Dictionary in g.units_in(p):
		n += Vector2(float(g.ctrl(u.fac) == me), float(g.ctrl(u.fac) == foe))
	var stand := Vector2(float(_hero >= 0), float(not g.hero_bonus(foe, p, -2, "d").h.is_empty())) * 190.0
	var room := root.get_viewport_rect().size.x - 112.0 - UITheme.SP_5 - stand.x - stand.y
	var least := 0.7 if compact() else 0.8
	_zoom = clampf(minf(room / (n.x + n.y) / (UnitCard.FULL.x + CardRow.GAP), _tall() / UnitCard.FULL.y), least, 0.7 if compact() else 1.15)
	_lines = 1
	if (n.x + n.y) * (UnitCard.FULL.x * least + CardRow.GAP) > room:
		_lines = 2
		n = (n / 2.0).ceil()
		stand = Vector2(215.0, 150.0 if stand.y > 0.0 else 0.0)
		room = root.get_viewport_rect().size.x - 112.0 - UITheme.SP_5 - stand.x - stand.y
		var high := (root.get_viewport_rect().size.y - (450.0 if compact() else 560.0) - CardRow.LINE_GAP) / 2.0
		_zoom = clampf(minf((room / (n.x + n.y) - CardRow.GAP) / UnitCard.FULL.x, high / UnitCard.FULL.y), 0.46, 1.0)
	_share = (n * (UnitCard.FULL.x * _zoom + CardRow.GAP) + stand).max(Vector2(420, 420))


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
	out.face = 34.0
	out.gap = 3.0
	out.show_odds(od if not _in.is_empty() else {})
	out.tooltip_text = "Un dé de 1 à 10\nIl s'ajoute à l'écart entre l'Attaque et la Défense. Rouge : vous reculez. Doré : statu quo. Vert : vous gagnez."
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


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The chances in the middle, a side each way; companies all alike are one card « ×3 ».
func _fill_phone(able: Array, od: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var foe: String = arg.foe
	root.add_child(Arena.make(me, foe))
	var v := phone_page("Bataille à %s" % g.provinces[arg.prov].name, LOW_SEAL)
	var field := row(v, UITheme.SP_4)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := column(field, UITheme.SP_3)
	var mid := column(field, 0)
	var right := column(field, UITheme.SP_3)
	for c: VBoxContainer in [left, mid, right]:
		c.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phone_boss(left)
	var ours := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == me)
	var theirs := g.units_in(arg.prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == foe)
	var here := _alike(ours, able)
	var there := _alike(theirs, [])
	var sides := 0.5 if tight() else PHONE_SIDES
	var share := clampf(sides * here.size() / maxf(here.size() + there.size(), 1.0), sides - 0.42, 0.42)
	_phone_cards(left, here, able, false, share)
	_phone_foe(right, od)
	_phone_cards(right, there, [], true, sides - share)
	var win: int = od.win if not _in.is_empty() else 0
	line(mid, "%d %%" % (win * 10), "GameLabel", UITheme.SUCCESS if win >= 5 else UITheme.GOLD_HI if win >= 3 else UITheme.DANGER).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line(mid, "de victoire", "StrongLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var force := row(mid, UITheme.SP_2, BoxContainer.ALIGNMENT_CENTER)
	line(force, str(od.A) if not _in.is_empty() else "0", "HeadingLabel")
	force.add_child(Mark.sign("attack", 22.0, "", UITheme.GOLD))
	line(force, "contre", "MutedLabel")
	line(force, str(od.Df), "HeadingLabel")
	force.add_child(Mark.sign("defense", 22.0, "", UITheme.PRESTIGE))
	var out := OutcomeDice.new()
	out.face = 28.0 if tight() else 34.0
	out.gap = 3.0
	out.show_odds(od if not _in.is_empty() else {})
	out.tooltip_text = "Un dé de 1 à 10\nIl s'ajoute à l'écart entre l'Attaque et la Défense. Rouge : vous reculez. Doré : statu quo. Vert : vous gagnez."
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var air := Control.new()
	air.custom_minimum_size.y = 14.0
	mid.add_child(air)
	mid.add_child(out)
	var why := g.battle_reason(me, arg.prov, foe)
	if why == "" and _in.is_empty():
		why = "Engagez au moins une carte."
	phone_tile("info", "Calcul", func() -> void: main.ask.show("info", "Le calcul", main.explain.battle(od), [Order.make("check", "Fermer", "", Callable())]), "Détaille l'Attaque et la Défense.")
	phone_rule("Bataille")
	line(_foot, "Coût : 1 Action, et 1 Cohésion par compagnie engagée.", "MutedLabel")
	phone_seal(WaxSeal.make("Donner l'assaut", _assault, "Lance le dé. Une bataille lancée ne s'annule pas.", why))


## Who commands your side; a touch passes to the next one.
func _phone_boss(parent: Node) -> void:
	var g := main.game
	var me := main.acting_house
	var ids: Array[int] = [-1]
	for h: Dictionary in g.heroes_in(arg.prov):
		if h.fac == me and g.hero_bonus(me, arg.prov, h.id, "a").b > 0:
			ids.append(h.id)
	var r := row(parent, UITheme.SP_3)
	r.add_child(Mark.of_house(me, 46.0, g.fname(me)))
	var h := g.hero(_hero)
	if not h.is_empty():
		r.add_child(Mark.figure(Look.hero_tex(h), 78.0, h.name))
	var words := "%s +%d" % [HeroFigure.short_name(g, h), g.hero_bonus(me, arg.prov, _hero, "a").b] if not h.is_empty() else "Sans héros"
	if ids.size() < 2:
		line(r, words, "NameLabel")
		return
	var b := Widgets.btn(words, func() -> void:
		_hero = ids[(ids.find(_hero) + 1) % ids.size()]
		main.sfx.play("select")
		main.windows.refresh(), "", "Qui commande\nTouchez pour changer. Le héros qui commande perd 1 point de vie si vous reculez.", "ChipButton")
	b.icon = Icons.tex("swap", 20, Color.WHITE)
	b.custom_minimum_size.y = 46.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)


func _phone_foe(parent: Node, od: Dictionary) -> void:
	var g := main.game
	var boss: Dictionary = g.hero_bonus(arg.foe, arg.prov, -2, "d").h
	var r := row(parent, UITheme.SP_3, BoxContainer.ALIGNMENT_END)
	var who := column(r, 0)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line(who, g.fname(arg.foe), "NameLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line(who, "%s +%d" % [HeroFigure.short_name(g, boss), od.def_hero[2]] if not boss.is_empty() else "Sans héros", "MutedLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not boss.is_empty():
		r.add_child(Mark.figure(Look.hero_tex(boss), 78.0, boss.name, true))
	r.add_child(Mark.of_house(arg.foe, 46.0, g.fname(arg.foe)))



## Width of both sides, of the screen; the one with more cards takes from the other.
const PHONE_SIDES := 0.61


## Cards of a side, one per kind of company in the same state; a touch moves one company in or out.
## What makes companies alike -> [companies].
func _alike(units: Array, able: Array) -> Dictionary:
	var g := main.game
	var groups := {}
	for u: Dictionary in units:
		var key := "%s/%s/%d/%d/%d/%s/%s" % [u.fac, u.type, g.coh_of(u), g.stat_of(u, "a"), g.stat_of(u, "d"), _in.has(u.id), able.has(u.id)]
		groups.get_or_add(key, []).append(u)
	return groups


## Cards a line and their scale: one line or two, whichever shows them larger.
func _phone_grid(n: int, share: float) -> Vector2:
	var view := root.get_viewport_rect().size
	var best := Vector2(1, 0)
	for lines: int in [1, 2]:
		var per := ceili(maxf(n, 1.0) / lines)
		var high: float = (view.y - HEAD - LOW_SEAL - 104.0) / lines - 18.0 * (lines - 1)
		var k := minf((view.x * share / per - 8.0) / UnitCard.FULL.x, high / UnitCard.FULL.y)
		if k > best.y + 0.02:
			best = Vector2(per, k)
	return Vector2(best.x, clampf(best.y, 0.36, 0.92 if phone() else 1.2))


func _phone_cards(parent: Node, groups: Dictionary, able: Array, theirs: bool, share: float) -> void:
	var g := main.game
	var fit := _phone_grid(groups.size(), share)
	var k := fit.y
	var grid := GridContainer.new()
	grid.columns = int(fit.x)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_END if theirs else Control.SIZE_SHRINK_BEGIN
	parent.add_child(grid)
	var under := Control.new()   # the count hangs below the card
	under.custom_minimum_size.y = 6.0
	parent.add_child(under)
	for list: Array in groups.values():
		var u: Dictionary = list[0]
		var id: int = u.id
		var c := UnitCard.of(g, u, k)
		c.times = list.size()
		grid.add_child(c)
		if theirs:
			c.mirrored = true
			c.focus_mode = Control.FOCUS_NONE
			continue
		c.chosen = _in.has(id)
		c.dim = not c.chosen
		c.say(GameData.UNITS[u.type].n, "Attaque %d, Cohésion %d.\nTouchez : %s." % [c.attack, c.cohesion, "en retirer une" if c.chosen else "en engager une"])
		c.refuse("" if able.has(id) else ("Immobilisée : un héros doit d'abord la rejoindre." if u.get("stuck", false) else "Sans héros, elle n'attaque pas."))
		c.pressed.connect(func() -> void:
			if _in.has(id):
				_in.erase(id)
			else:
				_in[id] = true
			main.sfx.play("select")
			main.windows.refresh())
