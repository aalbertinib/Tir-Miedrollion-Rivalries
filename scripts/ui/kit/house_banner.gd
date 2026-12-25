class_name HouseBanner
extends KitButton
## Cloth banner of a house: who. Hangs from the top with its emblem, and a number or a
## name under it; `length` says how far it hangs.

var house := ""
var value := ""
var name_under := ""
var name_px := UITheme.FS_H3   # largest size of the name
var holder := ""               # player who took this house, in gold under the name
var notes: Array = []          # small lines under everything
var crown := false       # in front
var mine := false        # brass thread along the edge
var length := 150.0
var breadth := 66.0
var crest_px := 36.0
var top_pad := 14.0
var dye := Color(0, 0, 0, 0)   # preview of a colour not chosen yet


static func make(f: String, w := 66.0, h := 150.0) -> HouseBanner:
	var b := HouseBanner.new()
	b.house = f
	b.breadth = w
	b.length = h
	b.crest_px = w * 0.55
	return b


func named() -> bool:
	return name_under != ""


func _get_minimum_size() -> Vector2:
	return Vector2(breadth, length)


func colour() -> Color:
	return dye if dye.a > 0.0 else Look.col(house)


func _paint(off: Vector2) -> void:
	var r := Rect2(Vector2((size.x - breadth) / 2.0, 0), Vector2(breadth, length - 5.0 - off.y))
	var cut := breadth * 0.22
	var col := colour()
	if disabled:
		col = col.lerp(UITheme.CARD, 0.55)
	Paint.cloth(self, r, col.lightened(0.08 * maxf(_lift, 0.0)), cut)
	if mine or button_pressed or has_focus(true):
		var e := r.grow(-3.0)
		draw_polyline(PackedVector2Array([Vector2(e.position.x, r.position.y), Vector2(e.position.x, e.end.y), Vector2(e.get_center().x, e.end.y - cut), e.end, Vector2(e.end.x, r.position.y)]), UITheme.GOLD, 3.0 if has_focus(true) or button_pressed else 2.0, true)
	var y := top_pad
	Paint.crest(self, Vector2(size.x / 2.0, y + crest_px / 2.0), house, crest_px, Color(UITheme.IVORY, 0.55 if disabled else 1.0))
	y += crest_px + 4.0
	if crown:
		var px := int(breadth * 0.3)
		Paint.icon(self, Vector2(size.x / 2.0, y + px / 2.0), "crown", px, UITheme.RICHES)
		y += px
	if name_under != "":
		var fs := name_px
		while fs > UITheme.FS_SMALL and Paint.width(name_under, UITheme.title_font, fs) > breadth - 10.0:
			fs -= 1
		Paint.text(self, Vector2(r.position.x, y), name_under, UITheme.title_font, fs, UITheme.IVORY, breadth, HORIZONTAL_ALIGNMENT_CENTER)
		y += UITheme.title_font.get_height(fs)
	if value != "":
		var fs := UITheme.FS_H2 if breadth < 100.0 else UITheme.FS_TITLE
		Paint.text(self, Vector2(r.position.x, y), value, UITheme.title_font, fs, UITheme.IVORY, breadth, HORIZONTAL_ALIGNMENT_CENTER)
	if holder != "":
		Paint.text(self, Vector2(r.position.x + 4.0, y + 2.0), holder, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.GOLD_HI, breadth - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
		y += 26.0
	for t: String in notes:
		Paint.text(self, Vector2(r.position.x + 8.0, y + 4.0), t, UITheme.sans, UITheme.FS_NOTE, UITheme.IVORY, breadth - 16.0, HORIZONTAL_ALIGNMENT_CENTER)
		y += 26.0
	_paint_lock(Vector2(r.end.x - 14.0, r.end.y - cut - 14.0))
