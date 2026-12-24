class_name Purse
extends HBoxContainer
## Top left: Richesses as a coin, what comes in each turn, capitals held. Each number says
## how it is made.

const PILL := 46.0     # phone: height of the pills at the top

var main: Main
var coin: Mark
var _income: Label
var _keep: Mark
var _caps: Label
var _turn: Label      # phone: « Tour 6/20 », there is no track of turns


func _init(m: Main) -> void:
	main = m
	add_theme_constant_override("separation", UITheme.SP_2)
	coin = Mark.coin("", 60.0, "Richesses")
	add_child(coin)
	_income = _word()
	add_child(_income)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14.0
	add_child(gap)
	_keep = Mark.sign("garrison", 24.0, "Capitales", UITheme.TEXT).linked(func() -> void: main.next_capital())
	add_child(_keep)
	_caps = _word()
	_caps.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_caps.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.next_capital())
	add_child(_caps)
	sort_children.connect(queue_redraw)
	if main.hud.phone:
		_make_pill(gap)


## Phone: one pill with the turn, the Richesses and what comes in.
func _make_pill(gap: Control) -> void:
	for c: Control in [gap, _keep, _caps]:
		c.visible = false
	custom_minimum_size.y = PILL
	_turn = _word()
	var line: Array[Control] = [_edge(16.0), _turn, _edge(14.0), coin, _income, _edge(18.0)]
	for i in line.size():
		if line[i].get_parent() == null:
			add_child(line[i])
		move_child(line[i], i)
	for l: Label in [_turn, _income]:
		l.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	coin.linked(main.windows.open.bind("stats"))


func _edge(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w - UITheme.SP_2
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Dark plate under the words: they lie on the map.
func _draw() -> void:
	if _turn:
		draw_style_box(UITheme.box(UITheme.PLATE, int(PILL / 2.0), Vector4.ZERO), Rect2(Vector2.ZERO, size))
		var x := (_turn.get_rect().end.x + coin.position.x) / 2.0
		draw_line(Vector2(x, 13), Vector2(x, size.y - 13.0), UITheme.BORDER, 1.0)
		return
	var r := Rect2(coin.position.x + coin.size.x / 2.0, 0, 0, 36.0)
	r.end.x = _caps.get_rect().end.x + 14.0
	r.position.y = (size.y - 36.0) / 2.0
	draw_style_box(UITheme.box(UITheme.PLATE, 18, Vector4.ZERO), r)


func _word() -> Label:
	var l := Widgets.nowrap(Widgets.label("", "StrongLabel"))
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


func fill() -> void:
	var g := main.game
	var small := main.hud.small
	coin.px = 36.0 if _turn else 48.0 if small else 60.0
	if _turn:
		_turn.text = "Tour %d/%d" % [g.turn, GameData.MAX_TURN]
		_turn.tooltip_text = "Tour %d sur %d\nÀ la fin du dernier, la maison qui a le plus de Prestige l'emporte." % [g.turn, GameData.MAX_TURN]
	coin.text = str(g.players[main.acting_house].r)
	coin.update_minimum_size()
	coin.queue_redraw()
	var n := g.income(main.acting_house)
	_income.text = "+%d" % n if small else "+%d par tour" % n
	coin.tooltip_text = main.explain.income()
	_income.tooltip_text = coin.tooltip_text
	var caps := g.capitals_for_victory(main.acting_house)
	_caps.text = "%d/%d" % [caps, GameData.CAPITAL_MAJORITY] if small else "%s sur %d" % [Game.nb(caps, "capitale"), GameData.CAPITAL_MAJORITY]
	_caps.tooltip_text = main.explain.capitals()
	var red := main.explain.capital_threat()
	_keep.icon = "warn" if red else "garrison"
	_keep.tint = UITheme.DANGER if red else UITheme.TEXT
	_keep.tooltip_text = _caps.tooltip_text + ("\nAttention : il manque 2 capitales ou moins à une maison pour la victoire militaire." if red else "")
	_keep.queue_redraw()
