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
var guide := {}              # the step shown, now: {say, target: Rect2, also: [Rect2], from: Rect2, to: Rect2, hand: "tap" | "drag" | ""}
var _hole := Rect2()         # the target, lit
var _from := Rect2()         # where a drag starts
var _to := Rect2()           # where a drag ends, in the target
var _lit: Array[Rect2] = []  # target first, then what else the step involves
var _lit_now: Array[Rect2] = []   # the same, gliding toward them
var _veil := 0.0             # the dark, fading in
var _hand_a := 0.0           # the hand, fading in and out
var _slide: Tween
var _held := false           # the player carried the bubble: it stays there until the next step
var _t := 0.0
var _idle := 0.0             # seconds since the last press: the hand shows after HAND_AFTER
var _nudge := 0.0            # time left of the « Pas encore » pulse
var _cheer := ""             # what the gesture before did, said over the next step
var _cheer_t := 0.0
var _why_open := true      # the rule behind the step, shown unless the player hides it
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
var _back: Button
var _more: VBoxContainer     # what the step says after its first sentence, as points
var _skip: Button
var _focus := -1             # free chapter: the goal whose guide is shown, on demand
var _done := {}              # free chapter: goals done, to cheer the one just made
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
	Grip.attach(_card, func() -> void:
		_held = true
		if _slide and _slide.is_valid():
			_slide.kill())
	var v := _card.col
	var top := GameScreen.row(v, UITheme.SP_2)
	top.add_child(Mark.sign("tutorial", 20.0))
	_chap = GameScreen.line(top, "", "SectionLabel")
	_dots = Dots.new()
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_dots)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fill)
	var quit := Widgets.btn("✕", stop.bind(false), "", tr("Quitter la leçon\nElle se reprend depuis le menu."), "BareButton")
	quit.focus_mode = Control.FOCUS_NONE
	top.add_child(quit)
	_note = GameScreen.text(v, "", "StrongLabel")
	_say = GameScreen.text(v, "", "StrongLabel" if phone else "NameLabel")
	_more = GameScreen.column(v)
	_list = GameScreen.column(v, UITheme.SP_1)
	_why = GameScreen.column(v)
	for l: Label in [_note, _say]:
		GameScreen.widen(l, _room)
	var foot := GameScreen.row(v, UITheme.SP_3)
	_back = lesson_btn(tr("Retour"), "prev", "SoftButton", go_back, tr("Revient à l'étape précédente."))
	foot.add_child(_back)
	_why_btn = lesson_btn(tr("Pourquoi ?"), "", "SoftButton", func() -> void:
		_why_open = not _why_open
		_shown = [], tr("Explique la règle derrière ce geste."))
	foot.add_child(_why_btn)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_skip = lesson_btn(tr("Passer"), "", "SoftButton", skip_intro, tr("Passe la présentation et commence à jouer."))
	foot.add_child(_skip)
	_next = lesson_btn(tr("Suivant"), "next", "GoButton", func() -> void:
		acked[idx] = true, tr("Passe à la suite."))
	foot.add_child(_next)
	UITheme.keep_fitted(_card, _place_card)


## A button of the lesson (GoButton, ShowButton, SoftButton): its icon after the words for going on,
## before them otherwise; it gives a little under the press.
static func lesson_btn(t: String, icon: String, kind: String, cb: Callable, tip: String) -> Button:
	var b := Widgets.btn(t, cb, "", tip, kind)
	b.focus_mode = Control.FOCUS_NONE
	if icon != "":
		b.icon = Icons.tex(icon, 16, UITheme.VELLUM_HI if kind == "GoButton" else UITheme.INK)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if icon == "next" else HORIZONTAL_ALIGNMENT_LEFT
	b.resized.connect(func() -> void: b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func() -> void: b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func() -> void: b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(b, "scale", Vector2.ONE, 0.18))
	return b


func set_steps(s: Array, ch: Array = chapters) -> void:
	steps = s
	chapters = ch


func running() -> bool:
	return visible and idx >= 0


func reset() -> void:
	acked = {}


## The step before can come back: a page read, or the game's own undo (the step says how).
func can_back() -> bool:
	if running() and free_chapter() and _focus >= 0:   # back to the goals
		return true
	if not running() or idx <= 0 or idx >= steps.size() or free_chapter():
		return false
	var s: Dictionary = steps[idx]
	if s.has("back_ok"):
		return bool((s.back_ok as Callable).call())
	return steps[idx - 1].get("manual", false) and acked.has(idx - 1)


