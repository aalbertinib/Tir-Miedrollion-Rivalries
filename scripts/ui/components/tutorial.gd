class_name Tutorial
extends Control
## The lesson, over the learning game: the screen darkens except around the element shown,
## a vellum card explains and offers Avant / Suivant / Quitter. A step may wait for a gesture
## (wait: a check on the game's state); every step's check runs each frame, and once true it
## stays done, so gestures count in any order. While busy() is true (a screen, a sheet) the
## lesson steps aside. The steps come from LearningGame. The mouse goes through the veil.
signal finished(completed: bool)
signal step_changed(i: int)

var fx: Fx                       # Node (scripts/ui/fx/fx.gd)
var sfx: Sfx                      # Node (scripts/ui/fx/sfx.gd)
var steps: Array = []        # [{t, b, target: Callable -> Rect2, wait: Callable -> bool, todo, prov}]
var busy: Callable           # -> bool: a window over the game
var safe: Callable           # -> Rect2: free map area (the card stays off side panels and bars when it fits)
var done := {}               # step index -> gesture made (kept across stop / start, cleared by reset)
var idx := -1
var _hole := Rect2()
var _t := 0.0
var _done_at := -1.0         # gesture step: moment the gesture was made
var _auto := true            # step reached by moving forward: the gesture made moves on to the next by itself
var _card: Vellum
var _title: Label
var _body: Label
var _todo: Label
var _todo_row: HBoxContainer
var _prog: Label
var _bar: StepBar
var _prev: CommandTile
var _next: CommandTile
const PAD := 24.0
var _wide := 460.0           # width of the card
var _phone := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_make()


