class_name OrderRing
extends Control
## Orders of the hero or place chosen, as counters in an arc above it. Follows the map when it moves; gives way while a march is being aimed.

const FAR := 225.0                   # counters' centres
const FAR_SMALL := 194.0             # the same in a small window: names keep clear of the next counter
const FAR_PHONE := 165.0             # phone: the arc keeps inside the little height there is
const LONG := 88.0                   # a name this wide would touch the next one
const STEP := deg_to_rad(33.2)       # between two counters
const SPREAD := deg_to_rad(222.0)    # widest arc

var main: Main
var tokens: Array[CommandTile] = []
var stop: CommandTile     # « Annuler » while aiming
var _at := Vector2.INF
var _there := Vector2.INF   # the place itself, on screen
var _tint := UITheme.GOLD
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


static func far(small: bool) -> float:
	return FAR_SMALL if small else FAR


## Distance of the counters: farther when there are more than the arc holds, or long or two-line names in a small window.
func radius() -> float:
	var wide := main.hud.small and tokens.any(func(t: CommandTile) -> bool: return t.get_combined_minimum_size().x > LONG or t.caption.contains("\n"))
	if docked():
		return 70.0   # nothing round the hero but its cards
	return (FAR_PHONE if main.hud.phone else far(main.hud.small)) * maxf(1.0, STEP * (tokens.size() - 1) / SPREAD) * (1.1 if wide else 1.0)


static func side(small: bool) -> float:
	return 54.0 if small else 66.0


## Phone, « Sous le pouce »: the counters lie in a row over the line of heroes, ending by the
## corner's tiles, under the right thumb.
func docked() -> bool:
	return main.hud.phone and main.settings.get("cmd_place", "dock") == "dock"


## Province under the circle (-1: none).
func place() -> int:
	return main.hud.place_chosen()


func fill() -> void:
	var orders := main.order_list.current()
	if main.hud.hand.recruiting:
		orders.clear()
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
	_at = Vector2.INF
	_follow()


func _process(_delta: float) -> void:
	var a := main.hud.commands_alpha() if main.game != null else 1.0
	visible = a > 0.02
	modulate.a = a
	if visible:
		_follow()


## The cards beside it moved: placed anew.
func refit() -> void:
	_at = Vector2.INF
	_follow()


## Counters go round the place, kept inside the free part of the window.
func _follow() -> void:
	if main.map == null or main.game == null:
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
	if docked():
		_dock()
		return
	var k := main.hud.reach()
	var step := minf(STEP, SPREAD / maxf(1.0, tokens.size() - 1))
	for i in tokens.size():
		var t := tokens[i]
		t.size = t.get_combined_minimum_size()
		var a := -PI / 2.0 + step * (i - (tokens.size() - 1) / 2.0)
		var o := c + Vector2(0, 15.0 * k) + Vector2(cos(a), sin(a)) * radius()
		t.position = (o - Vector2(t.size.x / 2.0, t.side / 2.0)).round()


## Right to left from the corner's tiles, over the line of heroes; a second row above when full.
func _dock() -> void:
	for t: Array in _dock_spots():
		var tok: CommandTile = t[0]
		tok.size = tok.get_combined_minimum_size()
		tok.position = t[1]


## [counter, position] of each docked counter, from their sizes alone.
func _dock_spots() -> Array:
	var hud := main.hud
	var right := hud.corner.position.x - 12.0
	var low := hud.bench.position.y - 8.0
	var x := right
	var y := low
	var tall := 0.0
	var out := []
	for i in range(tokens.size() - 1, -1, -1):
		var sz := tokens[i].get_combined_minimum_size()
		tall = maxf(tall, sz.y)
		if x - sz.x < 12.0:
			x = right
			y -= tall + 6.0
		x -= sz.x
		out.append([tokens[i], Vector2(x, y - sz.y).round()])
		x -= 10.0
	return out


## Top of the docked counters (the line of heroes when there are none).
func dock_top() -> float:
	var y := main.hud.bench.position.y - 8.0
	for t: Array in _dock_spots():
		y = minf(y, (t[1] as Vector2).y)
	return y


func _draw() -> void:
	if _at == Vector2.INF or place() < 0 or main.mode != "" or main.hud.hand.recruiting:
		return
	if docked():
		return
	if _there.distance_to(_at) > 24.0:   # held back from an edge: a thread to the place
		draw_line(_at, _there, Color(_tint, 0.7), 2.5, true)
		draw_circle(_there, 6.0, _tint, true, -1.0, true)
