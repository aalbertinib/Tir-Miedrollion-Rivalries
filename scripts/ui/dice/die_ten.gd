class_name DieTen
extends DieForm
## Die with ten kite faces numbered 1 to 10; two opposite faces add up to 11.

const TOP := [1, 7, 3, 9, 5]   # around the upper point
const GIRTH := 0.58            # from the axis to the corners around the middle
const POLE := 0.6

var _kites: Array[PackedVector3Array] = []   # point, corner, far corner, corner
var _frames: Array[Basis] = []               # face to die: right, down, out


func _init() -> void:
	rounding = 0.04
	tip = 1.1
	hop = 0.55
	normals.resize(10)
	_kites.resize(10)
	_frames.resize(10)
	var belt: Array[Vector3] = []
	var wave := POLE * (1.0 - cos(PI / 5.0)) / (1.0 + cos(PI / 5.0))   # keeps the kites flat
	for i in 10:
		belt.append(Vector3(cos(PI / 5.0 * i) * GIRTH, sin(PI / 5.0 * i) * GIRTH, wave if i % 2 else -wave))
	corners = [Vector3(0, 0, POLE), Vector3(0, 0, -POLE)]
	corners.append_array(belt)
	for i in 5:
		var far := 2 * i
		var kite := PackedVector3Array([Vector3(0, 0, POLE), belt[posmod(far - 1, 10)], belt[far], belt[far + 1]])
		_add(TOP[i], kite)
		_add(11 - TOP[i], PackedVector3Array(Array(kite).map(func(v: Vector3) -> Vector3: return -v)))
	rest = 0.0
	rest = reach(upright(1), 1.0)


func _add(face: int, kite: PackedVector3Array) -> void:
	var n := (kite[1] - kite[0]).cross(kite[3] - kite[0]).normalized()
	if n.dot(kite[0]) < 0.0:
		n = -n
	var down := (kite[2] - kite[0]).normalized()
	normals[face - 1] = n
	_kites[face - 1] = kite
	_frames[face - 1] = Basis(down.cross(n), down, n)


## The number reads upright.
func upright(face: int) -> Basis:
	return _frames[face - 1].transposed()


func settle(_yaw: float, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(-0.3, 0.3)


func _draw_face(ci: CanvasItem, mid: Vector2, b: Basis, i: int, side: float, bone: Color, ink: Color, _asked: bool) -> void:
	var kite := _kites[i]
	var out := normals[i] * rounding
	var heart := kite[0].lerp(kite[2], 0.62)
	var shape := PackedVector2Array()
	for v in kite:
		shape.append(mid + _flat(b * (heart.lerp(v, 0.88) + out)) * side)
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_colored_polygon(shape, bone)
	shape.append(shape[0])
	ci.draw_polyline(shape, bone, 2.0, true)
	var f := _frames[i]
	ci.draw_set_transform_matrix(Transform2D(_flat(b * f.x), _flat(b * f.y), mid + _flat(b * (heart + out)) * side))
	var px := roundi(side * 0.32)
	ci.draw_string(UITheme.title_font, Vector2(-side / 2.0, px * 0.34), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, side, px, ink)
	if i + 1 in [6, 9]:   # which way up
		ci.draw_line(Vector2(-px * 0.24, px * 0.5), Vector2(px * 0.24, px * 0.5), ink, maxf(2.0, px * 0.07), true)
