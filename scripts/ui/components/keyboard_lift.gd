class_name KeyboardLift
extends Node
## Phone: the on-screen keyboard covers the lower half. While a field under it is being
## written, everything slides up just enough to keep that field in sight.

const MARGIN := 10.0

static var fake := -1   # tests: height of the keyboard, window pixels


func _process(_delta: float) -> void:
	var root := get_tree().root
	var up := _lift(root)
	if absf(root.global_canvas_transform.origin.y + up) > 0.5:
		root.global_canvas_transform = Transform2D(0.0, Vector2(0.0, -up))


func _lift(root: Window) -> float:
	var tall := fake if fake >= 0 else DisplayServer.virtual_keyboard_get_height() if OS.has_feature("mobile") else 0
	var c := root.gui_get_focus_owner()
	var line := c as LineEdit
	var area := c as TextEdit
	if tall <= 0 or not (line and line.editable or area and area.editable):
		return 0.0
	var view := root.get_visible_rect().size.y
	var free := view - tall * view / maxf(root.size.y, 1.0)
	return roundf(clampf(c.get_global_rect().end.y + MARGIN - free, 0.0, view - free))
