class_name MapOnTable
extends Control
## The painted map lying on the council table, seen at an angle, a figure of each house on
## its capital. Drifts with the mouse; still when « Animations » is off.

const MAP := preload("res://assets/map/carte.png")
const CELLS := Vector2i(24, 16)
const TURN := deg_to_rad(-9.0)
const TILT := 0.55          # height kept once tilted
const DEPTH := 0.32         # how much the far edge shrinks
const EDGE := 0.012         # border of bare vellum, in map widths
const PARALLAX := 14.0
const EASE := 1.5           # mouse follow, 1/s
const POSES := ["str_m", "cha_f", "dip_m", "str_f", "cha_m"]

var main: Main
var _sheet: ArrayMesh
var _rim: ArrayMesh
var _look := Vector2.ZERO   # smoothed mouse, -1..1
var _white: Texture2D
var _figures: Array[Dictionary] = []   # {uv, tex}


func _init(m: Main) -> void:
	main = m
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(img)
	for n: String in MapData.PROV:
		var p: Dictionary = MapData.PROV[n]
		var i := GameData.PLAYERS.find(p.fac)
		if i >= 0 and p.capital:
			_figures.append({"uv": p.token / MapData.SIZE, "tex": Look.set_tex(Look.DEFAULT[p.fac], POSES[i])})
	_figures.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.uv.y < b.uv.y)
	resized.connect(_lay)


func _process(dt: float) -> void:
	if not main.fx.anim or size.x <= 0.0:
		return
	var aim := (get_local_mouse_position() / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	var was := _look
	_look = _look.lerp(aim, 1.0 - exp(-dt * EASE))
	if _look.distance_to(was) > 0.0005:
		queue_redraw()


## Point uv (0..1) of the map on the screen.
func at(uv: Vector2) -> Vector2:
	var w := size.y * 1.2
	var p := ((uv - Vector2(0.5, 0.5)) * Vector2(1.0, MapData.SIZE.y / MapData.SIZE.x)).rotated(TURN)
	var far := 1.0 / (1.0 - p.y * DEPTH * 2.0)
	return Vector2(size.x * 0.71, size.y * 0.55) + Vector2(p.x * far, p.y * far * (1.0 - TILT + 0.42)) * w


func _lay() -> void:
	_sheet = _grid(0.0)
	_rim = _grid(EDGE)
	queue_redraw()


func _grid(grow_by: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in CELLS.y + 1:
		for x in CELLS.x + 1:
			var uv := Vector2(x, y) / Vector2(CELLS)
			uvs.append(uv)
			pts.append(at(uv + (uv - Vector2(0.5, 0.5)) * grow_by * 2.0))
			if x < CELLS.x and y < CELLS.y:
				var i := y * (CELLS.x + 1) + x
				idx.append_array([i, i + 1, i + CELLS.x + 1, i + 1, i + CELLS.x + 2, i + CELLS.x + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _draw() -> void:
	if _sheet == null:
		return
	var off := -_look * PARALLAX
	draw_mesh(_rim, _white, Transform2D(0.0, off + Vector2(0, 16)), Color(0, 0, 0, 0.45))
	draw_mesh(_rim, _white, Transform2D(0.0, off), UITheme.VELLUM.darkened(0.3))
	draw_mesh(_sheet, MAP, Transform2D(0.0, off), Color(0.86, 0.87, 0.9))
	var px := size.y * 0.14
	for f in _figures:
		var c := at(f.uv) + off * 1.35
		draw_set_transform(c, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, px * 0.3, Color(0, 0, 0, 0.4), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(f.tex, Rect2(c - Vector2(px / 2.0, px * 0.92), Vector2(px, px)), false)
	# the words on the left stay readable
	var from := size.x * 0.43
	var to := size.x * 0.64
	draw_rect(Rect2(0, 0, from, size.y), UITheme.BG)
	draw_polygon(PackedVector2Array([Vector2(from, 0), Vector2(to, 0), Vector2(to, size.y), Vector2(from, size.y)]),
		PackedColorArray([UITheme.BG, Color(UITheme.BG, 0), Color(UITheme.BG, 0), UITheme.BG]))
