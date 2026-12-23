class_name Vellum
extends PanelContainer
## A vellum sheet: what is said or read. Everything placed inside takes the ink colours
## (UITheme.vellum()). torn: the uneven edge of a letter, for what lies on the map.

var torn := false
var col: VBoxContainer   # the sheet's content, top to bottom

var _edge := PackedVector2Array()


static func make(w := 0.0, pad := 24.0, letter := false) -> Vellum:
	var v := Vellum.new()
	v.torn = letter
	v.theme = UITheme.vellum()
	v.custom_minimum_size.x = w
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	if letter:
		var sb := StyleBoxEmpty.new()
		for s: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			sb.set_content_margin(s, pad)
		v.add_theme_stylebox_override("panel", sb)
	else:
		v.add_theme_stylebox_override("panel", UITheme.sheet_box(pad))
	v.col = VBoxContainer.new()
	v.col.add_theme_constant_override("separation", UITheme.SP_2)
	v.add_child(v.col)
	return v


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and torn:
		_tear()


## Uneven outline, always the same for a given size.
func _tear() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	_edge.clear()
	var corners := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var inward := (b - a).normalized().rotated(PI / 2.0)
		var n := maxi(3, int(a.distance_to(b) / 36.0))
		for j in n:
			_edge.append(a.lerp(b, float(j) / n) + inward * r.randf_range(0.0, 5.0))
	queue_redraw()


func _draw() -> void:
	if not torn or _edge.size() < 3:
		return
	for i in 3:
		draw_set_transform(Vector2(0, 3.0 + 2.0 * i))
		draw_colored_polygon(_edge, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(_edge, UITheme.VELLUM)
