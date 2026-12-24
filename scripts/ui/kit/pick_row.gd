class_name PickRow
extends KitButton
## One line of a list to choose from: a house or an icon, a name, a sentence under it, a
## figure at the right. The chosen one is lit; one out of reach says why.

var words := ""
var under := ""          # second line, on two lines at most
var value := ""          # at the right
var value_col := Color(0, 0, 0, 0)
var house := ""
var icon := ""
var picture: Texture2D
var chosen := false
var tall := 62.0:
	set(v):
		tall = v
		custom_minimum_size.y = v


static func make(t: String, figure: String, on: bool, cb: Callable) -> PickRow:
	var r := PickRow.new()
	r.words = t
	r.value = figure
	r.chosen = on
	r.custom_minimum_size.y = r.tall
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.pressed.connect(cb)
	r.say(t)
	return r


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(200, UITheme.HIT)


func _paint(_off: Vector2) -> void:
	var box := Rect2(Vector2.ZERO, size)
	if disabled:
		Paint.dashed_box(self, box.grow(-1), UITheme.R_CTRL, UITheme.kit(self, "off_line"))
	else:
		var hot := chosen or has_focus(true)
		draw_style_box(UITheme.box(UITheme.kit(self, "fill_hi" if _lift != 0.0 else "fill"), UITheme.R_CTRL, Vector4.ZERO, UITheme.GOLD if hot else UITheme.kit(self, "edge"), 3 if hot else 1), box)
	var ink := UITheme.kit(self, "off" if disabled else "text")
	var y := size.y / 2.0
	var x := 14.0
	if house != "":
		Paint.house_disc(self, Vector2(x + 20.0, y), house, 20.0)
		x += 54.0
	elif picture:
		var s := picture.get_size()
		draw_texture_rect_region(picture, Rect2(x, 4, size.y - 8.0, size.y - 8.0), Rect2(s * 0.06, s * 0.8))
		x += size.y + 4.0
	elif icon != "":
		Paint.icon(self, Vector2(x + 13.0, y), icon, 26, ink)
		x += 40.0
	var right := size.x - 14.0
	if value != "":
		var w := Paint.width(value, UITheme.sans_bold, UITheme.FS_VALUE)
		right -= w
		Paint.text(self, Vector2(right, y - UITheme.sans_bold.get_height(UITheme.FS_VALUE) / 2.0), value, UITheme.sans_bold, UITheme.FS_VALUE, value_col if value_col.a > 0.0 else ink)
		right -= 8.0
	var f := UITheme.title_font
	var h1 := f.get_height(UITheme.FS_BODY)
	var lh := UITheme.sans.get_height(UITheme.FS_SMALL)
	var n := 0
	if under != "":
		n = clampi(roundi(UITheme.sans.get_multiline_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, right - x, UITheme.FS_SMALL).y / lh), 1, 2)
	var top := y - (h1 + n * (lh - 2.0)) / 2.0
	Paint.text(self, Vector2(x, top), words, f, UITheme.FS_BODY, ink, right - x)
	if n > 0:
		draw_multiline_string(UITheme.sans, Vector2(x, top + h1 - 2.0 + UITheme.sans.get_ascent(UITheme.FS_SMALL)), under, HORIZONTAL_ALIGNMENT_LEFT, right - x, UITheme.FS_SMALL, 2, UITheme.kit(self, "off" if disabled else "muted"))
