class_name Hints
extends Control
## One-time hints during play: a small vellum note beside the part of the table it is about,
## that part ringed in brass. One at a time; « Compris » closes it for good, « Ne plus montrer »
## turns them all off. Knows nothing of main: HintFlow offers them and keeps what was seen.
signal read(key: String)
signal muted

var busy: Callable       # -> bool: the note steps aside (a screen open, the lesson guiding)
var avoid: Callable      # -> Rect2: what the note must not cover (the lesson's bubble)
var queue: Array = []    # [{key, say, aim: Callable -> Rect2}]
var _card: Vellum
var _say: Label
var _more: VBoxContainer
var _aim := Rect2()
var _t := 0.0
var _shown := ""
var _held := false       # carried by the player: stays there until the next note
const WIDE := 330.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = Vellum.make(WIDE, 14.0)
	_card.visible = false
	add_child(_card)
	Grip.attach(_card, func() -> void: _held = true)
	var top := GameScreen.row(_card.col, UITheme.SP_2)
	top.add_child(Mark.sign("info", 18.0))
	GameScreen.line(top, tr("Conseil"), "SectionLabel")
	_say = GameScreen.text(_card.col, "", "StrongLabel")
	GameScreen.widen(_say, WIDE - 28.0)
	_more = GameScreen.column(_card.col)
	var foot := GameScreen.row(_card.col, UITheme.SP_3)
	var off := Tutorial.lesson_btn(tr("Ne plus montrer"), "", "SoftButton", func() -> void:
		queue.clear()
		muted.emit(), tr("Plus aucun conseil ne s'affichera. Vous pouvez les réactiver dans les réglages."))
	foot.add_child(off)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	var ok := Tutorial.lesson_btn(tr("Compris"), "check", "GoButton", func() -> void:
		if not queue.is_empty():
			read.emit(str(queue.pop_front().key))
		_shown = "", tr("Ferme ce conseil."))
	foot.add_child(ok)
	UITheme.keep_fitted(_card, _place)


## Queues a note about the part `aim` points at (Rect2() for none); a key already queued is left.
func offer(key: String, say: String, aim: Callable = Callable()) -> void:
	if queue.any(func(e: Dictionary) -> bool: return e.key == key):
		return
	queue.append({"key": key, "say": say, "aim": aim})


func clear() -> void:
	queue.clear()
	_shown = ""
	_card.visible = false
	queue_redraw()


func showing() -> String:
	return _shown if _card.visible else ""


func _process(delta: float) -> void:
	_t += delta
	var on: bool = not queue.is_empty() and not (busy.is_valid() and busy.call())
	if not on:
		if _card.visible:
			_card.visible = false
			queue_redraw()
		return
	var e: Dictionary = queue[0]
	var aim: Callable = e.aim
	var r: Rect2 = aim.call() if aim.is_valid() else Rect2()
	_aim = r.grow(6.0) if r.has_area() else Rect2()
	if _shown != e.key or not _card.visible:
		_shown = e.key
		_held = false
		var parts := Brief.sentences(e.say)
		_say.text = parts[0] if not parts.is_empty() else ""
		for c in _more.get_children():
			_more.remove_child(c)
			c.queue_free()
		if parts.size() > 1:
			var rest := Brief.make()
			for x in parts.slice(1):
				rest.line(x, "dot")
			_more.add_child(BriefView.make(rest, WIDE - 28.0))
		_card.reset_size()
		_card.visible = true
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.25)
	_place()
	queue_redraw()


## Beside its part, on the side that keeps clear of the lesson's bubble; top centre without one.
func _place() -> void:
	if _held:
		_card.position = _card.position.clamp(Vector2.ZERO, (size - _card.size).max(Vector2.ZERO))
		return
	var cs := _card.get_combined_minimum_size()
	cs.x = maxf(cs.x, WIDE)
	var keep: Rect2 = avoid.call() if avoid.is_valid() else Rect2()
	var tries: Array[Vector2] = []
	if _aim.has_area():
		var cy := _aim.get_center().y - cs.y / 2.0
		var cx := _aim.get_center().x - cs.x / 2.0
		tries.append_array([Vector2(cx, _aim.position.y - cs.y - 16.0), Vector2(_aim.end.x + 16.0, cy), Vector2(_aim.position.x - cs.x - 16.0, cy), Vector2(cx, _aim.end.y + 16.0)])
	tries.append(Vector2((size.x - cs.x) / 2.0, 70.0))
	tries.append(Vector2(size.x - cs.x - 10.0, 70.0))
	tries.append(Vector2((size.x - cs.x) / 2.0, size.y - cs.y - 160.0))
	var best := tries[0]
	var least := INF
	for p: Vector2 in tries:
		p = p.clamp(Vector2(10, 10), (size - cs - Vector2(10, 10)).max(Vector2(10, 10)))
		var c := Rect2(p, cs)
		var cost := c.intersection(_aim).get_area() * 4.0 + c.intersection(keep.grow(8.0)).get_area() * 6.0
		if cost < least - 1.0:
			least = cost
			best = p
	_card.position = best.round()


func _draw() -> void:
	if not _card.visible or not _aim.has_area():
		return
	var a := 0.5 + 0.5 * sin(_t * 3.2)
	var halo := StyleBoxFlat.new()
	halo.draw_center = false
	halo.set_corner_radius_all(14)
	halo.set_border_width_all(int(2.0 + 3.0 * a))
	halo.border_color = Color(UITheme.GOLD_HI, 0.35 * a)
	draw_style_box(halo, _aim.grow(2.0 + 2.0 * a))
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(12)
	edge.set_border_width_all(2)
	edge.border_color = Color(UITheme.GOLD, 0.9)
	draw_style_box(edge, _aim)
