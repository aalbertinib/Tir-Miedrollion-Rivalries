class_name DyeSwatch
extends KitButton
## A strip of cloth in one of the dyes; the chosen one hangs lower.

var dye := ""
var chosen := false
var tall := 64.0


static func make(s: String, on: bool, cb: Callable, why := "") -> DyeSwatch:
	var d := DyeSwatch.new()
	d.dye = s
	d.chosen = on
	d.pressed.connect(cb)
	d.say(Look.SET_NAMES[s], Lang.t("Couleur de la bannière et des figurines. Purement visuel."))
	d.refuse(why)
	return d


func _get_minimum_size() -> Vector2:
	return Vector2(36, tall)


func _paint(_off: Vector2) -> void:
	var col := Color(Look.SETS[dye])
	var r := Rect2(1, 0, size.x - 2.0, tall - 6.0 if chosen else tall * 0.69 + 5.0 * maxf(_lift, 0.0))
	Paint.cloth(self, r, col.lerp(UITheme.CARD, 0.7) if disabled else col, 8.0)
	if chosen or has_focus(true):
		draw_line(r.position, Vector2(r.end.x, 0), UITheme.GOLD_HI, 5.0)
	_paint_lock(Vector2(size.x / 2.0, 18.0), 9.0)
