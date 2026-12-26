class_name Tutorial
extends Control
## The lesson over the learning game, in chapters. A step says one sentence beside what it is
## about and is done when the game says so (own); the step shown is the first one not done, so
## an undo or a detour brings the right one back by itself. A guided chapter darkens all but its
## target and, after a pause, a hand shows the gesture; a free chapter lists its steps as goals,
## in any order. The bubble follows the player into the screens that a step names. The steps
## come from LearningGame. The mouse goes through the veil: LearningGame.hold refuses the orders.
signal finished(completed: bool)
signal step_changed(i: int)

var fx: Fx                   # Node (scripts/ui/fx/fx.gd)
var sfx: Sfx                 # Node (scripts/ui/fx/sfx.gd)
var chapters: Array = []     # [{n: name, free: bool}]
var steps: Array = []        # [{ch, own: Callable -> bool, guide: Callable -> Dictionary, why, did, manual, goal}]
var busy: Callable           # -> bool: the lesson steps aside (a sheet, the dice, another house's turn)
var safe: Callable           # -> Rect2: free map area
var acked := {}              # manual step index -> read
var idx := -1
var guide := {}              # the step shown, now: {say, target: Rect2, from: Rect2, hand: "tap" | "drag" | ""}
var _hole := Rect2()
var _from := Rect2()
var _t := 0.0
var _idle := 0.0             # seconds since the last press: the hand shows after HAND_AFTER
var _nudge := 0.0            # time left of the « Pas encore » pulse
var _cheer := ""             # what the gesture before did, said over the next step
var _cheer_t := 0.0
var _why_open := false
var _lost := 0.0             # seconds the target has been out of sight
var _said := ""
var _shown := []             # what the card holds: rebuilt only when it changes
var _card: Vellum
var _chap: Label
var _dots: Dots
var _note: Label
var _say: Label
var _list: VBoxContainer
var _why: VBoxContainer
var _why_btn: Button
var _next: Button
var _room := 0.0
var _wide := 400.0
var _phone := false
const HAND_AFTER := 2.5
const HAND_LOOP := 1.8
const CHEER_FOR := 3.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_make()


## The bubble, laid out for the screen it lies on: made again when that turns into a phone's or back.
func _make() -> void:
	var phone := GameScreen.is_phone(get_viewport_rect().size)
	if _card and phone == _phone:
		return
	_phone = phone
	if _card:
		remove_child(_card)
		_card.queue_free()
	var pad := 12.0 if phone else 16.0
	_wide = 430.0 if phone else 400.0
	_room = _wide - pad * 2.0
	_card = Vellum.make(_wide, pad)
	add_child(_card)
	var v := _card.col
	var top := GameScreen.row(v, UITheme.SP_2)
	top.add_child(Mark.sign("tutorial", 20.0))
	_chap = GameScreen.line(top, "", "SectionLabel")
	_dots = Dots.new()
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_dots)
	_note = GameScreen.text(v, "", "StrongLabel")
	_say = GameScreen.text(v, "", "StrongLabel" if phone else "NameLabel")
	_list = GameScreen.column(v, UITheme.SP_1)
	_why = GameScreen.column(v)
	for l: Label in [_note, _say]:
		GameScreen.widen(l, _room)
	var foot := GameScreen.row(v, UITheme.SP_3)
	_why_btn = Widgets.btn("Pourquoi ?", func() -> void:
		_why_open = not _why_open
		_shown = [], "", "Explique la règle derrière ce geste.", "BareButton")
	foot.add_child(_why_btn)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_next = Widgets.btn("Compris", func() -> void:
		acked[idx] = true, "", "Passe à la suite.", "StrongButton")
	foot.add_child(_next)
	foot.add_child(Widgets.btn("Quitter la leçon", stop.bind(false), "", "Ferme la leçon. Elle se reprend depuis le menu.", "BareButton"))
	for b: Button in [_why_btn, _next]:
		b.focus_mode = Control.FOCUS_NONE
	UITheme.keep_fitted(_card, _place_card)


func set_steps(s: Array, ch: Array = chapters) -> void:
	steps = s
	chapters = ch


func running() -> bool:
	return visible and idx >= 0


func reset() -> void:
	acked = {}


func start(_at := 0) -> void:
	_make()
	if steps.is_empty():
		return
	visible = true
	idx = -1
	_cheer = ""
	_idle = 0.0
	_shown = []
	_follow()


