class_name HeroBench
extends Control
## Bottom left: your heroes standing on the edge of the table, with their hearts. The one
## who can act stands in full light; activated: ether spark; done for the turn: hourglass.

const STEP := 150.0
const FIGURE := 104.0
const PLATE := 86.0

var main: Main
var figures: Array[HeroFigure] = []


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func mine() -> Array:
	return main.game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)


func fill() -> void:
	var heroes := mine()
	while figures.size() > heroes.size():
		(figures.pop_back() as HeroFigure).queue_free()
	while figures.size() < heroes.size():
		var f := HeroFigure.new(main)
		add_child(f)
		figures.append(f)
	var step := STEP * (0.76 if main.hud.small else 1.0)
	for i in heroes.size():
		figures[i].position = Vector2(12.0 + i * step, 0)
		figures[i].show_hero(heroes[i], step - 6.0)
	update_minimum_size()
	queue_redraw()


func _get_minimum_size() -> Vector2:
	var step := STEP * (0.76 if main.hud != null and main.hud.small else 1.0)
	return Vector2(figures.size() * step + 24.0 if not figures.is_empty() else 0.0, FIGURE + PLATE - 16.0)


func _draw() -> void:
	if figures.is_empty():
		return
	var sb := UITheme.box(UITheme.SURFACE, 10, Vector4.ZERO, UITheme.BORDER, 1)
	sb.corner_radius_top_left = 0
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	draw_style_box(sb, Rect2(-2, size.y - PLATE, size.x + 2, PLATE + 2))