func go_back() -> void:
	if not can_back():
		return
	if free_chapter():
		_focus = -1
		_shown = []
		return
	var s: Dictionary = steps[idx]
	if s.has("back"):
		(s.back as Callable).call()
	else:
		acked.erase(idx - 1)
	_idle = 0.0


## Every page of the opening chapter read at once.
func skip_intro() -> void:
	for i in steps.size():
		if chapters[steps[i].ch].get("intro", false) and steps[i].get("manual", false):
			acked[i] = true


## Free chapter: shows the way to goal i (again: hides it).
func show_goal(i: int) -> void:
	_held = false
	_focus = -1 if _focus == i else i
	_idle = HAND_AFTER
	_shown = []


func start(_at := 0) -> void:
	_make()
	if steps.is_empty():
		return
	visible = true
	idx = -1
	_cheer = ""
	_idle = 0.0
	_shown = []
	_focus = -1
	_done = {}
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
		var chained: bool = i + 1 < steps.size() and steps[i + 1].ch == s.ch and not chapters[s.ch].get("free", false)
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
		_focus = -1
		_held = false
		_idle = 0.0
		_why_open = true
		_shown = []
		if _card.visible:
			_card.modulate.a = 0.0
			create_tween().tween_property(_card, "modulate:a", 1.0, 0.22)
		step_changed.emit(idx)
	var away: bool = busy.is_valid() and busy.call()
	_card.visible = not away
	if away:
		_hole = Rect2()
		_lit = []
		_lit_now = []
		_veil = 0.0
		queue_redraw()
		return
	var s: Dictionary = steps[idx]
	if free_chapter():
		_cheer_free()
		if _focus >= 0 and (_focus >= steps.size() or steps[_focus].ch != s.ch or _own(_focus)):
			_focus = -1
	var g: Dictionary = steps[_focus] if _focus >= 0 else s
	guide = g.guide.call() if g.has("guide") and (_focus >= 0 or not free_chapter()) else {}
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
	if _said != str(guide.get("say", "")):   # another sentence: the bubble goes back to its place
		_held = false
	_said = str(guide.get("say", ""))
	_from = _rect(guide.get("from"))
	_to = _rect(guide.get("to"))
	var lit: Array[Rect2] = []
	if _hole.has_area():
		lit.append(_hole)
		for x: Variant in guide.get("also", []):
			var e := _rect(x)
			if e.has_area():
				lit.append(e.grow(6.0))
	var moved := lit != _lit
	_lit = lit
	_glide()
	if before != _hole or moved:
		_place_card()
	queue_redraw()


static func _rect(x: Variant) -> Rect2:
	return x as Rect2 if x is Rect2 else Rect2()


## The lit places glide to where they are now; a new one closes in on it from wider.
func _glide() -> void:
	var dt := get_process_delta_time()
	var k := 1.0 - exp(-16.0 * dt)
	var was := _lit_now
	_lit_now = []
	for i in _lit.size():
		var r := _lit[i]
		var from := was[i] if i < was.size() else r.grow(70.0)
		_lit_now.append(Rect2(from.position.lerp(r.position, k), from.size.lerp(r.size, k)))
	var on := 1.0 if not free_chapter() or _focus >= 0 else 0.0
	_veil = move_toward(_veil, on, dt * 4.0)
	var show := 1.0 if guide.get("hand", "") != "" and _idle > HAND_AFTER and _hole.has_area() else 0.0
	_hand_a = move_toward(_hand_a, show, dt * (3.0 if show > 0.0 else 6.0))


## Free chapter: a goal just made is cheered, whichever it is.
func _cheer_free() -> void:
	var ch: int = steps[idx].ch
	for j in steps.size():
		if steps[j].ch != ch:
			continue
		var now := _own(j)
		if now and _done.has(j) and not _done[j] and steps[j].get("did", "") != "":
			_cheer = steps[j].did
			_cheer_t = CHEER_FOR
			if sfx:
				sfx.play("confirm")
		_done[j] = now


func free_chapter() -> bool:
	return idx >= 0 and idx < steps.size() and chapters[steps[idx].ch].get("free", false)


