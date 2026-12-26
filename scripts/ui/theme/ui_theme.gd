class_name UITheme
extends RefCounted
## Interface theme of « La table d'Almyr »: colour tokens, text sizes, fonts and the two
## themes of the game: `slate` (the table: dark ground, ivory text) and `vellum` (what is
## read: light sheet, ink text). A sheet sets the vellum theme on itself, so every control
## inside takes the ink colours; drawn components read theirs with `kit()`.
## Contrasts (WCAG 2.x): 4.5:1 for text, 3:1 for outlines and unavailable elements;
## `--shot-catalog` prints them.

# --- Colours on slate --------------------------------------------------------------------

const BG := Color("#1b2129")          # the table
const SURFACE := Color("#232b35")     # large panel on the table
const CARD := Color("#2b3541")        # small panel, button
const CURIE_CARD := Color("#35302a")  # card of the Curie, apart from the houses
const RAISED := Color("#2b3541")      # button at rest
const RAISED_HI := Color("#3d4b5a")   # button under the mouse
const SUNKEN := Color("#12171d")      # field, empty gauge, pressed button
const BORDER := Color("#46535f")      # panel edge, divider
const OUTLINE := Color("#8595a3")     # button edge
const TEXT := Color("#f0e6cd")
const MUTED := Color("#cdbd9f")       # secondary text
const FAINT := Color("#b3a78f")       # tertiary text
const DISABLED := Color("#98a4af")    # unavailable text
const OFF_LINE := Color("#66737f")    # unavailable edge
const GOLD := Color("#d9ab58")        # brass: what counts, focus
const GOLD_HI := Color("#ecc683")
const DANGER := Color("#ffb49f")
const DANGER_LINE := Color("#e2604f")
const SUCCESS := Color("#bfe08a")
const ETHER := Color("#c3a1ee")

# --- Colours on vellum -------------------------------------------------------------------

const VELLUM := Color("#ece1c6")
const VELLUM_MARK := Color("#d3c39c")   # chosen row
const VELLUM_HI := Color("#fff6df")     # button under the mouse, field
const INK := Color("#1c1510")
const INK_SOFT := Color("#4a3b28")      # secondary text
const INK_OFF := Color("#6b5c45")       # unavailable text
const INK_LINE := Color("#b7a67f")      # divider
const INK_OFF_LINE := Color("#8c7a5c")
const INK_GOLD := Color("#6e4a12")
const INK_FOCUS := Color("#8a5a12")
const INK_DANGER := Color("#8f2219")
const INK_SUCCESS := Color("#3f6b1d")
const INK_ETHER := Color("#5d3a99")

# --- Colours common to both --------------------------------------------------------------

const IVORY := Color("#fff8e6")         # on cloth, wax and dark provinces
const WAX := Color("#a5281e")
const ZONE_GARRISON := Color("#4b5f7a")   # company: in the garrison, free of any hero, under a hero
const ZONE_FREE := Color("#6f675a")
const ZONE_HERO := Color("#8a5a14")
const COIN := Color("#d8a441")
const COIN_RIM := Color("#6e4a12")
const COIN_INK := Color("#3a2506")
const TOKEN := Color("#2b231b")         # order token
const TOKEN_HI := Color("#4a3b2a")
const TOKEN_RIM := Color("#a59a86")
const THREAT_LOW := Color("#e0a030")    # map « Menaces » lens: weak to strong threat
const THREAT_HIGH := Color("#e03a2a")
const VEIL := Color("#10151bd9")        # what a lesson leaves in the dark
const PLATE := Color("#1b2129f7")       # under words that lie on the map
const SHADOW := Color(0, 0, 0, 0.5)
# game resources, on slate and on vellum (Icons.res_col)
const RICHES := Color("#f5c84c")
const PRESTIGE := Color("#8ec5ff")
const INFLUENCE := Color("#f29ccf")
const INK_RICHES := Color("#6e4a12")
const INK_PRESTIGE := Color("#20507f")
const INK_INFLUENCE := Color("#8d2a4e")


# --- Spacing, radii, targets ---------------------------------------------------------------

const SP_1 := 4
const SP_2 := 8
const SP_3 := 12
const SP_4 := 16
const SP_5 := 24
const SP_6 := 32
const R_SHEET := 4     # vellum
const R_FIELD := 5     # field, list
const R_CTRL := 9      # button
const R_CARD := 8      # panel
const HIT := 44.0      # smallest side of anything clickable

