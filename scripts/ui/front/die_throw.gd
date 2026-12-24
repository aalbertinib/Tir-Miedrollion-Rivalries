class_name DieThrow
extends RefCounted
## One die's throw, worked out backwards from the face it must show: picked up, thrown from
## the hand, two or three bounces, then it rolls over its edges and stops. Lengths in pixels,
## x to the right, y down the table, z up; the die comes to rest at the origin.

const HOPS := [[2.4, 0.36, 5.0], [1.3, 0.27, 3.4], [0.7, 0.17, 2.2]]   # way (sides), time (s), turn (rad)

var pos := Vector2.ZERO        # on the table
var height := 0.0              # centre of the die above the table
var turn := Basis.IDENTITY
var side := 74.0
var _legs: Array[Dictionary] = []   # from the hand to rest
var _leg := 0
var _t := 0.0


## Basis of a die lying flat with `face` up, turned by `yaw` on the table.
static func flat(face: int, yaw: float) -> Basis:
	var up: Vector3 = DieCube.NORMALS[clampi(face, 1, 6) - 1]
	var b := Basis.IDENTITY
	if up.z < -0.5:
		b = Basis(Vector3.RIGHT, PI)
	elif up.z < 0.5:
		b = Basis(up.cross(Vector3.BACK), PI / 2.0)
	return Basis(Vector3.BACK, yaw) * b


## face: result; hand: where it is thrown from; lean: which way it arrives (-1 from the right,
## 1 from the left); from: how it lies before the throw; wait: seconds before it is picked up.
static func make(face: int, px: float, hand: Vector2, lean: float, from: Basis, wait: float, rng: RandomNumberGenerator) -> DieThrow:
	var d := DieThrow.new()
	d.side = px
	var pace := rng.randf_range(0.9, 1.15)
	var yaw := lean * deg_to_rad(rng.randf_range(-6.0, 28.0))
	var way := Vector2.UP.rotated(yaw)
	var legs: Array[Dictionary] = []
	for i in rng.randi_range(1, 2):   # last first: over its edges, slower and slower
		legs.append({"kind": "roll", "time": (0.34 - 0.08 * i) * pace, "step": way * px, "axis": _across(way), "angle": PI / 2.0})
	for i in range(HOPS.size() - 1, 0, -1):
		if i == 2 and rng.randf() < 0.35:
			continue   # one bounce less
		var w := way.rotated(rng.randf_range(-0.3, 0.3))
		var hop: Array = HOPS[i]
		legs.append({"kind": "hop", "time": hop[1] * pace, "step": w * px * hop[0] * rng.randf_range(0.8, 1.2),
			"top": px * (0.85 if i == 1 else 0.28) * rng.randf_range(0.75, 1.25), "axis": _skew(w, rng), "angle": hop[2] * rng.randf_range(0.8, 1.3)})
	var land := Vector2.ZERO
	for l: Dictionary in legs:
		land -= l.step
	var fly := land - hand
	legs.append({"kind": "fly", "time": HOPS[0][1] * pace, "step": fly, "top": px * rng.randf_range(1.5, 2.1), "axis": _skew(fly.normalized(), rng), "angle": HOPS[0][2] * rng.randf_range(0.8, 1.3)})
	var at := Vector2.ZERO
	var b := flat(face, yaw + PI / 2.0 * rng.randi_range(0, 3))
	for l: Dictionary in legs:
		at -= l.step
		b = Basis(l.axis, -l.angle) * b
		l.at = at
		l.turn = b.orthonormalized()
	legs.append({"kind": "lift", "time": 0.26, "step": hand, "at": Vector2.ZERO, "turn": from, "to": legs[-1].turn, "top": legs[-1].top})
	if wait > 0.0:
		legs.append({"kind": "wait", "time": wait, "step": Vector2.ZERO, "at": Vector2.ZERO, "turn": from})
	legs.reverse()
	d._legs = legs
	d._pose(0.0)
	return d


## Axis a die turns around when it rolls towards `way`.
static func _across(way: Vector2) -> Vector3:
	return Vector3.BACK.cross(Vector3(way.x, way.y, 0.0))


static func _skew(way: Vector2, rng: RandomNumberGenerator) -> Vector3:
	var along := Vector3(way.x, way.y, 0.0)
	return (_across(way) + along * rng.randf_range(-0.6, 0.6) + Vector3.BACK * rng.randf_range(-0.6, 0.6)).normalized()


func done() -> bool:
	return _leg >= _legs.size()


## Still on the table, before it is picked up.
func waiting() -> bool:
	return not done() and _legs[_leg].kind in ["wait", "lift"]


## Moves on by delta. Returns what it met on the way: "", "lift" (picked up) or "knock" (hit the table).
func step(delta: float) -> String:
	var met := ""
	_t += delta
	while not done() and _t >= _legs[_leg].time:
		_t -= _legs[_leg].time
		if _legs[_leg].kind != "wait" and _legs[_leg].kind != "lift":
			met = "knock"
		_leg += 1
		if not done() and _legs[_leg].kind == "lift":
			met = "lift"
	_pose(0.0 if done() else _t / float(_legs[_leg].time))
	return met


func _pose(u: float) -> void:
	if done():
		var l: Dictionary = _legs[-1]
		pos = Vector2.ZERO
		turn = (Basis(l.axis, l.angle) * (l.turn as Basis)).orthonormalized()
		height = DieCube.reach(turn, side)
		return
	var l: Dictionary = _legs[_leg]
	var go := u
	var z := 0.0
	turn = l.turn
	match l.kind:
		"roll":   # hangs on the edge, then falls over
			var a := PI / 2.0 * (u + 0.6 * sin(TAU * u) / TAU)
			turn = Basis(l.axis, a) * turn
			go = (1.0 - cos(a) + sin(a)) / 2.0
		"hop":
			turn = Basis(l.axis, l.angle * u) * turn
			z = l.top * 4.0 * u * (1.0 - u)
		"fly":
			turn = Basis(l.axis, l.angle * u) * turn
			z = l.top * (1.0 + 0.8 * u - 1.8 * u * u)
		"lift":
			go = smoothstep(0.0, 1.0, u)
			turn = Basis(turn.get_rotation_quaternion().slerp((l.to as Basis).get_rotation_quaternion(), go))
			z = l.top * go
	pos = l.at + l.step * go
	height = z + DieCube.reach(turn, side)
