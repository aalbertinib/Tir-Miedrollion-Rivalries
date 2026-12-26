class_name Widgets
extends RefCounted
## Small stateless interface bricks, shared by all windows: labels
## with theme variation, buttons with a refusal reason, lore in italics.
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
	l.text = Platform.words(t)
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


static func btn(t: String, cb: Callable, reason := "", tip := "", variation := "") -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = reason != ""
	b.tooltip_text = reason if reason != "" else tip
	if reason != "":
		b.set_meta("reason", reason)
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(cb)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # keeps its own height beside a tall neighbour
	return b


## Any button out of reach, with its reason shown in its bubble ("": nothing changes).
static func refuse(b: BaseButton, reason: String) -> void:
	if reason != "":
		b.disabled = true
		b.set_meta("reason", reason)