## silent: stop while the interface rebuilds (theme), without an end signal.
func stop(completed: bool, silent := false) -> void:
	if not visible:
		return
	visible = false
	idx = -1
	if not silent:
		finished.emit(completed)


## An order the lesson refused: the target pulses and the bubble says so.
func nudge() -> void:
	_nudge = 1.6
	_idle = HAND_AFTER   # and the hand shows the way at once
	_shown = []


## First step not done. In a guided chapter a step counts as done once a later one of the same
## chapter is (the hero chosen once his company is given); a free chapter's goals stand alone.
func current() -> int:
	var first := steps.size()
	var later := false
	for i in range(steps.size() - 1, -1, -1):
		var s: Dictionary = steps[i]
		var chained: bool = i + 1 < steps.size() and steps[i + 1].ch == s.ch and not chapters[s.ch].free
		later = _own(i) or (chained and later)
		if not later:
			first = i
	return first


func _own(i: int) -> bool:
	var s: Dictionary = steps[i]
	return acked.has(i) if s.get("manual", false) else bool(s.own.call())


func _input(ev: InputEvent) -> void:
	if running() and (ev is InputEventMouseButton or ev is InputEventScreenTouch or ev is InputEventKey) and ev.is_pressed():
		_idle = 0.0


func _process(delta: float) -> void:
	if not running():
		return
	_t += delta
	_idle += delta
	_nudge = maxf(0.0, _nudge - delta)
	_cheer_t = maxf(0.0, _cheer_t - delta)
	_follow()


## The step shown follows the game; its bubble and target follow the screen.
func _follow() -> void:
	var i := current()
	if i >= steps.size():
		if sfx:
			sfx.play("victory")
		stop(true)
		return
	if i != idx:
		var forward := idx >= 0 and i > idx
		if forward and steps[idx].get("did", "") != "":
			_cheer = steps[idx].did
			_cheer_t = CHEER_FOR
		elif not forward:
			_cheer_t = 0.0
		if forward and sfx:
			sfx.play("confirm" if steps[idx].ch == steps[i].ch else "victory")
		idx = i
		_idle = 0.0
		_why_open = false
		_shown = []
		if fx and _card.visible:
			fx.pop_in(_card, 0.96, 0.18)
		step_changed.emit(idx)
	var away: bool = busy.is_valid() and busy.call()
	_card.visible = not away
	if away:
		_hole = Rect2()
		queue_redraw()
		return
	var s: Dictionary = steps[idx]
	guide = s.guide.call() if s.has("guide") else {}
	_fill(s)
	var before := _hole
	var r: Variant = guide.get("target", Rect2())
	if r is Rect2 and (r as Rect2).has_area():
		_hole = (r as Rect2).grow(8.0)
		_lost = 0.0
	else:   # a target fading out for a moment (the camera glides): kept a little
		_lost += get_process_delta_time()
		if _lost > 0.8 or _said != str(guide.get("say", "")):
			_hole = Rect2()
	_said = str(guide.get("say", ""))
	var f: Variant = guide.get("from", Rect2())
	_from = f as Rect2 if f is Rect2 else Rect2()
	if before != _hole:
		_place_card()
	queue_redraw()


func free_chapter() -> bool:
	return idx >= 0 and idx < steps.size() and chapters[steps[idx].ch].free


## The card's words, rebuilt only when they change.
func _fill(s: Dictionary) -> void:
	var ch: int = s.ch
	var free: bool = chapters[ch].free
	var in_ch := []
	for i in steps.size():
		if steps[i].ch == ch:
			in_ch.append(i)
	var made := in_ch.map(func(i: int) -> bool: return _own(i))
	var note := "Pas encore : suivez la leçon, ou quittez-la." if _nudge > 0.0 else (_cheer if _cheer_t > 0.0 else "")
	var key := [idx, guide.get("say", ""), made, note, _why_open]
	if key == _shown:
		return
	_shown = key
	_chap.text = "Chapitre %d · %s" % [ch + 1, chapters[ch].n]
	_dots.show_dots(in_ch.size(), in_ch.find(idx), made, free)
	_note.text = ("" if _nudge > 0.0 else "Bien joué : ") + note if note != "" else ""
	_note.visible = note != ""
	_note.add_theme_color_override("font_color", UITheme.INK_DANGER if _nudge > 0.0 else UITheme.INK_SUCCESS)
	_say.text = "Trois objectifs, dans l'ordre que vous voulez :" if free else str(guide.get("say", ""))
	_say.visible = _say.text != ""
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.visible = free
	if free:
		for j in in_ch.size():
			var r := GameScreen.row(_list, UITheme.SP_2)
			r.add_child(Mark.sign("check" if made[j] else "target", 18.0, "", UITheme.INK_SUCCESS if made[j] else UITheme.INK_GOLD))
			var l := GameScreen.text(r, steps[in_ch[j]].goal, "BodyLabel" if not made[j] else "MutedLabel")
			GameScreen.widen(l, _room - 28.0)
	for c in _why.get_children():
		_why.remove_child(c)
		c.queue_free()
	var why: String = s.get("why", "")
	_why_btn.visible = why != ""
	_why_btn.text = "Masquer" if _why_open else "Pourquoi ?"
	if _why_open and why != "":
		_why.add_child(BriefView.make(Brief.read(why), _room))
	_next.visible = s.get("manual", false)
	_card.reset_size()
	_place_card()