# --- Text sizes (1600×900 canvas) ----------------------------------------------------------

const FS_SMALL := 17   # smallest text of the game: names under icons
const FS_NOTE := 18
const FS_BODY := 20
const FS_VALUE := 22
const FS_H3 := 24
const FS_H2 := 28
const FS_H1 := 32
const FS_TITLE := 50
const FS_HERO := 64

# --- Motion (s) ----------------------------------------------------------------------------

const T_HOVER := 0.12
const T_PRESS := 0.08
const T_SHEET := 0.18

const FONT_DIR := "res://assets/fonts/"

static var sans: Font           # text
static var sans_bold: Font      # values, names under icons
static var title_font: Font     # Grenze: titles, house names
static var game_font: Font      # Grenze Gotisch: the game's name only
static var serif: Font          # Alegreya: what is told
static var serif_bold: Font
static var serif_italic: Font
## Text rendering (setting « Rendu du texte »): "net", "lisse", "lcd" or "msdf".
static var text_mode := "net"

static var _vellum: Theme


# --- Fonts ---------------------------------------------------------------------------------

## A font file of the game with its own rendering settings. Lining figures: digits stand as
## tall as capitals, all on the same line (the files default to old-style ones).
static func _font_file(file: String) -> FontFile:
	var f := (load(FONT_DIR + file) as FontFile).duplicate() as FontFile
	f.opentype_feature_overrides = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return f


## Weight of a variable font (axis « wght »), on the same file.
static func _weight(base: Font, w: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return v


static func _fonts() -> void:
	if sans:
		return
	sans = _font_file("AlegreyaSans-Regular.ttf")
	sans_bold = _font_file("AlegreyaSans-Bold.ttf")
	title_font = _weight(_font_file("Grenze-Variable.ttf"), 700)
	game_font = _weight(_font_file("GrenzeGotisch-Variable.ttf"), 600)
	var text := _font_file("Alegreya-Variable.ttf")
	serif = _weight(text, 500)
	serif_bold = _weight(text, 700)
	serif_italic = _weight(_font_file("Alegreya-Italic-Variable.ttf"), 500)
	for f: Font in [sans, sans_bold, title_font, serif, serif_bold, serif_italic]:
		f.fallbacks = [ThemeDB.fallback_font]   # arrows, ★: signs the bundled fonts lack
	apply_text(text_mode)


## Text rendering of the whole interface, on the fonts themselves (the themes follow):
## net: outlines snapped to pixels, no sub-pixel position (the sharpest);
## lisse: Godot's original settings; lcd: sub-pixel smoothing for LCD screens;
## msdf: vector glyphs, sharp at every size (a bit softer when small).
static func apply_text(mode: String) -> void:
	text_mode = mode
	if sans == null:
		return
	for f: Font in [sans, sans_bold, title_font, game_font, serif, serif_bold, serif_italic]:
		var file: Font = f.base_font if f is FontVariation else f
		file.set("multichannel_signed_distance_field", mode == "msdf")
		file.set("msdf_pixel_range", 8)
		file.set("generate_mipmaps", mode == "msdf")
		file.set("antialiasing", TextServer.FONT_ANTIALIASING_LCD if mode == "lcd" else TextServer.FONT_ANTIALIASING_GRAY)
		file.set("hinting", TextServer.HINTING_NORMAL if mode in ["net", "lcd"] else TextServer.HINTING_LIGHT)
		file.set("subpixel_positioning", TextServer.SUBPIXEL_POSITIONING_DISABLED if mode in ["net", "lcd"] else TextServer.SUBPIXEL_POSITIONING_AUTO)
		file.set("force_autohinter", false)


## Vector font (MSDF) for text placed on the map, which is scaled up and
## down by zoom: pixel rendering would look blurry there.
static func map_font() -> Font:
	var f := _font_file("Grenze-Variable.ttf")
	f.multichannel_signed_distance_field = true
	f.msdf_pixel_range = 16
	f.msdf_size = 64
	f.generate_mipmaps = true
	return _weight(f, 700)


# --- Contrast -------------------------------------------------------------------------------

static func _lin(x: float) -> float:
	return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)


