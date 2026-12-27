class_name CompanyHand
extends Control
## Company cards under the hero or the place chosen: those the hero leads and their free
## places, or all of yours standing there. A click raises a card: raised cards march, fight
## and are resupplied together. While recruiting, a hand at the bottom shows what the place
## can raise, with its price.

const GAP := 10.0
const MANY := 4
const TILT := 4.0         # degrees between two cards of a hero
const LIFT := 14.0        # room above for a raised card
const MOST := 440.0       # the same on a phone
const LEAST := 360.0      # the same where room is short
const WIDEST := 560.0     # cards under a place, before they overlap

var main: Main
var recruiting := false
var cards: Array[UnitCard] = []
var slots: Array[CardSlot] = []   # free places of the hero
var _title: Label
var _note: Label
var _tools: VBoxContainer      # right of the hand: garrison or not, the way back
var _garrison: CheckBox
var _leave: CommandTile
var _room := Rect2()
var _pick := ""               # phone: company touched, waiting for « Recruter »
var _hire: CommandTile        # phone: « Recruter »


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Widgets.nowrap(Widgets.label("", "HeadingLabel"))
	_note = Widgets.nowrap(Widgets.label("", "MutedLabel"))
	for l: Label in [_title, _note]:
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(UITheme.BG, 0.85))
		add_child(l)
	_tools = GameScreen.column(self, UITheme.SP_3)
	_garrison = CheckBox.new()
	_garrison.text = "En garnison"
	_garrison.tooltip_text = "En garnison\nLa recrue défend la capitale. Un héros sur place peut la prendre."
	_garrison.focus_mode = Control.FOCUS_NONE
	_tools.add_child(_garrison)
	_leave = CommandTile.make("close", "Renoncer", stop_recruiting, "Revient à la carte sans recruter.\nRaccourci : Échap").sized(46.0)
	_tools.add_child(_leave)
	if main.hud.phone:   # the way back and the act lie under the right thumb
		_tools.remove_child(_leave)
		_leave.shape = CommandTile.Shape.TOKEN
		_leave.sized(OrderRing.SIDE)
		add_child(_leave)
		_hire = CommandTile.token("check", "Recruter", _recruit, "Engage la compagnie choisie : 1 Action, plus son prix.").sized(66.0)
		_hire.hue = UITheme.GOLD
		_hire.halo = false
		add_child(_hire)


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


## Companies shown on one card each; on a phone, past MANY, those in the same state share one: a
## touch takes one of them in or out.
func _stacks(list: Array) -> Array:
	if not main.hud.phone or list.size() <= MANY:
		return list.map(func(u: Dictionary) -> Array: return [u])
	return alike(main.game, list, main.sel_units)


## The companies of list in groups that look and act the same; chosen: ids to keep apart.
static func alike(g: Game, list: Array, chosen: Dictionary) -> Array:
	var by := {}
	for u: Dictionary in list:
		by.get_or_add([u.fac, u.type, g.coh_of(u), g.stat_of(u, "a"), g.stat_of(u, "d"), u.get("hero", -1),
			u.get("garrison", false), u.get("stuck", false), chosen.has(u.id)], []).append(u)
	return by.values()


func stop_recruiting() -> void:
	recruiting = false
	_pick = ""
	main.refresh()


func fill() -> void:
	if recruiting and (not main.my_turn() or main.turns.ai_running or main.mode != "" or main.sel_prov < 0 or main.sel_kind != "prov"):
		recruiting = false
	for c in cards:
		_drop(c)
	cards.clear()
	for sl in slots:
		_drop(sl)
	slots.clear()
	_tools.visible = recruiting
	_leave.visible = recruiting
	if _hire:
		_hire.visible = recruiting
	if recruiting:
		_fill_recruits()
	elif main.hud.phone and main.hud.away():
		pass
	else:
		_title.text = ""
		_note.text = ""
		if main.mode != "":
			pass   # a march is being aimed: the map stays clear
		elif main.sel_kind == "hero":
			_fill_escort()
		else:
			for same: Array in _stacks(own()):
				_add_company(same[0])
				cards[-1].times = same.size()
	if main.hud.phone and not recruiting:
		_title.text = ""
		_note.text = ""
	_title.visible = _title.text != ""
	_note.visible = _note.text != ""
	if main.hud.phone and not recruiting and main.hud.sheet.visible:
		_to_sheet()
		return
	for c in cards:
		add_child(c)
	for sl in slots:
		add_child(sl)
	_lay()


## Phone: with the sheet open, the cards lie in it.
func _to_sheet() -> void:
	var deck := main.hud.sheet.deck
	if deck == null:
		for c in cards:
			c.free()
		for sl in slots:
			sl.free()
		cards.clear()
		slots.clear()
	for c in cards:
		deck.add_child(c)
	for sl in slots:
		deck.add_child(sl)
	if deck and deck.get_child_count() > 1:   # overlapped when there are many
		var one := UnitCard.FULL.x * zoom(true)
		deck.add_theme_constant_override("separation", int(minf(8.0, (PlaceSheet.INNER - one) / (deck.get_child_count() - 1) - one)))
	queue_redraw()


