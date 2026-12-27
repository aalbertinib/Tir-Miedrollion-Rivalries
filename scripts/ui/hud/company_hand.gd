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
const GROUP_GAP := 34.0   # between two groups of cards
const BAR_H := 28.0       # the bar of a group, just under the foot of its cards
const SLIDE := 0.3        # seconds a card takes to join its group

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
var _seen := {}               # unit id -> where its card lay last, to slide it from there
var _slide := {}              # unit id -> {"from": offset, "t": 0..1} while a card glides
var _zones := {}              # unit id -> zone and hero of the card at the last fill
var _place := []              # what the cards were shown for
var _layer: BarLayer                  # the bars, drawn above the cards
var _groups: Array[Dictionary] = []   # bars under the cards: zone, name, x0, x1, pulse
var _pulse := {}              # zone key -> 1..0 after a company joined it
var _pick := ""               # phone: company touched, waiting for « Recruter »
var _hire: CommandTile        # phone: « Recruter »


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer = BarLayer.new(self)
	add_child(_layer)
	_title = Widgets.nowrap(Widgets.label("", "HeadingLabel"))
	_note = Widgets.nowrap(Widgets.label("", "MutedLabel"))
	for l: Label in [_title, _note]:
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(UITheme.BG, 0.85))
		add_child(l)
	_tools = GameScreen.column(self, UITheme.SP_3)
	_garrison = CheckBox.new()
	_garrison.text = tr("En garnison")
	_garrison.tooltip_text = tr("En garnison\nLa recrue défend la capitale. Un héros sur place peut la prendre.")
	_garrison.focus_mode = Control.FOCUS_NONE
	_tools.add_child(_garrison)
	_leave = CommandTile.make("close", tr("Renoncer"), stop_recruiting, tr("Revient à la carte sans recruter.\nRaccourci : Échap")).sized(46.0)
	_tools.add_child(_leave)
	if main.hud.phone:   # the way back and the act lie under the right thumb
		_tools.remove_child(_leave)
		_leave.shape = CommandTile.Shape.TOKEN
		_leave.sized(OrderRing.SIDE)
		add_child(_leave)
		_hire = CommandTile.token("check", tr("Recruter"), _recruit, tr("Engage la compagnie choisie : 1 Action, plus son prix.")).sized(94.0)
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
	_groups.clear()   # no cards, no bars
	_layer.queue_redraw()
	var had_slots := slots.any(func(sl: CardSlot) -> bool: return sl.tint.a > 0.0)
	var key := [main.sel_kind, main.sel_prov, main.sel_hero]
	if key != _place:   # another place: nothing to glide from
		_place = key
		_seen.clear()
		_zones.clear()
		_slide.clear()
		_pulse.clear()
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
			_fill_destinations()
		else:
			for same: Array in _stacks(own()):
				_add_company(same[0])
				cards[-1].times = same.size()
			_fill_destinations()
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
	move_child(_layer, -1)
	_note_changes()
	_lay()
	if not had_slots:
		for sl in slots:
			if sl.tint.a > 0.0:
				_pop(sl)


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


## With companies chosen: a dashed place for each zone they can go to (PC; the phone has the ring).
func _fill_destinations() -> void:
	var g := main.game
	var me := main.acting_house
	if main.hud.phone or not main.my_turn() or main.sel_units.is_empty():
		return
	var ids: Array = main.sel_here().filter(func(id: Variant) -> bool: return g.unit(id).fac == me and (main.sel_kind == "prov" or g.unit(id).get("hero", -1) == main.sel_hero))
	if ids.is_empty():
		return
	if main.sel_kind == "hero":   # the hero's cards are chosen: moving them needs no free place
		for sl in slots:
			_drop(sl)
		slots.clear()
	for h: Dictionary in g.heroes_in(main.sel_prov):
		if h.fac == me and not (main.sel_kind == "hero" and h.id == main.sel_hero):
			var ok: Array = ids.filter(func(id: int) -> bool: return g.assign_reason(me, id, h.id) == "")
			if not ok.is_empty():
				_dest(tr("Sous %s") % String(h.name).get_slice(" de ", 0), "hero", "assign_company", ok, [h.id])
	if ids.any(func(id: int) -> bool: return g.detach_reason(me, id) == ""):
		_dest(tr("Sans héros"), "free", "detach_company", ids.filter(func(id: int) -> bool: return g.detach_reason(me, id) == ""), [])
	var ok: Array = ids.filter(func(id: int) -> bool: return g.garrison_reason(me, id) == "")
	if not ok.is_empty():
		_dest(tr("Garnison"), "garrison", "garrison", ok, [], "gratuit" if g.garrison_free(me, main.sel_prov) else "1 Action")


