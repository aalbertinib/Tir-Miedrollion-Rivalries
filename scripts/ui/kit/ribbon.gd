class_name Ribbon
extends Control
## Cloth stretched across the screen: a house takes its turn, wins, loses. Emblem at the
## left, a title and one line under it, both ends cut in a swallowtail.

const H := 76.0

var house := ""
var title := ""
var sub := ""
var dye := Color(0, 0, 0, 0)   # no house: this colour
var slim := false              # phone: one thin line, title then sub
var brief := false             # an announce: the first click or key sends it away


static func make(f: String, words: String, under := "", col := Color(0, 0, 0, 0)) -> Ribbon:
	var r := Ribbon.new()
	r.house = f
	r.title = words
	r.sub = under
	r.dye = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## You act: what lies under it shows at once.
func _input(ev: InputEvent) -> void:
	if brief and ev.is_pressed() and not ev.is_echo() and (ev is InputEventMouseButton or ev is InputEventKey):
		brief = false
		create_tween().tween_property(self, "self_modulate:a", 0.0, UITheme.T_SHEET)


func _get_minimum_size() -> Vector2:
	if slim:
		return Vector2(120.0 + Paint.width(title, UITheme.title_font, UITheme.FS_VALUE) + Paint.width(sub, UITheme.sans, UITheme.FS_SMALL), 44.0)
	var w := maxf(Paint.width(title, UITheme.title_font, UITheme.FS_H1), Paint.width(sub, UITheme.sans, UITheme.FS_NOTE))
	return Vector2(maxf(420.0, w + 190.0), H)


func _draw() -> void:
	var cut := 20.0
	var col := Look.col(house) if house != "" else dye
	if slim:
		_draw_slim(col)
		return
	Paint.dyed(self, PackedVector2Array([Vector2.ZERO, Vector2(cut, H / 2.0), Vector2(0, H)]),
		PackedVector2Array([Vector2(size.x, 0), Vector2(size.x - cut, H / 2.0), Vector2(size.x, H)]), col, [0.03, 0.0, -0.1], 0.4)
	if house != "":
		Paint.crest(self, Vector2(66, H / 2.0), house, 46.0)
	var x := 110.0 if house != "" else 60.0
	var tall := UITheme.title_font.get_height(UITheme.FS_H1)
	var y := (H - tall - (20.0 if sub != "" else 0.0)) / 2.0
	Paint.text(self, Vector2(x, y), title, UITheme.title_font, UITheme.FS_H1, UITheme.IVORY)
	if sub != "":
		Paint.text(self, Vector2(x, y + tall - 3.0), sub, UITheme.sans, UITheme.FS_NOTE, UITheme.IVORY)


func _draw_slim(col: Color) -> void:
	var y := size.y / 2.0
	draw_style_box(UITheme.box(col, int(y), Vector4.ZERO), Rect2(Vector2.ZERO, size))
	Paint.crest(self, Vector2(36, y), house, 26.0)
	var f := UITheme.title_font
	Paint.text(self, Vector2(60, y - f.get_height(UITheme.FS_VALUE) / 2.0), title, f, UITheme.FS_VALUE, UITheme.IVORY)
	Paint.text(self, Vector2(72.0 + Paint.width(title, f, UITheme.FS_VALUE), y - UITheme.sans.get_height(UITheme.FS_SMALL) / 2.0), sub, UITheme.sans, UITheme.FS_SMALL, UITheme.IVORY)
