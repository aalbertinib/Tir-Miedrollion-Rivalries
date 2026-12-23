class_name InfluenceScreen
extends GameScreen
## The favours of the realm: one ladder of ten tiers per neutral house and the Curie,
## what each threshold brings, and what your heroes can offer now.

const STEPS := [[10, "Intégration", "Provinces et revenus"], [5, "Alliance", "Troupes, +3 Prestige"], [3, "Compagnie offerte", "Elle reste à vous"]]

var _marks: Control


func fill() -> void:
	wipe()
	var g := main.game
	var v := page(56.0, 24.0, UITheme.SP_3)
	title(v, "Les faveurs du royaume", "Un pion par maison. En haut de l'échelle, le fief est à vous.")
	var sheet := Vellum.make(0.0, 22.0)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sheet)
	var body := row(sheet.col, UITheme.SP_5)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ladders: Array[FavourLadder] = []
	_marks = _legend(body)
	for f: String in g.alive:
		ladders.append(_ladder(body, f))
	_marks.draw.connect(_draw_marks.bind(ladders))
	ladders[0].resized.connect(_marks.queue_redraw)
	rule(sheet.col)
	_offers(sheet.col)
	var f_row := row(v, UITheme.SP_4)
	f_row.add_child(back())
	f_row.add_child(CommandTile.make("letter", "Ambassades", main.windows.open.bind("embassy"), "Trêves, alliances, échanges avec les autres maisons du trône."))
	f_row.add_child(rule_tile("Influence", "palier"))
	spring(f_row)
	var purse: int = g.players[main.acting_house].r
	f_row.add_child(Mark.coin(str(purse), 46.0, "Vos Richesses\nUne offre coûte %d Richesses." % GameData.HERO_INFL_COST))


## Names of the thresholds, level with the ladders (drawn: they follow the ladders' height).
func _legend(parent: Node) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = 150.0 if compact() else 210.0
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = "Les paliers\nPalier 3 : une compagnie offerte. Palier 5 : alliance, 3 Prestige. Palier 10 : ses provinces sont à vous.\nLa Curie : 3, droit de passage. 5, un Dhuir de la Curie. 10, alliance sacrée."
	parent.add_child(c)
	return c


func _draw_marks(ladders: Array[FavourLadder]) -> void:
	if ladders.is_empty() or not is_instance_valid(ladders[0]):
		return
	var l := ladders[0]
	var top := l.global_position.y - _marks.global_position.y
	var step := l.size.y / FavourLadder.TIERS
	var wide := ladders[-1].global_position.x + ladders[-1].size.x - _marks.global_position.x
	for s: Array in STEPS:
		var y: float = top + l.size.y - step * (s[0] - 1)
		_marks.draw_line(Vector2(0, y), Vector2(wide, y), Color(UITheme.INK, 0.55), 2.0)
		Paint.text(_marks, Vector2(0, y - 46.0), s[1], UITheme.title_font, UITheme.FS_VALUE if not compact() else UITheme.FS_NOTE, UITheme.INK)
		Paint.text(_marks, Vector2(0, y - 22.0), s[2], UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT)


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
		lines.append("Personne ne la courtise encore.")
	if ally != "":
		lines.append("Alliée à %s." % ("vous" if ally == me else g.fname(ally)))
	var hid := g.influence_hero(me, f) if up else -1
	if hid >= 0 and g.influence_reason(me, f, hid) == "":
		l.next = mini(l.tiers[me] + maxi(1, g.hero_infl_steps(g.hero(hid), f)), 10)
	lines.append("Clic : sa capitale sur la carte.")
	if not up:
		var by: String = g.fallen.get(f, "")
		lines = [g.fname(f), "Tombée%s." % (" : %s l'a prise" % g.fname(by) if by != "" else "")]
	l.tooltip_text = "\n".join(lines)
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.windows.close.call_deferred()
			main.select_province.call_deferred(g.capital_of(f), true))
	col.add_child(l)
	var under := "tombée" if not up else ("votre alliée" if ally == me else ("alliée de %s" % g.fname(ally) if ally != "" else "libre"))
	line(col, under, "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# --- What can be done now --------------------------------------------------------------------

func _offers(parent: Node) -> void:
	var g := main.game
	var me := main.acting_house
	var list := flow(parent, UITheme.SP_5)
	for f: String in g.alive:
		if not g.alive[f]:
			continue
		var hid := g.influence_hero(me, f)
		if hid >= 0:
			var h := g.hero(hid)
			var box := row(list)
			box.add_child(Mark.figure(Look.hero_tex(h), 64.0))
			var to: int = mini(g.players[me].inf[f] + maxi(1, g.hero_infl_steps(h, f)), 10)
			var say := line(box, "%s est à %s.\nSon offre mène au palier %d." % [h.name, g.provinces[h.prov].name, to], "StrongLabel")
			say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			box.add_child(CommandTile.make("coin", "Offrir", _do.bind("influence", [f, hid]), "Gagne un palier ou deux auprès de %s.\nCoût : %d Richesses et 1 action de héros." % [g.fname(f), GameData.HERO_INFL_COST], g.influence_reason(me, f, hid)))
		if g.allies.get(f, "") == me and g.kind(f) == "neutral":
			_favour(list, "%s vous doit des troupes." % g.fname(f), CommandTile.make("recruit", "Lever", _do.bind("levy", [f]), "%s lève un Clan Dhuir dans sa capitale.\nCoût : 1 Action et 1 palier." % g.fname(f), g.levy_reason(me, f)))
		if f == "curie" and g.players[me].inf[f] >= 5:
			_favour(list, "La Curie peut vous armer.", CommandTile.make("recruit", "Dhuir", _do.bind("curie_dhuir", []), "Un Dhuir de la Curie, à vous, dans votre capitale.\nCoût : 1 Action et 3 paliers.", g.curie_reason(me)))
	if list.get_child_count() == 0:
		text(parent, "Envoyez un Diplomate, ou un Champion sans armée, dans la capitale d'une maison pour gagner ses faveurs.", "BodyLabel")


func _favour(parent: Node, words: String, tile: CommandTile) -> void:
	var box := row(parent)
	line(box, words, "StrongLabel")
	box.add_child(tile)


func _do(method: String, args: Array) -> void:
	main.act(method, args)
	main.refresh()
