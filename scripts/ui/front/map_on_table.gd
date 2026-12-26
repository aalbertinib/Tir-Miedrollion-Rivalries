class_name MapOnTable
extends Control
## The painted map lying on the council table, seen at an angle, a figure of each house on
## its capital, clouds passing over and their shadows on the land (assets/fx/nuages.gdshader).
## Shifts with the mouse; still when « Animations » is off.

const MAP := preload("res://assets/map/carte.png")
const SKY := preload("res://assets/fx/nuages.gdshader")
const CELLS := Vector2i(24, 16)
const TURN := deg_to_rad(-9.0)
const TILT := 0.55          # height kept once tilted
const DEPTH := 0.32         # how much the far edge shrinks
const EDGE := 0.012         # border of bare vellum, in map widths
const WORDS := 460.0        # width kept for the menu in a narrow window
const PARALLAX := 14.0
const EASE := 1.5           # mouse follow, 1/s
const ALOFT := 0.09         # height of the clouds, in screen heights
const SKY_GROW := 0.12      # clouds past the edge of the map, in map widths
const BREATH := 0.018       # a figure at rest, part of its height
const FIELD := 256          # phone: side in pixels of the clouds' picture
const STEP := 1.0 / 30.0     # phone: time between two updates
const POSES: Array[String] = ["str_m", "cha_f", "dip_m", "str_f", "cha_m"]

var main: Main
var _sheet: ArrayMesh
var _rim: ArrayMesh
var _clouds: ArrayMesh
var _look := Vector2.ZERO   # smoothed mouse, -1..1
var _idle := 0.0
var _bake: SubViewport      # phone: the clouds, drawn small once an update, read by the two layers
var _bake_mat: ShaderMaterial
var _t := 78.0              # seconds: weather and figures
var _table: Node2D          # layers, from the table up
var _ground: Node2D
var _people: Node2D
var _sky: Node2D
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
	_table = _layer(_draw_table)
	_ground = _layer(_draw_ground, _weather(false))
	_people = _layer(_draw_people)
	_sky = _layer(_draw_sky, _weather(true))
	if Platform.mobile():
		_bake_clouds()
	resized.connect(_lay)


## Phone: the clouds are computed on FIELD² pixels instead of the whole screen, twice; the layers
## only read them (a little softer, much lighter).
func _bake_clouds() -> void:
	_bake = SubViewport.new()
	_bake.size = Vector2i(FIELD, FIELD)
	_bake.disable_3d = true
	_bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	_bake_mat = _weather(false)
	_bake_mat.set_shader_parameter("bake", true)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.material = _bake_mat
	_bake.add_child(r)
	add_child(_bake)
	for n: Node2D in [_ground, _sky]:
		var mat := n.material as ShaderMaterial
		mat.set_shader_parameter("field", _bake.get_texture())
		mat.set_shader_parameter("use_field", true)


func _layer(paint: Callable, mat: ShaderMaterial = null) -> Node2D:
	var n := Node2D.new()
	n.material = mat
	n.draw.connect(paint)
	add_child(n)
	return n


func _weather(aloft: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	mat.set_shader_parameter("aloft", aloft)
	mat.set_shader_parameter("grown", SKY_GROW)
	mat.set_shader_parameter("lit", UITheme.TEXT.lerp(Color.WHITE, 0.5))
	mat.set_shader_parameter("shade", UITheme.BG.lerp(Color.WHITE, 0.55))
	mat.set_shader_parameter("t", _t)
	return mat


func _process(dt: float) -> void:
	if not main.fx.anim or size.x <= 0.0:
		return
	if Platform.mobile():   # slow drift: 30 images a second look the same and halve the cloud shader's work
		_idle += dt
		if _idle < STEP:
			return
		dt = _idle
		_idle = 0.0
	var aim := (get_local_mouse_position() / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	_look = _look.lerp(aim, 1.0 - exp(-dt * EASE))
	_t += dt
	for n: Node2D in [_ground, _sky]:
		(n.material as ShaderMaterial).set_shader_parameter("t", _t)
	if _bake:
		_bake_mat.set_shader_parameter("t", _t)
		_bake.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shift()
	_people.queue_redraw()


## The higher a layer, the more it follows the mouse.
func _shift() -> void:
	var off := -_look * PARALLAX
	_table.position = off
	_ground.position = off
	_people.position = off * 1.35
	_sky.position = off * 2.2 - Vector2(0, size.y * ALOFT)


## Point uv (0..1) of the map on the screen.
func at(uv: Vector2) -> Vector2:
	var w := size.y * 1.2
	var p := ((uv - Vector2(0.5, 0.5)) * Vector2(1.0, MapData.SIZE.y / MapData.SIZE.x)).rotated(TURN)
	var far := 1.0 / (1.0 - p.y * DEPTH * 2.0)
	var mid := maxf(size.x * 0.69, WORDS + w * 0.52)
	return Vector2(mid, size.y * 0.55) + Vector2(p.x * far, p.y * far * (1.0 - TILT + 0.42)) * w


func _lay() -> void:
	_sheet = _grid(0.0)
	_rim = _grid(EDGE)
	_clouds = _grid(SKY_GROW)
	_shift()
	for n: Node2D in [_table, _ground, _people, _sky]:
		n.queue_redraw()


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


func _draw_table() -> void:
	if _rim:
		_table.draw_mesh(_rim, _white, Transform2D(0.0, Vector2(0, 16)), Color(0, 0, 0, 0.45))
		_table.draw_mesh(_rim, _white, Transform2D.IDENTITY, UITheme.VELLUM.darkened(0.3))


func _draw_ground() -> void:
	if _sheet:
		_ground.draw_mesh(_sheet, MAP, Transform2D.IDENTITY, Color(0.86, 0.87, 0.9))


func _draw_people() -> void:
	var px := size.y * 0.14
	for i in _figures.size():
		var c := at(_figures[i].uv)
		var tall := px * (1.0 + BREATH * sin(_t * 1.7 + i * 1.9))
		_people.draw_set_transform(c, 0.0, Vector2(1.0, 0.35))
		_people.draw_circle(Vector2.ZERO, px * 0.3, Color(0, 0, 0, 0.4), true, -1.0, true)
		_people.draw_set_transform(Vector2.ZERO)
		_people.draw_texture_rect(_figures[i].tex, Rect2(c - Vector2(px / 2.0, tall * 0.92), Vector2(px, tall)), false)


func _draw_sky() -> void:
	if _clouds:
		_sky.draw_mesh(_clouds, _white)
