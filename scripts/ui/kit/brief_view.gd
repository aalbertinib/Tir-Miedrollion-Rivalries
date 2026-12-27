class_name BriefView
extends VBoxContainer
## Draws a Brief, the one look of every long text on vellum: what matters in a band, then the
## figures (two sides, a bar of chances, amounts), then sentences with a sign, limits last.

const OUTCOME := {"win": ["check", UITheme.INK_SUCCESS], "draw": ["minus", UITheme.INK_GOLD], "lose": ["close", UITheme.INK_DANGER]}
const TWIN := 400.0      # least width for two sides next to each other
const BAR := 30.0

var wide := 300.0
var head: HBoxContainer  # row of the band (null: the text starts without one)
var _bleed := 0.0
var _tell: Callable      # text -> RichTextLabel


## w: room for the text. bleed: margin around it that a result's band covers. tell: makes the
## rich text of a sentence (with links); none: plain bubbles.
static func make(b: Brief, w: float, bleed := 0.0, tell := Callable()) -> BriefView:
	var v := BriefView.new()
	v.wide = w
	v.custom_minimum_size.x = w
	v._bleed = bleed
	v._tell = tell if tell.is_valid() else BriefView.plain
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", UITheme.SP_2)
	v._fill(b)
	return v


## Whether b starts with its own band, which stands for a title.
static func leads(b: Brief) -> bool:
	return b != null and not b.blocks.is_empty() and b.blocks[0].kind == "verdict"


func _fill(b: Brief) -> void:
	var i := 0
	while i < b.blocks.size():
		var o: Dictionary = b.blocks[i]
		var d: Dictionary = o.data
		match o.kind:
			"verdict":
				_verdict(d)
			"key":
				_key(d)
			"total":
				var next: Dictionary = b.blocks[i + 1] if i + 1 < b.blocks.size() else {}
				if next.get("kind", "") == "total":
					var after: Dictionary = b.blocks[i + 2] if i + 2 < b.blocks.size() else {}
					_sides(d, next.data, after.data.gap if after.get("kind", "") == "die" else null)
					i += 1
				else:
					_side(self, d, wide)
			"die":
				_line(o.said, "dice", "note")
			"odds":
				var parts: Array[Dictionary] = []
				while i < b.blocks.size() and b.blocks[i].kind == "odds":
					parts.append(b.blocks[i].data)
					i += 1
				i -= 1
				_odds(parts)
			"amount":
				_amount(d)
			"lore":
				_line("[i]%s[/i]" % o.said, "", "note")
			"warn":
				_line(o.said, d.get("icon", "warn"), "warn")
			_:
				_line(o.said, d.get("icon", ""), o.kind)
		i += 1


# --- Bands -------------------------------------------------------------------------------------

func _band(fill: Color, pad: Vector4) -> VBoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.box(fill, UITheme.R_SHEET, pad))
	add_child(p)
	head = _row(p, UITheme.SP_3)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return col


func _verdict(d: Dictionary) -> void:
	var sign: Array = OUTCOME[d.key]
	var col := _band(sign[1], Vector4(0, 2, 0, 10) if _bleed > 0.0 else Vector4(12, 8, 12, 8))
	if _bleed > 0.0:   # up to the edges of the sheet
		var sb: StyleBoxFlat = (head.get_parent() as PanelContainer).get_theme_stylebox("panel")
		sb.set_corner_radius_all(0)
		sb.expand_margin_left = _bleed
		sb.expand_margin_right = _bleed
		sb.expand_margin_top = _bleed
	head.add_child(Mark.sign(sign[0], 34.0, "", UITheme.IVORY))
	head.add_child(col)
	var room := wide - 34.0 - UITheme.SP_3 - (0.0 if _bleed > 0.0 else 24.0)
	_label(col, d.big, "HeadingLabel", room, UITheme.IVORY)
	if d.under != "":
		_label(col, d.under, "BodyLabel", room, UITheme.IVORY).add_theme_font_size_override("font_size", UITheme.FS_NOTE)


