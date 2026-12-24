class_name RailBar
extends Control
## Iron rod across the top of a page, a knob at each end: the house banners hang from it.

const TALL := 22.0
const ROD := 10.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = TALL


func _draw() -> void:
	var y := (TALL - ROD) / 2.0
	var iron := UITheme.OFF_LINE
	draw_rect(Rect2(8.0, y + 4.0, size.x - 16.0, ROD), Color(0, 0, 0, 0.35))
	for part: Array in [[0.0, ROD, iron.darkened(0.45)], [1.5, ROD - 5.0, iron], [2.0, 2.0, iron.lightened(0.45)]]:
		draw_rect(Rect2(8.0, y + part[0], size.x - 16.0, part[1]), part[2])
	for x: float in [9.0, size.x - 9.0]:
		var c := Vector2(x, TALL / 2.0)
		draw_circle(c, 9.0, iron.darkened(0.45), true, -1.0, true)
		draw_circle(c, 7.5, iron, true, -1.0, true)
		draw_circle(c - Vector2(2.0, 2.5), 2.5, iron.lightened(0.45), true, -1.0, true)
