class_name MapShade
extends Control
## Slate shadow at the top and the bottom of the map: what lies there stays readable.

const TOP := 84.0
const LOW := 170.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var o := -get_global_position()   # to the edges of the screen, also past a phone's safe area
	var w := get_viewport_rect().size
	_fade(Rect2(o.x, o.y, w.x, TOP - o.y), 0.85, 0.0)
	_fade(Rect2(o.x, o.y + w.y - LOW, w.x, LOW), 0.0, 0.7)


func _fade(r: Rect2, from: float, to: float) -> void:
	var a := Color(UITheme.BG, from)
	var b := Color(UITheme.BG, to)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))
