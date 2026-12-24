class_name BookPage
extends GameScreen
## A chapter of the book: chronicle, realm, accounts, rules, saved games, settings. Gives
## its two pages (left, right) under the cloth tabs that turn to the other chapters.

const CHAPTERS := [["journal", "journal", "Chronique", "Tout ce qui s'est passé, tour par tour.", "p_journal"], ["info", "crown", "Royaume", "Classement, quêtes, événements.", "p_info"],
	["stats", "chart", "Statistiques", "Courbes, combats, territoire.", "p_stats"], ["rules", "rules", "Règles", "Toutes les règles, avec recherche.", "p_rules"],
	["saves", "folder", "Sauvegardes", "Reprendre ou supprimer une partie.", ""], ["settings", "settings", "Réglages", "Affichage, sons, aide, version, touches.", "p_settings"]]
const OF_A_GAME := ["journal", "info", "stats"]

var chapter := ""          # tab under which this page lies
var book: BookFrame
var left: VBoxContainer
var right: VBoxContainer
var acts: HBoxContainer    # tiles of the right page, on the line of « Fermer »


func _init(m: Main, tab: String) -> void:
	super(m)
	chapter = tab
	note_at = Vector2(0.28, 2.0)   # over the edge of the left page, clear of the tabs


func build() -> void:
	var small := compact()
	var view := main.get_viewport_rect().size
	book = BookFrame.new()
	book.theme = UITheme.vellum()
	book.set_anchors_preset(Control.PRESET_FULL_RECT)
	var side := 24.0 if small else maxf(70.0, (view.x - 1740.0) / 2.0)
	book.offset_left = side
	book.offset_right = -side
	book.offset_top = 30.0 if small else 46.0
	book.offset_bottom = -20.0 if small else -44.0
	root.add_child(book)
	var pages := HBoxContainer.new()
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := 34.0 if small else 64.0
	pages.offset_left = pad
	pages.offset_right = -pad
	pages.offset_top = 32.0 if small else 40.0
	pages.offset_bottom = -26.0 if small else -36.0
	pages.add_theme_constant_override("separation", 72 if small else 104)
	book.add_child(pages)
	left = _page(pages)
	right = _page(pages)
	right.add_theme_constant_override("margin_top", 0)
	var gap := Control.new()   # the tabs hang over the top of the right page
	gap.custom_minimum_size.y = 62.0
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(gap)
	right = column(right, UITheme.SP_3)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var end := row(right.get_parent(), UITheme.SP_4)
	acts = row(end, UITheme.SP_4)
	acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.add_child(CommandTile.make("close", "Fermer", main.windows.close, "Ferme le livre.\nRaccourci : Échap"))
	_tabs()


## Position of its chapter in the book.
func order() -> int:
	return CHAPTERS.find_custom(func(c: Array) -> bool: return c[0] == chapter)


## The leaf that uncovers this page from the one just left, under the tabs.
func turned(leaf: PageTurn) -> void:
	book.add_child(leaf)
	book.move_child(leaf, -2)


func _page(parent: Node) -> VBoxContainer:
	var v := column(parent, UITheme.SP_3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.0
	v.custom_minimum_size.x = 100.0
	return v


func _tabs() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(h)
	for c: Array in CHAPTERS:
		var t := BookTab.make(c[0], c[1], c[2], c[0] == chapter)
		t.say(c[2], c[3], c[4])
		t.refuse("Disponible pendant une partie." if main.game == null and c[0] in OF_A_GAME else "")
		t.pressed.connect(main.windows.turn_to.bind(c[0]))
		h.add_child(t)
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.position = Vector2(-24.0 - h.get_combined_minimum_size().x + book.size.x, -14.0)
	h.offset_right = -24.0
	h.offset_left = -24.0 - h.get_combined_minimum_size().x
	h.offset_top = -14.0


# --- Bricks of the pages ---------------------------------------------------------------------

## Row of toggled tiles: sections or filters. spec: [key, icon, name, sentence].
func tiles(parent: Node, specs: Array, now: String, pick: Callable) -> HFlowContainer:
	var f := flow(parent, UITheme.SP_4)
	for s: Array in specs:
		f.add_child(CommandTile.make(s[1], s[2], pick.bind(s[0]), s[3]).sized(44.0).toggled_on(s[0] == now))
	return f


## Tiles that follow the last line of a list, set apart from it.
static func foot_tiles(parent: Node) -> HBoxContainer:
	var gap := Control.new()
	gap.custom_minimum_size.y = UITheme.SP_4
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)
	return row(parent, UITheme.SP_4)


## A row between two thin lines, tinted when chosen; cb: what a click does.
static func entry(parent: Node, tip: String, chosen := false, cb := Callable()) -> HBoxContainer:
	var b := BookRow.new()
	b.chosen = chosen
	b.tooltip_text = tip
	if cb.is_valid():
		b.pressed.connect(cb)
	else:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.still = true
	parent.add_child(b)
	return b.line


## Name in bold, a second line under it; takes the width left.
static func words(parent: Node, name: String, under := "", col: Variant = null) -> VBoxContainer:
	var v := column(parent, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	for t: Array in [[name, "StrongLabel", col], [under, "SmallLabel", null]]:
		if t[0] != "":
			var l := line(v, t[0], t[1], t[2])
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return v
