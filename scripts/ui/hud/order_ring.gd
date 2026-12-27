class_name OrderRing
extends Control
## Orders of the hero or place chosen, as counters in an arc above it. Follows the map when it moves; gives way while a march is being aimed.

const FAR := 225.0                   # counters' centres
const FAR_SMALL := 194.0             # the same in a small window: names keep clear of the next counter
const FAR_PHONE := 164.0
const STEP_PHONE := deg_to_rad(34.0)
const STEP_MANY := deg_to_rad(28.0)   # phone, a hero beside the open « Plus »
const STEP_FULL := deg_to_rad(30.0)   # phone: AT_HAND counters, on a wider arc
const WIDE_FULL := 215.0
const LIFT_FULL := 10.0             # phone: its ends stay above the arrows beside the name
const BIG := 86.0                    # phone: the order that matters most, at the top of the arc, then the others
const SIDE := 72.0
const AT_HAND := 7                   # phone: counters the arc holds, « Plus » among them
const BESIDE := 3                    # phone: orders left round the hero while « Plus » is open
const FIRST := ["travel", "attack", "quest", "influence", "recruit", "duel", "ether", "move", "supply", "potion", "garrison", "flag_down", "check", "swap", "letter", "sell"]
const LONG := 88.0                   # a name this wide would touch the next one
const STEP := deg_to_rad(33.2)       # between two counters
const SPREAD := deg_to_rad(222.0)    # widest arc
const SPREAD_WIDE := deg_to_rad(200.0)   # the same over a wide hand

var main: Main
var tokens: Array[CommandTile] = []
var stop: CommandTile     # « Annuler » while aiming
var go: CommandTile       # phone: « Voyager », plays the march aimed at
var more: CommandTile     # phone: « Plus »
var _at := Vector2.INF
var _there := Vector2.INF   # the place itself, on screen
var _tint := UITheme.GOLD
var _first: Order         # phone: the order that matters most
var _key := []            # what the counters were built from


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stop = CommandTile.token("close", tr("Annuler"), func() -> void:
		main.orders.cancel_mode()
		main.refresh(), tr("Annule ce déplacement, sans aucun coût.\nRaccourci : Échap"))
	stop.visible = false
	add_child(stop)
	if main.hud.phone:
		go = CommandTile.token("check", tr("Voyager"), main.orders.confirm_aim, tr("Part pour la province touchée.")).sized(94.0)
		go.hue = UITheme.GOLD
		more = CommandTile.token("next", tr("Plus"), func() -> void:
			main.hud.open_more(not main.hud.more.open), tr("Les autres ordres, et pourquoi certains sont impossibles.")).sized(SIDE)
		stop.sized(SIDE)
		for t: CommandTile in [go, more, stop]:
			t.touch = 4.0
			t.visible = false
		add_child(go)
		add_child(more)


static func far(small: bool) -> float:
	return FAR_SMALL if small else FAR


## Distance of the counters: farther when there are more than the arc holds, long names in a small window, two-line names in a small window or among many.
func radius() -> float:
	if main.hud.phone:
		return FAR_PHONE
	var small := main.hud.small
	var wide := tokens.any(func(t: CommandTile) -> bool: return small and t.get_combined_minimum_size().x > LONG or (small or tokens.size() > 6) and t.caption.contains("\n"))
	return far(main.hud.small) * maxf(1.0, STEP * (tokens.size() - 1) / spread()) * (1.1 if wide else 1.0)


## Computer: a hand of 4 cards or more comes up beside the arc, whose ends stay above it.
func spread() -> float:
	var wide: bool = not main.hud.phone and main.sel_kind == "hero" and main.game.hero_cmd(main.game.hero(main.sel_hero)) >= 4
	return SPREAD_WIDE if wide else SPREAD


## Phone: the arc holds all it can.
func full() -> bool:
	return main.hud.phone and tokens.size() + int(more.visible) >= AT_HAND


## The same distance, sideways.
func reach_x() -> float:
	return WIDE_FULL if full() else radius()


static func side(small: bool) -> float:
	return 82.0 if small else 98.0


## Province under the circle (-1: none).
func place() -> int:
	return main.hud.place_chosen()


