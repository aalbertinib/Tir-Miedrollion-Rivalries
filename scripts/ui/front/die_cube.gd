class_name DieCube
extends RefCounted
## Draws one die in relief on a canvas item, seen from above and slightly in front: a cube with
## rounded edges in its house's colour, ivory faces, pips, and its shadow on the table.

const PIPS := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], 5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
	6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}
## Outward normal of the faces 1 to 6; two opposite faces add up to 7.
const NORMALS: Array[Vector3] = [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const VIEW := Vector2(0.914, 0.407)   # cosine and sine of the view's slant (24°)
const RISE := 0.6                     # how far up the screen a die in the air goes
const FAR := 1100.0                   # distance of the eye: a die in the air looks bigger
const LIGHT := Vector3(-0.35, -0.45, 0.82)
const ROUND := 0.15                   # radius of the edges, in sides
const FACE := 0.41                    # half width of the ivory, in sides

static var _face := PackedVector2Array()   # outline of a face, side 1
static var _ball := PackedVector2Array()


## Height of the centre of a die touching the table, turned by b.
static func reach(b: Basis, side: float) -> float:
	return side * ((0.5 - ROUND) * (absf(b.x.z) + absf(b.y.z) + absf(b.z.z)) + ROUND)


## at: where it lies on ci when it rests; height: of its centre above the table; asked: « ? »
## instead of the pips; fade: 0 to 1, towards the background.
static func draw(ci: CanvasItem, at: Vector2, height: float, b: Basis, side: float, edge: Color, asked: bool, fade: float) -> void:
	if _face.is_empty():
		_prepare()
	var up := height - side / 2.0
	var k := FAR / (FAR - up)
	var mid := at - Vector2(0, up * RISE)
	var ground := at + Vector2(0, side / 2.0 * VIEW.y)
	var body := PackedVector2Array()
	var shade := PackedVector2Array()
	for i in 8:
		var v := b * (Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * side * (0.5 - ROUND))
		var c := mid + _flat(v) * k
		var z := height + v.z
		var s := ground + Vector2(v.x + z * 0.22, v.y * VIEW.x + z * 0.1)
		for q in _ball:
			body.append(c + q * side * ROUND * k)
			shade.append(s + q * side * ROUND)
	_shadow(ci, Geometry2D.convex_hull(shade), maxf(up, 0.0) / side, fade)
	body = Geometry2D.convex_hull(body)
	var rim := edge.lerp(UITheme.BG, fade)
	ci.draw_colored_polygon(body, rim)
	ci.draw_polyline(body, rim.darkened(0.35), 1.5, true)
	for i in 6:
		var n := b * NORMALS[i]
		if n.y * VIEW.y + n.z * VIEW.x > 0.02:
			_draw_face(ci, mid + _flat(n * side / 2.0) * k, b, i, n, side * k, asked, fade)
	ci.draw_set_transform(Vector2.ZERO)


static func _prepare() -> void:
	for i in 10:
		_ball.append(Vector2.RIGHT.rotated(TAU * i / 10.0))
	for c in 4:
		for i in 5:
			var a := PI / 2.0 * (c + i / 4.0)
			_face.append(Vector2.ONE.rotated(PI / 2.0 * c) * (FACE - 0.12) + Vector2.RIGHT.rotated(a) * 0.12)
	_face.append(_face[0])


## Offset on the screen of a point v away from the centre of the die.
static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y * VIEW.x - v.z * VIEW.y)


## Wider and paler as the die goes up.
static func _shadow(ci: CanvasItem, hull: PackedVector2Array, up: float, fade: float) -> void:
	var ink := Color(0, 0, 0, 0.17 / (1.0 + up * 0.9) * (1.0 - fade))
	for i in 3:
		for p in Geometry2D.offset_polygon(hull, (i - 0.5) * (3.0 + 5.0 * up), Geometry2D.JOIN_ROUND):
			ci.draw_colored_polygon(p, ink)


static func _draw_face(ci: CanvasItem, at: Vector2, b: Basis, i: int, n: Vector3, side: float, asked: bool, fade: float) -> void:
	var u := NORMALS[i].abs()
	u = Vector3(u.z + u.y, 0, u.x)   # an edge of the face; the other one follows
	var x := _flat(b * u)
	var y := _flat(b * NORMALS[i].cross(u))
	var lit := clampf(0.42 + 0.62 * n.dot(LIGHT), 0.35, 1.0)
	var bone := UITheme.IVORY.darkened(1.0 - lit).lerp(UITheme.BG, fade)
	var ink := UITheme.INK.lerp(UITheme.BG, fade)
	ci.draw_set_transform_matrix(Transform2D(x * side, y * side, at))
	ci.draw_colored_polygon(_face.slice(0, -1), bone)
	ci.draw_polyline(_face, bone, 1.5 / side, true)
	ci.draw_set_transform_matrix(Transform2D(x, y, at))
	if asked:
		var px := roundi(side * 0.6)
		ci.draw_string(UITheme.title_font, Vector2(-side / 2.0, side * 0.2), "?", HORIZONTAL_ALIGNMENT_CENTER, side, px, ink)
		return
	for q: Array in PIPS[i + 1]:
		ci.draw_circle(Vector2(q[0], q[1]) * side * 0.23, side * 0.08, ink, true, -1.0, true)
