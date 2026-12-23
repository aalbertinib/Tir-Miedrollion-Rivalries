class_name CompanyHand
extends Control
## Bottom centre: your companies in the place chosen, as a hand of cards. A click raises a
## card: raised cards march, fight and are resupplied together. While recruiting, the hand
## shows what the place can raise, with its price.

const GAP := 10.0

var main: Main
var recruiting := false
var cards: Array[UnitCard] = []
var _title: Label
var _note: Label
var _tools: HBoxContainer
var _garrison: CheckBox
var _room := Rect2()


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Widgets.nowrap(Widgets.label("", "HeadingLabel"))
	_note = Widgets.nowrap(Widgets.label("", "MutedLabel"))
	for l: Label in [_title, _note]:
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(UITheme.BG, 0.85))
		add_child(l)
	_tools = GameScreen.row(self, UITheme.SP_4)
	_tools.add_child(CommandTile.make("close", "Renoncer", stop_recruiting, "Range les cartes sans rien lever.\nRaccourci : Échap").sized(46.0))
	_garrison = CheckBox.new()
	_garrison.text = "En garnison"
	_garrison.tooltip_text = "En garnison\nLa compagnie arrive en garnison : elle garde la capitale et n'a pas besoin de héros."
	_garrison.focus_mode = Control.FOCUS_NONE
	_tools.add_child(_garrison)


func own() -> Array:
	var g := main.game
	if main.sel_prov < 0:
		return []
	var out := g.units_in(main.sel_prov).filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == main.acting_house)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order_of(a) < _order_of(b))
	return out


## By hero, then without a hero, the garrison last.
static func _order_of(u: Dictionary) -> int:
	return 1 << 40 if u.get("garrison", false) else (1 << 39 if u.get("hero", -1) < 0 else int(u.hero) * 10000) + int(u.id)


func stop_recruiting() -> void:
	recruiting = false
	main.refresh()


func fill() -> void:
	if recruiting and (not main.my_turn() or main.turns.ai_running or main.mode != "" or main.sel_prov < 0 or main.sel_kind != "prov"):
		recruiting = false
	for c in cards:
		remove_child(c)
		c.queue_free()
	cards.clear()
	_tools.visible = recruiting
	if recruiting:
		_fill_recruits()
	elif main.sel_kind != "hero" or main.mode == "move":
		_title.text = ""
		_note.text = ""
		for u: Dictionary in own():
			_add_company(u)
	else:
		_fill_escort()
	_title.visible = _title.text != ""
	_note.visible = _note.text != ""
	for c in cards:
		add_child(c)
	_lay()


## The companies the chosen hero leads.
func _fill_escort() -> void:
	var g := main.game
	var h := g.hero(main.sel_hero)
	_title.text = ""
	_note.text = ""
	if h.is_empty() or h.fac != main.acting_house:
		return
	for u: Dictionary in g.attached_to(h.id):
		_add_company(u)


func _add_company(u: Dictionary) -> void:
	var g := main.game
	var c := UnitCard.of(g, u, _zoom())
	var id: int = u.id
	c.set_meta("unit", id)
	c.chosen = main.sel_units.has(id)
	var state := ""
	if u.get("garrison", false):
		c.state_icon = "garrison"
		state = "En garnison : garde la capitale, ne marche pas."
	elif u.get("stuck", false):
		c.state_icon = "warn"
		c.state_red = true
		state = "Immobilisée : un de vos héros doit la rejoindre."
	elif u.get("hero", -1) < 0:
		c.state_icon = "man"
		state = "Sans héros : ne marche pas." if u.fac == main.acting_house else "Compagnie de %s, votre alliée." % g.fname(u.fac)
	else:
		state = "Sous %s." % g.hero(u.hero).get("name", "un héros")
	var left := g.unit_range(u)
	if left <= 0 or (not g.move_order.is_empty() and g.move_order.ids.has(id)):
		c.dim = true
		c.state_icon = "hourglass"
		state += "\nA déjà marché" + (" autant qu'elle pouvait." if left <= 0 else " dans cet ordre.")
	elif c.cohesion <= 1:
		c.state_icon = "warn"
		c.state_red = true
	c.say(GameData.UNITS[u.type].n, "Attaque %d, Défense %d, Cohésion %d sur %d.\n%s\n%s" % [maxi(0, GameData.UNITS[u.type].a - g.coh_penalty(u, "a")), maxi(0, GameData.UNITS[u.type].d - g.coh_penalty(u, "d")), g.coh_of(u), GameData.COH_MAX, state,
		"Clic : la reposer." if c.chosen else "Clic : lever la carte."])
	c.pressed.connect(func() -> void:
		if not main.my_turn():
			main.snack("Ce n'est pas votre tour.", "warn")
			return
		if main.sel_units.has(id):
			main.sel_units.erase(id)
		else:
			main.sel_units[id] = true
		main.sfx.play("select")
		main.refresh())
	cards.append(c)


func _fill_recruits() -> void:
	var g := main.game
	var me := main.acting_house
	var p := main.sel_prov
	_title.text = "%s lève des troupes" % g.provinces[p].name
	_note.text = "Choisissez une carte. Elle arrive au tour %d." % (g.turn + 1)
	_garrison.visible = g.provinces[p].capital
	for t: String in GameData.RECRUITABLE:
		var u: Dictionary = GameData.UNITS[t]
		var c := UnitCard.make(me, t, UnitCard.PIPS, _zoom())
		var why := g.recruit_reason(me, p, t)
		c.price = u.c
		c.dim = why != ""
		c.note = "%d sur %d en jeu" % [g.count_type(me, t), g.type_limit(me, t)]
		c.say(u.n, "Attaque %d, Défense %d. Coût : 1 Action et %d Richesses.\n%s" % [u.a, u.d, u.c, main.hints.tip(t).get_slice("\n", 1)])
		c.refuse(why)
		c.pressed.connect(func() -> void:
			recruiting = false
			main.act("recruit", [p, t, true] if _garrison.button_pressed and _garrison.visible else [p, t])
			main.refresh())
		cards.append(c)


func _zoom() -> float:
	return 0.74 if main.hud.small else 1.0


## Room between the bench and the seal: cards overlap rather than leave it.
func place(room: Rect2) -> void:
	_room = room
	_lay()


func _lay() -> void:
	size = _room.size
	position = _room.position
	if cards.is_empty():
		queue_redraw()
		return
	var one := cards[0].get_combined_minimum_size()
	var step := one.x + GAP
	if cards.size() > 1:
		step = minf(step, (size.x - one.x) / (cards.size() - 1))
	var x := (size.x - step * (cards.size() - 1) - one.x) / 2.0
	var y := size.y - one.y - 14.0
	for i in cards.size():
		cards[i].size = one
		cards[i].position = Vector2(x + i * step, y - (16.0 if cards[i].chosen else 0.0)).round()
	_title.position = Vector2(maxf(x, 0.0), y - 74.0)
	_note.position = Vector2(maxf(x, 0.0), y - 40.0)
	_tools.reset_size()
	_tools.position = Vector2(minf(x + step * (cards.size() - 1) + one.x, size.x) - _tools.size.x, y - 92.0)
	queue_redraw()


## Dark ground under the recruiting hand.
func _draw() -> void:
	if not recruiting:
		return
	var from := size.y - 330.0
	for i in 12:
		draw_rect(Rect2(-_room.position.x, from + i * 27.5, get_viewport_rect().size.x, 27.5), Color(UITheme.BG, 0.88 * minf(1.0, i / 6.0)))