func _drop(c: Node) -> void:
	if c.get_parent():
		c.get_parent().remove_child(c)
	c.queue_free()


## The companies the chosen hero leads, then the places left.
func _fill_escort() -> void:
	var g := main.game
	var h := g.hero(main.sel_hero)
	if h.is_empty() or h.fac != main.acting_house:
		return
	for u: Dictionary in g.attached_to(h.id):
		_add_company(u)
	for i in g.hero_cmd(h) - cards.size():
		slots.append(CardSlot.make(zoom(main.hud.small), main.windows.open.bind("armies")))


func _add_company(u: Dictionary) -> void:
	var g := main.game
	var c := UnitCard.of(g, u, zoom(main.hud.small))
	var id: int = u.id
	c.set_meta("unit", id)
	c.chosen = main.sel_units.has(id)
	var state := ""
	if u.get("garrison", false):
		c.state_icon = "garrison"
		state = "En garnison : défend la capitale. Un héros sur place peut la prendre."
	elif u.get("stuck", false):
		c.state_icon = "warn"
		c.state_red = true
		state = "Immobilisée : un de vos héros doit venir la chercher."
	elif u.get("hero", -1) < 0:
		c.state_icon = "hourglass"
		state = "Sans héros : reste sur place." if u.fac == main.acting_house else "Fournie par %s, votre alliée." % g.the(u.fac)
	else:
		state = "Sous %s." % g.hero(u.hero).get("name", "un héros")
	if c.cohesion <= 1:
		c.state_icon = "warn"
		c.state_red = true
	c.say(GameData.UNITS[u.type].n, "Attaque %d, Défense %d, Cohésion %d sur %d.\n%s\n%s" % [c.attack, c.defence, g.coh_of(u), GameData.COH_MAX, state,
		"Clic : désélectionner." if c.chosen else "Clic : sélectionner."])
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
	_title.text = "Recruter à %s" % g.provinces[p].name
	_note.text = "Choisissez une compagnie. Elle arrivera au tour %d." % (g.turn + 1)
	_garrison.visible = g.provinces[p].capital
	for t: String in g.recruitable_types():
		var u: Dictionary = GameData.UNITS[t]
		var c := UnitCard.make(me, t, UnitCard.PIPS, 0.84 if main.hud.phone else 0.74 if main.hud.small else 1.0)
		var why := g.recruit_reason(me, p, t)
		c.price = u.c
		c.dim = why != ""
		c.note = "%d sur %d en jeu" % [g.count_type(me, t), g.type_limit(me, t)]
		c.say(u.n, "Attaque %d, Défense %d. Coût : 1 Action et %d Richesses.\n%s" % [u.a, u.d, u.c, main.hints.tip(t).get_slice("\n", 1)])
		c.refuse(why)
		c.chosen = t == _pick
		c.pressed.connect(func() -> void:
			_pick = t
			if _hire:   # touched by mistake costs nothing: « Recruter » confirms
				main.sfx.play("select")
				main.refresh()
			else:
				_recruit())
		cards.append(c)
	if _hire:
		_note.text = "Arrive au tour %d" % (g.turn + 1)
		if _pick != "" and g.recruit_reason(me, p, _pick) != "":
			_pick = ""
		_hire.refuse("" if _pick != "" else "Choisissez d'abord une compagnie.")


func _recruit() -> void:
	var t := _pick
	recruiting = false
	_pick = ""
	main.act("recruit", [main.sel_prov, t, true] if _garrison.button_pressed and _garrison.visible else [main.sel_prov, t])
	main.refresh()


## Size of a card lying on the map.
static var small_k := 0.7   # Hud.place: smaller on a phone


static func zoom(small: bool) -> float:
	return small_k if small else 0.84


func _process(_delta: float) -> void:
	var a := main.hud.commands_alpha() if main.game != null else 1.0
	visible = a > 0.02
	modulate.a = a
	if not recruiting and not (main.hud.phone and main.hud.sheet.visible) and not (cards.is_empty() and slots.is_empty()) and main.game != null and main.map != null:
		_lay_around()


## Room of the recruiting hand, above the line of heroes.
func place(room: Rect2) -> void:
	_room = room
	_lay()


func _lay() -> void:
	size = _room.size
	position = _room.position
	if main.hud.phone:
		if recruiting and not cards.is_empty():
			_lay_band()
		elif not main.hud.sheet.visible:
			_lay_around()
		queue_redraw()
		return
	if recruiting and not cards.is_empty():
		_lay_hand()
	else:
		_lay_around()
	queue_redraw()


