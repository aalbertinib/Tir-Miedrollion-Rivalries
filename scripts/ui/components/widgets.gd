class_name Widgets
extends RefCounted
## Small stateless interface bricks, shared by all windows: labels
## with theme variation, cards, buttons with a refusal reason, wrapped tooltip text.
## The styles themselves come from UITheme (type variations).


static var _lore: Array = []


## Lore passages (quest texts, mood lines, quoted event text), longest first.
static func _lore_list() -> Array:
	if _lore.is_empty():
		for prov: Variant in GameData.QUESTS:
			for q: Variant in GameData.QUESTS[prov]:
				_lore.append(q[1])
		for k: Variant in Flavour.PHRASES:
			_lore.append_array(Flavour.PHRASES[k])
		var re := RegEx.create_from_string("«[^»]*»")
		for t: Variant in GameData.EVENTS:
			for m in re.search_all(GameData.EVENTS[t][1]):
				_lore.append(m.get_string())
		_lore.sort_custom(func(a: Variant, b: Variant) -> bool: return a.length() > b.length())
	return _lore


## BBCode text with its lore passages in italics.
static func lore(t: String) -> String:
	for p: Variant in _lore_list():
		if t.contains(p) and not t.contains("[i]" + p):
			t = t.replace(p, "[i]%s[/i]" % p)
	return t


## The colour if the condition holds, otherwise nothing (null: the theme colour), for the
## last argument of label().
static func color_if(condition: bool, col: Color) -> Variant:
	if condition:
		return col
	return null


## Label with theme variation (BodyLabel, MutedLabel, HeadingLabel…), optional colour.
static func label(t: String, variation := "BodyLabel", col: Variant = null) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if col != null:
		l.add_theme_color_override("font_color", col)
	return l


## No wrapping: an auto-wrapping Label collapses to 0 px
## wide in an HBox or a grid.
static func nowrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## Section title (sentence case).
static func section(parent: Node, t: String) -> void:
	parent.add_child(label(t, "SectionLabel"))


## A card (rounded frame) and its vertical content.
static func card(parent: Node, accent: Variant = null) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = "Slot"
	if accent != null:
		# same box as the « Card » variation, left border in the given colour
		var sb := UITheme.box(UITheme.CARD, UITheme.R_CARD, Vector4(14, 12, 14, 12), UITheme.BORDER, 1)
		sb.border_width_left = 4
		sb.border_color = accent
		pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	return v


static func btn(t: String, cb: Callable, reason := "", tip := "", variation := "") -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = reason != ""
	b.tooltip_text = reason if reason != "" else tip
	if reason != "":
		b.set_meta("reason", reason)   # also shown under the row by _why
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(cb)
	return b


## Any button out of reach, with its reason shown in its bubble ("": nothing changes).
static func refuse(b: BaseButton, why: String) -> void:
	if why != "":
		b.disabled = true
		b.set_meta("reason", why)


## Under a row of buttons: why the greyed-out buttons are so (one line per
## reason; the button name first when the reasons differ).
static func why(box: Node, buttons: Array) -> void:
	var by := {}   # reason -> short labels
	for b: Variant in buttons:
		if b is Button and b.disabled and b.has_meta("reason"):
			var r: String = b.get_meta("reason")
			if not by.has(r):
				by[r] = []
			by[r].append(b.text.split("  ·  ")[0].split(" · ")[0])
	for r: Variant in by:
		var who := "" if by.size() == 1 else ", ".join(by[r]) + " : "
		box.add_child(label("✕ " + who + r, "MutedLabel"))
