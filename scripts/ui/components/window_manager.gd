class_name WindowManager
extends RefCounted
## Full screens over the map or the title (GameScreen): one at a time, with the veil that
## darkens what is behind. Escape, a right click or its « Carte » tile close it.

## The main screen.
var main: Main
var screens := {}              # key -> GameScreen (register)
var open_key := ""             # "" : none
var _under: Array = []         # [key, arg] of the screen a rule or a preview was opened from
var stage: Control             # permanent, under the messages of the overlay
var _veil: ColorRect
var _opened := {}              # keys opened since launch: the first opening of each is timed in the log
var _fresh := false            # the screen was just filled: open()'s refresh does not fill it again


func _init(m: Main) -> void:
	main = m


## Permanent nodes, at the bottom of the overlay.
func build(parent: Control) -> void:
	stage = Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.visible = false
	stage.add_child(_veil)
	stage.resized.connect(_on_resized)


func register(key: String, s: GameScreen) -> void:
	screens[key] = s


func current() -> GameScreen:
	return screens.get(open_key)


## Opens screen key (closing the one before); what: given to it as `arg`.
func open(key: String, what: Variant = null) -> void:
	if not screens.has(key):
		return
	var was := open_key != ""
	var s: GameScreen = screens[key]
	var in_book := current() is BookPage and s is BookPage   # the book stays: no fade, a leaf at most
	var leaf := _leaf_to(s as BookPage) if in_book else null
	_shut()
	_under = []
	open_key = key
	s.arg = what
	var t0 := Time.get_ticks_usec()
	_mount(s)
	if not _opened.has(key):
		_opened[key] = true
		_time_first(key, (Time.get_ticks_usec() - t0) / 1000.0)
	main.hud.step_aside(true)
	if main.map:
		main.map.tooltip_text = ""
	main.notifs.close()
	main.todo_menu.close()
	if leaf:
		(s as BookPage).turned(leaf)
	elif in_book:
		pass
	elif was:
		main.fx.fade_in(s.root)
	else:
		_veil.visible = true
		main.fx.fade_in(_veil, Fx.T_MID)
		main.fx.fade_in(s.root, Fx.T_MID)
		main.sfx.play("open")
	_fresh = true
	main.refresh()
	_fresh = false


## First opening of a screen: the build, then the first frames, in the log (a slow first opening
## on a phone shows there: « [tempo] »).
func _time_first(key: String, built: float) -> void:
	var frames := PackedStringArray()
	var tree := main.get_tree()
	for i in 5:
		var t := Time.get_ticks_usec()
		await tree.process_frame
		frames.append("%.0f" % ((Time.get_ticks_usec() - t) / 1000.0))
	print("[tempo] première ouverture de « %s » : construction %.0f ms, images %s ms" % [key, built, " / ".join(frames)])


## The leaf that goes over between two chapters; null within one, or without animations.
func _leaf_to(to: BookPage) -> PageTurn:
	var from := current() as BookPage
	if from.phone() or not main.fx.anim or from.chapter == to.chapter or not from.is_open():
		return null
	return PageTurn.make(from.book, to.order() > from.order())


func _mount(s: GameScreen) -> void:
	_veil.color = Color(UITheme.BG, 0.0 if s.beside else s.shade())
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE if s.beside else Control.MOUSE_FILTER_STOP
	s.root = Control.new()
	s.root.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(s.root)
	Platform.keep_safe(s.root, s.hugs() and s.phone())
	if Platform.mobile() and main.snackbar:
		main.snackbar.dismiss_plain()
	s.build()
	s.fill()
	if main.map:
		main.map.covered = not s.beside


func _shut() -> void:
	var s := current()
	open_key = ""
	if main.map:
		main.map.covered = false
	if s == null:
		return
	if s.is_open():
		s.root.get_parent().remove_child(s.root)
		s.root.queue_free()
	s.root = null
	s.closed()


func close() -> void:
	if open_key == "":
		return
	if not _under.is_empty():
		var back := _under
		open(back[0], back[1])
		return
	_shut()
	_veil.visible = false
	main.hud.step_aside(false)
	main.fx.ghost_out(_veil)
	main.sfx.play("close")
	main.refresh()
	main.flush_snacks()


## Closes without a sound nor a refresh: the game screen is being replaced.
func reset() -> void:
	_shut()
	_under = []
	_veil.visible = false
	main.hud.step_aside(false)


func toggle(key: String) -> void:
	if open_key == key:
		close()
	else:
		open(key)


## The open screen hides the whole map (its veil opaque and faded in).
func covers() -> bool:
	var s := current()
	return s != null and s.is_open() and not s.beside and _veil.visible and _veil.color.a >= 0.99 and _veil.modulate.a >= 0.99


func is_open(key := "") -> bool:
	return open_key != "" if key == "" else open_key == key


## Opens key over the current screen: closing it comes back here.
func open_over(key: String, what: Variant = null) -> void:
	var from := [open_key, current().arg] if open_key != "" and not key == open_key else []
	open(key, what)
	_under = from


## Another chapter of the book.
func turn_to(key: String) -> void:
	open(key)
	main.sfx.play("page")


## The game changed: the open screen follows. A screen may rebuild its content: the
## focused control and the scrolled lists come back at the same place.
func refresh() -> void:
	var s := current()
	if _fresh or s == null or not s.is_open():
		return
	var fo := main.get_viewport().gui_get_focus_owner()
	var way: Array[int] = []
	var quiet := fo != null and not fo.has_focus(true)
	if fo and s.root.is_ancestor_of(fo):
		var n: Node = fo
		while n != s.root:
			way.push_front(n.get_index())
			n = n.get_parent()
	var lists := s.root.find_children("*", "ScrollContainer", true, false).map(func(c: ScrollContainer) -> int: return c.scroll_vertical)
	s.fill()
	if not is_instance_valid(fo) or not fo.is_inside_tree():
		_refocus(s.root, way, quiet)
	var now := s.root.find_children("*", "ScrollContainer", true, false)
	for i in mini(lists.size(), now.size()):
		if lists[i] > 0:
			now[i].set_deferred("scroll_vertical", lists[i])


func _refocus(from: Node, way: Array[int], quiet: bool) -> void:
	if way.is_empty():
		return
	var n := from
	for i in way:
		if i >= n.get_child_count():
			return
		n = n.get_child(i)
	var c := n as Control
	if c and c.focus_mode != Control.FOCUS_NONE:
		c.grab_focus(quiet)


## The book at a rule, on the line that names term.
func open_rule(section := "", term := "") -> void:
	main.rules_win.open(section, term)


var _was: Array[bool] = [false, false]   # compact, phone


## Crossing the small-window limit, or a phone's (a folding screen opened): the open screen is laid out again.
func _on_resized() -> void:
	var now: Array[bool] = [GameScreen.is_compact(stage.size), GameScreen.is_phone(main.get_viewport_rect().size)]
	if now != _was:
		_was = now
		var s := current()
		if s and s.is_open():
			stage.remove_child(s.root)
			s.root.queue_free()
			_mount(s)
