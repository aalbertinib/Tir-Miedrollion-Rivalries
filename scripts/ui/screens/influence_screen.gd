class_name InfluenceScreen
extends GameScreen
## The favours of the realm: one ladder of ten tiers per neutral house and the Curie,
## what each threshold brings, and what your heroes can offer now.

## [tier, name, gain]. The Curie has its own: it cannot be integrated.
const STEPS := [[10, "Intégration", "Ses provinces à vous"], [5, "Alliance", "+3 Prestige, troupes"], [3, "Compagnie", "Offerte, à vous"]]
const CURIE_STEPS := [[10, "Alliance sacrée", "Troupes à vos ordres"], [5, "Dhuirs", "À acheter, 5 à 9"], [3, "Passage", "Marches libres"]]
const TIP := "Palier 3 : une compagnie offerte. Palier 5 : alliance, 3 Prestige. Palier 10 : ses provinces sont à vous."
const CURIE_TIP := "Palier 3 : droit de passage. Paliers 5 à 9 : un Dhuir de la Curie par action, contre des Richesses. Palier 10 : alliance sacrée, ses troupes sont à vos ordres.\nLa Curie ne peut pas être intégrée : Demetras reste indépendante."


## What the tiers bring with house f, for a bubble.
static func tip_of(f: String) -> String:
	return CURIE_TIP if f == "curie" else TIP


## Neutral houses, then the Curie, which stands apart.
func _houses() -> Array:
	var out: Array = main.game.alive.keys().filter(func(f: String) -> bool: return f != "curie")
	out.append("curie")
	return out


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var g := main.game
	var v := page(56.0, 24.0, UITheme.SP_3)
	title(v, "Influence", "Gagnez des paliers auprès des maisons neutres. Au palier 10, leurs provinces sont à vous. La Curie, elle, reste indépendante.")
	var sheet := Vellum.make(0.0, 22.0)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sheet)
	var body := row(sheet.col, UITheme.SP_5)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ladders: Array[FavourLadder] = []
	var marks := _legend(body, "Les paliers\n" + TIP)
	for f: String in _houses():
		if f == "curie":
			body.add_child(VSeparator.new())
		ladders.append(_ladder(body, f))
	var curie: FavourLadder = ladders.pop_back()
	var curie_marks := _legend(body, "Les paliers de la Curie\n" + CURIE_TIP)
	marks.draw.connect(_draw_marks.bind(marks, ladders, STEPS))   # a screen laid out again may still draw the old one
	curie_marks.draw.connect(_draw_marks.bind(curie_marks, [curie] as Array[FavourLadder], CURIE_STEPS))
	ladders[0].resized.connect(marks.queue_redraw)
	curie.resized.connect(curie_marks.queue_redraw)
	rule(sheet.col)
	_offers(sheet.col)
	var f_row := row(v, UITheme.SP_4)
	f_row.add_child(back())
	f_row.add_child(CommandTile.make("letter", "Diplomatie", main.windows.open.bind("embassy"), "Trêves, alliances et échanges avec les maisons rivales."))
	f_row.add_child(rule_tile("Influence", "palier"))
	spring(f_row)
	var purse: int = g.players[main.acting_house].r
	f_row.add_child(Mark.coin(str(purse), 46.0, "Vos Richesses\nGagner de l'Influence coûte %d Richesses." % GameData.HERO_INFL_COST))


