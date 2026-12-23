class_name KeyCap
extends PanelContainer
## A key of the keyboard (« Entrée »), as written in bubbles, menus and the keys screen.


static func make(keys: String) -> KeyCap:
	var k := KeyCap.new()
	k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 9.0
	pad.content_margin_right = 9.0
	k.add_theme_stylebox_override("panel", pad)
	k.add_child(Widgets.nowrap(Widgets.label(keys, "SmallLabel")))
	return k


func _draw() -> void:
	draw_style_box(UITheme.box(Color(0, 0, 0, 0), 5, Vector4.ZERO, UITheme.kit(self, "muted"), 2), Rect2(Vector2.ZERO, size))
