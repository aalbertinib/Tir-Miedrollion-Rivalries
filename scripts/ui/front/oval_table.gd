class_name OvalTable
extends Control
## The council table: dark oval, brass rim, and before each chair the heroes chosen, with a
## wax seal once their player is ready.

const SEAL := preload("res://assets/ui/sceau.png")
const FIGURE := 92.0

var places: Array[Dictionary] = []   # {at: Vector2 (0..1), heroes: Array[Texture2D], ready: bool}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _oval(c: Vector2, r: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 96:
		pts.append(c + Vector2.from_angle(TAU * i / 96.0) * r)
	return pts


func _draw() -> void:
	var c := size / 2.0
	draw_colored_polygon(_oval(c + Vector2(0, 14), c), Color(0, 0, 0, 0.4))
	draw_colored_polygon(_oval(c, c), UITheme.GOLD.darkened(0.25))
	draw_colored_polygon(_oval(c, c - Vector2(16, 16)), UITheme.INK)
	draw_colored_polygon(_oval(c, c - Vector2(19, 19)), UITheme.CARD)
	for p in places:
		var at: Vector2 = p.at * size
		var n: int = p.heroes.size()
		for i in n:
			var x := at.x + (i - (n - 1) / 2.0) * FIGURE * 0.62 + (24.0 if p.ready else 0.0)
			draw_texture_rect(p.heroes[i], Rect2(x - FIGURE / 2.0, at.y - FIGURE / 2.0, FIGURE, FIGURE), false)
		if p.ready:
			draw_texture_rect(SEAL, Rect2(at + Vector2(-FIGURE * 0.95, -32), Vector2(64, 64)), false)