## Names of the thresholds, level with the ladders (drawn: they follow the ladders' height).
func _legend(parent: Node, tip: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = 150.0 if compact() else 210.0
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = tip
	parent.add_child(c)
	return c


func _draw_marks(marks: Control, ladders: Array[FavourLadder], steps: Array) -> void:
	if ladders.is_empty() or not is_instance_valid(ladders[0]):
		return
	var l := ladders[0]
	var top := l.global_position.y - marks.global_position.y
	var step := l.size.y / FavourLadder.TIERS
	var before := l.global_position.x < marks.global_position.x   # names on the right of their ladder
	var from := l.global_position.x + l.size.x - marks.global_position.x if before else 0.0
	var wide := marks.size.x if before else (ladders[-1].global_position.x + ladders[-1].size.x - marks.global_position.x)
	for s: Array in steps:
		var y: float = top + l.size.y - step * (s[0] - 1)
		marks.draw_line(Vector2(from, y), Vector2(wide, y), Color(UITheme.INK, 0.55), 2.0)
		Paint.text(marks, Vector2(0, y - 46.0), s[1], UITheme.title_font, UITheme.FS_VALUE if not compact() else UITheme.FS_NOTE, UITheme.INK)
		Paint.text(marks, Vector2(0, y - 22.0), s[2], UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT)


func _ladder(parent: Node, f: String) -> FavourLadder:
	var g := main.game
	var me := main.acting_house
	var up: bool = g.alive[f]
	var ally: String = g.allies.get(f, "")
	var col := column(parent, UITheme.SP_1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := line(col, g.fname(f), "NameLabel")
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if compact():
		name.add_theme_font_size_override("font_size", UITheme.FS_NOTE)
	var l := FavourLadder.new()
	l.house = f
	l.me = me
	l.fallen = not up
	l.custom_minimum_size = Vector2(60, 200)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lines: Array[String] = [g.fname(f)]
	for pid: String in g.order:
		l.tiers[pid] = g.players[pid].inf.get(f, 0)
		if l.tiers[pid] > 0:
			lines.append("%s : palier %d sur 10." % ["Vous" if pid == me else g.fname(pid), l.tiers[pid]])
	if lines.size() == 1:
		lines.append("Aucune maison n'y a d'Influence.")
	if ally != "":
		lines.append("Alliée de %s." % ("vous" if ally == me else g.fname(ally)))
	var hid := g.influence_hero(me, f) if up else -1
	if hid >= 0 and g.influence_reason(me, f, hid) == "":
		l.next = mini(l.tiers[me] + maxi(1, g.hero_infl_steps(g.hero(hid), f)), 10)
	lines.append("Clic : voir sa capitale sur la carte.")
	if not up:
		var by: String = g.fallen.get(f, "")
		lines = [g.fname(f), "Sa capitale est tombée%s." % (", prise par %s" % g.fname(by) if by != "" else "")]
	l.tooltip_text = "\n".join(lines)
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var down := [Vector2.INF]
	l.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				down[0] = mb.position
			elif down[0].distance_to(mb.position) < 12.0:
				main.windows.close.call_deferred()
				main.select_province.call_deferred(g.capital_of(f), true))
	col.add_child(l)
	var under := "tombée" if not up else ("votre alliée" if ally == me else ("alliée de %s" % g.fname(ally) if ally != "" else "libre"))
	line(col, under, "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# --- What can be done now --------------------------------------------------------------------

## What house f offers now: {what: order of Game, args, cost: in Richesses, why: refusal, steps}.
func _offers_of(f: String) -> Array[Dictionary]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Dictionary] = []
	if not g.alive[f]:
		return out
	var hid := g.influence_hero(me, f)
	if hid >= 0:
		out.append({"what": "influence", "args": [f, hid], "cost": GameData.HERO_INFL_COST, "why": g.influence_reason(me, f, hid), "steps": maxi(1, g.hero_infl_steps(g.hero(hid), f))})
	if g.allies.get(f, "") == me and g.kind(f) == "neutral":
		out.append({"what": "levy", "args": [f], "cost": g.infl_cost(me, f), "why": g.levy_reason(me, f)})
	if f == "curie" and g.players[me].inf[f] >= 5:
		out.append({"what": "curie_dhuir", "args": [], "cost": 3 * g.infl_cost(me, "curie"), "why": g.curie_reason(me)})
	return out


func _offers(parent: Node) -> void:
	var g := main.game
	var me := main.acting_house
	var list := flow(parent, UITheme.SP_5)
	for f: String in _houses():
		for o in _offers_of(f):
			if o.what != "influence":
				var tip := "%s recrute pour vous un Clan Dhuir dans sa capitale." % g.fname(f) if o.what == "levy" else "Un Dhuir de la Curie rejoint votre capitale."
				var box_words := "%s peut vous fournir des troupes." % g.fname(f) if o.what == "levy" else "La Curie peut vous fournir un Dhuir."
				_favour(list, box_words, CommandTile.make("recruit", "Recruter" if o.what == "levy" else "Dhuir", _do.bind(o.what, o.args), "%s\nCoût : 1 Action et %d Richesses." % [tip, o.cost], o.why))
				continue
			var h := g.hero(o.args[1])
			var box := row(list)
			box.add_child(Mark.figure(Look.hero_tex(h), 64.0))
			var to: int = mini(g.players[me].inf[f] + o.steps, 10)
			var say := line(box, "%s est à %s.\nIl peut atteindre le palier %d." % [h.name, g.provinces[h.prov].name, to], "StrongLabel")
			say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			box.add_child(CommandTile.make("influence", "Gagner", _do.bind(o.what, o.args), "Gagne 1 ou 2 paliers auprès de %s.\nCoût : %d Richesses et 1 action de héros." % [g.the(f), o.cost], o.why))
	if list.get_child_count() == 0:
		text(parent, "Envoyez un Diplomate, ou un Champion sans armée, dans la capitale d'une maison neutre pour y gagner de l'Influence.", "BodyLabel")


func _favour(parent: Node, words: String, tile: CommandTile) -> void:
	var box := row(parent)
	line(box, words, "StrongLabel")
	box.add_child(tile)


func _do(method: String, args: Array) -> void:
	main.act(method, args)
	main.refresh()


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone() -> void:
	var g := main.game
	var me := main.acting_house
	var v := phone_page("Influence")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(s, UITheme.SP_3)
	v.add_child(grid)
	for f: String in _houses():
		var c := FavourCard.new()
		c.house = f
		c.name_of = g.fname(f)
		c.tier = g.players[me].inf.get(f, 0)
		var ally: String = g.allies.get(f, "")
		var best := ""
		for pid: String in g.order:
			if pid != me and g.players[pid].inf.get(f, 0) > maxi(c.tier, 0 if best == "" else g.players[best].inf[f]):
				best = pid
		var acts := _acts(f)
		c.usable = acts.any(func(o: Order) -> bool: return o.allowed())
		c.under = "Tombée" if not g.alive[f] else "Vous pouvez agir" if c.usable else "Votre alliée" if ally == me else "Alliée de %s" % g.fname(ally) if ally != "" else "%s : palier %d" % [g.fname(best), g.players[best].inf[f]] if best != "" else "Libre"
		c.fallen = not g.alive[f]
		c.say(g.fname(f), "Palier %d sur 10. Touchez : ce que vous pouvez faire." % c.tier)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.pressed.connect(func() -> void:
			var rows := acts.duplicate()
			rows.append(Order.make("target", "Voir sa capitale", "", func() -> void: show_place(g.capital_of(f))))
			main.ask.choose(g.fname(f), "Palier %d sur 10.\n%s" % [c.tier, tip_of(f)], rows))
		grid.add_child(c)
	var gains := row(v, UITheme.SP_5)
	line(gains, "Maisons neutres · 3 : compagnie.  5 : alliance.  10 : ses provinces.", "MutedLabel")
	line(gains, "La Curie · 3 : passage.  5 à 9 : Dhuirs.  10 : alliance sacrée, sans intégration.", "MutedLabel")
	phone_tile("letter", "Diplomatie", main.windows.open.bind("embassy"), "Trêves, alliances et échanges avec les maisons rivales.")
	phone_rule("Influence", "palier")
	line(_foot, "Gagner un palier : un héros sur place, 1 action et %d Richesses." % GameData.HERO_INFL_COST, "MutedLabel")


## What can be done now with house f.
func _acts(f: String) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for o in _offers_of(f):
		var words := "Recruter un Clan Dhuir (%d Richesses)" % o.cost
		if o.what == "influence":
			words = "Gagner %s avec %s" % [Game.nb(o.steps, "palier"), HeroFigure.short_name(g, g.hero(o.args[1]))]
		elif o.what == "curie_dhuir":
			words = "Appeler un Dhuir (%d Richesses)" % o.cost
		out.append(Order.make("influence" if o.what == "influence" else "recruit", words, "", _do.bind(o.what, o.args), o.why))
	return out
