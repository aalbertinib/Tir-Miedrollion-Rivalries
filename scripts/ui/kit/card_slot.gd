class_name CardSlot
extends KitButton
## Free place of a hero for one more company: the outline of a card.

var k := 1.0


static func make(zoom: float, cb: Callable) -> CardSlot:
	var s := CardSlot.new()
	s.k = zoom
	s.pressed.connect(cb)
	s.say("Place libre", "Ce héros peut commander une compagnie de plus : une recrue sur place le rejoint.\nClic : ouvrir l'écran Armées.")
	return s


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return UnitCard.FULL * k


func _paint(off: Vector2) -> void:
	var box := Rect2(off, UnitCard.FULL * k)
	var ink := UITheme.GOLD_HI if _lift > 0.01 or has_focus(true) else UITheme.MUTED
	draw_style_box(UITheme.box(Color(UITheme.BG, 0.88), int(7 * k), Vector4.ZERO, Color.TRANSPARENT, 0), box)
	Paint.dashed_box(self, box.grow(-1), 7.0 * k, ink)
	Paint.icon(self, box.get_center() - Vector2(0, 12), "plus", 26, ink)
	Paint.text(self, Vector2(box.position.x, box.get_center().y + 6.0), "Libre", UITheme.sans_bold, UITheme.FS_SMALL, ink, box.size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
