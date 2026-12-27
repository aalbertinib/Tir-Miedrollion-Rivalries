class_name StatChart
extends Control
## One statistic of every house turn by turn: the house in front thick, the others faded.
## Dragging sets the turn of the StatView. Modes: values, gap to the first, rank.

const L := 44.0
const T := 30.0
const B := 26.0

var view: StatView
var stat := ""
var mode := "val"
var _drag := false


func _init(v: StatView, k: String, m: String) -> void:
	view = v
	stat = k
	mode = m
	custom_minimum_size.y = 96.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HSIZE
	add_to_group("keeps_slide")
	tooltip_text = tr("%s\nGlissez pour changer de tour.") % StatView.name_of(k)
	v.cursor_moved.connect(queue_redraw)
	v.focus_changed.connect(queue_redraw)


func _right() -> float:
	return 112.0 if size.x > 420.0 else 76.0


func _at(f: String, i: int) -> float:
	match mode:
		"gap":
			return float(view.value(stat, f, i) - view.lead(stat, i))
		"rank":
			return float(view.order.size() + 1 - view.rank(stat, f, i))
	return float(view.value(stat, f, i))


func _gui_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = mb.pressed
		if mb.pressed:
			_aim(mb.position.x)
		accept_event()
	elif ev is InputEventMouseMotion and _drag:
		_aim((ev as InputEventMouseMotion).position.x)
		accept_event()


func _aim(px: float) -> void:
	var n := view.count()
	if n > 1:
		view.set_cursor(clampi(roundi((px - L) / maxf(size.x - L - _right(), 1.0) * (n - 1)), 0, n - 1))


func _draw() -> void:
	var n := view.count()
	var houses := view.houses()
	var area := Rect2(L, T, size.x - L - _right(), size.y - T - B)
	var lo := 0.0
	var hi := 1.0
	if mode == "rank":
		lo = 0.6
		hi = view.order.size() + 0.4
	else:
		for f: String in houses:
			for i in n:
				lo = minf(lo, _at(f, i))
				hi = maxf(hi, _at(f, i))
		if mode == "gap":
			hi = maxf(hi, 1.0)
	var ticks: Array = []
	if mode == "rank":
		for r in view.order.size():
			ticks.append(float(view.order.size() - r))
	else:
		var step := _tick((hi - lo) / 3.0)
		var v := ceili(lo / step) * step
		while v <= hi:
			ticks.append(float(v))
			v += step
		if mode != "gap":
			hi = maxf(hi, ticks.back() if not ticks.is_empty() else hi)
	var px := func(i: int) -> float: return area.position.x + (area.size.x * i / float(n - 1) if n > 1 else area.size.x / 2.0)
	var py := func(v: float) -> float: return area.end.y - area.size.y * (v - lo) / maxf(hi - lo, 0.001)
	for t: float in ticks:
		var y: float = py.call(t)
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), UITheme.INK_LINE, 1.0)
		var words := str(roundi(view.order.size() + 1 - t)) if mode == "rank" else str(roundi(t))
		Paint.text(self, Vector2(0, y - 11.0), words, UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT, L - 8.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var every := maxi(1, ceili(n / 10.0))
	for i in n:
		if i % every == 0 or i == n - 1:
			var t := str(i + 1) if i < n - 1 or n == 1 or not view.over else "fin"
			Paint.text(self, Vector2(px.call(i) - 24.0, area.end.y + 4.0), t, UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT, 48.0, HORIZONTAL_ALIGNMENT_CENTER)
	var cx: float = px.call(view.cur)
	draw_line(Vector2(cx, area.position.y), Vector2(cx, area.end.y), UITheme.INK_SOFT, 1.5)
	var front := view.shown()
	var order := houses.filter(func(f: String) -> bool: return f != front)
	order.append(front)
	for f: String in order:
		var on := f == front
		var col := StatView.dye(f)
		var line_col := Color(col, 1.0 if on else 0.32)
		var pts := PackedVector2Array()
		for i in n:
			pts.append(Vector2(px.call(i), py.call(_at(f, i))))
		if pts.size() >= 2:
			draw_polyline(pts, line_col, 5.0 if on else 2.0, true)
		draw_circle(pts[view.cur], 6.0 if on else 3.5, line_col, true, -1.0, true)
	var ft := view.value(stat, front, view.cur)
	var rk := view.rank(stat, front, view.cur)
	Paint.text(self, Vector2(0, 0), StatView.name_of(stat), UITheme.sans_bold, UITheme.FS_NOTE, UITheme.INK)
	Paint.text(self, Vector2(0, 0), "%s : %d · %s" % [view.nm(front), ft, StatView.ord(rk)], UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT, size.x, HORIZONTAL_ALIGNMENT_RIGHT)
	var end_y: float = py.call(_at(front, n - 1))
	var end_words := "%s %s" % [view.nm(front), _end_figure(front, n - 1)]
	Paint.text(self, Vector2(area.end.x + 8.0, end_y - 11.0), end_words, UITheme.sans_bold, UITheme.FS_SMALL, StatView.dye(front), _right() - 8.0)


func _end_figure(f: String, i: int) -> String:
	match mode:
		"gap":
			var g := view.value(stat, f, i) - view.lead(stat, i)
			return tr("en tête") if g == 0 else str(g)
		"rank":
			return StatView.ord(view.rank(stat, f, i))
	return str(view.value(stat, f, i))


static func _tick(raw: float) -> int:
	var t := 1
	while t * 5 <= raw:
		t *= 10
	return t if t >= raw else (t * 2 if t * 2 >= raw else t * 5)
