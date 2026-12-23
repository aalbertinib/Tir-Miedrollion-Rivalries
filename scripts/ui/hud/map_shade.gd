class_name MapShade
extends Control
## Slate shadow at the top and the bottom of the map: what lies there stays readable.

const TOP := 84.0
const LOW := 170.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	_fade(Rect2(0, 0, size.x, TOP), 0.85, 0.0)
	_fade(Rect2(0, size.y - LOW, size.x, LOW), 0.0, 0.7)


func _fade(r: Rect2, from: float, to: float) -> void:
	var a := Color(UITheme.BG, from)
	var b := Color(UITheme.BG, to)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, a, b, b]))
