class_name CardSlot
extends KitButton
## Free place of a hero for one more company: the outline of a card.

var k := 1.0
var words := "Libre"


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


## Look of a free place, large under the hero or small in the line of heroes.
static func outline(ci: CanvasItem, box: Rect2, radius: float, ink: Color) -> void:
	ci.draw_style_box(UITheme.box(Color(UITheme.BG, 0.88), int(radius), Vector4.ZERO, Color.TRANSPARENT, 0), box)
	Paint.dashed_box(ci, box.grow(-1), radius, ink)


func _paint(off: Vector2) -> void:
	var box := Rect2(off, UnitCard.FULL * k)
	var ink := UITheme.GOLD_HI if _lift > 0.01 or has_focus(true) else UITheme.MUTED
	if get_theme_color("ground", "Kit") == UITheme.VELLUM:   # on vellum: ink, no dark ground
		ink = UITheme.INK
		Paint.dashed_box(self, box.grow(-1), 7.0 * k, ink)
	else:
		outline(self, box, 7.0 * k, ink)
	Paint.icon(self, box.get_center() - Vector2(0, 12), "plus", 26, ink)
	Paint.text(self, Vector2(box.position.x, box.get_center().y + 6.0), words, UITheme.sans_bold, UITheme.FS_SMALL, ink, box.size.x, HORIZONTAL_ALIGNMENT_CENTER, ink != UITheme.INK)
