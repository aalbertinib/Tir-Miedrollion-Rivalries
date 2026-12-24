class_name OrderRing
extends Control
## Orders of the hero or place chosen, as counters in an arc above it. Follows the map when it moves; gives way while a march is being aimed.

const FAR := 225.0                   # counters' centres
const FAR_SMALL := 194.0             # the same in a small window: names keep clear of the next counter
const BIG := 62.0                    # phone: the order that matters most, then the others, under the thumb
const SIDE := 52.0
const AT_HAND := 3                   # phone: orders in sight, the others behind « Plus »
const FIRST := ["attack", "quest", "influence", "recruit", "duel", "ether", "move", "supply", "potion", "garrison", "flag_down", "swap", "letter", "sell"]
const LONG := 88.0                   # a name this wide would touch the next one
const STEP := deg_to_rad(33.2)       # between two counters
const SPREAD := deg_to_rad(222.0)    # widest arc

var main: Main
var tokens: Array[CommandTile] = []
var stop: CommandTile     # « Annuler » while aiming
var go: CommandTile       # phone: « Voyager », plays the march aimed at
var more: CommandTile     # phone: « Plus »
var _at := Vector2.INF
var _there := Vector2.INF   # the place itself, on screen
var _tint := UITheme.GOLD
var _left := 0.0
var _key := []            # what the counters were built from


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stop = CommandTile.token("close", "Annuler", func() -> void:
		main.orders.cancel_mode()
		main.refresh(), "Annule ce déplacement, sans aucun coût.\nRaccourci : Échap")
	stop.visible = false
	add_child(stop)
	if main.hud.phone:
		go = CommandTile.token("check", "Voyager", main.orders.confirm_aim, "Part pour la province touchée.").sized(66.0)
		go.hue = UITheme.GOLD
		more = CommandTile.token("next", "Plus", func() -> void:
			main.hud.more.open = not main.hud.more.open
			main.hud.sheet_open = false
			main.refresh(), "Les autres ordres, et pourquoi certains sont impossibles.").sized(SIDE)
		stop.sized(SIDE)
		for t: CommandTile in [go, more, stop]:
			t.touch = 4.0
			t.visible = false
		add_child(go)
		add_child(more)


static func far(small: bool) -> float:
	return FAR_SMALL if small else FAR


## Distance of the counters: farther when there are more than the arc holds, or long or two-line names in a small window.
func radius() -> float:
	var wide := main.hud.small and tokens.any(func(t: CommandTile) -> bool: return t.get_combined_minimum_size().x > LONG or t.caption.contains("\n"))
	return far(main.hud.small) * maxf(1.0, STEP * (tokens.size() - 1) / SPREAD) * (1.1 if wide else 1.0)


static func side(small: bool) -> float:
	return 54.0 if small else 66.0


## Province under the circle (-1: none).
func place() -> int:
	return main.hud.place_chosen()


func fill() -> void:
	var orders := main.order_list.current()
	if main.hud.hand.recruiting or (main.hud.phone and main.hud.sheet.recap):
		orders.clear()
	if main.hud.phone:
		orders = _at_hand(orders)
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
				_under_thumb(t, o, tokens.is_empty())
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
	stop.visible = main.mode in ["move", "hero_move"]
	if go:
		go.visible = stop.visible and main.orders.aim >= 0
		go.set_caption("Marcher" if main.mode == "move" else "Voyager")
	_at = Vector2.INF
	_follow()


func _process(_delta: float) -> void:
	var a := main.hud.commands_alpha() if main.game != null else 1.0
	visible = a > 0.02
	modulate.a = a
	if visible:
		_follow()


## Phone: the few orders to show, most useful first; the rest goes to « Plus ».
func _at_hand(all: Array[Order]) -> Array[Order]:
	var near: Array[Order] = []
	var rest: Array[Order] = []
	for o in all:
		if o.allowed() and o.icon in FIRST and not (o.icon == "move" and o.name == "Voyager"):
			near.append(o)
		else:
			rest.append(o)
	near.sort_custom(func(a: Order, b: Order) -> bool: return FIRST.find(a.icon) < FIRST.find(b.icon))
	rest = near.slice(AT_HAND) + rest
	near = near.slice(0, AT_HAND)
	if rest.is_empty():
		main.hud.more.open = false
	main.hud.more.show_orders(rest)
	more.visible = not rest.is_empty()
	more.icon = "down" if main.hud.more.open else "next"
	more.set_caption("Fermer" if main.hud.more.open else "Plus")
	more.queue_redraw()
	return near


func _under_thumb(t: CommandTile, o: Order, first: bool) -> void:
	var strong := first and o.icon in ["attack", "quest", "influence", "recruit"]
	t.sized(BIG if strong else SIDE)
	t.touch = 4.0
	if o.odds != "":
		t.inside = o.odds
		t.hue = UITheme.WAX
		t.set_caption(o.label())
	elif strong:
		t.hue = UITheme.GOLD


## The cards beside it moved: placed anew.
func refit() -> void:
	_at = Vector2.INF
	_follow()


## Counters go round the place, kept inside the free part of the window.
func _follow() -> void:
	if main.map == null or main.game == null:
		return
	if main.hud.phone:
		_line_up()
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
	for t in tokens:
		t.visible = p >= 0
	queue_redraw()
	if p < 0:
		return
	var k := main.hud.reach()
	var step := minf(STEP, SPREAD / maxf(1.0, tokens.size() - 1))
	for i in tokens.size():
		var t := tokens[i]
		t.size = t.get_combined_minimum_size()
		var a := -PI / 2.0 + step * (i - (tokens.size() - 1) / 2.0)
		var o := c + Vector2(0, 15.0 * k) + Vector2(cos(a), sin(a)) * radius()
		t.position = (o - Vector2(t.size.x / 2.0, t.side / 2.0)).round()


## Phone: right to left from the seal, names level with « Fin du tour ».
func _line_up() -> void:
	var seal := main.hud.corner
	var name_y := size.y - 6.0 - UITheme.sans_bold.get_height(UITheme.FS_SMALL)   # where the names start
	var x := seal.position.x - 10.0
	var line: Array[CommandTile] = []
	if stop.visible:   # the seal steps aside
		x = size.x - 16.0
		line.append(go)
		line.append(stop)
	else:
		line.append_array(tokens)
		line.append(more)
	for t in line:
		if not t.visible:
			continue
		t.size = t.get_combined_minimum_size()
		x -= t.size.x
		t.position = Vector2(x, name_y - t.side - 7.0).round()
		x -= 8.0
	_left = x


## Phone: where the line of orders starts, the room left of it is for what is chosen.
func left() -> float:
	return _left


func _draw() -> void:
	if _at == Vector2.INF or place() < 0 or main.mode != "" or main.hud.hand.recruiting:
		return
	if main.hud.phone:
		return
	if _there.distance_to(_at) > 24.0:   # held back from an edge: a thread to the place
		draw_line(_at, _there, Color(_tint, 0.7), 2.5, true)
		draw_circle(_there, 6.0, _tint, true, -1.0, true)
