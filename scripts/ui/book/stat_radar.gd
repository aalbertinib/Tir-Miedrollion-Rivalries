class_name StatRadar
extends Control
## The statistics chosen as axes, one polygon per house at the turn of the cursor; 100 % is
## the first house. The house in front is filled, the others faded.

var view: StatView
var stats: Array = []


func _init(v: StatView, keys: Array) -> void:
	view = v
	stats = keys
	custom_minimum_size = Vector2(200, 170)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.cursor_moved.connect(queue_redraw)
	v.focus_changed.connect(queue_redraw)


func _draw() -> void:
	var n := stats.size()
	if n < 3:
		return
	var c := size / 2.0
	var rad := maxf(40.0, minf(size.x / 2.0 - 130.0, size.y / 2.0 - 30.0))
	var at := func(j: int, k: float) -> Vector2:
		var a := -PI / 2.0 + TAU * j / n
		return c + Vector2(cos(a), sin(a)) * rad * k
	for k: float in [0.25, 0.5, 0.75, 1.0]:
		var ring := PackedVector2Array()
		for j in n:
			ring.append(at.call(j, k))
		ring.append(ring[0])
		draw_polyline(ring, UITheme.INK_SOFT if k == 1.0 else UITheme.INK_LINE, 1.5 if k == 1.0 else 1.0)
	for j in n:
		draw_line(c, at.call(j, 1.0), UITheme.INK_LINE, 1.0)
		var d: Vector2 = (at.call(j, 1.0) - c).normalized()
		var tip: Vector2 = at.call(j, 1.0) + d * 10.0
		var side := 0.0 if absf(d.x) < 0.3 else signf(d.x)   # sides: the text stands beside the tip, not over it
		var x := tip.x - 60.0 + 60.0 * side
		Paint.text(self, Vector2(x, tip.y - 11.0 + d.y * 12.0), StatView.name_of(stats[j]), UITheme.sans_bold, UITheme.FS_SMALL, UITheme.INK, 120.0, HORIZONTAL_ALIGNMENT_CENTER if side == 0.0 else (HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT))
	var front := view.shown()
	var order := view.houses().filter(func(f: String) -> bool: return f != front)
	order.append(front)
	for f: String in order:
		var on := f == front
		var col := StatView.dye(f)
		var pts := PackedVector2Array()
		for j in n:
			var k: String = stats[j]
			pts.append(at.call(j, maxf(0.02, float(view.value(k, f, view.cur)) / maxf(1.0, view.lead(k, view.cur)))))
		if on:
			draw_colored_polygon(pts, Color(col, 0.28))
		pts.append(pts[0])
		draw_polyline(pts, Color(col, 1.0 if on else 0.4), 5.0 if on else 2.0, true)
		if on:
			for q in pts.size() - 1:
				draw_circle(pts[q], 6.0, col, true, -1.0, true)
