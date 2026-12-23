class_name BookRow
extends BaseButton
## One line of a list in the book, as tall as what it holds, with a thin rule under it.

var line: HBoxContainer
var chosen := false
var still := false     # nothing to click


func _init() -> void:
	set_meta("kit", true)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	line = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", UITheme.SP_3)
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 8.0
	line.offset_right = -8.0
	add_child(line)
	line.minimum_size_changed.connect(update_minimum_size)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _get_minimum_size() -> Vector2:
	return Vector2(line.get_combined_minimum_size().x + 16.0, maxf(line.get_combined_minimum_size().y + 10.0, UITheme.HIT))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if chosen:
		draw_rect(r, UITheme.VELLUM_MARK)
	elif is_hovered() and not still:
		draw_rect(r, Color(UITheme.VELLUM_MARK, 0.5))
	draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), UITheme.INK_LINE, 1.0)
	if has_focus(true):
		draw_rect(r.grow(-1.5), UITheme.INK_FOCUS, false, 3.0)
