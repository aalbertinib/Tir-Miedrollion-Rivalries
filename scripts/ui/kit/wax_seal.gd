class_name WaxSeal
extends KitButton
## Red wax seal: the act of the screen that cannot be taken back (end of turn, assault,
## opening the table). One per screen. Cold and grey when it cannot be pressed.

const WARM := preload("res://assets/ui/sceau.png")
const COLD := preload("res://assets/ui/sceau_froid.png")

var caption := ""
var sub := ""
var house := ""        # emblem pressed in the wax
var side := 130.0
var glow := 0.0        # 0..1: breathes when nothing is left to do (TurnFeedback)


static func make(words: String, cb: Callable, body := "", why := "", key := "") -> WaxSeal:
	var s := WaxSeal.new()
	s.caption = words
	s.pressed.connect(cb)
	s.say(words, body, key)
	s.refuse(why)
	return s


func sized(px: float) -> WaxSeal:
	side = px
	update_minimum_size()
	return self


func words(t: String, under := "") -> void:
	if t != caption or under != sub:
		caption = t
		sub = under
		update_minimum_size()
		queue_redraw()


func _fs() -> int:
	return UITheme.FS_H2 if side >= 120.0 else UITheme.FS_H3 if side > 80.0 else UITheme.FS_SMALL


func _font() -> Font:
	return UITheme.title_font if side > 80.0 else UITheme.sans_bold


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	var w := maxf(side, Paint.width(caption, _font(), _fs()))
	var h := side + 4.0 + _font().get_height(_fs())
	if sub != "":
		w = maxf(w, Paint.width(sub, UITheme.sans, UITheme.FS_SMALL))
		h += UITheme.sans.get_height(UITheme.FS_SMALL)
	return Vector2(w, h)


func _paint(_off: Vector2) -> void:
	var c := Vector2(size.x / 2.0, side / 2.0)
	var s := side * (1.0 + 0.04 * _lift)
	var tex := COLD if disabled else WARM
	var r := Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s))
	var light := 1.0 + 0.18 * maxf(_lift, glow) + 0.12 * minf(_lift, 0.0)
	draw_texture_rect(tex, Rect2(r.position + Vector2(0, 6), r.size), false, Color(0, 0, 0, 0.35))
	draw_texture_rect(tex, r, false, Color(light, light, light))
	if house != "":
		var px := s * 0.42
		Paint.crest(self, c + Vector2(1.5, 1.5), house, px, Color(1, 0.85, 0.8, 0.28))
		Paint.crest(self, c - Vector2(1.5, 1.5), house, px, Color(0, 0, 0, 0.45))
		Paint.crest(self, c, house, px, Color("#4a4a4d") if disabled else Color("#821a13"))
	if has_focus(true):
		draw_arc(c, side / 2.0 + 3.0, 0, TAU, 64, UITheme.kit(self, "focus"), 3.0, true)
	_paint_lock(c + Vector2(side, -side) * 0.36, 15.0)
	var y := side + 2.0
	Paint.text(self, Vector2(0, y), caption, _font(), _fs(), UITheme.kit(self, "off" if disabled else "text"), size.x, HORIZONTAL_ALIGNMENT_CENTER, UITheme.kit(self, "text") == UITheme.TEXT)
	if sub != "":
		Paint.text(self, Vector2(0, y + _font().get_height(_fs())), sub, UITheme.sans, UITheme.FS_SMALL, UITheme.kit(self, "muted"), size.x, HORIZONTAL_ALIGNMENT_CENTER, UITheme.kit(self, "text") == UITheme.TEXT)