static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## The colour closest to c that reads on bg (lightened or darkened).
static func readable(c: Color, bg: Color, ratio := 4.5) -> Color:
	var out := c
	var lighten := luminance(bg) < 0.2
	for i in 24:
		if contrast(out, bg) >= ratio:
			break
		out = out.lightened(0.07) if lighten else out.darkened(0.07)
	return out


## Readable ink on a flat colour c: ivory as long as it reads.
static func ink_on(c: Color) -> Color:
	return IVORY if contrast(IVORY, c) >= 3.8 else INK


# --- Boxes ---------------------------------------------------------------------------------

static func box(bg: Color, radius := 6, pad := Vector4(12, 8, 12, 8), border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb


## Vellum sheet: ink edge and a soft shadow.
static func sheet_box(pad := 24.0, shadow := true) -> StyleBoxFlat:
	var sb := box(VELLUM, R_SHEET, Vector4(pad, pad, pad, pad), INK, 2)
	if shadow:
		sb.shadow_color = SHADOW
		sb.shadow_size = 12
		sb.shadow_offset = Vector2(0, 6)
	return sb


## Keeps a floating sheet (a PanelContainer placed outside a container) at the size of its
## content. Outside a container, a Control grows with its minimum but never shrinks;
## and a wrapping Label only knows its real height once its width is
## given, at the next sort (before that, one word per line: very tall). Without this callback, the sheet
## keeps the height of that first computation. `placed` is called back after each adjustment.
static func keep_fitted(c: Control, placed := Callable()) -> void:
	var fit := func() -> void:
		if not is_instance_valid(c):
			return
		c.reset_size()
		if placed.is_valid():
			placed.call()
	c.minimum_size_changed.connect(fit, CONNECT_DEFERRED)


## Check (--shot modes): "" if floating sheet `c` has the size of its content and
## fits in `vp`, otherwise what is wrong.
static func fit_issue(c: Control, vp: Rect2) -> String:
	var m := c.get_combined_minimum_size()
	if absf(c.size.y - m.y) > 1.0 or c.size.x > m.x + 1.0:   # size: without the scale of an animation in progress
		return "taille %s au lieu de %s" % [c.size.round(), m.round()]
	var r := Rect2(c.global_position, c.size)
	if not vp.encloses(r.grow(-1)):
		return "hors de l'écran %s" % r
	return ""


# --- The two themes ------------------------------------------------------------------------

## Colours of a theme by role, the same roles on slate and on vellum (type « Kit »).
const ROLES := {
	"slate": {"text": TEXT, "muted": MUTED, "faint": FAINT, "gold": GOLD, "danger": DANGER, "danger_line": DANGER_LINE,
		"ok": SUCCESS, "ether": ETHER, "off": DISABLED, "off_line": OFF_LINE, "line": BORDER, "edge": OUTLINE, "focus": GOLD,
		"fill": RAISED, "fill_hi": RAISED_HI, "fill_down": SUNKEN, "chosen": Color("#e9dcbc"), "chosen_ink": INK, "field": SUNKEN,
		"ground": BG, "mark": CARD, "R": RICHES, "Prestige": PRESTIGE, "palier": INFLUENCE,
		"go": Color("#e9dcbc"), "go_hi": VELLUM_HI, "go_down": Color("#cdbd98"), "go_ink": INK, "help": Color("#2d5a82"), "help_hi": Color("#3b73a4"),
		"help_down": Color("#1f4262"), "help_edge": Color("#9fc4e4"), "help_ink": IVORY, "lip": Color(0, 0, 0, 0.55)},
	"vellum": {"text": INK, "muted": INK_SOFT, "faint": INK_OFF, "gold": INK_GOLD, "danger": INK_DANGER, "danger_line": INK_DANGER,
		"ok": INK_SUCCESS, "ether": INK_ETHER, "off": INK_OFF, "off_line": INK_OFF_LINE, "line": INK_LINE, "edge": INK, "focus": INK_FOCUS,
		"fill": Color("#f6ecd6"), "fill_hi": VELLUM_HI, "fill_down": Color("#cdbd98"), "chosen": INK, "chosen_ink": TEXT, "field": Color("#f8f1de"),
		"ground": VELLUM, "mark": VELLUM_MARK, "R": INK_RICHES, "Prestige": INK_PRESTIGE, "palier": INK_INFLUENCE,
		"go": INK, "go_hi": INK_SOFT, "go_down": Color("#000000"), "go_ink": VELLUM_HI, "help": Color("#2f5d86"), "help_hi": Color("#3b73a4"),
		"help_down": Color("#264b6d"), "help_edge": Color("#1d3a56"), "help_ink": IVORY, "lip": Color("#9c8b66")},
}


## Colour of a role (ROLES) in the theme control c is under.
static func kit(c: Control, role: String) -> Color:
	return c.get_theme_color(role, "Kit")


## Theme of the root window: the slate table.
static func build() -> Theme:
	_fonts()
	return _make(ROLES.slate)


## Theme of what lies on a vellum sheet.
static func vellum() -> Theme:
	if _vellum == null:
		_fonts()
		_vellum = _make(ROLES.vellum)
	return _vellum


static func _make(c: Dictionary) -> Theme:
	var th := Theme.new()
	th.default_font = sans
	th.default_font_size = FS_BODY
	for role: String in c:
		th.set_color(role, "Kit", c[role])
	_labels(th, c)
	_buttons(th, c)
	_fields(th, c)
	_panels(th, c)
	return th


static func _labels(th: Theme, c: Dictionary) -> void:
	th.set_color("font_color", "Label", c.text)
	th.set_constant("line_spacing", "Label", 0)
	# variation: [colour, size, font]
	var kinds := {
		"GameLabel": [c.text, FS_HERO, game_font],
		"ScreenLabel": [c.text, FS_TITLE, title_font],
		"TitleLabel": [c.text, FS_H1, title_font],
		"HeadingLabel": [c.text, FS_H2, title_font],
		"NameLabel": [c.text, FS_H3, title_font],
		"ValueLabel": [c.text, FS_VALUE, sans_bold],
		"StrongLabel": [c.text, FS_BODY, sans_bold],
		"BodyLabel": [c.text, FS_BODY, sans],
		"MutedLabel": [c.muted, FS_NOTE, sans],
		"SectionLabel": [c.gold, FS_NOTE, sans_bold],
		"SmallLabel": [c.muted, FS_SMALL, sans],
		"LoreLabel": [c.text, FS_VALUE, serif_italic],
	}
	for k: String in kinds:
		th.set_type_variation(k, "Label")
		th.set_color("font_color", k, kinds[k][0])
		th.set_font_size("font_size", k, kinds[k][1])
		th.set_font("font", k, kinds[k][2])
	th.set_color("default_color", "RichTextLabel", c.text)
	th.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	th.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())
	th.set_font("bold_font", "RichTextLabel", sans_bold)
	th.set_font("italics_font", "RichTextLabel", serif_italic)
	th.set_font("bold_italics_font", "RichTextLabel", title_font)   # [b][i]: a title inside a long text
	for s: String in ["normal", "bold", "italics", "bold_italics", "mono"]:
		th.set_font_size(s + "_font_size", "RichTextLabel", FS_BODY)
	th.set_constant("line_separation", "RichTextLabel", 3)
	# rich text of notes: small, secondary
	th.set_type_variation("NoteRich", "RichTextLabel")
	th.set_color("default_color", "NoteRich", c.muted)
	for s: String in ["normal", "bold", "italics"]:
		th.set_font_size(s + "_font_size", "NoteRich", FS_NOTE)


