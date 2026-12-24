class_name DieForm
extends RefCounted
## Shape of a die and how it is drawn in relief on a canvas item, seen from above and slightly
## in front: a solid with rounded edges in its house's colour, ivory faces, its shadow on the
## table. DieCube: six faces; DieTen: ten. x to the right, y down the table, z up; lengths in sides.

const VIEW := Vector2(0.914, 0.407)   # cosine and sine of the view's slant (24°)
const RISE := 0.6                     # how far up the screen a die in the air goes
const FAR := 1100.0                   # distance of the eye: a die in the air looks bigger
const LIGHT := Vector3(-0.35, -0.45, 0.82)

static var _ball := PackedVector2Array()

var corners: Array[Vector3] = []   # centres of the rounded corners
var normals: Array[Vector3] = []   # outward, face 1 first
var rounding := 0.15               # radius of the edges
var tip := PI / 2.0                # turn from one face to the next when it rolls
var hop := 1.0                     # length and height of its bounces
var rest := 0.5                    # height of its centre when it lies flat


## Turn that puts `face` up.
func upright(_face: int) -> Basis:
	return Basis.IDENTITY


## How it may lie once stopped, after coming from `yaw`.
func settle(yaw: float, _rng: RandomNumberGenerator) -> float:
	return yaw


## How far it has moved after turning by `a` over an edge, in sides.
func rolled(a: float) -> float:
	return rest * a


## Basis of a die lying flat with `face` up, turned by `yaw` on the table.
func flat(face: int, yaw: float) -> Basis:
	return Basis(Vector3.BACK, yaw) * upright(clampi(face, 1, normals.size()))


## Height of the centre of a die touching the table, turned by b.
func reach(b: Basis, side: float) -> float:
	var low := 0.0
	for c in corners:
		low = maxf(low, -(b * c).z)
	return side * (low + rounding)


## at: where it lies on ci when it rests; height: of its centre above the table; asked: « ? »
## instead of the value; fade: 0 to 1, towards the background.
func draw(ci: CanvasItem, at: Vector2, height: float, b: Basis, side: float, edge: Color, asked := false, fade := 0.0) -> void:
	if _ball.is_empty():
		for i in 10:
			_ball.append(Vector2.RIGHT.rotated(TAU * i / 10.0))
	var up := height - side * rest
	var k := FAR / (FAR - up)
	var mid := at - Vector2(0, up * RISE)
	var ground := at + Vector2(0, side * rest * VIEW.y)
	var body := PackedVector2Array()
	var shade := PackedVector2Array()
	for corner in corners:
		var v := b * (corner * side)
		var c := mid + _flat(v) * k
		var z := height + v.z
		var s := ground + Vector2(v.x + z * 0.22, v.y * VIEW.x + z * 0.1)
		for q in _ball:
			body.append(c + q * side * rounding * k)
			shade.append(s + q * side * rounding)
	_shadow(ci, Geometry2D.convex_hull(shade), maxf(up, 0.0) / side, fade)
	body = Geometry2D.convex_hull(body)
	var rim := edge.lerp(UITheme.BG, fade)
	ci.draw_colored_polygon(body, rim)
	ci.draw_polyline(body, rim.darkened(0.35), 1.5, true)
	var ink := UITheme.INK.lerp(UITheme.BG, fade)
	for i in normals.size():
		var n := b * normals[i]
		if n.y * VIEW.y + n.z * VIEW.x > 0.02:
			var lit := clampf(0.42 + 0.62 * n.dot(LIGHT), 0.35, 1.0)
			_draw_face(ci, mid, b, i, side * k, UITheme.IVORY.darkened(1.0 - lit).lerp(UITheme.BG, fade), ink, asked)
	ci.draw_set_transform(Vector2.ZERO)


## Face i of a die whose centre is at mid.
func _draw_face(_ci: CanvasItem, _mid: Vector2, _b: Basis, _i: int, _side: float, _bone: Color, _ink: Color, _asked: bool) -> void:
	pass


## Offset on the screen of a point v away from the centre of the die.
static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y * VIEW.x - v.z * VIEW.y)


## Wider and paler as the die goes up.
static func _shadow(ci: CanvasItem, hull: PackedVector2Array, up: float, fade: float) -> void:
	var ink := Color(0, 0, 0, 0.17 / (1.0 + up * 0.9) * (1.0 - fade))
	for i in 3:
		for p in Geometry2D.offset_polygon(hull, (i - 0.5) * (3.0 + 5.0 * up), Geometry2D.JOIN_ROUND):
			ci.draw_colored_polygon(p, ink)
