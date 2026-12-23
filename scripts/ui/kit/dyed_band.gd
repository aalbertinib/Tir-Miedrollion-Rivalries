class_name DyedBand
extends PanelContainer
## A wide strip of a house's cloth with a brass thread: what belongs to one of its heroes.

var house := ""


static func make(f: String, pad := 18.0) -> DyedBand:
	var b := DyedBand.new()
	b.house = f
	var sb := StyleBoxEmpty.new()
	sb.set_content_margin_all(pad)
	b.add_theme_stylebox_override("panel", sb)
	return b


## Dark enough for ivory words, whatever the dye.
static func ground(f: String) -> Color:
	var c := Look.col(f).darkened(0.25)
	while UITheme.contrast(UITheme.IVORY, c) < 5.0:
		c = c.darkened(0.08)
	return c


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var col := ground(house)
	draw_rect(r, col)
	draw_rect(Rect2(0, 0, size.x, size.y * 0.35), Color(1, 1, 1, 0.04))
	draw_rect(r.grow(-6.0), Color(UITheme.GOLD, 0.85), false, 2.0)
