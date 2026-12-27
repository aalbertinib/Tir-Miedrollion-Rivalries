class_name TodoMenu
extends RefCounted
## « Ordres encore possibles »: everything still playable this turn, read from the engine's
## *_reason(). A row plays the order or leads to the place, hero or screen where it is given.
## Opens before the turn ends, or with its key.

const WIDE := 460.0

## One thing left to do.
class Todo extends RefCounted:
	var icon := ""
	var title := ""
	var detail := ""
	var tip := ""
	var go: Callable
	var at_once := false     # the row plays it; the sheet stays open


## The main screen.
var main: Main
var _list: ShortList
var _head: Label
var _foot: HBoxContainer


func _init(m: Main) -> void:
	main = m


static func _todo(icon: String, title: String, detail: String, tip: String, go: Callable, at_once := false) -> Todo:
	var t := Todo.new()
	t.icon = icon
	t.title = title
	t.detail = detail
	t.tip = tip
	t.go = go
	t.at_once = at_once
	return t


## Everything still possible, the most useful first.
func items() -> Array[Todo]:
	var out: Array[Todo] = []
	out.append_array(_places())
	out.append_array(_heroes())
	var g := main.game
	var me := main.acting_house
	var near: Array = g.alive.keys().filter(func(f: String) -> bool: return g.influence_hero(me, f) >= 0)
	if not near.is_empty():
		out.append(_todo("influence", tr("Un héros peut gagner de l'Influence"), tr("auprès de %s") % ", ".join(near.map(func(f: String) -> String: return g.fname(f))),
			tr("Ouvre l'écran Influence.\nCoût : %d Richesses.") % GameData.HERO_INFL_COST, main.windows.open.bind("inf")))
	return out


func _places() -> Array[Todo]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Todo] = []
	for pr: Dictionary in g.provinces:
		for t: String in g.battle_targets(me, pr.id):
			if g.battle_reason(me, pr.id, t) != "":
				continue
			var od: Dictionary = g.battle_odds(me, pr.id, [], t, -1)
			if od.win > 0:   # no face wins it: not a thing left to do
				out.append(_todo("attack", tr("Bataille possible à %s") % pr.name, "contre %s, %d %%" % [g.fname(t), od.win * 10], tr("Affiche %s : choisissez ensuite « Attaquer ».") % pr.name, main.select_province.bind(pr.id, true)))
	for p: int in g.owned_capitals(me):
		var types: Array = g.recruitable_types().filter(func(t: String) -> bool: return g.recruit_reason(me, p, t) == "")
		if not types.is_empty():
			out.append(_todo("recruit", tr("Recruter à %s") % g.provinces[p].name, tr("arrivée au prochain tour"),
				", ".join(types.map(func(t: String) -> String: return "%s %d Richesses" % [tr(GameData.UNITS[t].s), GameData.UNITS[t].c])) + ".", _recruit.bind(p)))
	for pr: Dictionary in g.provinces:
		if g.resupply_reason(me, pr.id) == "":
			var n: int = g.resupply_targets(me, pr.id).size()
			out.append(_todo("supply", tr("Ravitailler à %s") % pr.name, "%s, %d Richesses" % [Game.nb(n, "compagnie"), 2 * n], tr("Rend 1 de Cohésion à chacune. Un clic suffit."),
				func() -> void: main.act("resupply", [pr.id]), true))
	return out


func _heroes() -> Array[Todo]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Todo] = []
	for h: Dictionary in g.heroes:
		if h.fac != me:
			continue
		var quest := g.quest_reason(me, h.id) == ""
		if quest or g.hero_ready_reason(me, h.id) == "":
			var cost: String = Game.nb(g.hap, "action") if g.hero_cost(me, h.id) == "action" else "2 actions"
			out.append(_todo("quest" if quest else "heroes", tr("%s peut agir") % h.name, tr("%sà %s, %s") % [tr("Quête ") if quest else "", g.provinces[h.prov].name, cost], tr("Affiche %s et ses ordres.") % h.name, main.show_hero.bind(int(h.id))))
	return out


func _recruit(p: int) -> void:
	main.select_province(p, true)
	main.hud.open_recruit()


func toggle() -> void:
	if main.ask.is_open("todo"):
		close()
	else:
		open()


func close() -> void:
	main.ask.close("todo")


func open() -> void:
	if main.game == null or main.game.over or not main.my_turn() or main.turns.ai_running or main.ask.is_open():
		return
	var sheet := Vellum.make(WIDE, 24.0)
	_head = GameScreen.text(sheet.col, "", "HeadingLabel")
	_list = ShortList.make(0.5)
	sheet.col.add_child(_list)
	var again := CheckBox.new()
	again.text = tr("Afficher ce rappel avant la fin du tour")
	again.tooltip_text = tr("Rappel avant la fin du tour\nSi des ordres restent possibles, cette liste s'affiche avant de terminer le tour. Se change aussi dans les réglages.")
	again.button_pressed = main.settings.confirm_end
	again.toggled.connect(func(on: bool) -> void: main.prefs.set_value("confirm_end", on))
	sheet.col.add_child(again)
	_foot = GameScreen.row(sheet.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	_foot.add_child(CommandTile.make("close", tr("Rester"), main.ask.cancel, tr("Revient à la carte et continue le tour.\nRaccourci : Échap")))
	var end := CommandTile.make("end_turn", tr("Terminer"), main.turns.on_turn_button, tr("Termine le tour sans jouer ces ordres."), "", "end_turn")
	_foot.add_child(end)
	main.ask.lay(sheet, Callable(), "todo", func() -> void:
		var view := main.get_viewport_rect().size
		sheet.position = Vector2(view.x - sheet.size.x - Hud.EDGE, clampf(main.hud.corner_top() - sheet.size.y + 40.0, 8.0, maxf(8.0, view.y - sheet.size.y - 8.0))).round(), 0.35)
	refresh()
	main.tips.focus_quietly(end)


## The game changed: rows follow, and the sheet leaves with the turn.
func refresh() -> void:
	if not main.ask.is_open("todo") or not is_instance_valid(_list):
		return
	if main.game.over or not main.my_turn() or main.turns.ai_running:
		close()
		return
	main.clear_children(_list.col)
	var todo := items()
	_head.text = tr("Ordres encore possibles") if not todo.is_empty() else tr("Plus rien à jouer ce tour")
	for t in todo:
		if _list.col.get_child_count() > 0:
			GameScreen.rule(_list.col)
		_list.col.add_child(_row(t))
	_list.fit()


func _row(t: Todo) -> Button:
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.custom_minimum_size.y = 58.0
	b.tooltip_text = "%s\n%s" % [t.title, t.tip]
	b.pressed.connect(func() -> void:
		if not t.at_once:
			close()
		t.go.call()
		main.refresh())
	var h := GameScreen.row(b)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8.0
	h.offset_right = -8.0
	h.add_child(Mark.sign(t.icon, 24.0))
	var v := GameScreen.column(h, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spec: Array in [[t.title, "StrongLabel"], [t.detail, "SmallLabel"]]:
		var l := GameScreen.line(v, spec[0], spec[1])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not t.at_once:
		h.add_child(Mark.sign("next", 20.0))
	return b
