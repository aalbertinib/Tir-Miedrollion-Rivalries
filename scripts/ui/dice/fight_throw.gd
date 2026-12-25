class_name FightThrow
extends Control
## The dice of a battle (one, ten faces) or of a duel (one each, six faces) thrown between the
## two houses, then what they give. Display only: the rules have rolled already (FightDice).
## A click or a key goes straight on.

const HOLD := 1.4        # seconds the outcome stays
const SAFE := 0.25       # a second click of the order is not a skip
const TEN := 150.0       # sizes of the dice
const SIX := 88.0

signal ended

var sfx: Sfx
var _queue: Array[Dictionary] = []   # {title, duel, a, b, na, nb, fa, fb, dice, sum, out, good}
var _dice: Array[Dictionary] = []    # {form, throw, side, spot, col}
var _box: VBoxContainer
var _title: Label
var _sides: Array[Dictionary] = []   # {banner, words, force}, attacker first
var _stage: Control                  # the dice are drawn over everything
var _field: Control                  # keeps their room between the banners
var _sum: Label
var _out: Label
var _age := 0.0
var _held := -1.0                    # seconds since they stopped, -1: they roll
var _rng := RandomNumberGenerator.new()   # animation only


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	_rng.randomize()
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.draw.connect(_draw_dice)
	add_child(_stage)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BG)


func playing() -> bool:
	return visible


## Shows these fights one after the other.
func play(fights: Array[Dictionary]) -> void:
	_queue = fights
	visible = true
	set_process(true)
	_next()


## The game is left: nothing more is shown nor told.
func stop() -> void:
	_queue.clear()
	_dice.clear()
	visible = false
	set_process(false)


func _next() -> void:
	if _queue.is_empty():
		stop()
		ended.emit()
		return
	_age = 0.0
	_held = -1.0
	_lay(_queue.pop_front())


func _lay(f: Dictionary) -> void:
	if not is_instance_valid(_box):
		_build()
	_title.text = Platform.words(f.title)
	for i in 2:
		var side: Dictionary = _sides[i]
		(side.banner as HouseBanner).house = f.a if i == 0 else f.b
		(side.banner as HouseBanner).queue_redraw()
		(side.words as Label).text = Platform.words(f.na if i == 0 else f.nb)
		(side.force as Label).text = Platform.words(f.fa if i == 0 else f.fb)
	_field.custom_minimum_size = Vector2(minf(620.0, size.x * 0.45), 280.0)
	_out.text = Platform.words(f.out)
	if f.col is Color:
		_out.add_theme_color_override("font_color", f.col)
	else:
		_out.remove_theme_color_override("font_color")
	_sum.text = Platform.words(f.sum)
	_tell(false)
	_dice.clear()
	var lag := 0.08
	if f.duel:
		for i in 2:
			var to := -1.0 if i == 0 else 1.0
			var yaw := -to * deg_to_rad(_rng.randf_range(52.0, 78.0))
			_add(DieCube.new(), f.dice[i], SIX, Vector2(to * 95.0, 0), Vector2(to * 460.0, 150.0), yaw, lag + i * 0.12, Look.col(f.a if i == 0 else f.b))
	else:
		_add(DieTen.new(), f.dice[0], TEN, Vector2.ZERO, Vector2(-380, 230), deg_to_rad(_rng.randf_range(35.0, 60.0)), lag, Look.col(f.a))
	if sfx:
		sfx.play("dice")


## The stage of every fight, built once: each fight only changes its words and banners.
func _build() -> void:
	_box = GameScreen.column(self, UITheme.SP_4)
	move_child(_box, 0)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = GameScreen.line(_box, "", "TitleLabel")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line_up := GameScreen.row(_box, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	_sides = [_side(line_up)]
	_field = Control.new()
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_up.add_child(_field)
	_sides.append(_side(line_up))
	_out = GameScreen.line(_box, "", "TitleLabel")
	_out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum = GameScreen.line(_box, "", "MutedLabel")
	_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _side(parent: Node) -> Dictionary:
	var col := GameScreen.column(parent, UITheme.SP_2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 230.0
	var b := HouseBanner.make("", 120.0, 170.0)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	var words := GameScreen.line(col, "", "HeadingLabel")
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var force := GameScreen.line(col, "", "StrongLabel", UITheme.GOLD_HI)
	force.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return {"banner": b, "words": words, "force": force}


## hand: where it is thrown from, away from its spot.
func _add(form: DieForm, face: int, side: float, spot: Vector2, hand: Vector2, yaw: float, lag: float, col: Color) -> void:
	_dice.append({"form": form, "side": side, "spot": spot, "col": col, "throw": DieThrow.make(form, face, side, hand - spot, yaw, lag, _rng)})


func _process(delta: float) -> void:
	_age += delta
	if _held >= 0.0:
		_held += delta
		if _held > HOLD:
			_next()
		return
	var still := true
	for d in _dice:
		var th: DieThrow = d.throw
		if not th.done() and th.step(delta) == "knock" and sfx:
			sfx.play("dice_land", _rng.randf_range(0.8, 1.0) if th.done() else _rng.randf_range(1.0, 1.25))
		still = still and th.done()
	_stage.queue_redraw()
	if still:
		_held = 0.0
		_tell(true)


## The outcome keeps its room while the dice roll.
func _tell(on: bool) -> void:
	_sum.modulate.a = 1.0 if on else 0.0
	_out.modulate.a = _sum.modulate.a


func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey or ev is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if ev.is_pressed() and not ev.is_echo() and _age > SAFE:
		_next()


func _draw_dice() -> void:
	if not is_instance_valid(_field):
		return
	var mid := _field.get_global_rect().get_center() - _stage.get_global_rect().position
	for d in _dice:
		var th: DieThrow = d.throw
		if not th.waiting():
			(d.form as DieForm).draw(_stage, mid + d.spot + th.pos, th.height, th.turn, d.side, d.col)
