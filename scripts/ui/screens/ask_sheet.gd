class_name AskSheet
extends RefCounted
## Vellum sheets laid over everything: a question, a choice between orders, an event to
## read, the news. Their tiles name the act, never « OK ». Escape, a right click or a click
## beside a sheet take its way back. Sheets stack; the last one answers.

const WIDTH := 470.0

## The main screen.
var main: Main
var _stack: Array[Dictionary] = []   # {veil, sheet, back: Callable, tag}


func _init(m: Main) -> void:
	main = m


## Lays a sheet already filled. back: called when it is left without an answer; tag: names
## it for is_open() and close(); place: where it goes (centred if none).
func lay(sheet: Vellum, back := Callable(), tag := "", place := Callable(), dark := 0.72) -> void:
	var veil := ColorRect.new()
	veil.color = Color(UITheme.BG, dark)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.sheets.add_child(veil)
	veil.add_child(sheet)
	_stack.append({"veil": veil, "sheet": sheet, "back": back, "tag": tag})
	veil.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			cancel())
	var put := place if place.is_valid() else func() -> void:
		sheet.position = ((veil.size - sheet.size) / 2.0).max(Vector2(8, 8)).round()
	UITheme.keep_fitted(sheet, put)
	veil.resized.connect(put)
	put.call_deferred()
	main.fx.pop_in(sheet, 0.96, UITheme.T_SHEET)
	main.sfx.play("open")


## A question or a message with its answers, left to right. extra: a control between the
## text and the tiles. brief: the text already in blocks (a result stands for the title).
func show(icon: String, title: String, body: String, answers: Array[Order], back := Callable(), extra: Control = null, tag := "", width := WIDTH, brief: Brief = null) -> Vellum:
	var sheet := Vellum.make(width, 28.0)
	if brief == null and body != "":
		brief = Brief.read(body)
	var head := GameScreen.row(sheet.col)
	head.visible = not BriefView.leads(brief)
	if icon != "":
		head.add_child(Mark.sign(icon, 30.0))
	var t := GameScreen.text(head, title, "HeadingLabel")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(t, width - 120.0)
	var told_box := VBoxContainer.new()
	told_box.add_theme_constant_override("separation", UITheme.SP_2)
	if brief:
		told_box.add_child(BriefView.make(brief, width - 56.0, 26.0, main.hints.told))
	if extra:
		told_box.add_child(extra)
	var listed := extra != null and (extra is ScrollContainer or not extra.find_children("*", "ScrollContainer", true, false).is_empty())
	if listed:   # its list already scrolls on its own
		sheet.col.add_child(told_box)
	else:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.add_child(told_box)
		told_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sheet.col.add_child(scroll)
		_keep_in_view(scroll, told_box)
	var foot := BookPage.foot_tiles(sheet.col)
	foot.alignment = BoxContainer.ALIGNMENT_END
	for o in answers:
		var tile := CommandTile.make(o.icon, o.name, _answer.bind(sheet, o.play), o.body, o.reason, o.key)
		if o.icon in ["trash", "quit"]:
			tile.red()
		foot.add_child(tile)
	lay(sheet, back, tag)
	if foot.get_child_count() > 0:
		var last := foot.get_child(foot.get_child_count() - 1) as CommandTile
		main.tips.focus_quietly(foot.get_child(0) as Control if last.danger else last)   # Enter never erases
	return sheet


## The text part scrolls when the sheet would not fit the screen; the head and the tiles stay in view.
func _keep_in_view(scroll: ScrollContainer, told_box: Control) -> void:
	var cap := func() -> void:
		if not is_instance_valid(scroll) or not scroll.is_inside_tree():
			return
		var sheet := scroll.get_parent().get_parent() as Control
		var own := told_box.get_combined_minimum_size().y
		scroll.custom_minimum_size.y = own
		var over := sheet.get_combined_minimum_size().y - (main.get_viewport_rect().size.y - 16.0)
		scroll.custom_minimum_size.y = maxf(own - maxf(over, 0.0), minf(own, 80.0))
	told_box.minimum_size_changed.connect(cap)
	cap.call_deferred()


## « Yes » does cb; the way back changes nothing. extra, width: as in show().
func confirm(icon: String, title: String, body: String, yes: String, cb: Callable, no := tr("Annuler"), back := Callable(), extra: Control = null, width := WIDTH) -> void:
	show(icon, title, body, [Order.make("close", no, tr("Ne change rien.\nRaccourci : Échap"), back), Order.make(icon, yes, "", cb)], back, extra, "", width)


## A list of orders to pick from.
func choose(title: String, body: String, rows: Array[Order]) -> void:
	var view := main.get_viewport_rect().size
	var twin := GameScreen.is_phone(view) and rows.size() > 4   # a long list in two columns, not off the screen
	var list := GridContainer.new()
	list.columns = 2 if twin else 1
	list.add_theme_constant_override("h_separation", UITheme.SP_2)
	list.add_theme_constant_override("v_separation", UITheme.SP_2)
	var held: Array[Vellum] = [null]   # the sheet, known once shown
	for o in rows:
		var b := Widgets.btn(o.name, func() -> void: _answer(held[0], o.play), o.reason, o.name + ("\n" + o.body if o.body != "" else ""))
		Icons.put(b, o.icon, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = UITheme.HIT + 4.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(b)
	held[0] = show(rows[0].icon, title, body, [Order.make("close", tr("Annuler"), tr("Ne change rien.\nRaccourci : Échap"), Callable())], Callable(), list, "", minf(WIDTH * 1.6, view.x - 40.0) if twin else WIDTH)


func is_open(tag := "") -> bool:
	return not _stack.is_empty() if tag == "" else _stack.any(func(e: Dictionary) -> bool: return e.tag == tag)


## The sheet on top; null if none.
func top() -> Vellum:
	return _stack.back().sheet if not _stack.is_empty() else null


## Leaves the sheet on top without an answer; false if there is none.
func cancel() -> bool:
	if _stack.is_empty():
		return false
	var e: Dictionary = _stack.back()
	_answer(e.sheet, e.back)
	return true


## Closes the sheet named tag, without calling anything.
func close(tag: String) -> void:
	for e: Dictionary in _stack.duplicate():
		if e.tag == tag:
			_answer(e.sheet, Callable())


## Removes every sheet at once, without calling anything (the screen under them changes).
func clear() -> void:
	for e in _stack:
		(e.veil as Control).queue_free()
	_stack.clear()


func _answer(sheet: Vellum, cb: Callable) -> void:
	var i := _stack.find_custom(func(e: Dictionary) -> bool: return e.sheet == sheet)
	if i < 0:
		return
	var veil: Control = _stack[i].veil
	_stack.remove_at(i)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.fx.fade_free(veil, 0.12)
	if cb.is_valid():
		cb.call()
