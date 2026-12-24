class_name Ribbon
extends Control
## Cloth stretched across the screen: a house takes its turn, wins, loses. Emblem at the
## left, a title and one line under it, both ends cut in a swallowtail.

const H := 76.0

var house := ""
var title := ""
var sub := ""
var dye := Color(0, 0, 0, 0)   # no house: this colour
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
	var w := maxf(Paint.width(title, UITheme.title_font, UITheme.FS_H1), Paint.width(sub, UITheme.sans, UITheme.FS_NOTE))
	return Vector2(maxf(420.0, w + 190.0), H)


func _draw() -> void:
	var cut := 20.0
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x - cut, H / 2.0), Vector2(size.x, H), Vector2(0, H), Vector2(cut, H / 2.0)])
	var shade := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in pts:
		shade.append(p + Vector2(0, 5))
		uv.append(Vector2(p.y / H, p.x / 300.0))
	var col := Look.col(house) if house != "" else dye
	draw_colored_polygon(shade, Color(0, 0, 0, 0.4))
	draw_colored_polygon(pts, col.lightened(0.05), uv, Paint.CLOTH)
	if house != "":
		Paint.crest(self, Vector2(66, H / 2.0), house, 46.0)
	var x := 110.0 if house != "" else 60.0
	var tall := UITheme.title_font.get_height(UITheme.FS_H1)
	var y := (H - tall - (20.0 if sub != "" else 0.0)) / 2.0
	Paint.text(self, Vector2(x, y), title, UITheme.title_font, UITheme.FS_H1, UITheme.IVORY)
	if sub != "":
		Paint.text(self, Vector2(x, y + tall - 3.0), sub, UITheme.sans, UITheme.FS_NOTE, UITheme.IVORY)