## The card's words, rebuilt only when they change.
func _fill(s: Dictionary) -> void:
	var ch: int = s.ch
	var free: bool = chapters[ch].get("free", false)
	var in_ch := []
	for i in steps.size():
		if steps[i].ch == ch:
			in_ch.append(i)
	var made := in_ch.map(func(i: int) -> bool: return _own(i))
	var note := tr("Pas encore : suivez la leçon, ou quittez-la.") if _nudge > 0.0 else (_cheer if _cheer_t > 0.0 else "")
	var key := [idx, guide.get("say", ""), made, note, _why_open, _focus, can_back()]
	if key == _shown:
		return
	_shown = key
	_chap.text = "Chapitre %d · %s" % [ch + 1, chapters[ch].n]
	_dots.show_dots(in_ch.size(), in_ch.find(idx), made, free)
	_note.text = ("" if _nudge > 0.0 else tr("Bien joué : ")) + note if note != "" else ""
	_note.visible = note != ""
	_note.add_theme_color_override("font_color", UITheme.INK_DANGER if _nudge > 0.0 else UITheme.INK_SUCCESS)
	var said := (str(guide.get("say", "")) if _focus >= 0 else tr("Vos objectifs, dans l'ordre de votre choix. « Montrer » vous guide.")) if free else str(guide.get("say", ""))
	var parts := Brief.sentences(said)
	_say.text = parts[0] if not parts.is_empty() else ""
	_say.visible = _say.text != ""
	for c in _more.get_children():
		_more.remove_child(c)
		c.queue_free()
	_more.visible = parts.size() > 1
	if parts.size() > 1:
		var rest := Brief.make()
		for x in parts.slice(1):
			rest.line(x, "dot")
		var points := BriefView.make(rest, _room)
		_more.add_child(points)
		if fx:
			fx.cascade(points)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.visible = free and not (_phone and _focus >= 0)   # a phone: the way to one goal, or the goals
	if _list.visible:
		for j in in_ch.size():
			var r := GameScreen.row(_list, UITheme.SP_2)
			r.add_child(Mark.sign("check" if made[j] else "target", 18.0, "", UITheme.INK_SUCCESS if made[j] else UITheme.INK_GOLD))
			var l := GameScreen.text(r, steps[in_ch[j]].goal, "SmallLabel" if _phone else "StrongLabel" if in_ch[j] == _focus else "BodyLabel" if not made[j] else "MutedLabel")
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			GameScreen.widen(l, _room - 28.0 - (108.0 if not made[j] else 0.0))
			if not made[j] and steps[in_ch[j]].has("guide"):
				var on: bool = in_ch[j] == _focus
				var show := lesson_btn(tr("Masquer") if on else tr("Montrer"), "" if on else "target", "SoftButton" if on else "ShowButton", show_goal.bind(in_ch[j]), tr("Montre où cliquer pour cet objectif."))
				show.custom_minimum_size.x = 104.0   # « Montrer » and « Masquer » line up in a column
				r.add_child(show)
	for c in _why.get_children():
		_why.remove_child(c)
		c.queue_free()
	var why: String = (steps[_focus].get("why", "") if _focus >= 0 else chapters[ch].get("why", "")) if free else s.get("why", "")
	_why_btn.visible = why != ""
	_why_btn.text = tr("Masquer") if _why_open else tr("Pourquoi ?")
	if _why_open and why != "":
		_why.add_child(BriefView.make(Brief.points(why), _room))
	_next.visible = s.get("manual", false)
	ButtonFx.breathe(_next, _next.visible)
	_skip.visible = chapters[ch].get("intro", false)
	_back.visible = can_back()
	_back.text = tr("Objectifs") if free else tr("Retour")
	_card.reset_size()
	_place_card()


func _place_card() -> void:
	if not _card:
		return
	if _held:   # where the player left it, inside the screen
		_card.position = _card.position.clamp(Vector2.ZERO, (size - _card.size).max(Vector2.ZERO))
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
	if free_chapter() and not _hole.has_area():
		pos = Vector2(area.position.x, area.position.y + area.size.y * 0.3)
	elif not _hole.has_area():
		pos = Vector2(area.get_center().x - cs.x / 2.0, area.position.y + 8.0)
	else:
		pos = _spot(area, full, cs)
	pos.x = clampf(pos.x, 10.0, maxf(10.0, size.x - cs.x - 10.0))
	pos.y = clampf(pos.y, 10.0, maxf(10.0, size.y - cs.y - 10.0))
	_move_card(pos.round())


## Glides the bubble to its new place, or puts it there when it was hidden.
func _move_card(pos: Vector2) -> void:
	if _slide and _slide.is_valid():
		_slide.kill()
	if not _card.visible or _card.position.distance_to(pos) < 2.0 or not is_inside_tree():
		_card.position = pos
		return
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(_card, "position", pos, 0.24)


