class_name GameScreen
extends RefCounted
## One full screen over the map (or over the title). WindowManager opens one at a time:
## it gives a fresh `root`, calls build() once, then fill() after every change of the
## game, and closed() when the screen leaves. Subclasses keep no node after closed().

## The main screen.
var main: Main
var root: Control          # full-window host; null while closed
var arg: Variant = null    # what open() was given (a hero, a house…)
var veil := 1.0            # how dark the map gets behind; 1: hidden, nothing mixes with the words
var note_at := Vector2(0.5, 8.0)   # short messages: middle (share of the width), top
var beside := false        # lies beside the map, which stays bright and clickable
var _pin: VBoxContainer     # phone: band under the scrolled page, where the foot stays
var _margin: MarginContainer   # margins of the last page()


func _init(m: Main) -> void:
	main = m


## Creates what does not change while the screen is open.
func build() -> void:
	pass


## Shows the game as it is now.
func fill() -> void:
	pass


## The screen has just left.
func closed() -> void:
	pass


## False: Escape and a right click do not close it (they do what `refused` does).
func may_close() -> bool:
	return true


func is_open() -> bool:
	return root != null and is_instance_valid(root)


## Small window: fewer columns, smaller cards (Hud.compact follows the same limit).
func compact() -> bool:
	return is_compact(main.get_viewport_rect().size)


static func is_compact(view: Vector2) -> bool:
	return view.x < 1500.0 or view.y < 820.0


## Phone in landscape: so little height that a screen scrolls and its foot stays pinned.
## A phone lower than most: pages leave out what they can.
func tight() -> bool:
	return phone() and root.get_viewport_rect().size.y < 480.0


func phone() -> bool:
	return is_phone(main.get_viewport_rect().size)


const PHONE := 700.0   # canvas height under which the layout is a phone's; below any PC canvas (Main.MIN_CANVAS)


static func is_phone(view: Vector2) -> bool:
	return view.y < PHONE


## Empties the screen before it is laid out again (WindowManager.refresh keeps the focus
## and the scrolled lists).
func wipe() -> void:
	main.clear_children(root)


# --- Phone: the same frame for every screen -----------------------------------------------------

const EDGE := 16.0          # from the side of the screen
const HEAD := 64.0          # under the title
const LOW := 64.0           # over the buttons at the bottom
const LOW_SEAL := 112.0     # over the seal

var _foot: HBoxContainer     # phone: buttons at the bottom left


## True: on a phone this screen is laid out to the edges and goes round the camera itself
## (phone_page).
func hugs() -> bool:
	return false


## How dark the map gets behind.
func shade() -> float:
	return veil


## Left edge of what lies at the height of a camera.
func clear_x() -> float:
	var x := EDGE
	for c in Platform.cutouts(main.get_viewport()):
		if c.position.x < 200.0:
			x = maxf(x, c.end.x - root.global_position.x + 8.0)
	return x


