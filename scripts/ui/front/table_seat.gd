class_name TableSeat
extends KitButton
## A chair of the online table: the house's banner, its name, who sits there, and a state.

const W := 220.0
const BANNER := Vector2(92, 130)

var house := ""
var who := ""
var dye := Color(0, 0, 0, 0)   # colour worn by this seat's player
var holder := ""         # name of the player sitting here
var state := ""
var state_icon := ""
var tone := UITheme.MUTED
var pale := false          # nobody will play it
var mine := false
var card := false          # phone: banner on top, words and heroes under it
var heroes: Array[Texture2D] = []


func colour() -> Color:
	return dye if dye.a > 0.0 else Look.col(house)


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	if card:
		return Vector2(150, 200)
	return Vector2(BANNER.x + 12.0 + W, BANNER.y + 8.0)


func _paint(off: Vector2) -> void:
	if card:
		_paint_card()
		return
	var r := Rect2(off, BANNER)
	var col := colour()
	Paint.cloth(self, r, col.lerp(UITheme.CARD, 0.6) if pale else col.lightened(0.08 * maxf(_lift, 0.0)), 20.0)
	if mine or has_focus(true):
		draw_rect(r.grow(-3.0), UITheme.GOLD_HI if has_focus(true) else UITheme.GOLD, false, 3.0)
	Paint.crest(self, r.position + Vector2(BANNER.x / 2.0, 46.0), house, 54.0, Color(UITheme.IVORY, 0.5 if pale else 1.0))
	var x := BANNER.x + 12.0
	Paint.text(self, Vector2(x, 14), tr(GameData.FACTIONS[house].n), UITheme.title_font, UITheme.FS_H2, UITheme.TEXT)
	Paint.text(self, Vector2(x, 50), who, UITheme.sans_bold, UITheme.FS_BODY, UITheme.GOLD_HI if holder != "" else UITheme.TEXT, W)
	Paint.icon(self, Vector2(x + 9.0, 90), state_icon, 18, tone)
	Paint.text(self, Vector2(x + 24.0, 78), state, UITheme.sans, UITheme.FS_SMALL, tone, W - 24.0)


func _paint_card() -> void:
	draw_style_box(UITheme.box(UITheme.CARD, UITheme.R_CARD, Vector4.ZERO, UITheme.GOLD if mine else UITheme.BORDER, 3 if mine else 1), Rect2(Vector2.ZERO, size))
	var col := colour()
	Paint.cloth(self, Rect2(12, 0, 56, 84), col.lerp(UITheme.CARD, 0.6) if pale else col, 14.0)
	Paint.crest(self, Vector2(40, 32), house, 40.0, Color(UITheme.IVORY, 0.5 if pale else 1.0))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in heroes.size():
		draw_texture_rect(heroes[i], Rect2(size.x - 70.0 - 44.0 * i, 14, 72, 72), false)
	var w := size.x - 24.0
	Paint.text(self, Vector2(12, 94), tr(GameData.FACTIONS[house].n), UITheme.title_font, UITheme.FS_H2, UITheme.TEXT, w)
	_cut(Vector2(12, 132), who, UITheme.sans_bold, UITheme.GOLD_HI if holder != "" else UITheme.TEXT, w)
	Paint.icon(self, Vector2(21, 175), state_icon, 18, tone)
	_cut(Vector2(36, 164), state, UITheme.sans, tone, w - 24.0)


func _cut(at: Vector2, t: String, font: Font, col: Color, w: float) -> void:
	var l := TextParagraph.new()
	l.add_string(t, font, UITheme.FS_SMALL)
	l.width = w
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.draw(get_canvas_item(), at, col)