## The spot that covers the least of what is lit, the target counting most: beside the
## target, then beside all that is lit, then the top, the bottom or a corner of the screen.
func _spot(area: Rect2, full: Rect2, cs: Vector2) -> Vector2:
	var all := _hole
	for r: Rect2 in _lit:
		all = all.merge(r)
	var tries: Array[Vector2] = []
	for room: Rect2 in [area, full]:
		for around: Rect2 in _lit + [all]:
			tries.append_array(_around(around, room, cs))
		tries.append(Vector2(room.get_center().x - cs.x / 2.0, room.position.y + 8.0))
		tries.append(Vector2(room.get_center().x - cs.x / 2.0, room.end.y - cs.y - 8.0))
		for c: Vector2 in [room.position, Vector2(room.end.x - cs.x, room.position.y), Vector2(room.position.x, room.end.y - cs.y), room.end - cs]:
			tries.append(c)
	var best := tries[0]
	var least := INF
	for p: Vector2 in tries:
		var c := Rect2(p, cs).grow(6.0)
		var cost := 0.0
		for i in _lit.size():
			cost += c.intersection(_lit[i]).get_area() * (8.0 if i == 0 else 1.0)
		if cost < least - 1.0:
			least = cost
			best = p
	return best


## Bubble spots beside rect h, the sides with room first (right, left, above, below).
static func _around(h: Rect2, area: Rect2, cs: Vector2) -> Array[Vector2]:
	var gap := 22.0
	var out: Array[Vector2] = []
	var cy := clampf(h.get_center().y - cs.y / 2.0, area.position.y, maxf(area.position.y, area.end.y - cs.y))
	var cx := clampf(h.get_center().x - cs.x / 2.0, area.position.x, maxf(area.position.x, area.end.x - cs.x))
	if h.end.x + gap + cs.x < area.end.x:
		out.append(Vector2(h.end.x + gap, cy))
	if h.position.x - gap - cs.x > area.position.x:
		out.append(Vector2(h.position.x - gap - cs.x, cy))
	if h.position.y - gap - cs.y > area.position.y:
		out.append(Vector2(cx, h.position.y - gap - cs.y))
	if h.end.y + gap + cs.y < area.end.y:
		out.append(Vector2(cx, h.end.y + gap))
	return out


func _draw() -> void:
	if not running() or not _card.visible or (free_chapter() and _focus < 0):
		return
	var vp := Rect2(Vector2.ZERO, size)
	var dim := Color(UITheme.VEIL, (0.25 if free_chapter() else 0.45) * _veil)
	if _lit_now.is_empty():
		draw_rect(vp, Color(UITheme.VEIL, 0.25 * _veil))
		return
	_dark(vp, dim)
	var a := 0.5 + 0.5 * sin(_t * (9.0 if _nudge > 0.0 else 3.2))
	var warn := _nudge > 0.0
	for i in range(_lit_now.size() - 1, -1, -1):
		var h := _lit_now[i].intersection(vp)
		if i == 0:
			var halo := StyleBoxFlat.new()
			halo.draw_center = false
			halo.set_corner_radius_all(16)
			halo.set_border_width_all(int(2.0 + 4.0 * a))
			halo.border_color = Color(UITheme.DANGER if warn else UITheme.GOLD_HI, 0.35 * a)
			draw_style_box(halo, h.grow(3.0 + 3.0 * a))
		var edge := StyleBoxFlat.new()
		edge.draw_center = false
		edge.set_corner_radius_all(12)
		edge.set_border_width_all(3 if i == 0 else 2)
		edge.border_color = Color(UITheme.DANGER_LINE if warn and i == 0 else UITheme.GOLD, 0.95 if i == 0 else 0.7)
		draw_style_box(edge, h)
	if _hand_a > 0.0 and guide.get("hand", "") != "":
		_hand(_lit_now[0])


## The veil with a hole for each lit place: cut in cells along their edges, the cells
## outside every hole darkened.
func _dark(vp: Rect2, dim: Color) -> void:
	var xs: Array[float] = [0.0, vp.size.x]
	var ys: Array[float] = [0.0, vp.size.y]
	var holes: Array[Rect2] = []
	for r: Rect2 in _lit_now:
		var h := r.intersection(vp)
		if not h.has_area():
			continue
		holes.append(h)
		xs.append_array([h.position.x, h.end.x])
		ys.append_array([h.position.y, h.end.y])
	xs.sort()
	ys.sort()
	for j in ys.size() - 1:
		var y0 := ys[j]
		var y1 := ys[j + 1]
		if y1 - y0 < 0.5:
			continue
		var run := -1.0   # cells of one row drawn as one rect
		for i in xs.size() - 1:
			var cell := Rect2(xs[i], y0, xs[i + 1] - xs[i], y1 - y0)
			if cell.size.x < 0.5:
				continue
			var mid := cell.get_center()
			var open := holes.any(func(h: Rect2) -> bool: return h.has_point(mid))
			if not open and run < 0.0:
				run = cell.position.x
			elif open and run >= 0.0:
				draw_rect(Rect2(run, y0, cell.position.x - run, y1 - y0), dim)
				run = -1.0
		if run >= 0.0:
			draw_rect(Rect2(run, y0, vp.size.x - run, y1 - y0), dim)


