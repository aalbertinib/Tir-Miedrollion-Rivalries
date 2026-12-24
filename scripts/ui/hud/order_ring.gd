class_name OrderRing
extends Control
## Circle on the place chosen, with its orders as counters around it. Follows the map when
## it moves; gives way while a march is being aimed.

const NEAR := 88.0        # radius of the circle
const FAR := 146.0        # counters' centres
const START := -2.75      # first counter, radians (left, a little above)

var main: Main
var tokens: Array[CommandTile] = []
var stop: CommandTile     # « Annuler » while aiming
var _at := Vector2.INF
var _tint := UITheme.GOLD
var _key := []            # what the counters were built from


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stop = CommandTile.token("close", "Annuler", func() -> void:
		main.orders.cancel_mode()
		main.refresh(), "Abandonne ce déplacement. Rien n'est dépensé si personne n'a bougé.\nRaccourci : Échap")
	stop.visible = false
	add_child(stop)


## Province under the circle (-1: none).
func place() -> int:
	if main.sel_kind == "hero":
		return main.game.hero(main.sel_hero).get("prov", -1)
	return main.sel_prov


func fill() -> void:
	var orders := main.order_list.current()
	if main.hud.hand.recruiting:
		orders.clear()
	var key := [main.sel_kind, main.sel_hero, place(), main.sel_units.keys()]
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
			var t := CommandTile.token(o.icon, o.name, o.play, o.body, o.reason, o.key)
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
		stop.position = Vector2((size.x - stop.size.x) / 2.0, size.y - main.map.banner_bottom - maxf(116.0, main.map.banner.size.y + 9.0) - stop.size.y)   # clear of a three-line banner
	var p := place()
	var at := main.map.to_screen(main.game.provinces[p].pos) if p >= 0 else Vector2.INF
	if at == _at:
		return
	_at = at
	var on := p >= 0 and Rect2(Vector2.ZERO, size).grow(60.0).has_point(at)
	for t in tokens:
		t.visible = on
	queue_redraw()
	if not on:
		return
	var step := minf(0.84, TAU / maxf(1.0, tokens.size()))
	var c := at
	var safe := main.hud.free_rect().grow_individual(-190, -170, -190, -150)
	if safe.size.x > 0.0 and safe.size.y > 0.0:
		c = at.clamp(safe.position, safe.end)
	var foes := main.hud.foes
	if foes.visible and Rect2(c - Vector2(190, 170), Vector2(380, 320)).intersects(foes.get_rect()):   # no order under their cards
		c.x = maxf(minf(c.x, foes.position.x - 200.0), safe.position.x)
	for i in tokens.size():
		var t := tokens[i]
		t.size = t.get_combined_minimum_size()
		var a := START + step * i
		var o := c + Vector2(cos(a) * FAR * 1.08, sin(a) * FAR)
		t.position = (o - Vector2(t.size.x / 2.0, t.side / 2.0)).round()


func _draw() -> void:
	if _at == Vector2.INF or place() < 0 or main.mode != "":
		return
	draw_arc(_at, NEAR, 0, TAU, 96, Color(0, 0, 0, 0.45), 7.0, true)
	draw_arc(_at, NEAR, 0, TAU, 96, _tint, 3.5, true)