## The card, laid out for the screen it lies on: made again when that turns into a phone's or back.
func _make() -> void:
	var phone := GameScreen.is_phone(get_viewport_rect().size)
	if _card and phone == _phone:
		return
	_phone = phone
	if _card:
		remove_child(_card)
		_card.queue_free()
	var pad := 14.0 if phone else PAD
	_wide = 400.0 if phone else 460.0
	_card = Vellum.make(_wide, pad)
	add_child(_card)
	var v := _card.col
	var top := GameScreen.row(v, UITheme.SP_2)
	top.add_child(Mark.sign("tutorial", 24.0))
	_prog = GameScreen.line(top, "", "SectionLabel")
	_title = GameScreen.text(v, "", "NameLabel" if phone else "TitleLabel")
	_body = GameScreen.text(v, "")
	_todo_row = GameScreen.row(v, UITheme.SP_2)
	_todo_row.add_child(Mark.sign("target", 24.0, "", UITheme.INK_DANGER))
	_todo = GameScreen.text(_todo_row, "", "StrongLabel", UITheme.INK_DANGER)
	_todo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if phone:   # its number beside the title, on one line
		_title.reparent(top)
		_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.move_child(_title, 1)
	_bar = StepBar.new()
	_bar.visible = not phone   # the number says it
	v.add_child(_bar)
	var foot := GameScreen.row(v, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	_prev = CommandTile.make("prev", "Précédent", func() -> void: go(idx - 1), "Revient à l'étape précédente.")
	_next = CommandTile.make("next", "Suivant", func() -> void: go(idx + 1), "Passe à l'étape suivante.")
	for t: CommandTile in [_prev, _next, CommandTile.make("exit", "Quitter", stop.bind(false), "Ferme la leçon. Elle se reprend depuis l'écran de pause.")]:
		t.focus_mode = Control.FOCUS_NONE
		if phone:
			t.sized(40.0)
		foot.add_child(t)
	# wrapping texts: width known from the first layout, then the card follows its content
	for l: Label in ([_body] if phone else [_title, _body]):
		l.custom_minimum_size.x = _wide - pad * 2.0
	_todo.custom_minimum_size.x = _wide - pad * 2.0 - 32.0
	UITheme.keep_fitted(_card, _place_card)


func set_steps(s: Array) -> void:
	steps = s


func running() -> bool:
	return visible and idx >= 0


func reset() -> void:
	done = {}


## First step whose gesture is not made yet (0 if all are).
func first_open() -> int:
	if done.is_empty():
		return 0
	for i in steps.size():
		if steps[i].has("wait") and not done.has(i):
			return i
	return steps.size() - 1


func start(at := 0) -> void:
	_make()
	if steps.is_empty():
		return
	visible = true
	go(clampi(at, 0, steps.size() - 1))


## silent: stop while the interface rebuilds (theme), without an end signal.
func stop(completed: bool, silent := false) -> void:
	if not visible:
		return
	visible = false
	idx = -1
	if not silent:
		finished.emit(completed)


func go(i: int) -> void:
	if i >= steps.size():
		if sfx:
			sfx.play("victory")
		stop(true)
		return
	_auto = i > idx   # Previous: a step already done waits for « Suivant »
	idx = clampi(i, 0, steps.size() - 1)
	_done_at = -1.0
	var s: Dictionary = steps[idx]
	_prog.text = ("%d sur %d" if not _bar.visible else "Leçon, étape %d sur %d") % [idx + 1, steps.size()]
	_title.text = s.t
	_body.text = s.b
	_todo.text = "À vous : " + s.todo if s.has("todo") else ""
	_todo_row.visible = s.has("todo")
	_todo.add_theme_color_override("font_color", UITheme.INK_DANGER)
	_bar.show_steps(steps.size(), idx, done)
	_prev.refuse("C'est la première étape." if idx == 0 else "")
	_word_next(s.has("wait"))
	if sfx:
		sfx.play("page")
	_update_hole()
	_card.reset_size()
	_place_card()
	if fx:
		fx.pop_in(_card, 0.96, 0.18)
	step_changed.emit(idx)


func _word_next(waits: bool) -> void:
	var last := idx == steps.size() - 1
	_next.icon = "check" if last else "next"
	_next.set_caption("Terminer" if last else ("Passer" if waits else "Suivant"))
	_next.queue_redraw()


func _target() -> Rect2:
	if idx < 0 or idx >= steps.size():
		return Rect2()
	var s: Dictionary = steps[idx]
	if not s.has("target"):
		return Rect2()
	var r: Variant = s.target.call()
	return r if r is Rect2 else Rect2()


func _update_hole() -> void:
	var r := _target()
	_hole = r.grow(8.0) if r.has_area() else Rect2()


func _process(delta: float) -> void:
	if not running():
		return
	_t += delta
	_check_all()
	var away: bool = busy.is_valid() and busy.call()
	_card.visible = not away
	if away:
		_hole = Rect2()
		queue_redraw()
		return
	var before := _hole
	_update_hole()
	if before != _hole:
		_place_card()
	var s: Dictionary = steps[idx]
	if s.has("wait") and _done_at < 0.0 and done.has(idx):
		_done_at = _t
		_todo.text = "Bien joué."
		_todo.add_theme_color_override("font_color", UITheme.INK_SUCCESS)
		_word_next(false)
		if sfx and _auto:
			sfx.play("confirm")
	if _auto and _done_at >= 0.0 and _t - _done_at > 1.1:
		go(idx + 1)
	queue_redraw()


## Each step's gesture, whatever the step shown: done once, done for good.
func _check_all() -> void:
	for i in steps.size():
		if not done.has(i) and steps[i].has("wait") and steps[i].wait.call():
			done[i] = true


func _place_card() -> void:
	var cs := _card.get_combined_minimum_size()
	cs.x = maxf(cs.x, _wide)
	var full := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	var pos := _pos_in(full, cs)
	if safe.is_valid():
		var sr: Rect2 = (safe.call() as Rect2).grow(-10.0)   # may turn negative: sizes compared first
		if sr.size.x >= cs.x and sr.size.y >= cs.y:
			var p2 := _pos_in(sr, cs)
			if not _hole.has_area() or not Rect2(p2, cs).intersects(_hole):
				pos = p2
	_card.position = pos.round()


## Card spot inside area: beside the hole if there is room, else the centre; clamped to area.
func _pos_in(area: Rect2, cs: Vector2) -> Vector2:
	var pos := area.get_center() - cs / 2.0
	if _hole.has_area():
		var h := _hole
		var gap := 18.0
		if h.end.x + gap + cs.x < area.end.x:
			pos = Vector2(h.end.x + gap, h.get_center().y - cs.y / 2.0)
		elif h.position.x - gap - cs.x > area.position.x:
			pos = Vector2(h.position.x - gap - cs.x, h.get_center().y - cs.y / 2.0)
		elif h.end.y + gap + cs.y < area.end.y:
			pos = Vector2(h.get_center().x - cs.x / 2.0, h.end.y + gap)
		elif h.position.y - gap - cs.y > area.position.y:
			pos = Vector2(h.get_center().x - cs.x / 2.0, h.position.y - gap - cs.y)
	pos.x = clampf(pos.x, area.position.x, maxf(area.position.x, area.end.x - cs.x))
	pos.y = clampf(pos.y, area.position.y, maxf(area.position.y, area.end.y - cs.y))
	return pos


func _draw() -> void:
	if not running() or not _card.visible:
		return
	var dim := Color(UITheme.VEIL, 0.5)
	var vp := Rect2(Vector2.ZERO, size)
	if not _hole.has_area():
		draw_rect(vp, Color(UITheme.VEIL, 0.35))
		return
	var h := _hole.intersection(vp)
	draw_rect(Rect2(0, 0, vp.size.x, h.position.y), dim)
	draw_rect(Rect2(0, h.end.y, vp.size.x, vp.size.y - h.end.y), dim)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dim)
	draw_rect(Rect2(h.end.x, h.position.y, vp.size.x - h.end.x, h.size.y), dim)
	var a := 0.55 + 0.45 * sin(_t * 4.0)
	draw_rect(h.grow(2.0 + 2.0 * a), Color(UITheme.GOLD_HI, 0.35 * a), false, 6.0)
	draw_rect(h, Color(UITheme.GOLD, 0.9), false, 2.5)


## Progress: one stroke per step, green when done, brass for the one shown.
class StepBar extends Control:
	var _n := 0
	var _at := 0
	var _done := {}

	func show_steps(n: int, at: int, made: Dictionary) -> void:
		_n = n
		_at = at
		_done = made
		custom_minimum_size.y = 8.0
		queue_redraw()

	func _draw() -> void:
		for i in _n:
			var col := UITheme.INK_FOCUS if i == _at else (UITheme.INK_SUCCESS if i < _at or _done.has(i) else UITheme.INK_LINE)
			draw_rect(Rect2(i * 30.0, 1.0, 24.0, 6.0), col)