func _dest(words: String, z: String, method: String, ids: Array, more: Array, cost := "gratuit") -> void:
	var sl := CardSlot.make(zoom(main.hud.small), func() -> void:
		for id: int in ids:
			if not main.act(method, [id] + more):
				break
		main.sel_units.clear()
		main.refresh())
	sl.words = words.replace("Sous ", "Sous\n")
	sl.tint = UnitCard.zone_col(z)
	sl.icon_name = UnitCard.zone_icon(z)
	sl.set_meta("zone", z)
	sl.say(words, (tr("Les compagnies choisies quittent leur héros et restent sur place.") if z == "free" else tr("Place les compagnies choisies : %s.") % words.to_lower()) + tr("\nCoût : %s.") % cost)
	slots.append(sl)


func _add_company(u: Dictionary) -> void:
	var g := main.game
	var c := UnitCard.of(g, u, zoom(main.hud.small))
	var id: int = u.id
	c.set_meta("unit", id)
	c.chosen = main.sel_units.has(id)
	var state := ""
	if u.get("garrison", false):
		c.zone = "garrison"
		state = tr("En garnison : défend la capitale. Un héros sur place peut la prendre.")
	elif u.get("stuck", false):
		c.zone = "free"
		c.state_icon = "warn"
		c.state_red = true
		state = tr("Immobilisée : un de vos héros doit venir la chercher.")
	elif u.get("hero", -1) < 0:
		c.zone = "free"
		state = tr("Sans héros : reste sur place.") if u.fac == main.acting_house else tr("Fournie par %s, votre alliée.") % g.the(u.fac)
	else:
		c.zone = "hero"
		state = "Sous %s." % g.hero(u.hero).get("name", tr("un héros"))
	c.set_meta("zone_key", _zone_key(u))
	c.set_meta("zone_name", zone_name(g, u))
	if c.cohesion <= 1:
		c.state_icon = "warn"
		c.state_red = true
	c.say(tr(GameData.UNITS[u.type].n), tr("Attaque %d, Défense %d, Cohésion %d sur %d.\n%s\n%s") % [c.attack, c.defence, g.coh_of(u), GameData.COH_MAX, state,
		tr("Clic : désélectionner.") if c.chosen else tr("Clic : sélectionner.")])
	c.pressed.connect(func() -> void:
		if not main.my_turn():
			main.snack(tr("Ce n'est pas votre tour."), "warn")
			return
		if main.sel_units.has(id):
			main.sel_units.erase(id)
		else:
			main.sel_units[id] = true
		main.sfx.play("select")
		main.refresh())
	cards.append(c)


## What a card stands for: its zone, and the hero when it is under one.
static func _zone_key(u: Dictionary) -> String:
	return "garrison" if u.get("garrison", false) else "hero%d" % int(u.hero) if u.get("hero", -1) >= 0 and not u.get("stuck", false) else "free"


## Written on the bar of its group: the hero's title, « Sans héros », « Garnison ».
static func zone_name(g: Game, u: Dictionary) -> String:
	if u.get("garrison", false):
		return Lang.t("Garnison")
	if u.get("hero", -1) >= 0 and not u.get("stuck", false):
		return String(g.hero(u.hero).get("name", Lang.t("Héros"))).get_slice(" de ", 0)
	return Lang.t("Sans héros")


