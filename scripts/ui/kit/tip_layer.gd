class_name TipLayer
extends Control
## Hover bubbles of the whole game, on one vellum style: under the mouse after `delay`, on
## the control reached with Tab, kept on screen by a middle click (Escape removes it). Alt
## held names everything at once. Reads `tooltip_text` (first line: the name; a line
## « Raccourci : X »: the key) and the metas « reason » (why it is refused) and « key »
## (Keybinds action). Godot's own tooltips are switched off in project.godot.

const PIN_MAX := 3
const WIDTH := 330.0
const WIDE := 520.0        # two sides next to each other
const GAP := 10.0
const KEY_LINE := "Raccourci : "

var delay := 0.5
var always := false        # setting « Nommer tous les éléments »: as if Alt were held
## Control that holds what Alt names now (the screen open, or the whole game).
var scope := Callable()

var _on: Control           # what the bubble talks about
var _text := ""
var _wait := 0.0
var _bubble: Vellum
var _by_key := false       # last moved with the keyboard: the focused control has its bubble
var _naming := false
var _named := false
var _pinned: Array[Vellum] = []

## Touch screen: a bubble comes under a finger held still for HOLD seconds, stays once the finger
## lifts (that lift presses nothing) and goes at the next touch.
var touch := false
const HOLD := 0.45
const STILL_PX := 14.0
var _finger := false
var _down_at := Vector2.ZERO
var _held := 0.0
var _long := false
var _faking := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _input(ev: InputEvent) -> void:
	if touch and not _faking and _touch_input(ev):
		return
	var key := ev as InputEventKey
	if key and key.keycode == KEY_ALT:
		_naming = key.pressed
		queue_redraw()
	elif key and key.pressed:
		_by_key = key.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).relative.length() > 0.5:
		_by_key = false
	elif ev is InputEventMouseButton and ev.is_pressed():
		_by_key = false
		_hide()
		_wait = -0.6   # a click: no bubble over what it opens


## A bubble is on screen (not a pinned one).
func showing() -> bool:
	return _bubble != null and is_instance_valid(_bubble)


## Touch: follows the finger; true when the event is eaten (the lift after a long press).
func _touch_input(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).index == 0:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_hide()
			_on = null
			_finger = true
			_long = false
			_held = 0.0
			_down_at = t.position
		else:
			_finger = false
			if not _long and _held >= 0.0:
				_say_why.call_deferred()
		return false
	if ev is InputEventScreenDrag and (ev as InputEventScreenDrag).index == 0:
		if (ev as InputEventScreenDrag).position.distance_to(_down_at) > STILL_PX:
			_held = -INF   # a drag or a scroll, not a long press
		return false
	var mb := ev as InputEventMouseButton
	if mb and not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _long:
		_long = false
		get_viewport().set_input_as_handled()
		_lift_elsewhere(mb)
		return true
	return false


## Touch: a short tap on a command out of reach says why, as a long press does.
func _say_why() -> void:
	var b := get_viewport().gui_get_hovered_control() as KitButton
	if b and b.disabled and b.reason != "" and not showing():
		_show(b, _tip_of(b))


func _show(c: Control, t: String) -> void:
	_hide()
	_on = c
	_text = t
	_bubble = _build(c, t)
	_place(_bubble, _anchor(c))


## Ends the press far from anything, so the control under the finger is not pressed.
func _lift_elsewhere(mb: InputEventMouseButton) -> void:
	var far := Vector2(-10000.0, -10000.0)
	var mv := InputEventMouseMotion.new()
	mv.position = far
	mv.global_position = far
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	var up := mb.duplicate() as InputEventMouseButton
	up.position = far
	up.global_position = far
	_faking = true
	get_viewport().push_input(mv)
	get_viewport().push_input(up)
	_faking = false


func _touch_process(delta: float) -> void:
	if not _finger:
		return   # the bubble shown stays until the next touch
	_held += delta
	if _long or _held < HOLD:
		return
	var c := _source()
	var t := _tip_of(c) if c else ""
	if t == "":
		return
	_show(c, t)
	_long = true


