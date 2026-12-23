class_name TableSeat
extends KitButton
## A chair of the online table: the house's banner, its name, who sits there, and a state.

const W := 220.0
const BANNER := Vector2(92, 130)

var house := ""
var who := ""
var state := ""
var state_icon := ""
var tone := UITheme.MUTED
var pale := false          # nobody will play it
var mine := false


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(BANNER.x + 12.0 + W, BANNER.y + 8.0)


func _paint(off: Vector2) -> void:
	var r := Rect2(off, BANNER)
	var col := Look.col(house)
	Paint.cloth(self, r, col.lerp(UITheme.CARD, 0.6) if pale else col.lightened(0.08 * maxf(_lift, 0.0)), 20.0)
	if mine or has_focus(true):
		draw_rect(r.grow(-3.0), UITheme.GOLD_HI if has_focus(true) else UITheme.GOLD, false, 3.0)
	Paint.crest(self, r.position + Vector2(BANNER.x / 2.0, 46.0), house, 54.0, Color(UITheme.IVORY, 0.5 if pale else 1.0))
	var x := BANNER.x + 12.0
	Paint.text(self, Vector2(x, 14), GameData.FACTIONS[house].n, UITheme.title_font, UITheme.FS_H2, UITheme.TEXT)
	Paint.text(self, Vector2(x, 50), who, UITheme.sans_bold, UITheme.FS_BODY, UITheme.TEXT, W)
	Paint.icon(self, Vector2(x + 9.0, 90), state_icon, 18, tone)
	Paint.text(self, Vector2(x + 24.0, 78), state, UITheme.sans, UITheme.FS_SMALL, tone, W - 24.0)