## Companies that changed zone since the last fill: their card flashes, the bar of their new group pulses.
func _note_changes() -> void:
	var now := {}
	for c in cards:
		if not c.has_meta("unit"):
			continue
		var id: int = c.get_meta("unit")
		var k: String = c.get_meta("zone_key")
		now[id] = k
		if _zones.has(id) and _zones[id] != k and KitButton.animate:
			c.flash_col = UnitCard.zone_col(c.zone).lightened(0.35)
			c.create_tween().tween_method(func(v: float) -> void:
				c.flash = v
				c.queue_redraw(), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_pulse[k] = 1.0
	_zones = now


func _pop(n: Control) -> void:
	if not KitButton.animate or not is_instance_valid(n):
		return
	n.pivot_offset = n.size / 2.0
	n.scale = Vector2(0.86, 0.86)
	n.modulate.a = 0.0
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "modulate:a", 1.0, 0.15)


func _fill_recruits() -> void:
	var g := main.game
	var me := main.acting_house
	var p := main.sel_prov
	_title.text = tr("Recruter à %s") % g.provinces[p].name
	_note.text = tr("Choisissez une compagnie. Elle arrivera au tour %d.") % (g.turn + 1)
	_garrison.visible = g.provinces[p].capital
	for t: String in g.recruitable_types():
		var u: Dictionary = GameData.UNITS[t]
		var c := UnitCard.make(me, t, UnitCard.PIPS, 0.84 if main.hud.phone else 0.74 if main.hud.small else 1.0)
		var why := g.recruit_reason(me, p, t)
		c.price = u.c
		c.dim = why != ""
		c.note = tr("%d sur %d en jeu") % [g.count_type(me, t), g.type_limit(me, t)]
		c.say(u.n, tr("Attaque %d, Défense %d. Coût : 1 Action et %d Richesses.\n%s") % [u.a, u.d, u.c, main.hints.tip(t).get_slice("\n", 1)])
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
		_note.text = tr("Arrive au tour %d") % (g.turn + 1)
		if _pick != "" and g.recruit_reason(me, p, _pick) != "":
			_pick = ""
		_hire.refuse("" if _pick != "" else tr("Choisissez d'abord une compagnie."))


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


func _process(delta: float) -> void:
	for id: Variant in _slide.keys():
		_slide[id].t += delta
		if _slide[id].t >= SLIDE:
			_slide.erase(id)
	for k: Variant in _pulse.keys():
		_pulse[k] = maxf(0.0, _pulse[k] - delta / 0.9)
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


## Under the hero's plate, slightly fanned, or under the circle of the place: one group per
## zone (hero, no hero, garrison), each with its bar.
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
	var apart := 0.0   # room the groups take between them
	for i in range(1, all.size()):
		if not staged and _zone_of(all[i]) != _zone_of(all[i - 1]):
			apart += GROUP_GAP
	if cards.size() > 1 and not staged:   # the cards close up; the places for them never do
		var room := widest() - apart
		step = minf(step, (room - one.x) / (cards.size() - 1))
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
	var xs: Array[float] = [0.0]   # left edge of each card, groups apart and places at full width
	for i in range(1, all.size()):
		var by := step if all[i] is UnitCard and all[i - 1] is UnitCard else one.x + GAP
		xs.append(xs[-1] + by + (GROUP_GAP if _zone_of(all[i]) != _zone_of(all[i - 1]) else 0.0))
	var row := xs[-1] + one.x
	_groups.clear()
	for i in all.size():
		var from := i - (all.size() - 1) / 2.0
		all[i].size = one
		all[i].pivot_offset = one / 2.0
		all[i].rotation_degrees = from * TILT if staged else 0.0
		var up := 12.0 if all[i] is UnitCard and (all[i] as UnitCard).chosen else 0.0
		var to := (top + Vector2(from * step - one.x / 2.0 if staged else xs[i] - row / 2.0, LIFT - up)).round()
		if all[i] is UnitCard and all[i].has_meta("unit"):
			var id: int = all[i].get_meta("unit")
			var rel := to - top   # against the row, so that a camera move is no glide
			if _seen.has(id) and KitButton.animate and not _slide.has(id) and (_seen[id] as Vector2).distance_to(rel) > 6.0:
				_slide[id] = {"from": _seen[id] - rel, "t": 0.0}
			_seen[id] = rel
			if _slide.has(id):
				var e: float = 1.0 - pow(1.0 - clampf(_slide[id].t / SLIDE, 0.0, 1.0), 3.0)
				to += ((_slide[id].from as Vector2) * (1.0 - e)).round()
		all[i].position = to
		if all[i] is UnitCard and not staged:
			var c := all[i] as UnitCard
			var k: String = c.get_meta("zone_key", "")
			if _groups.is_empty() or _groups[-1].key != k:
				_groups.append({"key": k, "zone": c.zone, "name": c.get_meta("zone_name", ""), "x0": to.x, "x1": to.x + one.x, "y": top.y + LIFT + one.y + 4.0})
			else:
				_groups[-1].x1 = to.x + one.x
	_layer.queue_redraw()
	queue_redraw()


