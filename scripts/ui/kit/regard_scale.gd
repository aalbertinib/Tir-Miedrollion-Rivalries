class_name RegardScale
extends Control
## What a house thinks of you, from -5 to +5: five red dots one way, five green the other.

const DOT := 8.0
const STEP := 22.0

var value := 0


static func make(v: int, tip: String) -> RegardScale:
	var s := RegardScale.new()
	s.value = v
	s.tooltip_text = tip
	s.custom_minimum_size = Vector2(STEP * 13.0 + 44.0, 26.0)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	return s


func _draw() -> void:
	var y := size.y / 2.0
	Paint.icon(self, Vector2(STEP * 0.5, y), "close", 18, UITheme.INK_DANGER)
	Paint.icon(self, Vector2(STEP * 12.5, y), "heart", 18, UITheme.INK_SUCCESS)
	var t := ("%+d" % value).replace("-", "−") if value != 0 else "0"
	Paint.text(self, Vector2(STEP * 13.0 + 8.0, y - UITheme.sans_bold.get_height(UITheme.FS_BODY) / 2.0), t, UITheme.sans_bold, UITheme.FS_BODY, UITheme.INK_DANGER if value < 0 else (UITheme.INK_SUCCESS if value > 0 else UITheme.INK_SOFT))
	for i in range(-5, 6):
		var c := Vector2(STEP * (i + 6.5), y)
		if i == 0:
			draw_circle(c, 4.0, UITheme.INK, true, -1.0, true)
			continue
		if (value < 0 and i < 0 and i >= value) or (value > 0 and i > 0 and i <= value):
			draw_circle(c, DOT, UITheme.INK_DANGER if i < 0 else UITheme.INK_SUCCESS, true, -1.0, true)
		draw_circle(c, DOT, UITheme.INK, false, 1.5, true)