## Raised look: a hard lip under the button; it lifts under the mouse and sinks when pressed.
static func _relief(sb: StyleBoxFlat, lip: Color, depth: int) -> void:
	sb.shadow_color = lip
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, depth)


static func _button(th: Theme, type: String, fill: Color, hi: Color, down: Color, fg: Color, edge: Color, c: Dictionary, pad := Vector4(14, 8, 14, 8), lip := Color(0, 0, 0, 0)) -> void:
	var sunk := Vector4(pad.x, pad.y + 1, pad.z, pad.w - 1)
	th.set_stylebox("normal", type, box(fill, R_CTRL, pad, edge, 2))
	th.set_stylebox("hover", type, box(hi, R_CTRL, pad, c.focus, 2))
	th.set_stylebox("pressed", type, box(down, R_CTRL, sunk if lip.a > 0.0 else pad, c.focus, 2))
	th.set_stylebox("hover_pressed", type, box(down, R_CTRL, sunk if lip.a > 0.0 else pad, c.focus, 2))
	if lip.a > 0.0:
		_relief(th.get_stylebox("normal", type), lip, 2)
		_relief(th.get_stylebox("hover", type), lip, 3)
		_relief(th.get_stylebox("pressed", type), lip, 1)
		_relief(th.get_stylebox("hover_pressed", type), lip, 1)
	th.set_stylebox("disabled", type, box(Color(0, 0, 0, 0), R_CTRL, pad, Color(c.off_line, 0.8), 1))
	var focus := box(Color(0, 0, 0, 0), R_CTRL + 3, pad, c.focus, 3)
	focus.draw_center = false
	focus.set_expand_margin_all(4)
	th.set_stylebox("focus", type, focus)
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(st, type, fg)
	for st: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		th.set_color(st, type, fg)
	th.set_color("font_disabled_color", type, c.off)
	th.set_color("icon_disabled_color", type, c.off)
	th.set_font("font", type, sans_bold)
	th.set_constant("h_separation", type, SP_2)


