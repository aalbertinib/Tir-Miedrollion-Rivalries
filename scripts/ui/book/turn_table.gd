class_name TurnTable
extends VBoxContainer
## Houses and chosen statistics at the turn of the cursor: figure, rank, change since the
## turn before; sorted by the first statistic. Pointing at a row puts the house in front.

var view: StatView
var stats: Array = []
var flat := false   # phone: figure and note on one line, rows half as tall
var _rows := {}    # house -> PanelContainer
var _cells := {}   # house -> {stat -> [figure Label, note Label]}
var _drawn := []   # houses in the order last drawn
var _lit := UITheme.box(UITheme.VELLUM_MARK, 6, Vector4(8, 2, 8, 2))
var _plain := UITheme.box(Color(0, 0, 0, 0), 6, Vector4(8, 2, 8, 2))


func _init(v: StatView, keys: Array, one_line := false) -> void:
	view = v
	stats = keys
	flat = one_line
	add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UITheme.SP_2)
	head.add_child(_gap(46.0, 2.0))
	for k: String in stats:
		var l := Widgets.nowrap(Widgets.label(StatView.short_of(k) if stats.size() > 4 else StatView.name_of(k), "SectionLabel"))
		l.tooltip_text = StatView.name_of(k)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		head.add_child(l)
	add_child(head)
	for f: String in v.order:
		_row(f)
	v.cursor_moved.connect(update)
	v.focus_changed.connect(_on_focus)
	update()


func _gap(w: float, share: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = share
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _row(f: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.tooltip_text = tr("%s%s\nSurvol : la mettre en avant. Clic : la garder en avant.") % [view.nm(f), " (vous)" if f == view.me else ""]
	p.mouse_entered.connect(view.set_focus.bind(f))
	p.mouse_exited.connect(view.set_focus.bind(""))
	p.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			view.set_pin(f))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UITheme.SP_2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var m := Mark.of_house(f, 28.0 if flat else 36.0)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	var name_l := Widgets.nowrap(Widgets.label(view.nm(f), "StrongLabel", UITheme.INK_GOLD if f == view.me else null))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_stretch_ratio = 1.6 if stats.size() > 3 else 2.0
	name_l.custom_minimum_size.x = 94.0
	name_l.clip_text = true
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(name_l)
	_cells[f] = {}
	for k: String in stats:
		var col: BoxContainer = HBoxContainer.new() if flat else VBoxContainer.new()
		col.add_theme_constant_override("separation", UITheme.SP_1 if flat else 0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var a := Widgets.nowrap(Widgets.label("", "StrongLabel"))
		var b := Widgets.nowrap(Widgets.label("", "SmallLabel"))
		for l: Label in [a, b]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(l)
		h.add_child(col)
		_cells[f][k] = [a, b]
	_rows[f] = p
	add_child(p)


func update() -> void:
	var i := view.cur
	var order := view.houses()
	_drawn = order.duplicate()
	var first: String = stats[0]
	order.sort_custom(func(a: String, b: String) -> bool:
		var va := view.value(first, a, i)
		var vb := view.value(first, b, i)
		return va > vb or (va == vb and view.order.find(a) < view.order.find(b)))
	for j in order.size():
		move_child(_rows[order[j]], j + 1)
	_light()
	for f: String in view.order:
		_rows[f].visible = view.on(f)
		for k: String in stats:
			var v := view.value(k, f, i)
			var r := view.rank(k, f, i)
			var d := v - view.value(k, f, i - 1) if i > 0 else 0
			var cell: Array = _cells[f][k]
			(cell[0] as Label).text = str(v)
			(cell[0] as Label).add_theme_color_override("font_color", UITheme.INK_GOLD if r == 1 else UITheme.INK)
			(cell[1] as Label).text = "%s%s" % [StatView.ord(r), "" if d == 0 else ("  +%d" if d > 0 else "  -%d") % absi(d)]
			(cell[1] as Label).add_theme_color_override("font_color", UITheme.INK_SUCCESS if d > 0 else (UITheme.INK_DANGER if d < 0 else UITheme.INK_OFF))


## A hover only lights a row (a row leaving the tree on close must not sort its busy table); houses shown or hidden: all anew.
func _on_focus() -> void:
	if view.houses() != _drawn:
		update()
	else:
		_light()


func _light() -> void:
	for f: String in view.order:
		_rows[f].add_theme_stylebox_override("panel", _lit if f == view.shown() else _plain)
