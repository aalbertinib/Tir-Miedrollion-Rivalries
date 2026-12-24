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
var form: DieForm
var _legs: Array[Dictionary] = []   # from the hand to rest
var _leg := 0
var _t := 0.0


## face: result; hand: where it is thrown from; yaw: which way it arrives (0: straight up the
## table); wait: seconds before it moves; from: how it lies before it is picked up (none: it is
## in the hand already).
static func make(shape: DieForm, face: int, px: float, hand: Vector2, yaw: float, wait: float, rng: RandomNumberGenerator, from: Variant = null) -> DieThrow:
	var d := DieThrow.new()
	d.form = shape
	d.side = px
	var far := px * shape.hop
	var pace := rng.randf_range(0.9, 1.15)
	var way := Vector2.UP.rotated(yaw)
	var legs: Array[Dictionary] = []
	for i in rng.randi_range(1, 2):   # last first: over its edges, slower and slower
		legs.append({"kind": "roll", "time": (0.34 - 0.08 * i) * pace, "step": way * px * shape.rolled(shape.tip), "axis": _across(way), "angle": shape.tip})
	for i in range(HOPS.size() - 1, 0, -1):
		if i == 2 and rng.randf() < 0.35:
			continue   # one bounce less
		var w := way.rotated(rng.randf_range(-0.3, 0.3))
		var hop: Array = HOPS[i]
		legs.append({"kind": "hop", "time": hop[1] * pace, "step": w * far * hop[0] * rng.randf_range(0.8, 1.2),
			"top": far * (0.85 if i == 1 else 0.28) * rng.randf_range(0.75, 1.25), "axis": _skew(w, rng), "angle": hop[2] * rng.randf_range(0.8, 1.3)})
	var land := Vector2.ZERO
	for l: Dictionary in legs:
		land -= l.step
	var fly := land - hand
	legs.append({"kind": "fly", "time": HOPS[0][1] * pace, "step": fly, "top": far * rng.randf_range(1.5, 2.1), "axis": _skew(fly.normalized(), rng), "angle": HOPS[0][2] * rng.randf_range(0.8, 1.3)})
	var at := Vector2.ZERO
	var b := shape.flat(face, shape.settle(yaw, rng))
	for l: Dictionary in legs:
		at -= l.step
		b = Basis(l.axis, -l.angle) * b
		l.at = at
		l.turn = b.orthonormalized()
	if from is Basis:
		legs.append({"kind": "lift", "time": 0.26, "step": hand, "at": Vector2.ZERO, "turn": from, "to": legs[-1].turn, "top": legs[-1].top})
	if wait > 0.0:
		legs.append({"kind": "wait", "time": wait, "step": Vector2.ZERO, "at": Vector2.ZERO, "turn": from if from is Basis else legs[-1].turn})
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
		var last: Dictionary = _legs[-1]
		pos = Vector2.ZERO
		turn = (Basis(last.axis, last.angle) * (last.turn as Basis)).orthonormalized()
		height = form.reach(turn, side)
		return
	var l: Dictionary = _legs[_leg]
	var go := u
	var z := 0.0
	turn = l.turn
	match l.kind:
		"roll":   # hangs on the edge, then falls over
			var a: float = l.angle * (u + 0.6 * sin(TAU * u) / TAU)
			turn = Basis(l.axis, a) * turn
			go = form.rolled(a) / form.rolled(l.angle)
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
	height = z + form.reach(turn, side)
