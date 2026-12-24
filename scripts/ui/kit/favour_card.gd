class_name FavourCard
extends KitButton
## Phone: the favour of one neutral house on a card: its name, your tier out of ten with the
## three thresholds marked, and who else courts it.

const MARKS := [3, 5, 10]

var house := ""
var name_of := ""
var tier := 0
var under := ""
var usable := false       # something can be done there now
var fallen := false


func _get_minimum_size() -> Vector2:
	return Vector2(220, 134)


func named() -> bool:
	return true


func _paint(_off: Vector2) -> void:
	var edge := UITheme.GOLD if usable or has_focus(true) else UITheme.BORDER
	draw_style_box(UITheme.box(UITheme.RAISED if _lift != 0.0 else UITheme.CARD, UITheme.R_CARD, Vector4.ZERO, edge, 2 if usable else 1), Rect2(Vector2.ZERO, size))
	var ink := UITheme.DISABLED if fallen else UITheme.TEXT
	Paint.house_disc(self, Vector2(30, 32), house, 16.0)
	var f := UITheme.title_font
	Paint.text(self, Vector2(54, 32.0 - f.get_height(UITheme.FS_BODY) / 2.0), name_of, f, UITheme.FS_BODY, ink, size.x - 100.0)
	Paint.text(self, Vector2(0, 32.0 - UITheme.sans_bold.get_height(UITheme.FS_VALUE) / 2.0), str(tier), UITheme.sans_bold, UITheme.FS_VALUE, UITheme.GOLD if tier > 0 else UITheme.MUTED, size.x - 14.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var step := (size.x - 28.0) / 10.0
	for i in 10:
		var r := Rect2(14.0 + step * i, 64, step - 3.0, 16)
		draw_rect(r, UITheme.GOLD if i < tier else UITheme.BG)
		if i + 1 in MARKS:
			draw_rect(r.grow(-1), UITheme.IVORY, false, 2.0)
	Paint.text(self, Vector2(14, 96), under, UITheme.sans, UITheme.FS_SMALL, UITheme.GOLD if usable else UITheme.MUTED, size.x - 28.0)
