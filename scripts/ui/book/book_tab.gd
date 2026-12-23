class_name BookTab
extends KitButton
## Cloth ribbon at the top of the book: one chapter. The open one hangs lower.

const DYES := {"journal": Color("#2f5f94"), "info": Color("#7a2f55"), "stats": Color("#1f7470"), "rules": Color("#3c7a35"), "saves": Color("#98312a"), "settings": Color("#686052")}

var chapter := ""
var icon := ""
var caption := ""
var here := false


static func make(key: String, icon_name: String, words: String, open: bool) -> BookTab:
	var t := BookTab.new()
	t.chapter = key
	t.icon = icon_name
	t.caption = words
	t.here = open
	return t


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(118, 106)


func _paint(_off: Vector2) -> void:
	var long := 104.0 if here else 84.0 + 6.0 * maxf(_lift, 0.0)
	var dye: Color = DYES[chapter]
	if disabled:
		dye = dye.lerp(UITheme.CARD, 0.6)
	var r := Rect2(2, 0, size.x - 4.0, long)
	Paint.cloth(self, r, dye.lightened(0.1 * maxf(_lift, 0.0)), 14.0)
	var y := 30.0 if here else 14.0
	var ink := Color(UITheme.IVORY, 0.6 if disabled else 1.0)
	Paint.icon(self, Vector2(size.x / 2.0, y + 11.0), icon, 24, ink)
	Paint.text(self, Vector2(0, y + 24.0), caption, UITheme.title_font, UITheme.FS_NOTE + 1, ink, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if has_focus(true):
		draw_rect(r.grow(-3.0), UITheme.GOLD_HI, false, 3.0)
	_paint_lock(Vector2(size.x - 16.0, 16.0), 10.0)


func _has_point(p: Vector2) -> bool:
	return Rect2(0, 0, size.x, 104.0 if here else 90.0).has_point(p)