## Under the hero's plate, slightly fanned, or under the circle of the place.
func _lay_around() -> void:
	var all: Array[Control] = []
	all.append_array(cards)
	all.append_array(slots)
	var at := main.hud.focus_point()
	if all.is_empty() or at == Vector2.INF:
		return
	var staged := main.sel_kind == "hero"
	var one := UnitCard.FULL * zoom(main.hud.small)
	var step := one.x + GAP
	if all.size() > 1 and not staged:
		step = minf(step, (widest() - one.x) / (all.size() - 1))
	var top := at + Vector2(0, HeroStage.CARDS_Y * main.hud.reach()) - position
	var floor_y := main.hud.bench.position.y - 10.0 - TILT * 3.0   # a wide ring in a small window: smaller cards, off the line of heroes
	var room := floor_y - (position.y + top.y + LIFT)
	if not main.hud.phone and room < one.y:
		one *= clampf(room / one.y, 0.6, 1.0)
		step = minf(step, one.x + GAP)
	var bar := main.hud.screens
	if main.hud.small and not main.hud.phone and bar.visible and position.y + top.y + LIFT + one.y + TILT * 3.0 > bar.position.y:   # beside the row of screens (tilted corners too)
		var edge := position.x + top.x - (step * (all.size() - 1) + one.x) / 2.0
		top.x += clampf(bar.get_rect().end.x + 14.0 - edge, 0.0, one.x * 1.5)
	for i in all.size():
		var from := i - (all.size() - 1) / 2.0
		all[i].size = one
		all[i].pivot_offset = one / 2.0
		all[i].rotation_degrees = from * TILT if staged else 0.0
		var up := 12.0 if all[i] is UnitCard and (all[i] as UnitCard).chosen else 0.0
		all[i].position = (top + Vector2(from * step - one.x / 2.0, LIFT - up)).round()


func widest() -> float:
	if main.hud.phone:   # between the line of heroes and the row of screens
		return clampf(main.hud.screens.position.x - main.hud.left_end() - 2.0 * Hud.CLEAR, LEAST, MOST)
	return WIDEST * main.hud.reach()


## Width of the cards lying on the map.
func wide() -> float:
	var one := UnitCard.FULL.x * zoom(main.hud.small)
	return minf((cards.size() + slots.size()) * (one + GAP), maxf(one, widest()))


## Height of the recruiting hand, its title included.
func tall() -> float:
	if main.hud.phone:
		return cards[0].get_combined_minimum_size().y + 66.0 if not cards.is_empty() else 0.0
	return cards[0].get_combined_minimum_size().y + 110.0 if not cards.is_empty() else 0.0


## Phone: a band at the bottom, the cards from the left, the act at the right.
func _lay_band() -> void:
	var low := size.y - 6.0
	_hire.size = _hire.get_combined_minimum_size()
	_hire.position = Vector2(size.x - 16.0 - _hire.size.x, low - _hire.size.y).round()
	_leave.size = _leave.get_combined_minimum_size()
	_leave.position = Vector2(_hire.position.x - _leave.size.x - 12.0, low - _leave.size.y).round()
	var one := cards[0].get_combined_minimum_size()
	var x := main.hud.clear_x() + 4.0
	var right := _leave.position.x - 16.0
	var step := minf(one.x + GAP + 4.0, (right - x - one.x) / maxf(1.0, cards.size() - 1))
	for i in cards.size():
		cards[i].size = one
		cards[i].position = Vector2(x + i * step, low - one.y - (8.0 if cards[i].chosen else 0.0)).round()
	var y := size.y - tall() + 8.0
	_title.reset_size()
	_note.reset_size()
	_title.position = Vector2(x, y)
	_note.position = Vector2(x + _title.size.x + 14.0, y + _title.size.y - _note.size.y - 3.0)
	_tools.reset_size()
	_tools.position = Vector2(size.x - 16.0 - _tools.size.x, y).round()


func _lay_hand() -> void:
	_tools.reset_size()
	var one := cards[0].get_combined_minimum_size()
	var step := one.x + GAP
	if cards.size() > 1:
		step = minf(step, (size.x - _tools.size.x - UITheme.SP_5 - one.x) / (cards.size() - 1))
	var x := (size.x - step * (cards.size() - 1) - one.x - UITheme.SP_5 - _tools.size.x) / 2.0
	var y := size.y - one.y - 14.0
	for i in cards.size():
		cards[i].size = one
		cards[i].position = Vector2(x + i * step, y).round()
	_title.position = Vector2(maxf(x, 0.0), y - 74.0)
	_note.position = Vector2(maxf(x, 0.0), y - 40.0)
	_tools.position = Vector2(x + step * (cards.size() - 1) + one.x + UITheme.SP_5, y + (one.y - _tools.size.y) / 2.0).round()


## Dark ground under the recruiting hand.
func _draw() -> void:
	if not recruiting:
		return
	var across := get_viewport_rect().size.x
	var from := size.y - tall() - 90.0
	var full := from + 90.0
	var clear := Color(UITheme.BG, 0.0)
	var dark := UITheme.BG
	var x := -global_position.x
	if main.hud.phone:   # a plain band, to the edges of the screen
		draw_rect(Rect2(x, full, across, get_viewport_rect().size.y - full), dark)
		draw_line(Vector2(x, full), Vector2(x + across, full), UITheme.BORDER, 1.0)
		return
	draw_polygon(PackedVector2Array([Vector2(x, from), Vector2(x + across, from), Vector2(x + across, full), Vector2(x, full)]), PackedColorArray([clear, clear, dark, dark]))
	draw_rect(Rect2(x, full, across, get_viewport_rect().size.y - full), dark)