## The hand that shows the gesture: a press on the target, or a drag from `from` to `to`.
func _hand(h: Rect2) -> void:
	var p := fmod(maxf(0.0, _idle - HAND_AFTER), HAND_LOOP) / HAND_LOOP
	var to := (_to if _to.has_area() else h).get_center()
	var at := to
	var press := 0.0
	var fade := _hand_a
	if guide.get("hand", "") == "drag" and _from.has_area():
		var a := _from.get_center()
		var k := _ease(clampf((p - 0.22) / 0.5, 0.0, 1.0))
		var mid := (a + to) / 2.0 + (to - a).orthogonal().normalized() * minf(80.0, a.distance_to(to) * 0.25)
		at = _curve(a, mid, to, k)
		press = _ease(clampf((p - 0.08) / 0.12, 0.0, 1.0)) * (1.0 - _ease(clampf((p - 0.76) / 0.1, 0.0, 1.0)))
		for i in 16:   # the trail
			var q := float(i) / 15.0 * k
			draw_circle(_curve(a, mid, to, q), 2.0 + 2.0 * q / maxf(k, 0.01), Color(UITheme.GOLD_HI, 0.55 * fade * press))
		if p > 0.76:   # dropped
			_ripple(to, (p - 0.76) / 0.24, fade)
		fade *= 1.0 - _ease(clampf((p - 0.88) / 0.12, 0.0, 1.0))
	else:
		var down := _ease(clampf((p - 0.15) / 0.2, 0.0, 1.0))
		var up := _ease(clampf((p - 0.5) / 0.2, 0.0, 1.0))
		press = down * (1.0 - up)
		at = to + Vector2(14.0, 22.0) * (1.0 - down + up)
		if p > 0.35:
			_ripple(to, (p - 0.35) / 0.65, fade)
	_pointer(at, press, fade)


static func _ease(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


static func _curve(a: Vector2, mid: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(mid, k).lerp(mid.lerp(b, k), k)


func _ripple(c: Vector2, k: float, fade: float) -> void:
	draw_arc(c, 12.0 + 34.0 * _ease(k), 0.0, TAU, 48, Color(UITheme.GOLD_HI, 0.8 * (1.0 - k) * fade), 3.0, true)


## The pointing hand of the table: a vellum glove with a brass cuff, the fingertip on `at`;
## it presses down (press 0..1) a little smaller.
func _pointer(at: Vector2, press: float, fade: float) -> void:
	var k := (1.2 if _phone else 1.0) * (1.0 - 0.1 * press)
	var ink := Color(UITheme.INK, fade)
	var skin := Color(UITheme.VELLUM, fade)
	var parts := [   # [rect, radius, fill]: the finger's tip at 0,0, pointing up
		[Rect2(-12, 20, 9, 18), 5, skin],      # thumb
		[Rect2(-6, 0, 12, 34), 6, skin],       # finger
		[Rect2(-7, 20, 31, 28), 9, skin],      # fist
		[Rect2(-5, 45, 27, 10), 3, Color(UITheme.COIN, fade)],   # cuff
	]
	for shadow: bool in [true, false]:
		draw_set_transform(at + (Vector2(3, 5) * k if shadow else Vector2.ZERO), -0.42, Vector2(k, k))
		for e: Array in parts:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(int(e[1]))
			sb.anti_aliasing = true
			if shadow:
				sb.bg_color = Color(0, 0, 0, 0.3 * fade)
			else:
				sb.bg_color = e[2]
				sb.set_border_width_all(2)
				sb.border_color = Color(UITheme.COIN_RIM, fade) if e[2] != skin else ink
			draw_style_box(sb, e[0])
		if not shadow:   # knuckles and the cuff's seam
			for x: float in [6.0, 14.0]:
				draw_line(Vector2(x, 23), Vector2(x, 32), Color(UITheme.INK_SOFT, 0.8 * fade), 1.5, true)
			draw_line(Vector2(-1, 50), Vector2(18, 50), Color(UITheme.COIN_RIM, fade), 1.5, true)
	draw_set_transform(Vector2.ZERO)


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