static func _buttons(th: Theme, c: Dictionary) -> void:
	var none := Color(0, 0, 0, 0)
	_button(th, "Button", c.fill, c.fill_hi, c.fill_down, c.text, c.edge, c, Vector4(14, 8, 14, 8), c.lip)
	# a line of a list or a menu: no edge, marked when chosen
	th.set_type_variation("RowButton", "Button")
	_button(th, "RowButton", none, Color(c.mark, 0.6), c.mark, c.text, none, c, Vector4(10, 6, 10, 6))
	for st: String in ["hover", "pressed", "hover_pressed"]:
		(th.get_stylebox(st, "RowButton") as StyleBoxFlat).set_border_width_all(0)
	th.set_stylebox("disabled", "RowButton", box(none, R_CTRL, Vector4(10, 6, 10, 6)))
	# a choice among a few (filters, small sets): inked when chosen
	th.set_type_variation("ChipButton", "Button")
	_button(th, "ChipButton", none, c.fill_hi, c.chosen, c.text, c.edge, c, Vector4(12, 6, 12, 6))
	for st: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		th.set_color(st, "ChipButton", c.chosen_ink)
	# the action of a form, when a seal would be too much
	th.set_type_variation("StrongButton", "Button")
	_button(th, "StrongButton", c.go, c.go_hi, c.go_down, c.go_ink, GOLD, c, Vector4(14, 8, 14, 8), c.lip)
	th.set_type_variation("DangerButton", "Button")
	_button(th, "DangerButton", c.fill, c.fill_hi, c.fill_down, c.danger, c.danger_line, c, Vector4(14, 8, 14, 8), c.lip)
	# going on: ink and brass on vellum, cream and brass on slate; showing the way: brass; help: steel blue
	var lp := Vector4(12, 6, 12, 6)
	th.set_type_variation("GoButton", "Button")
	_button(th, "GoButton", c.go, c.go_hi, c.go_down, c.go_ink, GOLD, c, lp, c.lip)
	th.set_type_variation("ShowButton", "Button")
	_button(th, "ShowButton", COIN, GOLD_HI, COIN_RIM, INK, COIN_RIM, c, lp, COIN_RIM)
	th.set_type_variation("HelpButton", "Button")
	_button(th, "HelpButton", c.help, c.help_hi, c.help_down, c.help_ink, c.help_edge, c, lp, c.lip)
	th.set_type_variation("SoftButton", "Button")
	_button(th, "SoftButton", c.mark, c.fill_hi, c.fill_down, c.text, c.line, c, lp, c.lip)
	# ✕ and other bare signs
	th.set_type_variation("BareButton", "Button")
	_button(th, "BareButton", none, Color(c.mark, 0.8), c.mark, c.text, none, c, Vector4(6, 6, 6, 6))
	for st: String in ["hover", "pressed", "hover_pressed"]:
		(th.get_stylebox(st, "BareButton") as StyleBoxFlat).set_border_width_all(0)

	for t: String in ["CheckBox", "CheckButton"]:
		for st: String in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
			th.set_stylebox(st, t, box(none, R_CTRL, Vector4(2, 6, 2, 6)))
		th.set_stylebox("focus", t, th.get_stylebox("focus", "Button"))
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			th.set_color(st, t, c.text)
		th.set_color("font_disabled_color", t, c.off)
		th.set_constant("h_separation", t, SP_3)
	th.set_icon("unchecked", "CheckBox", _svg(_check_svg(false, c.edge)))
	th.set_icon("checked", "CheckBox", _svg(_check_svg(true, c.edge)))
	th.set_icon("unchecked_disabled", "CheckBox", _svg(_check_svg(false, c.off_line, true)))
	th.set_icon("checked_disabled", "CheckBox", _svg(_check_svg(true, c.off_line, true)))
	th.set_icon("radio_unchecked", "CheckBox", _svg(_radio_svg(false, c.edge)))
	th.set_icon("radio_checked", "CheckBox", _svg(_radio_svg(true, c.edge)))
	th.set_icon("radio_unchecked_disabled", "CheckBox", _svg(_radio_svg(false, c.off_line)))
	th.set_icon("radio_checked_disabled", "CheckBox", _svg(_radio_svg(true, c.off_line)))


