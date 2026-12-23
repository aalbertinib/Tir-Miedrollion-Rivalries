class_name RankBanners
extends Control
## Top right: one cloth banner per house, first in Prestige on the left and hanging lowest.
## Small window: yours and the first one (or the second, when you lead).

const STEP := 77.0

var main: Main
var by_house := {}      # house -> HouseBanner
var _ranked: Array = []
var _long := {}         # house -> how far its banner hangs at full size
var _small := false


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func fill() -> void:
	var g := main.game
	_ranked = g.order.duplicate()
	_ranked.sort_custom(func(a: String, b: String) -> bool: return g.players[a].pr > g.players[b].pr or g.players[a].pr == g.players[b].pr and g.order.find(a) < g.order.find(b))
	if by_house.keys().size() != g.order.size() or not by_house.has(g.order[0]):
		for c in get_children():
			c.queue_free()
		by_house = {}
		for f: String in g.order:
			var b := HouseBanner.make(f)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_show.bind(f))
			add_child(b)
			by_house[f] = b
	var top: float = maxf(1.0, g.players[_ranked[0]].pr)
	for f: String in _ranked:
		var b: HouseBanner = by_house[f]
		var pr: int = g.players[f].pr
		b.value = str(pr)
		b.mine = f == main.acting_house
		_long[f] = 112.0 + 62.0 * clampf(pr / top, 0.0, 1.0)
		b.tooltip_text = main.explain.house(f)
		b.queue_redraw()


func _show(f: String) -> void:
	var c := main.game.capital_of(f)
	if c >= 0:
		main.select_province(c, true)


func place(view: Vector2, small: bool) -> void:
	_small = small
	var shown: Array = _ranked
	if small and _ranked.size() > 2:
		var me := main.acting_house
		shown = [_ranked[0], me] if _ranked[0] != me else [me, _ranked[1]]
	var k := 0.8 if small else 1.0
	size = Vector2(STEP * k * shown.size(), 190.0 * k)
	position = Vector2(view.x - size.x - 12.0, 0)
	for f: String in by_house:
		var b: HouseBanner = by_house[f]
		b.visible = f in shown
		b.breadth = 66.0 * k
		b.crest_px = 36.0 * k
		b.top_pad = 12.0 * k
		b.length = _long.get(f, 112.0) * k
		b.update_minimum_size()
		b.size = Vector2(b.breadth, b.length)
		b.position = Vector2(shown.find(f) * STEP * k, 0)


func bottom() -> float:
	return 150.0 if _small else 184.0