func _key(d: Dictionary) -> void:
	var col := _band(UITheme.VELLUM_MARK, Vector4(12, 8, 10, 8))
	var sb: StyleBoxFlat = (head.get_parent() as PanelContainer).get_theme_stylebox("panel")
	sb.border_width_left = 5
	var ink: Color = d.get("ink", UITheme.INK_SUCCESS)
	sb.border_color = ink
	var room := wide - 22.0
	if d.get("house", "") != "":
		head.add_child(Mark.of_house(d.house, 34.0))
		room -= 34.0 + UITheme.SP_3
	elif d.get("icon", "") != "":
		head.add_child(Mark.sign(d.icon, 26.0, "", ink))
		room -= 26.0 + UITheme.SP_3
	head.add_child(col)
	var big := Icons.rich(safe(d.big), 20, true)
	if d.get("icon", "") != "" and big.count("[img") == 1:   # the sign of the band is enough
		var i := big.find("[img")
		big = big.erase(i, big.find("[/img]") + 6 - i)
	_told(col, "[b]%s[/b]" % big, room, UITheme.FS_BODY)
	if d.under != "":
		_told(col, Icons.rich(safe(d.under), 18, true), room, UITheme.FS_NOTE)


# --- Figures -----------------------------------------------------------------------------------

func _sides(a: Dictionary, b: Dictionary, gap: Variant) -> void:
	if wide < TWIN:
		_side(self, a, wide)
		_side(self, b, wide)
		return
	var r := _row(self, UITheme.SP_2)
	var mid := 52.0 if gap != null else 8.0
	var w := floorf((wide - mid - UITheme.SP_2 * 2.0) / 2.0)
	_side(r, a, w)
	var between := VBoxContainer.new()
	between.mouse_filter = Control.MOUSE_FILTER_IGNORE
	between.custom_minimum_size.x = mid
	between.alignment = BoxContainer.ALIGNMENT_CENTER
	between.add_theme_constant_override("separation", -4)
	r.add_child(between)
	if gap != null:
		for t: Array in [[tr("écart"), "MutedLabel"], [signed(gap), "HeadingLabel"]]:
			var l := Widgets.nowrap(Widgets.label(t[0], t[1]))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			between.add_child(l)
	_side(r, b, w)


## A total over what it is made of.
func _side(parent: Node, d: Dictionary, w: float) -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size.x = w
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 0)
	parent.add_child(col)
	var top := _row(col, UITheme.SP_2)
	if d.get("house", "") != "":
		top.add_child(Mark.of_house(d.house, 26.0))
	elif d.get("icon", "") != "":
		top.add_child(Mark.sign(d.icon, 24.0, "", d.get("ink", UITheme.INK)))
	var value := str(d.value)
	var room := w - Paint.width(value, UITheme.title_font, UITheme.FS_H2) - 26.0 - UITheme.SP_2 * 2.0
	_label(top, d.label, "StrongLabel", room).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spring(top)
	top.add_child(Widgets.nowrap(Widgets.label(value, "HeadingLabel")))
	var edge := ColorRect.new()
	edge.color = UITheme.INK
	edge.custom_minimum_size.y = 2.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(edge)
	for o: Dictionary in d.get("rows", []):
		_part(col, o, w)


func _part(parent: Node, o: Dictionary, w: float) -> void:
	var r := _row(parent, UITheme.SP_2)
	r.custom_minimum_size.y = 34.0
	var side := 0.0
	if o.get("tex") != null:
		r.add_child(Mark.figure(o.tex, 34.0))
		side = 34.0 + UITheme.SP_2
	elif o.get("icon", "") != "":
		r.add_child(Mark.sign(o.icon, 22.0))
		side = 22.0 + UITheme.SP_2
	var words: String = ("%d %s" % [o.n, o.name]) if o.n > 1 else o.name
	_label(r, words, "BodyLabel", w - side - 46.0 - UITheme.SP_2).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spring(r)
	var v := Widgets.nowrap(Widgets.label(("+%d" if o.hero else "%d") % o.value, "ValueLabel"))
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if o.hero:   # a bonus, not a strength
		v.add_theme_stylebox_override("normal", UITheme.box(UITheme.VELLUM_MARK, 10, Vector4(7, 0, 7, 0)))
	r.add_child(v)