static func _fields(th: Theme, c: Dictionary) -> void:
	var pad := Vector4(12, 8, 12, 8)
	for t: String in ["LineEdit", "TextEdit"]:
		th.set_stylebox("normal", t, box(c.field, R_FIELD, pad, c.edge, 2))
		var focus := box(Color(0, 0, 0, 0), R_FIELD, pad, c.focus, 3)
		focus.draw_center = false
		th.set_stylebox("focus", t, focus)
		th.set_stylebox("read_only", t, box(Color(c.field, 0.5), R_FIELD, pad, c.off_line, 2))
		th.set_color("font_color", t, c.text)
		th.set_color("font_uneditable_color", t, c.muted)
		th.set_color("font_readonly_color", t, c.muted)
		th.set_color("font_placeholder_color", t, c.off)
		th.set_color("caret_color", t, c.focus)
		th.set_color("selection_color", t, Color(c.gold, 0.35))
	th.set_constant("minimum_character_width", "LineEdit", 3)
	var arrow := _svg('<path d="M5 9l7 7 7-7" fill="none" stroke="#%s" stroke-width="2" stroke-linecap="round"/>' % (c.text as Color).to_html(false), 20)
	th.set_icon("arrow", "OptionButton", arrow)
	th.set_constant("arrow_margin", "OptionButton", 12)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb: StyleBoxFlat = th.get_stylebox(st, "Button").duplicate()
		sb.content_margin_right = 40
		sb.set_corner_radius_all(R_FIELD)
		th.set_stylebox(st, "OptionButton", sb)
	# lists always open as a sheet, whatever they hang from
	th.set_stylebox("panel", "PopupMenu", box(VELLUM, R_FIELD, Vector4(6, 6, 6, 6), INK, 2))
	th.set_stylebox("hover", "PopupMenu", box(VELLUM_MARK, 3, Vector4(4, 4, 4, 4)))
	th.set_color("font_color", "PopupMenu", INK)
	th.set_color("font_hover_color", "PopupMenu", INK)
	th.set_color("font_disabled_color", "PopupMenu", INK_OFF)
	th.set_font("font", "PopupMenu", sans)
	th.set_font_size("font_size", "PopupMenu", FS_BODY)
	th.set_constant("v_separation", "PopupMenu", 14)
	th.set_constant("item_start_padding", "PopupMenu", 10)
	th.set_constant("item_end_padding", "PopupMenu", 14)
	th.set_icon("radio_checked", "PopupMenu", _svg('<path d="M4 12.5l5 5L20 6.5" fill="none" stroke="#1c1510" stroke-width="2.6" stroke-linecap="round"/>', 18))
	th.set_icon("radio_unchecked", "PopupMenu", _svg("", 18))
	# slider: a brass knob on a thin line
	th.set_stylebox("slider", "HSlider", box(c.line, 3, Vector4(0, 3, 0, 3)))
	th.set_stylebox("grabber_area", "HSlider", box(c.gold, 3, Vector4(0, 3, 0, 3)))
	th.set_stylebox("grabber_area_highlight", "HSlider", box(c.gold, 3, Vector4(0, 3, 0, 3)))
	for st: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		th.set_icon(st, "HSlider", _svg('<circle cx="12" cy="12" r="10.5" fill="#%s" stroke="#6e4a12" stroke-width="1.8"/>' % ("e9c06a" if st == "grabber_highlight" else "d8a441"), 30))
	# thin scrollbars, with a clear gap on the content side; the groove stays visible
	for t: String in ["VScrollBar", "HScrollBar"]:
		var up := t == "VScrollBar"
		th.set_stylebox("scroll", t, _bar_box(Color(c.line, 0.6), up))
		th.set_stylebox("grabber", t, _bar_box(c.gold, up))
		th.set_stylebox("grabber_highlight", t, _bar_box(c.focus, up))
		th.set_stylebox("grabber_pressed", t, _bar_box(c.focus, up))
	th.set_stylebox("background", "ProgressBar", box(c.field, 3, Vector4.ZERO, c.line, 1))
	th.set_stylebox("fill", "ProgressBar", box(c.gold, 3, Vector4.ZERO))
	th.set_color("font_color", "ProgressBar", c.text)


