class_name MoreOrders
extends PanelContainer
## Phone: the orders that are not under the thumb, and those out of reach with their
## reason. Opened by « Plus », closed by an order, by « Fermer » or by a new choice.

const WIDE := 300.0
const NARROW := 218.0      # small phone: the hero keeps their place beside it

var main: Main
var open := false
static var wide := WIDE
var _grid: GridContainer


func _init(m: Main) -> void:
	main = m
	add_theme_stylebox_override("panel", UITheme.box(UITheme.SURFACE, UITheme.R_CARD, Vector4(12, 8, 12, 8), UITheme.BORDER, 1))
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", UITheme.SP_4)
	_grid.add_theme_constant_override("v_separation", UITheme.SP_1)
	add_child(_grid)
	visible = false
	Swipe.over(self, [Vector2.RIGHT, Vector2.DOWN], func(_way: Vector2) -> void: main.hud.open_more(false))


func show_orders(rest: Array[Order]) -> void:
	visible = open and not rest.is_empty()
	if not visible:
		main.clear_children(_grid)
		return
	wide = WIDE if main.hud.layer.size.x > 1100.0 else NARROW
	rest.sort_custom(func(a: Order, b: Order) -> bool: return a.allowed() and not b.allowed())
	_fill(rest, 0)
	var corner := main.hud.corner
	var room := minf(main.hud.layer.size.y - 160.0, corner.position.y - corner.menu.get_rect().end.y - 14.0)
	if get_combined_minimum_size().y > room:
		_grid.columns = 2
	for brief: int in [1, 2]:   # very small phone: fewer sentences, a tap on a refused order still says why
		if get_combined_minimum_size().y > room:
			_fill(rest, brief)
			_grid.columns = 2
	reset_size()


## brief: 0 every sentence, 1 those of the refused orders, 2 none.
func _fill(rest: Array[Order], brief: int) -> void:
	main.clear_children(_grid)
	var said := {}   # attacks refused for one same reason: said once
	for o in rest:
		if o.icon == "attack" and not o.allowed():
			if said.has(o.reason):
				continue
			said[o.reason] = true
			if rest.filter(func(a: Order) -> bool: return a.icon == "attack" and a.reason == o.reason).size() > 1:
				o = Order.make("attack", tr("Attaquer"), o.body, o.play, o.reason)
		var row := OrderRow.make(o, func() -> void:
			open = false
			o.play.call()
			main.refresh(), brief)
		_grid.add_child(row)
	_grid.add_child(OrderRow.make(Order.make("rules", tr("Règles des ordres"), "", Callable()), main.windows.open_rule.bind(tr("Actions d'Autorité"), "")))
	_grid.columns = 1


## One order: icon, name, and one sentence under it (why not, or what it does).
class OrderRow extends KitButton:
	var order: Order
	var _under := ""

	static func make(o: Order, cb: Callable, brief := 0) -> OrderRow:
		var r := OrderRow.new()
		r.order = o
		r._under = o.reason if o.reason != "" else o.body.get_slice("\n", 0).get_slice(". ", 0).trim_suffix(".") + ("." if o.body != "" else "")
		if brief == 2 or brief == 1 and o.allowed():
			r._under = ""
		r.pressed.connect(cb)
		r.say(o.label().replace("\n", " "), o.body)
		r.refuse(o.reason)
		var h := 22.0 + r._lines() * 20.0 + 10.0
		r.custom_minimum_size = Vector2(MoreOrders.wide, maxf(h, UITheme.HIT + 2.0))
		return r

	func named() -> bool:
		return true

	func _lines() -> int:
		if _under == "":
			return 0
		return clampi(roundi(UITheme.sans.get_multiline_string_size(_under, HORIZONTAL_ALIGNMENT_LEFT, MoreOrders.wide - 42.0, UITheme.FS_SMALL).y / UITheme.sans.get_height(UITheme.FS_SMALL)), 1, 2)

	func _paint(_off: Vector2) -> void:
		if _lift != 0.0 or has_focus(true):
			draw_style_box(UITheme.box(UITheme.CARD, UITheme.R_CTRL, Vector4.ZERO), Rect2(Vector2.ZERO, size))
		var ink := UITheme.DISABLED if disabled else UITheme.TEXT
		Paint.icon(self, Vector2(18, size.y / 2.0), order.icon, 24, ink)
		if disabled:
			Paint.badge(self, Vector2(30, size.y / 2.0 - 12.0), "lock", UITheme.BG, UITheme.MUTED, 9.0)
		var tall := 22.0 + _lines() * 20.0
		var y := (size.y - tall) / 2.0
		Paint.text(self, Vector2(42, y - 1.0), order.name.replace("\n", " "), UITheme.sans_bold, UITheme.FS_NOTE, UITheme.MUTED if disabled else UITheme.TEXT, MoreOrders.wide - 42.0)
		if _under != "":
			draw_multiline_string(UITheme.sans, Vector2(42, y + 21.0 + UITheme.sans.get_ascent(UITheme.FS_SMALL)), _under, HORIZONTAL_ALIGNMENT_LEFT, MoreOrders.wide - 42.0, UITheme.FS_SMALL, 2, UITheme.MUTED)