func _place_card() -> void:
	if not _card:
		return
	var cs := _card.get_combined_minimum_size()
	cs.x = maxf(cs.x, _wide)
	var full := Rect2(Vector2(10, 10), size - Vector2(20, 20))
	var area := full
	if safe.is_valid():
		var sr: Rect2 = (safe.call() as Rect2).grow(-10.0)
		if sr.size.x >= cs.x and sr.size.y >= cs.y:
			area = sr
	var pos: Vector2
	if free_chapter():
		pos = Vector2(area.position.x, area.position.y + area.size.y * 0.3)
	elif not _hole.has_area():
		pos = Vector2(area.get_center().x - cs.x / 2.0, area.position.y + 8.0)
	else:
		pos = _beside(area, cs)
		if Rect2(pos, cs).intersects(_hole):
			pos = _beside(full, cs)
	pos.x = clampf(pos.x, 10.0, maxf(10.0, size.x - cs.x - 10.0))
	pos.y = clampf(pos.y, 10.0, maxf(10.0, size.y - cs.y - 10.0))
	_card.position = pos.round()


## Card spot beside the hole, the side with room first (right, left, below, above).
func _beside(area: Rect2, cs: Vector2) -> Vector2:
	var h := _hole
	var gap := 26.0
	var pos := area.get_center() - cs / 2.0
	if h.end.x + gap + cs.x < area.end.x:
		pos = Vector2(h.end.x + gap, h.get_center().y - cs.y / 2.0)
	elif h.position.x - gap - cs.x > area.position.x:
		pos = Vector2(h.position.x - gap - cs.x, h.get_center().y - cs.y / 2.0)
	elif h.position.y - gap - cs.y > area.position.y:
		pos = Vector2(h.get_center().x - cs.x / 2.0, h.position.y - gap - cs.y)
	elif h.end.y + gap + cs.y < area.end.y:
		pos = Vector2(h.get_center().x - cs.x / 2.0, h.end.y + gap)
	pos.x = clampf(pos.x, area.position.x, maxf(area.position.x, area.end.x - cs.x))
	pos.y = clampf(pos.y, area.position.y, maxf(area.position.y, area.end.y - cs.y))
	return pos


func _draw() -> void:
	if not running() or not _card.visible or free_chapter():
		return
	var vp := Rect2(Vector2.ZERO, size)
	var dim := Color(UITheme.VEIL, 0.5 if steps[idx].ch == 0 else 0.38)
	if not _hole.has_area():
		draw_rect(vp, Color(UITheme.VEIL, 0.25))
		return
	var h := _hole.intersection(vp)
	draw_rect(Rect2(0, 0, vp.size.x, h.position.y), dim)
	draw_rect(Rect2(0, h.end.y, vp.size.x, vp.size.y - h.end.y), dim)
	draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), dim)
	draw_rect(Rect2(h.end.x, h.position.y, vp.size.x - h.end.x, h.size.y), dim)
	var a := 0.55 + 0.45 * sin(_t * (9.0 if _nudge > 0.0 else 4.0))
	var line := UITheme.DANGER if _nudge > 0.0 else UITheme.GOLD
	var halo := StyleBoxFlat.new()
	halo.draw_center = false
	halo.set_corner_radius_all(14)
	halo.set_border_width_all(int(3.0 + 3.0 * a))
	halo.border_color = Color(UITheme.GOLD_HI if _nudge <= 0.0 else UITheme.DANGER, 0.3 * a)
	draw_style_box(halo, h.grow(3.0 + 2.0 * a))
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(12)
	edge.set_border_width_all(3)
	edge.border_color = Color(line, 0.95)
	draw_style_box(edge, h)
	if not _phone:
		_tail(h)
	if guide.get("hand", "") != "" and _idle > HAND_AFTER:
		_hand(h)