static func _panels(th: Theme, c: Dictionary) -> void:
	th.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	th.set_stylebox("panel", "Panel", box(c.ground, 0))
	th.set_type_variation("Board", "PanelContainer")     # panel lying on the table
	th.set_stylebox("panel", "Board", box(CARD, R_CARD, Vector4(20, 18, 20, 18), BORDER, 2))
	th.set_type_variation("Sheet", "PanelContainer")     # vellum (Vellum also sets the theme)
	th.set_stylebox("panel", "Sheet", sheet_box())
	th.set_type_variation("Slot", "PanelContainer")      # framed line or box inside a panel
	th.set_stylebox("panel", "Slot", box(Color(c.fill, 0.7), R_FIELD, Vector4(12, 8, 12, 8), c.line, 1))
	th.set_type_variation("Pill", "PanelContainer")      # short line over the map
	th.set_stylebox("panel", "Pill", box(BG, 20, Vector4(18, 6, 18, 6), OUTLINE, 2))
	th.set_stylebox("panel", "TooltipPanel", sheet_box(12.0, false))
	th.set_color("font_color", "TooltipLabel", INK)
	th.set_font_size("font_size", "TooltipLabel", FS_NOTE)
	for t: String in ["BoxContainer", "VBoxContainer", "HBoxContainer"]:
		th.set_constant("separation", t, SP_2)
	for sep: String in ["VSeparator", "HSeparator"]:
		var line := StyleBoxLine.new()
		line.color = c.line
		line.thickness = 1
		line.vertical = sep == "VSeparator"
		th.set_stylebox("separator", sep, line)
		th.set_constant("separation", sep, SP_2)


# --- Drawn parts ---------------------------------------------------------------------------

## Texture of an SVG body on a 24×24 grid, px displayed, drawn at twice that size.
static func _svg(body: String, px := 28) -> Texture2D:
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">%s</svg>' % body
	if img.load_svg_from_string(svg, px * 2.0 / 24.0) != OK:
		img = Image.create(px, px, false, Image.FORMAT_RGBA8)
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(px, px))
	return t


static func _check_svg(on: bool, edge: Color, off := false) -> String:
	var fill := "none" if not on or off else "#" + INK_DANGER.to_html(false)
	var mark := "#fff3d6" if not off else "#" + edge.to_html(false)
	return '<rect x="1.5" y="1.5" width="21" height="21" rx="4.5" fill="%s" stroke="#%s" stroke-width="1.7" %s/>' % [fill, edge.to_html(false), 'stroke-dasharray="3 2.4"' if off else ""] \
		+ ('<path d="M6 12.5l4 4 8-9" fill="none" stroke="%s" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>' % mark if on else "")


static func _radio_svg(on: bool, edge: Color) -> String:
	return '<circle cx="12" cy="12" r="10.2" fill="none" stroke="#%s" stroke-width="1.7"/>' % edge.to_html(false) \
		+ ('<circle cx="12" cy="12" r="5.6" fill="#%s"/>' % (INK_DANGER.to_html(false) if edge == INK else GOLD.to_html(false)) if on else "")


## Scrollbar part: 5 px of colour, after 5 transparent px on the content side
## (left of a vertical bar, above a horizontal one).
static func _bar_box(col: Color, vertical: bool) -> StyleBoxFlat:
	var sb := box(col, 2, Vector4(5, 2, 5, 2) if vertical else Vector4(2, 5, 2, 5))
	sb.border_color = Color(0, 0, 0, 0)
	if vertical:
		sb.border_width_left = 5
	else:
		sb.border_width_top = 5
	return sb