func _process(delta: float) -> void:
	if touch:
		_touch_process(delta)
		return
	if _naming:
		if not Input.is_key_pressed(KEY_ALT):   # released while the window was elsewhere
			_naming = false
		queue_redraw()
	elif always or _named:
		_named = always
		queue_redraw()
	var c := _source()
	var t := _tip_of(c) if c else ""
	if t == "":
		_hide()
		_on = null
		_wait = minf(_wait + delta, 0.0)
		return
	if c != _on or t != _text:
		var near := _bubble != null and is_instance_valid(_bubble)   # already reading bubbles: the next one comes at once
		_hide()
		_on = c
		_text = t
		_wait = delay if near else minf(_wait, 0.0)
	if _bubble == null:
		_wait += delta
		if _wait >= delay:
			_bubble = _build(c, t)
			_place(_bubble, _anchor(c))
	elif not _by_key and c.size.x > 400.0:
		_place(_bubble, _anchor(c))   # over a large control (the map), it follows the mouse


## What the bubble is about: the control under the mouse or the focused one, or the
## closest parent with something to say.
func _source() -> Control:
	var vp := get_viewport()
	var c := vp.gui_get_focus_owner() if _by_key else vp.gui_get_hovered_control()
	while c and _tip_of(c) == "":
		c = c.get_parent() as Control
	return c


static func _tip_of(c: Control) -> String:
	if c is RichTextLabel:   # its [hint] words
		return c.get_tooltip(c.get_local_mouse_position())
	return Platform.words(c.tooltip_text)


func _anchor(c: Control) -> Rect2:
	if not _by_key and (c.size.x > 400.0 or c is RichTextLabel):
		return Rect2(get_viewport().get_mouse_position() - Vector2(8, 8), Vector2(16, 16))
	return c.get_global_rect()


func _hide() -> void:
	if _bubble and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null