## The bubble's point, toward the target.
func _tail(h: Rect2) -> void:
	var c := _card.get_rect()
	var to := h.get_center()
	var at := Vector2(clampf(to.x, c.position.x + 24.0, c.end.x - 24.0), clampf(to.y, c.position.y + 24.0, c.end.y - 24.0))
	var n := Vector2.ZERO
	if to.x < c.position.x:
		at.x = c.position.x
		n = Vector2.LEFT
	elif to.x > c.end.x:
		at.x = c.end.x
		n = Vector2.RIGHT
	elif to.y < c.position.y:
		at.y = c.position.y
		n = Vector2.UP
	elif to.y > c.end.y:
		at.y = c.end.y
		n = Vector2.DOWN
	else:
		return
	var side := Vector2(-n.y, n.x) * 12.0
	draw_colored_polygon(PackedVector2Array([at + side - n * 2.0, at - side - n * 2.0, at + n * 16.0]), UITheme.VELLUM)


## The hand that shows the gesture: a press on the target, or a drag from `from` to it.
func _hand(h: Rect2) -> void:
	var p := fmod(_idle - HAND_AFTER, HAND_LOOP) / HAND_LOOP
	var to := h.get_center()
	var at := to
	var press := 0.0
	if guide.hand == "drag" and _from.has_area():
		var a := _from.get_center()
		var k := clampf((p - 0.15) / 0.6, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		var mid := (a + to) / 2.0 + (to - a).orthogonal().normalized() * minf(80.0, a.distance_to(to) * 0.25)
		at = a.lerp(mid, k).lerp(mid.lerp(to, k), k)
		for i in 12:   # the trail
			var q := float(i) / 11.0 * k
			draw_circle(a.lerp(mid, q).lerp(mid.lerp(to, q), q), 3.5, Color(UITheme.GOLD_HI, 0.7))
		press = 1.0 if p > 0.12 and p < 0.82 else 0.0
	else:
		at = to + Vector2(0, -10.0 * (1.0 - clampf((p - 0.2) / 0.2, 0.0, 1.0)))
		press = 1.0 if p > 0.4 and p < 0.6 else 0.0
		if p > 0.4:
			var r := 14.0 + 40.0 * (p - 0.4) / 0.6
			draw_arc(to, r, 0.0, TAU, 40, Color(1, 1, 1, 0.7 * (1.0 - (p - 0.4) / 0.6)), 3.0)
	if press > 0.0:
		draw_circle(at, 16.0, Color(1, 1, 1, 0.35))
	if _phone:   # a fingertip
		draw_circle(at, 20.0, Color(1, 1, 1, 0.85))
		draw_arc(at, 20.0, 0.0, TAU, 32, UITheme.BG, 3.0)
	else:   # the pointer
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 40), Vector2(10, 30), Vector2(17, 46), Vector2(24, 43), Vector2(17, 27), Vector2(30, 27)])
		for i in pts.size():
			pts[i] = at + pts[i]
		draw_colored_polygon(pts, Color.WHITE)
		pts.append(pts[0])
		draw_polyline(pts, UITheme.BG, 3.0)


## Progress in the chapter: one dot per step, green when done, brass for the one shown.
class Dots extends Control:
	var _n := 0
	var _at := 0
	var _made: Array = []

	func show_dots(n: int, at: int, made: Array, _free: bool) -> void:
		_n = n
		_at = at
		_made = made
		custom_minimum_size = Vector2(n * 16.0, 12.0)
		queue_redraw()

	func _draw() -> void:
		for i in _n:
			var c := Vector2(i * 16.0 + 6.0, 6.0)
			var done: bool = i < _made.size() and _made[i]
			draw_circle(c, 5.0, UITheme.INK_SUCCESS if done else (UITheme.INK_FOCUS if i == _at else UITheme.INK_LINE))
			if i == _at and not done:
				draw_arc(c, 7.5, 0.0, TAU, 20, UITheme.INK_FOCUS, 1.5)