func fill() -> void:
	var orders := main.order_list.current()
	if main.hud.hand.recruiting or (main.hud.phone and main.hud.sheet.visible):
		orders.clear()
	if main.sel_kind == "hero":   # a hero's orders: only those possible now
		orders = orders.filter(func(o: Order) -> bool: return o.allowed())
	if main.hud.phone:
		orders = _at_hand(orders)
	else:
		orders = _one_attack(orders, 3, true)   # more names round the hero would crowd the arc
	var key := [main.sel_kind, main.sel_hero, place(), main.sel_units.keys(), main.hud.small]
	for o in orders:
		key.append([o.icon, o.name, o.reason, o.body])
	var focus := -1
	for i in tokens.size():
		if tokens[i].has_focus(true):
			focus = i
	if key != _key:
		var fresh: bool = _key.is_empty() or key[0] != _key[0] or key[1] != _key[1] or key[2] != _key[2]
		_key = key
		for t in tokens:
			remove_child(t)
			t.queue_free()
		tokens.clear()
		for o in orders:
			var t := CommandTile.token(o.icon, o.name, o.play, o.body, o.reason, o.key).sized(side(main.hud.small))
			if main.hud.phone:
				_under_thumb(t, o, o == _first)
			add_child(t)
			tokens.append(t)
		if focus >= 0 and focus < tokens.size():
			tokens[focus].grab_focus()
		if fresh and main.settings.anim:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, UITheme.T_SHEET)
	_tint = UITheme.GOLD
	if main.sel_kind == "hero" and main.game.active_hero == main.sel_hero and main.game.hap > 0:
		_tint = UITheme.ETHER
	elif place() >= 0 and not main.game.battle_targets(main.acting_house, place()).is_empty():
		_tint = UITheme.DANGER
	stop.visible = main.mode == "hero_move"
	if go:
		go.visible = stop.visible and main.orders.aim >= 0
	_at = Vector2.INF
	_follow()


func _process(_delta: float) -> void:
	var a := main.hud.commands_alpha() if main.game != null else 1.0
	visible = a > 0.02
	modulate.a = a
	if visible:
		_follow()


## From `least` enemy camps on: one « Attaquer » counter, then whom; refused with the first reason when
## none can be attacked now. locked: refused attacks count too.
func _one_attack(all: Array[Order], least: int, locked := false) -> Array[Order]:
	var foes: Array[Order] = all.filter(func(o: Order) -> bool: return o.icon == "attack" and (locked or o.allowed()))
	if foes.size() < least:
		return all
	var open: Array[Order] = foes.filter(func(o: Order) -> bool: return o.allowed())
	var at := all.find(foes[0])
	all = all.filter(func(o: Order) -> bool: return o not in foes)
	all.insert(at, Order.make("attack", tr("Attaquer"), tr("%d camps ennemis ici : choisissez lequel.") % foes.size(), main.ask.choose.bind(tr("Attaquer qui ?"), tr("Vos chances, avant de préparer la bataille."), foes), "" if not open.is_empty() else foes[0].reason))
	return all


## Phone: the few orders to show, most useful first; the rest goes to « Plus ».
func _at_hand(all: Array[Order]) -> Array[Order]:
	var near: Array[Order] = []
	var rest: Array[Order] = []
	all = _one_attack(all, 2)
	for o in all:
		if _rank(o) >= 0 and (o.allowed() or main.sel_kind == "hero") and not (main.sel_kind == "hero" and o.icon == "garrison"):   # moves of chosen companies wait behind « Plus »   # a hero's: all of them, as on a computer
			near.append(o)
		else:
			rest.append(o)
	near.sort_custom(func(a: Order, b: Order) -> bool: return _rank(a) + (0 if a.allowed() else 100) < _rank(b) + (0 if b.allowed() else 100))
	_first = near[0] if not near.is_empty() and near[0].allowed() else null
	var room := AT_HAND if rest.is_empty() and near.size() <= AT_HAND else AT_HAND - 1
	if main.hud.more.open and (not rest.is_empty() or near.size() > room):   # the list needs the arc's room
		room = BESIDE
	rest = near.slice(room) + rest
	near = near.slice(0, room)
	near = _best_on_top(near, 1 if not rest.is_empty() else 0)
	if rest.is_empty():
		main.hud.more.open = false
	main.hud.more.show_orders(rest)
	more.visible = not rest.is_empty()
	more.icon = "down" if main.hud.more.open else "next"
	more.set_caption(tr("Fermer") if main.hud.more.open else tr("Plus"))
	more.queue_redraw()
	return near


## Place of an order among the useful ones, the hero's journey first; -1: behind « Plus ».
static func _rank(o: Order) -> int:
	return FIRST.find("travel" if o.icon == "move" and o.name == Lang.t("Voyager") else o.icon)


## The first order at the top of the arc, the next ones on either side; after: tiles that end the arc.
static func _best_on_top(near: Array[Order], after: int) -> Array[Order]:
	var spots := range(near.size())
	var top := (near.size() + after - 1) / 2.0
	spots.sort_custom(func(a: int, b: int) -> bool: return absf(a - top) < absf(b - top))
	var out: Array[Order] = near.duplicate()
	for i in near.size():
		out[spots[i]] = near[i]
	return out