func _zone_of(c: Control) -> String:
	if c is UnitCard:
		return (c as UnitCard).get_meta("zone_key", "")
	return "slot"


func widest() -> float:
	if main.hud.phone:   # between the line of heroes and the row of screens
		var till := main.hud.more.position.x - 90.0 if main.hud.more.visible else main.hud.screens.position.x   # « Plus » open: its panel and the arrows
		return clampf(till - main.hud.left_end() - 2.0 * Hud.CLEAR, LEAST * (0.7 if main.hud.more.visible else 1.0), MOST)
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


## Ends every glide, flash and pulse at once (screenshots, tests).
func settle() -> void:
	_slide.clear()
	_pulse.clear()
	for c in cards:
		c.flash = 0.0
	for sl in slots:
		sl.scale = Vector2.ONE
		sl.modulate.a = 1.0
	_lay()


## The bar under a group: what its companies are, once, in words and with a sign.
func _bar(ci: CanvasItem, gr: Dictionary) -> void:
	var col := UnitCard.zone_col(gr.zone)
	var pulse: float = _pulse.get(gr.key, 0.0)
	var label: String = gr.name
	if main.hud.phone and gr.zone == "free":
		label = tr("Libre")
	var fs := UITheme.FS_SMALL + 2
	var tw := Paint.width(label, UITheme.sans_bold, fs) + 24.0
	var wide := maxf(float(gr.x1) - float(gr.x0), tw + 16.0)
	var r := Rect2((float(gr.x0) + float(gr.x1)) / 2.0 - wide / 2.0, gr.y, wide, BAR_H)
	ci.draw_style_box(UITheme.box(col.lightened(pulse * 0.3), 9, Vector4.ZERO, UITheme.GOLD_HI if pulse > 0.0 else UITheme.INK, 2 + int(pulse * 2.0)), r.grow(pulse * 3.0))
	var x0 := r.position.x + (r.size.x - tw) / 2.0
	Paint.icon(ci, Vector2(x0 + 9.0, r.position.y + BAR_H / 2.0), UnitCard.zone_icon(gr.zone), 16, UITheme.IVORY)
	Paint.text(ci, Vector2(x0 + 24.0, r.position.y + BAR_H / 2.0 - UITheme.sans_bold.get_height(fs) / 2.0), label, UITheme.sans_bold, fs, UITheme.IVORY)


## Draws the bars on ci (the layer above the cards).
func draw_bars(ci: CanvasItem) -> void:
	if recruiting or (main.hud.phone and main.hud.sheet.visible):
		return
	for gr: Dictionary in _groups:
		_bar(ci, gr)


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


## Overlay of the hand: the bars of the groups, above their cards.
class BarLayer extends Control:
	var hand: CompanyHand


	func _init(h: CompanyHand) -> void:
		hand = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


	func _draw() -> void:
		hand.draw_bars(self)
