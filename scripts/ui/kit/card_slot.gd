class_name CardSlot
extends KitButton
## Free place of a hero for one more company: the outline of a card.

var k := 1.0
var words := "Libre"
var tint := Color.TRANSPARENT   # a destination of the companies chosen: the colour of its zone
var icon_name := "plus"


static func make(zoom: float, cb: Callable) -> CardSlot:
	var s := CardSlot.new()
	s.k = zoom
	s.pressed.connect(cb)
	s.say(Lang.t("Place libre"), Lang.t("Ce héros peut commander une compagnie de plus : une recrue sur place le rejoint.\nClic : ouvrir l'écran Armées."))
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
	if tint.a > 0.0:
		ink = tint.lightened(0.45)
	if get_theme_color("ground", "Kit") == UITheme.VELLUM:   # on vellum: ink, no dark ground
		ink = UITheme.INK
		Paint.dashed_box(self, box.grow(-1), 7.0 * k, ink)
	else:
		outline(self, box, 7.0 * k, ink)
	if tint.a > 0.0 and (_lift > 0.01 or has_focus(true)):   # under the finger: its zone fills
		draw_style_box(UITheme.box(Color(tint, 0.5), int(7.0 * k), Vector4.ZERO, Color.TRANSPARENT, 0), box.grow(-2))
	Paint.icon(self, box.get_center() - Vector2(0, 16), icon_name, 26, ink)
	var y := box.get_center().y + 2.0
	for line: String in words.split("\n"):
		Paint.text(self, Vector2(box.position.x, y), line, UITheme.sans_bold, UITheme.FS_SMALL, ink, box.size.x, HORIZONTAL_ALIGNMENT_CENTER, ink != UITheme.INK)
		y += UITheme.sans_bold.get_height(UITheme.FS_SMALL)