## Way back and title at the top, buttons (phone_tile) and seal at the bottom, both to the
## edges; gives the room between them, which shrinks its content before it cuts any.
func phone_page(words: String, low := LOW, gap := UITheme.SP_3, back_to := Callable()) -> VBoxContainer:
	var way := bare_tile("prev", tr("Retour"), back_to if back_to.is_valid() else main.windows.close, tr("Revient à la carte.") if not back_to.is_valid() else tr("Revient à l'écran précédent."))
	phone_head(way, words, 10.0)
	note_at = Vector2(0.5, 8.0)
	var fit := FitBox.new()
	root.add_child(fit)
	fit.set_anchors_preset(Control.PRESET_FULL_RECT)
	fit.offset_left = clear_x()
	fit.offset_top = HEAD
	fit.offset_right = -EDGE
	fit.offset_bottom = -low
	_foot = row(root, UITheme.SP_3)
	_foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_foot.offset_left = EDGE
	_foot.offset_top = -54.0
	_foot.offset_bottom = -8.0
	var v := column(fit, gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return v


## Tile without frame nor name under it: way back, cross.
static func bare_tile(icon: String, name: String, cb: Callable, tip: String) -> CommandTile:
	var t := CommandTile.make(icon, "", cb).sized(46.0)
	t.bare = true
	t.touch = 6.0
	t.say(name, tip)
	return t


## Way back and title beside it, at the top left; gives the title.
func phone_head(way: CommandTile, words: String, top: float) -> Label:
	root.add_child(way)
	way.position = Vector2(EDGE, top)
	way.size = way.get_combined_minimum_size()
	var l := line(root, words, "TitleLabel")
	l.position = Vector2(EDGE + 62.0, top + 23.0 - l.get_combined_minimum_size().y / 2.0)
	return l


## Button at the bottom left of a phone_page: icon and words on one line.
func phone_tile(icon: String, words: String, cb: Callable, tip := "", why := "", kind := "ChipButton") -> Button:
	var b := Widgets.btn(words, cb, why, words + ("\n" + tip if tip != "" else ""), kind)
	b.icon = Icons.tex(icon, 20, Color.WHITE)
	b.custom_minimum_size.y = 46.0
	_foot.add_child(b)
	return b


func phone_rule(section: String, term := "") -> void:
	phone_tile("rules", tr("Règle"), main.windows.open_rule.bind(section, term), tr("Ouvre le livre à « %s ».") % tr(section), "", "HelpButton")


## The act of the screen, bottom right.
func phone_seal(seal: WaxSeal) -> void:
	seal.house = main.acting_house
	seal.touch = 6.0
	root.add_child(seal.sized(78.0))
	var sz := seal.get_combined_minimum_size()
	seal.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	seal.offset_left = -EDGE - sz.x
	seal.offset_top = -6.0 - sz.y
	seal.offset_right = -EDGE
	seal.offset_bottom = -6.0


## Dark panel with rounded corners; gives its column.
func panel(parent: Node, pad := 14.0, on := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(UITheme.CARD if on else UITheme.SURFACE, UITheme.R_CARD, Vector4(pad, pad, pad, pad), UITheme.GOLD if on else UITheme.BORDER, 2 if on else 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return column(p, UITheme.SP_2)


# --- Bricks shared by the screens -----------------------------------------------------------

## Back to the map, on place p.
func show_place(p: int) -> void:
	main.windows.close()
	main.select_province(p, true)


## Margins around the whole screen, and a column inside.
func page(side := 56.0, top := 28.0, gap := UITheme.SP_4) -> VBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact():
		side *= 0.5
		top *= 0.6
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, int(side))
	for s: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, int(top))
	root.add_child(m)
	_margin = m
	if not phone():
		_pin = null
		return column(m, gap)
	m.add_theme_constant_override("margin_top", int(UITheme.SP_2))
	m.add_theme_constant_override("margin_bottom", int(UITheme.SP_1))
	var outer := column(m, UITheme.SP_1)
	var fit := FitBox.new()
	fit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(fit)
	var v := column(fit, gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pin = column(outer, UITheme.SP_1)
	return v


## Margins round the last page().
func page_margin() -> MarginContainer:
	return _margin


## parent null: a loose column, to lay in a sheet.
static func column(parent: Node, gap := UITheme.SP_2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(gap))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent:
		parent.add_child(v)
	return v


static func row(parent: Node, gap := UITheme.SP_3, align := BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(gap))
	h.alignment = align
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


static func flow(parent: Node, gap := UITheme.SP_3) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", int(gap))
	f.add_theme_constant_override("v_separation", int(gap))
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	return f


## Pushes what follows to the far end of a row or a column.
static func spring(parent: Container) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## Scrolling column that takes the room left.
static func scroll(parent: Node, gap := UITheme.SP_2) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	parent.add_child(sc)
	var v := column(sc, gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


static func text(parent: Node, t: String, variation := "BodyLabel", col: Variant = null) -> Label:
	var l := Widgets.label(t, variation, col)
	parent.add_child(l)
	return l


## Gives a wrapping text its width at once: its height is right before the first layout.
static func widen(l: Control, w: float) -> void:
	l.custom_minimum_size.x = w
	l.size.x = w
	if l is Label:
		(l as Label).get_line_count()   # shapes the text now
	l.update_minimum_size()


## One line that never wraps.
static func line(parent: Node, t: String, variation := "BodyLabel", col: Variant = null) -> Label:
	var l := Widgets.nowrap(Widgets.label(t, variation, col))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


## Title of the screen, one sentence beside or under it.
func title(parent: Node, t: String, under := "") -> void:
	var h := flow(parent, UITheme.SP_4)
	line(h, t, "ScreenLabel")
	if under != "":
		var l := line(h, under, "MutedLabel")
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		l.add_theme_constant_override("line_spacing", 0)


## Title in the middle of the screen, one sentence under it.
func title_centred(parent: Node, t: String, under := "") -> void:
	line(parent, t, "ScreenLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_at = Vector2(0.5, 88.0 if compact() else 104.0)
	if under != "":
		line(parent, under, "MutedLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Foot of a screen that ends on a wax seal: tiles left, seal in the middle, a note right.
func foot(parent: Node, tiles: Array[CommandTile], seal: WaxSeal, note := "") -> HBoxContainer:
	var h := row(_pin if is_instance_valid(_pin) else parent, UITheme.SP_5)
	h.size_flags_vertical = Control.SIZE_SHRINK_END
	var left := row(h, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	var right := row(h, UITheme.SP_4)
	h.move_child(right, 1)
	for side: HBoxContainer in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = 1.0
		side.custom_minimum_size.x = 100.0
	for t in tiles:
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		left.add_child(t)
	h.add_child(seal.sized(84.0 if phone() else 112.0 if compact() else 140.0))
	h.move_child(seal, 1)
	if note != "":
		var l := text(right, note, "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return right


static func rule(parent: Node) -> void:
	parent.add_child(HSeparator.new())


## Tile that goes back to the map (Escape does the same).
func back(words := tr("Retour"), icon := "prev") -> CommandTile:
	return CommandTile.make(icon, words, main.windows.close, tr("Revient à la carte.\nRaccourci : Échap"))


## Tile that opens a rule at its passage.
func rule_tile(section: String, term := "") -> CommandTile:
	return CommandTile.make("rules", tr("Règle"), main.windows.open_rule.bind(section, term), tr("Ouvre le livre à « %s ».") % tr(section)).helped()


static func tile_of(o: Order) -> CommandTile:
	return CommandTile.make(o.icon, o.name, o.play, o.body, o.reason, o.key)
