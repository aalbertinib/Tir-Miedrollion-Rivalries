class_name CompanyHand
extends Control
## Company cards under the hero or the place chosen: those the hero leads and their free
## places, or all of yours standing there. A click raises a card: raised cards march, fight
## and are resupplied together. While recruiting, a hand at the bottom shows what the place
## can raise, with its price.

const GAP := 10.0
const TILT := 4.0         # degrees between two cards of a hero
const LIFT := 14.0        # room above for a raised card
const WIDEST := 560.0     # cards under a place, before they overlap

var main: Main
var recruiting := false
var cards: Array[UnitCard] = []
var slots: Array[CardSlot] = []   # free places of the hero
var _title: Label
var _note: Label
var _tools: VBoxContainer      # right of the hand: garrison or not, the way back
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
	_tools = GameScreen.column(self, UITheme.SP_3)
	_garrison = CheckBox.new()
	_garrison.text = "En garnison"
	_garrison.tooltip_text = "En garnison\nLa compagnie défendra la capitale sans héros, mais ne marchera pas."
	_garrison.focus_mode = Control.FOCUS_NONE
	_tools.add_child(_garrison)
	_tools.add_child(CommandTile.make("close", "Renoncer", stop_recruiting, "Revient à la carte sans recruter.\nRaccourci : Échap").sized(46.0))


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
	for sl in slots:
		remove_child(sl)
		sl.queue_free()
	slots.clear()
	_tools.visible = recruiting
	if recruiting:
		_fill_recruits()
	else:
		_title.text = ""
		_note.text = ""
		if main.mode != "":
			pass   # a march is being aimed: the map stays clear
		elif main.sel_kind == "hero":
			_fill_escort()
		else:
			for u: Dictionary in own():
				_add_company(u)
	_title.visible = _title.text != ""
	_note.visible = _note.text != ""
	for c in cards:
		add_child(c)
	for sl in slots:
		add_child(sl)
	_lay()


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
		state = "En garnison : défend la capitale, ne marche pas."
	elif u.get("stuck", false):
		c.state_icon = "warn"
		c.state_red = true
		state = "Immobilisée : un de vos héros doit venir la chercher."
	elif u.get("hero", -1) < 0:
		c.state_icon = "man"
		state = "Sans héros : ne marche pas." if u.fac == main.acting_house else "Fournie par %s, votre alliée." % g.the(u.fac)
	else:
		state = "Sous %s." % g.hero(u.hero).get("name", "un héros")
	var left := g.unit_range(u)
	if left <= 0 or (not g.move_order.is_empty() and g.move_order.ids.has(id)):
		c.dim = true
		c.state_icon = "hourglass"
		state += "\nA déjà marché" + (" : plus de déplacement ce tour." if left <= 0 else " avec cette Action.")
	elif c.cohesion <= 1:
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
	for t: String in GameData.RECRUITABLE:
		var u: Dictionary = GameData.UNITS[t]
		var c := UnitCard.make(me, t, UnitCard.PIPS, 0.74 if main.hud.small else 1.0)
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


## Size of a card lying on the map.
static var small_k := 0.7   # Hud.place: smaller on a phone


static func zoom(small: bool) -> float:
	return small_k if small else 0.84


func _process(_delta: float) -> void:
	var a := main.hud.commands_alpha() if main.game != null else 1.0
	visible = a > 0.02
	modulate.a = a
	if not recruiting and not (cards.is_empty() and slots.is_empty()) and main.game != null and main.map != null:
		_lay_around()


## Room of the recruiting hand, above the line of heroes.
func place(room: Rect2) -> void:
	_room = room
	_lay()


func _lay() -> void:
	size = _room.size
	position = _room.position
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
		step = minf(step, (WIDEST * main.hud.reach() - one.x) / (all.size() - 1))
	var top := at + Vector2(0, HeroStage.CARDS_Y * main.hud.reach()) - position
	for i in all.size():
		var from := i - (all.size() - 1) / 2.0
		all[i].size = one
		all[i].pivot_offset = one / 2.0
		all[i].rotation_degrees = from * TILT if staged else 0.0
		var up := 12.0 if all[i] is UnitCard and (all[i] as UnitCard).chosen else 0.0
		all[i].position = (top + Vector2(from * step - one.x / 2.0, LIFT - up)).round()


## Width of the cards lying on the map.
func wide() -> float:
	var one := UnitCard.FULL.x * zoom(main.hud.small)
	return minf((cards.size() + slots.size()) * (one + GAP), maxf(one, WIDEST * main.hud.reach()))


## Height of the recruiting hand, its title included.
func tall() -> float:
	return cards[0].get_combined_minimum_size().y + 110.0 if not cards.is_empty() else 0.0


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
	var x := -_room.position.x
	draw_polygon(PackedVector2Array([Vector2(x, from), Vector2(x + across, from), Vector2(x + across, full), Vector2(x, full)]), PackedColorArray([clear, clear, dark, dark]))
	draw_rect(Rect2(x, full, across, get_viewport_rect().size.y - full), dark)
