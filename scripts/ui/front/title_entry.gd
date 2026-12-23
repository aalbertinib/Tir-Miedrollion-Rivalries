class_name TitleEntry
extends KitButton
## A line of the title menu: icon and large words; the first one carries the wax seal.

const SEAL := preload("res://assets/ui/sceau.png")

var icon := ""
var words := ""
var under := ""
var sealed := false


static func make(icon_name: String, t: String, cb: Callable, body: String, key := "") -> TitleEntry:
	var e := TitleEntry.new()
	e.icon = icon_name
	e.words = t
	e.pressed.connect(cb)
	e.say(t, body, key)
	return e


func _fs() -> int:
	return UITheme.FS_H1 + 4 if sealed else UITheme.FS_H2


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	var w := maxf(Paint.width(words, UITheme.serif, _fs()), Paint.width(under, UITheme.sans, UITheme.FS_NOTE))
	return Vector2(76.0 + w + 12.0, 80.0 if under != "" else 50.0)


func _paint(_off: Vector2) -> void:
	var hot := maxf(_lift, 0.0)
	var x := 76.0 + 6.0 * hot
	var ink := UITheme.TEXT.lerp(UITheme.GOLD_HI, hot)
	var mid := 26.0
	if sealed:
		var r := Rect2(Vector2(30, mid + 4.0) - Vector2(28, 28), Vector2(56, 56))
		draw_texture_rect(SEAL, r, false, Color(1, 1, 1).lightened(0.0) * (1.0 + 0.15 * hot))
	else:
		Paint.icon(self, Vector2(30, mid), icon, 28, ink)
	Paint.text(self, Vector2(x, mid - UITheme.serif.get_height(_fs()) / 2.0), words, UITheme.title_font if sealed else UITheme.serif, _fs(), ink, -1.0, HORIZONTAL_ALIGNMENT_LEFT, true)
	if under != "":
		Paint.text(self, Vector2(x, mid + 20.0), under, UITheme.sans, UITheme.FS_NOTE, UITheme.GOLD, -1.0, HORIZONTAL_ALIGNMENT_LEFT, true)
	if has_focus(true):
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.GOLD_HI, false, 3.0)
