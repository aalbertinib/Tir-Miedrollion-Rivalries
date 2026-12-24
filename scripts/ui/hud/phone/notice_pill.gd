class_name NoticePill
extends KitButton
## Phone: a notice in two short lines, title then the sentence that matters.

var _icon := ""
var _hue := Color.WHITE
var _title := ""
var _line := ""


static func make(icon: String, hue: Color, title: String, text: String) -> NoticePill:
	var b := NoticePill.new()
	b._icon = icon
	b._hue = hue
	b._title = title
	var said := Array(text.split("\n", false)).filter(func(l: String) -> bool: return l == Widgets.lore(l))   # no mood line
	b._line = str(said[-1]) if not said.is_empty() else ""
	b.say(title, text)
	b.touch = 2.0
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(Notifications.PHONE_WIDE, 48.0)
	return b


func named() -> bool:
	return true


func _paint(_off: Vector2) -> void:
	draw_style_box(UITheme.box(UITheme.PLATE, UITheme.R_CARD, Vector4.ZERO, UITheme.BORDER, 1), Rect2(Vector2.ZERO, size))
	draw_style_box(UITheme.box(_hue, 2, Vector4.ZERO), Rect2(6, 8, 4, size.y - 16.0))
	Paint.icon(self, Vector2(28, size.y / 2.0), _icon, 22, UITheme.TEXT)
	_short(2.0, _title, UITheme.sans_bold, UITheme.TEXT)
	_short(22.0, _line, UITheme.sans, UITheme.MUTED)


func _short(y: float, t: String, font: Font, col: Color) -> void:
	var l := TextLine.new()
	l.add_string(t, font, UITheme.FS_SMALL)
	l.width = size.x - 56.0
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.draw(get_canvas_item(), Vector2(46, y), col)