func _under_thumb(t: CommandTile, o: Order, first: bool) -> void:
	var strong := first and (o.icon in ["attack", "quest", "influence", "recruit"] or o.name == Lang.t("Voyager"))
	t.sized(BIG if strong or o.odds != "" else SIDE)
	t.touch = 4.0
	if o.odds != "":
		t.inside = o.odds
		t.hue = UITheme.WAX
		t.set_caption(o.label())
	elif strong:
		t.hue = UITheme.GOLD
	if o.icon == "influence":   # with whom: in its bubble
		t.set_caption(o.name.get_slice("\n", 0))


## The cards beside it moved: placed anew.
func refit() -> void:
	_at = Vector2.INF
	_follow()


## Counters go round the place, kept inside the free part of the window.
func _follow() -> void:
	if main.map == null or main.game == null:
		return
	if main.hud.phone and stop.visible:
		_by_goal()
		return
	if stop.visible:
		stop.size = stop.get_combined_minimum_size()
		var b := main.map.banner.get_global_rect()
		var beside := Vector2(b.end.x + 14.0, b.get_center().y - stop.size.y / 2.0)   # level with the prompt, never over the map's middle
		var room := size.x - main.hud.corner.size.x - stop.size.x - 20.0
		var before := Vector2(b.position.x - stop.size.x - 14.0, beside.y)
		if main.map.banner.visible and beside.x < room and beside.y + stop.size.y < size.y:
			stop.position = beside
		elif main.map.banner.visible and before.x > 20.0 and before.y + stop.size.y < size.y:
			stop.position = before
		else:
			stop.position = Vector2((size.x - stop.size.x) / 2.0, size.y - main.map.banner_bottom - maxf(116.0, main.map.banner.size.y + 9.0) - stop.size.y)   # clear of a three-line banner
	var p := place()
	var c := main.hud.focus_point()
	var there := main.map.to_screen(main.game.provinces[p].pos) if p >= 0 else Vector2.INF
	if there != _there:
		_there = there
		queue_redraw()
	if c == _at:
		return
	_at = c
	var arc := tokens.duplicate()
	if more and more.visible:
		arc.append(more)
	for t: CommandTile in arc:
		t.visible = p >= 0
	queue_redraw()
	if p < 0:
		return
	var k := main.hud.reach()
	var step := minf(STEP if not main.hud.phone else STEP_FULL if full() else STEP_MANY if main.hud.more.open and main.sel_kind == "hero" and arc.size() < 5 else STEP_PHONE, spread() / maxf(1.0, arc.size() - 1))
	for i in arc.size():
		var t: CommandTile = arc[i]
		t.size = t.get_combined_minimum_size()
		var a := -PI / 2.0 + step * (i - (arc.size() - 1) / 2.0)
		var o := c + Vector2(0, 15.0 * k - (LIFT_FULL if main.hud.phone and arc.size() >= 6 else 0.0)) + Vector2(cos(a) * reach_x(), sin(a) * radius())
		t.position = (o - Vector2(t.size.x / 2.0, t.side / 2.0)).round()
		if main.hud.phone:
			t.position.y = maxf(t.position.y, 2.0)


## Phone, a journey aimed: « Annuler » and « Voyager » over the province touched, on the map; without
## one yet, « Annuler » alone in the corner.
func _by_goal() -> void:
	for t: CommandTile in [stop, go]:
		t.size = t.get_combined_minimum_size()
	if not go.visible:
		stop.position = (size - stop.size - Vector2(16.0, 6.0)).round()
		return
	var at := main.map.to_screen(main.game.provinces[main.orders.aim].pos)
	var wide := stop.size.x + 14.0 + go.size.x
	var y := at.y - 46.0 - go.size.y
	if y < 58.0:   # no room above
		y = at.y + 40.0
	var from := Vector2(clampf(at.x - wide / 2.0, 80.0, maxf(80.0, size.x - wide - 16.0)), clampf(y, 58.0, maxf(58.0, main.hud.screens.position.y - go.size.y - 8.0)))
	stop.position = (from + Vector2(0, go.side - stop.side)).round()
	go.position = (from + Vector2(stop.size.x + 14.0, 0)).round()


func _draw() -> void:
	if _at == Vector2.INF or place() < 0 or main.mode != "" or main.hud.hand.recruiting:
		return
	if _there.distance_to(_at) > 24.0:   # held back from an edge: a thread to the place
		draw_line(_at, _there, Color(_tint, 0.7), 2.5, true)
		draw_circle(_there, 6.0, _tint, true, -1.0, true)