## The bubble of control c, or a pinned copy.
func _build(c: Control, t: String) -> Vellum:
	var v := Vellum.make(0.0, 16.0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.col.add_theme_constant_override("separation", 6)
	var brief := Brief.of(c) if c.get_meta("reason", "") == "" else null
	if brief:
		return _told(v, brief)
	var lines := t.split("\n")
	var keys := Keybinds.text(c.get_meta("key"), " ou ") if c.has_meta("key") else ""
	var head := HBoxContainer.new()
	v.col.add_child(head)
	var sign_name: Variant = c.get("icon")
	if sign_name is String and sign_name != "":
		head.add_child(Mark.sign(sign_name, 24.0))
	var title := Widgets.label(lines[0], "NameLabel")
	title.custom_minimum_size.x = _wide(lines[0], UITheme.title_font, UITheme.FS_H3, WIDTH - 70.0)
	head.add_child(title)
	if c.has_meta("reason") and c.get_meta("reason") != lines[0]:
		var why := HBoxContainer.new()
		why.add_child(Mark.sign("hourglass" if c is KitButton and (c as KitButton).waiting else "lock", 20.0, "", UITheme.INK_DANGER))
		var no := Widgets.label(str(c.get_meta("reason")), "StrongLabel", UITheme.INK_DANGER)
		no.custom_minimum_size.x = WIDTH - 62.0
		why.add_child(no)
		v.col.add_child(why)
	var body := Brief.make()
	for i in range(1, lines.size()):
		if lines[i].begins_with(KEY_LINE):
			keys = lines[i].trim_prefix(KEY_LINE)
		elif lines[i].strip_edges() != "":
			if lines[i].begins_with("Clic") or lines[i].begins_with("Toucher"):
				body.add("click", lines[i])
			else:
				body.blocks.append_array(Brief.read(lines[i]).blocks)
	if not body.blocks.is_empty():
		var most := 0.0
		for b in body.blocks:
			most = maxf(most, _wide(b.said, UITheme.sans_bold, UITheme.FS_NOTE, WIDTH - 60.0) + 28.0)
		v.col.add_child(BriefView.make(body, most))
	if keys != "":
		v.col.add_child(KeyCap.make(keys))
	v.set_meta("head", head)
	add_child(v)
	v.reset_size()
	return v


## A bubble with figures: the Brief hung on its control.
func _told(v: Vellum, b: Brief) -> Vellum:
	var sides := b.blocks.any(func(o: Dictionary) -> bool: return o.kind == "total")
	var wide := minf(WIDE if sides else WIDTH, get_viewport_rect().size.x - 60.0) - 32.0
	var view := BriefView.make(b, wide, 14.0)
	if BriefView.leads(b):
		v.set_meta("head", view.head)
		v.set_meta("band", true)
	else:
		var head := HBoxContainer.new()
		v.col.add_child(head)
		var title := Widgets.label(b.title, "NameLabel")
		title.custom_minimum_size.x = _wide(b.title, UITheme.title_font, UITheme.FS_H3, wide - 60.0)
		head.add_child(title)
		v.set_meta("head", head)
	v.col.add_child(view)
	add_child(v)
	v.reset_size()
	return v


static func _wide(t: String, font: Font, fs: int, most: float) -> float:
	return minf(ceilf(Paint.width(t, font, fs)) + 2.0, most)


## Under the control, above it when there is no room, always inside the window.
func _place(v: Vellum, r: Rect2) -> void:
	v.reset_size()
	var vp := get_viewport_rect().size
	var y := r.end.y + GAP
	if touch:   # above the finger, which hides what is under it
		y = r.position.y - GAP - v.size.y
		if y < 8.0:
			y = r.end.y + GAP
	if y + v.size.y > vp.y - 8.0:
		y = r.position.y - GAP - v.size.y
	if y < 8.0:   # neither under nor above: beside it
		y = clampf(r.get_center().y - v.size.y / 2.0, 8.0, maxf(8.0, vp.y - v.size.y - 8.0))
		var right := r.end.x + GAP
		v.position = Vector2(right if right + v.size.x < vp.x - 8.0 else r.position.x - GAP - v.size.x, y).max(Vector2(8, 8))
		return
	v.position = Vector2(clampf(r.get_center().x - v.size.x / 2.0, 8.0, maxf(8.0, vp.x - v.size.x - 8.0)), y)


## Gives c the keyboard focus without its ring nor bubble: Enter answers the sheet that
## has just opened.
func focus_quietly(c: Control) -> void:
	(func() -> void:
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus(true)).call_deferred()


# --- Pinned bubbles --------------------------------------------------------------------

## Keeps the bubble of c (else what is under the mouse) on screen; false if there is nothing to keep.
func pin(c := _source()) -> bool:
	if c == null:
		return false
	_pinned = _pinned.filter(func(p: Vellum) -> bool: return is_instance_valid(p))
	if _pinned.size() >= PIN_MAX:
		(_pinned.pop_front() as Vellum).queue_free()
	var v := _build(c, _tip_of(c))
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	var x := Button.new()
	x.theme_type_variation = "BareButton"
	x.icon = Icons.tex("close", 18, Color.WHITE)
	if v.has_meta("band"):   # white on the coloured band, inside its width
		for s: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			x.add_theme_color_override("icon_%s_color" % s, UITheme.IVORY)
		for l: Control in (v.get_meta("head") as Control).get_child(1).get_children():
			l.custom_minimum_size.x -= UITheme.HIT + UITheme.SP_3
	x.custom_minimum_size = Vector2(UITheme.HIT, UITheme.HIT)
	x.tooltip_text = tr("Fermer\nFerme cette infobulle.\nRaccourci : Échap")
	x.pressed.connect(func() -> void: _pinned.erase(v); v.queue_free())
	(v.get_meta("head") as Control).add_child(x)
	_place(v, _anchor(c))
	_pinned.append(v)
	return true


## Removes the last pinned bubble; false if there is none.
func unpin() -> bool:
	while not _pinned.is_empty():
		var v: Vellum = _pinned.pop_back()
		if is_instance_valid(v) and not v.is_queued_for_deletion():
			v.queue_free()
			return true
	return false


## Bubble on screen now (tests).
func shown() -> Vellum:
	return _bubble if is_instance_valid(_bubble) else null


# --- Alt: the name of everything -----------------------------------------------------------

func _draw() -> void:
	if not (_naming or always) or not scope.is_valid():
		return
	var root: Control = scope.call()
	if not is_instance_valid(root):
		return
	var view := get_viewport_rect()
	var used: Array[Rect2] = []
	for c: Control in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c is Label or c is RichTextLabel or c.size.x > 400.0 or c.tooltip_text == "":
			continue
		if c is KitButton and (c as KitButton).named() or c is Button and (c as Button).text != "":
			continue
		var t := c.tooltip_text.get_slice("\n", 0)
		var w := Paint.width(t, UITheme.sans_bold, UITheme.FS_SMALL) + 14.0
		var r := c.get_global_rect()
		var box := Rect2(clampf(r.get_center().x - w / 2.0, 2.0, view.size.x - w - 2.0), minf(r.end.y - 8.0, view.size.y - 28.0), w, 26.0)
		for k in 6:   # names do not cover each other
			var hit := used.any(func(o: Rect2) -> bool: return o.intersects(box))
			if not hit:
				break
			box.position.y -= 27.0
		used.append(box)
		draw_style_box(UITheme.box(UITheme.VELLUM, 4, Vector4.ZERO, UITheme.INK, 1), box)
		Paint.text(self, box.position + Vector2(7, 2), t, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.INK)
