class_name DieCube
extends DieForm
## Die with six faces and their pips; two opposite faces add up to 7.

const PIPS := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], 5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
	6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}
const FACE := 0.41   # half width of the ivory, in sides

static var _face := PackedVector2Array()   # outline of a face, side 1


func _init() -> void:
	normals = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
	for i in 8:
		corners.append(Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * (0.5 - rounding))
	if _face.is_empty():
		for c in 4:
			for i in 5:
				_face.append(Vector2.ONE.rotated(PI / 2.0 * c) * (FACE - 0.12) + Vector2.RIGHT.rotated(PI / 2.0 * (c + i / 4.0)) * 0.12)
		_face.append(_face[0])


func upright(face: int) -> Basis:
	var up := normals[face - 1]
	if up.z < -0.5:
		return Basis(Vector3.RIGHT, PI)
	return Basis.IDENTITY if up.z > 0.5 else Basis(up.cross(Vector3.BACK), PI / 2.0)


func settle(yaw: float, rng: RandomNumberGenerator) -> float:
	return yaw + PI / 2.0 * rng.randi_range(0, 3)


func rolled(a: float) -> float:
	return (1.0 - cos(a) + sin(a)) / 2.0


func _draw_face(ci: CanvasItem, mid: Vector2, b: Basis, i: int, side: float, bone: Color, ink: Color, asked: bool) -> void:
	var at := mid + _flat(b * normals[i] * side / 2.0)
	var u := normals[i].abs()
	u = Vector3(u.z + u.y, 0, u.x)   # an edge of the face; the other one follows
	var x := _flat(b * u)
	var y := _flat(b * normals[i].cross(u))
	ci.draw_set_transform_matrix(Transform2D(x * side, y * side, at))
	ci.draw_colored_polygon(_face.slice(0, -1), bone)
	ci.draw_polyline(_face, bone, 1.5 / side, true)
	ci.draw_set_transform_matrix(Transform2D(x, y, at))
	if asked:
		ci.draw_string(UITheme.title_font, Vector2(-side / 2.0, side * 0.2), "?", HORIZONTAL_ALIGNMENT_CENTER, side, roundi(side * 0.6), ink)
		return
	for q: Array in PIPS[i + 1]:
		ci.draw_circle(Vector2(q[0], q[1]) * side * 0.23, side * 0.08, ink, true, -1.0, true)
