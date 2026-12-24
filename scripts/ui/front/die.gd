class_name Die
extends Control
## A house's pair of dice in relief: a question mark before the throw, a golden halo while it
## waits for the player's click (hot) or has to roll again (mark). Each die is thrown on its
## own path (DieThrow) and stops on the face it was given.

signal clicked
signal knocked(strength: float)   # a die hits the table, 1: hardest, 0: its last
signal picked_up
signal landed                     # all the dice lie still

const SIDES := [74.0, 56.0]   # first die, tie-break die
const GAP := 28.0

var faces := [0, 0]    # 0: not thrown yet; one entry: save from before the second die
var dim := false       # outside the current roll
var hot := false       # waits for the player's click
var mark := false      # tied: will roll again
var rim := UITheme.INK   # house colour: ties the die to its seat
var _t := 0.0
var _form := DieCube.new()
var _rest: Array[Basis] = []       # how each die lies
var _throws: Array[DieThrow] = []  # empty: nothing moves


func _init() -> void:
	size = Vector2(SIDES[0] + GAP + SIDES[1], SIDES[0])
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_lay()


func _gui_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if hot and mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()


func _process(delta: float) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hot else Control.CURSOR_ARROW
	tooltip_text = "Vos dés\nClic ou Entrée : les lancer." if hot else ""
	if hot or mark:
		_t += delta
		queue_redraw()
	if not _throws.is_empty():
		_roll(delta)


func thrown() -> bool:
	return faces.any(func(f: Variant) -> bool: return f > 0)


## Lies still on these faces at once.
func set_value(v: Variant) -> void:
	_throws.clear()
	faces = _read(v)
	_lay()


static func _read(v: Variant) -> Array:
	if v is Array:
		return v.duplicate()
	return [int(v / 10.0), int(v) % 10] if int(v) > 6 else [int(v)]


## Throws the dice from `hand` (from this control's corner) after `wait` seconds; they stop on v.
func throw_to(v: Variant, hand: Vector2, wait: float, rng: RandomNumberGenerator) -> void:
	faces = _read(v)
	if _rest.size() != faces.size():
		_lay()
	_throws.clear()
	var spots := _spots()
	for i in faces.size():
		var from_hand := hand - spots[i] + Vector2((i - 0.5) * 50.0, rng.randf_range(-20.0, 20.0))
		var yaw := deg_to_rad(rng.randf_range(-6.0, 28.0)) * (1.0 if i == 0 else -1.0)   # they come from either side
		_throws.append(DieThrow.make(_form, faces[i], SIDES[i], from_hand, yaw, wait + i * rng.randf_range(0.03, 0.1), rng, _rest[i]))
	queue_redraw()


func _roll(delta: float) -> void:
	var still := true
	for i in _throws.size():
		var th := _throws[i]
		if th.done():
			continue
		match th.step(delta):
			"lift":
				if i == 0:
					picked_up.emit()
			"knock":
				knocked.emit(0.0 if th.done() else clampf(th.pos.length() / (SIDES[i] * 4.0), 0.0, 1.0))
		still = still and th.done()
	queue_redraw()
	if still:
		for i in _throws.size():
			_rest[i] = _throws[i].turn
		_throws.clear()
		landed.emit()


## Dice laid flat, the second a little askew.
func _lay() -> void:
	_rest.clear()
	for i in faces.size():
		_rest.append(_form.flat(maxi(faces[i], 1), 0.05 if i == 0 else -0.16))
	queue_redraw()


## Centre of each die at rest.
func _spots() -> Array[Vector2]:
	var w := -GAP
	for i in faces.size():
		w += SIDES[i] + GAP
	var x := (size.x - w) / 2.0
	var out: Array[Vector2] = []
	for i in faces.size():
		out.append(Vector2(x + SIDES[i] / 2.0, size.y - SIDES[i] / 2.0))
		x += SIDES[i] + GAP
	return out


func _draw() -> void:
	if hot or mark:
		var p := 0.5 + 0.5 * sin(_t * 5.0)
		draw_rect(Rect2(Vector2.ZERO, size).grow(15.0 + 2.0 * p), Color(UITheme.GOLD_HI, 0.55 + 0.45 * p), false, 3.0)
	var spots := _spots()
	var fade := 0.55 if dim else 0.0
	for i in faces.size():
		if i < _throws.size():
			var th := _throws[i]
			_form.draw(self, spots[i] + th.pos, th.height, th.turn, SIDES[i], rim, th.waiting(), fade)
		else:
			_form.draw(self, spots[i], SIDES[i] / 2.0, _rest[i], SIDES[i], rim, faces[i] <= 0, fade)