func _amount(d: Dictionary) -> void:
	var r := _row(self, UITheme.SP_2)
	r.custom_minimum_size.y = 26.0
	var room := wide - 64.0
	if d.get("house", "") != "":
		r.add_child(Mark.of_house(d.house, 24.0))
		room -= 24.0 + UITheme.SP_2
	elif d.get("icon", "") != "":
		r.add_child(Mark.sign(d.icon, 20.0))
		room -= 20.0 + UITheme.SP_2
	_label(r, d.label, "BodyLabel", room).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spring(r)
	r.add_child(Widgets.nowrap(Widgets.label(str(d.value), "ValueLabel")))


## Shares of one bar, each with its sign, its word when there is room, its percentage.
func _odds(parts: Array[Dictionary]) -> void:
	var shown := parts.filter(func(p: Dictionary) -> bool: return p.share > 0)
	if shown.size() < 2:   # the band says it all
		return
	var r := _row(self, 2)
	var least := 58.0
	var room := wide - 2.0 * (shown.size() - 1) - least * shown.size()
	for p: Dictionary in shown:
		var sign: Array = OUTCOME[p.key]
		var share: float = p.share / float(p.of)
		var w := floorf(least + room * share)
		var cell := PanelContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = Vector2(w, BAR)
		cell.add_theme_stylebox_override("panel", UITheme.box(sign[1], 0, Vector4.ZERO))
		r.add_child(cell)
		var c := _row(cell, UITheme.SP_1)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(Mark.sign(sign[0], 16.0, "", UITheme.IVORY))
		var pct := "%d %%" % roundi(share * 100.0)
		var full := "%s %s" % [p.word, pct]
		var l := Widgets.nowrap(Widgets.label(full if Paint.width(full, UITheme.sans_bold, UITheme.FS_SMALL) + 28.0 < w else pct, "StrongLabel", UITheme.IVORY))
		l.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.add_child(l)


# --- Sentences ----------------------------------------------------------------------------------

func _line(t: String, icon: String, kind: String) -> void:
	var r := _row(self, UITheme.SP_2)
	var room := wide
	var warn := kind == "warn"
	if icon != "":
		var m := Mark.sign(icon, 20.0, "", UITheme.INK_DANGER if warn else UITheme.INK_SOFT if kind == "note" else UITheme.INK)
		m.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		r.add_child(m)
		room -= 20.0 + UITheme.SP_2
	var bb := Icons.rich(t if t.begins_with("[i]") else safe(t), 18, true)
	if warn and not bb.contains("[b]"):
		bb = "[b]%s[/b]" % bb
	if kind in ["note", "click"]:
		bb = "[color=#%s]%s[/color]" % [UITheme.INK_SOFT.to_html(false), bb]
	_told(r, bb, room, UITheme.FS_NOTE)


static func safe(t: String) -> String:
	return Platform.words(t).replace("[", "[lb]")


func _told(parent: Node, bb: String, room: float, fs: int) -> void:
	_dress(_tell.call(bb), parent, room, fs, UITheme.INK)


## One marked sentence outside a Brief, room wide.
static func sentence(parent: Node, bb: String, room: float, fs := UITheme.FS_NOTE, col := UITheme.INK) -> RichTextLabel:
	var l := plain(bb)
	_dress(l, parent, room, fs, col)
	return l


static func _dress(l: RichTextLabel, parent: Node, room: float, fs: int, col: Color) -> void:
	l.add_theme_color_override("default_color", col)
	for s: String in ["normal", "bold", "italics", "bold_italics"]:
		l.add_theme_font_size_override(s + "_font_size", fs)
	parent.add_child(l)
	GameScreen.widen(l, room)


## Rich text without links nor bubble of its own.
static func plain(bb: String) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.theme_type_variation = "NoteRich"
	l.text = bb
	return l


# --- Bricks -------------------------------------------------------------------------------------

static func signed(n: int) -> String:
	return "−%d" % -n if n < 0 else "+%d" % n


static func _row(parent: Node, gap: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", int(gap))
	parent.add_child(h)
	return h


static func _spring(parent: Node) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)


## A label no wider than its words, wrapped at room.
static func _label(parent: Node, t: String, variation: String, room: float, col: Variant = null) -> Label:
	var l := Widgets.label(t, variation, col)
	parent.add_child(l)
	var th := UITheme.vellum()   # not in the tree yet: the theme is asked, not the label
	GameScreen.widen(l, minf(ceilf(Paint.width(l.text, th.get_font("font", variation), th.get_font_size("font_size", variation))) + 2.0, room))
	return l
