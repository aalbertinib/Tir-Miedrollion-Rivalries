class_name FavourRow
extends KitButton
## Phone: the favour of one house on a card: name, next gain, what can be done now, and its
## track under them (`track`, laid here).

const PAD := 12.0
const TOP := 34.0         # name, goal and what can be done, over the track

var house := ""
var name_of := ""
var goal := ""
var brief := ""           # the same goal in fewer words, when it does not fit
var extra := ""           # after the goal, when there is room
var act := ""             # what can be done now, "": nothing
var tier := 0
var fallen := false
var tight := false
var track: FavourTrack    # null: fallen


func hold(t: FavourTrack) -> void:
	track = t
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(380, 74.0 if tight else 86.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and track:
		var low := 5.0 if tight else 10.0
		track.cell = clampf(size.y - low - (TOP - 4.0 if tight else TOP) - FavourTrack.HEAD, 16.0, FavourTrack.TALLEST)
		track.update_minimum_size()
		var h := track.cell + FavourTrack.HEAD
		track.position = Vector2(PAD + 34.0, size.y - h - low)
		track.size = Vector2(size.x - PAD * 2.0 - 34.0, h)


func _paint(off: Vector2) -> void:
	var on := act != "" or has_focus(true)
	var ground := UITheme.BG if fallen else UITheme.CURIE_CARD if house == "curie" else UITheme.RAISED_HI if _lift > 0.0 else UITheme.CARD
	draw_style_box(UITheme.box(ground, UITheme.R_CARD, Vector4.ZERO, UITheme.GOLD if on else UITheme.BORDER, 2 if on else 1), Rect2(Vector2.ZERO, size))
	var y := size.y / 2.0 if track == null else track.position.y / 2.0 + (2.0 if tight else 3.0)
	y += off.y * 0.5
	var small := UITheme.sans
	var right := size.x - PAD
	if act != "":
		var w := Paint.width(act, UITheme.sans_bold, UITheme.FS_SMALL) + 20.0
		right -= w
		draw_style_box(UITheme.box(UITheme.GOLD, 6), Rect2(right, y - 14.0, w, 28.0))
		_line(right + 10.0, y, act, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.COIN_INK)
		right -= UITheme.SP_2
	Paint.house_disc(self, Vector2(PAD + 13.0, y), house, 13.0)
	var x := PAD + 34.0
	_line(x, y, name_of, UITheme.title_font, UITheme.FS_H3, UITheme.DISABLED if fallen else UITheme.TEXT)
	x += Paint.width(name_of, UITheme.title_font, UITheme.FS_H3) + UITheme.SP_2
	var words := goal if x + Paint.width(goal, small, UITheme.FS_SMALL) <= right else brief
	if extra != "" and x + Paint.width(goal + " · " + extra, small, UITheme.FS_SMALL) <= right:
		words = extra if goal == "" else goal + " · " + extra
	Paint.text(self, Vector2(x, y - small.get_height(UITheme.FS_SMALL) / 2.0), words, small, UITheme.FS_SMALL, UITheme.MUTED, right - x)
	if track:
		var n := str(tier)
		_line(PAD + 26.0 - Paint.width(n, UITheme.sans_bold, UITheme.FS_VALUE), track.position.y + track.size.y - track.cell / 2.0, n, UITheme.sans_bold, UITheme.FS_VALUE, UITheme.GOLD if tier > 0 else UITheme.MUTED)


## Words centred on height y.
func _line(x: float, y: float, t: String, font: Font, fs: int, col: Color) -> void:
	Paint.text(self, Vector2(x, y - font.get_height(fs) / 2.0), t, font, fs, col)
