class_name Die
extends Control
## A house's pair of dice: faces with pips, a question mark before the throw, a golden
## halo while it waits for the player's click (hot) or has to roll again (mark).

const SIDES := [74.0, 56.0]   # first die, tie-break die
const GAP := 8.0
const PIPS := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]],
	4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], 5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]],
	6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}
signal clicked
var faces := [0, 0]    # 0: not thrown yet; one entry: save from before the second die
var dim := false       # outside the current roll
var hot := false       # waits for the player's click
var mark := false      # tied: will roll again
var rim := Color.TRANSPARENT   # house colour: ties the die to its seat
var _t := 0.0

func _init() -> void:
	size = Vector2(SIDES[0] + GAP + SIDES[1], SIDES[0])
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP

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

func thrown() -> bool:
	return faces.any(func(f: Variant) -> bool: return f > 0)

func set_value(v: Variant) -> void:
	if v is Array:
		faces = v.duplicate()
	else:
		faces = [int(v / 10.0), int(v) % 10] if int(v) > 6 else [int(v)]

func _draw() -> void:
	if hot or mark:
		var p := 0.5 + 0.5 * sin(_t * 5.0)
		draw_rect(Rect2(Vector2.ZERO, size).grow(5.0 + 2.0 * p), Color(UITheme.GOLD_HI, 0.55 + 0.45 * p), false, 3.0)
	var w := -GAP
	for i in faces.size():
		w += SIDES[i] + GAP
	var x := (size.x - w) / 2.0
	for i in faces.size():
		var sd: float = SIDES[i]
		_draw_die(Rect2(Vector2(x, size.y - sd), Vector2(sd, sd)), faces[i], i)
		x += sd + GAP

func _draw_die(r: Rect2, face: int, i: int) -> void:
	var a := 0.45 if dim else 1.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UITheme.IVORY, a)
	sb.set_corner_radius_all(int(r.size.x * 0.2))
	sb.border_color = Color(rim, a) if rim.a > 0.0 else Color(UITheme.INK, a)
	sb.set_border_width_all(4 if rim.a > 0.0 else 2)
	sb.shadow_color = Color(0, 0, 0, 0.0 if dim else 0.45)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(2, 4)
	draw_set_transform(r.get_center(), 0.12 if i == 1 else 0.0)   # second die a little askew
	draw_style_box(sb, Rect2(-r.size / 2.0, r.size))
	var ink := Color(UITheme.INK, a)
	if face <= 0:
		var f: Font = UITheme.title_font
		draw_string(f, Vector2(-r.size.x / 2.0, r.size.y * 0.2), "?", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y * 0.55), ink)
	else:
		for q: Variant in PIPS[clampi(face, 1, 6)]:
			draw_circle(Vector2(q[0], q[1]) * r.size.x * 0.25, r.size.x * 0.085, ink)
	draw_set_transform(Vector2.ZERO)
