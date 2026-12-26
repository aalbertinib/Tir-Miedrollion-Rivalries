class_name RulesPage
extends BookPage
## Rules (game aid, RulesData text): sections with search on the left page, the text on the
## right one. Opened on a section, or on the passage that defines a term.

## Passage of terms the rules never define on a line of their own: term -> text of its line.
const FOCUS_LINES := {
	"Victoire au Prestige": "exploit · points", "Actions d'Autorité": "recruter", "Attaque": "att · déf",
	"Défense": "att · déf", "Points de Vie": "comb. · pv",
}
const SPACER := "[font_size=6] [/font_size]"   # small gap line above a subtitle

var section_btns: Array[Button] = []   # [All the rules] + one per section
var search: LineEdit
var view: RichTextLabel
var selected := -1             # -1: all the sections
var focus_term := ""           # term targeted by the last click on a rule ("": none)
var focus_hot := false         # its passage still pulses
var focus_line := ""           # text of the highlighted passage ("": none found)
var _found: Label
var _nav: HBoxContainer
var _from := []                # [section, term] shown before a link was followed
var _focus_gen := 0            # number of the last highlighted passage (a stale timer does nothing)
var _tag := RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]|\\[[^\\]]*\\]")   # a tag, or a whole picture with its path


func _init(m: Main) -> void:
	super(m, "rules")


## Opens the rules on a section (its title), or on the line that defines focus.
func open(section := "", focus := "") -> void:
	var was := [selected, focus_term] if is_open() else []
	focus_term = focus
	focus_line = ""
	focus_hot = focus != ""
	_focus_gen += 1
	if focus != "":
		_cool.call_deferred(_focus_gen)
		var where: String = main.hints.term_index().get(focus, ["", ""])[1]
		if where != "":   # the term has its « [b]term[/b] : … » line: go to that section
			section = where
	selected = main.hints.rule_sections().find_custom(func(s: Dictionary) -> bool: return s.t == section)
	_from = was
	if is_open():
		search.text = ""
		fill()
	elif main.windows.current() is BookPage or main.windows.is_open("pause"):
		main.windows.open("rules")
	else:
		main.windows.open_over("rules")


## The glow of the targeted passage fades, its mark stays.
func _cool(gen: int) -> void:
	await main.get_tree().create_timer(3.0).timeout
	if gen == _focus_gen and focus_hot:
		focus_hot = false
		if is_open():
			fill()


func closed() -> void:
	focus_term = ""
	focus_hot = false
	_from = []


func build() -> void:
	super()
	heading("Règles")
	left.size_flags_stretch_ratio = 0.6 if phone() else 1.0
	search = LineEdit.new()
	search.placeholder_text = "Rechercher : ravitailler, palier…"
	search.tooltip_text = "Rechercher dans les règles\nLe nombre de résultats s'affiche à côté de chaque section."
	search.clear_button_enabled = true
	search.right_icon = Icons.tex("search", 22, UITheme.INK_SOFT)
	search.text_changed.connect(func(_t: String) -> void: go(-1, false))
	left.add_child(search)
	_found = line(left, "", "SmallLabel")
	var list := scroll(left, 0)
	var secs := main.hints.rule_sections()
	section_btns = []
	var group := ""
	for i in range(-1, secs.size()):
		if i >= 0 and main.hints.rule_group(secs[i].t) != group:
			group = main.hints.rule_group(secs[i].t)
			var g := line(list, group, "SectionLabel")
			g.custom_minimum_size.y = 34.0
			g.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var name: String = "Toutes les règles" if i < 0 else secs[i].t
		var b := Widgets.btn(name, go.bind(i), "", "Affiche toutes les sections à la suite." if i < 0 else "%s\n%s" % [name, secs[i].sub], "RowButton")
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = Icons.tex(main.hints.RULE_ICONS.get(name, "rules"), 22, Color.WHITE)
		list.add_child(b)
		section_btns.append(b)
	view = RichTextLabel.new()
	view.theme_type_variation = "NoteRich"
	view.add_theme_color_override("default_color", UITheme.INK)
	view.bbcode_enabled = true
	view.selection_enabled = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.add_theme_constant_override("line_separation", 3)
	view.add_theme_constant_override("paragraph_separation", 6)
	view.meta_clicked.connect(_on_link)
	right.add_child(view)
	_nav = acts
	_nav.add_child(CommandTile.make("prev", "Précédent", func() -> void: go(selected - 1), "Section précédente."))
	_nav.add_child(CommandTile.make("next", "Suivant", func() -> void: go(selected + 1), "Section suivante."))
	_nav.add_child(CommandTile.make("undo", "Retour", _back, "Revient à la page d'avant."))


## Shows section i (-1: all, or those found); the search stays. leafing: a page goes over.
func go(i: int, leafing := true) -> void:
	i = clampi(i, -1, main.hints.rule_sections().size() - 1)
	if leafing and i != selected:
		turn_section(i > selected)
	selected = i
	focus_term = ""
	fill()


func _back() -> void:
	var b := _from
	_from = []
	selected = b[0]
	focus_term = b[1]
	fill()


func _on_link(m: Variant) -> void:
	if str(m).begins_with("sec:"):   # titles of the overview
		go(int(str(m).substr(4)))
	else:
		main.hints.on_rule_meta(m)


func fill() -> void:
	var q := _fold(search.text.strip_edges())
	var secs := main.hints.rule_sections()
	var parts: Array[String] = []
	var focus_par := -1
	var total := 0
	for i in secs.size():
		var s: Dictionary = secs[i]
		var n := _rule_hits(s, q)
		total += n
		var b := section_btns[i + 1]
		b.text = s.t + ("  (%d)" % n if n > 0 else "")
		b.modulate.a = 0.55 if q != "" and n == 0 else 1.0
		b.set_pressed_no_signal(i == selected)
		if (selected >= 0 and i != selected) or (selected < 0 and q != "" and n == 0):
			continue
		var raw := _mark(Icons.rich(s.body, 18, true), q).split("\n")
		var lines := Array(raw).map(_rule_line)
		for k in range(1, raw.size()):   # what a rule is for, right under its name
			if lines[k - 1].begins_with(SPACER) and raw[k] != "" and not raw[k].begins_with("•") and not raw[k].begins_with("[b]"):
				lines[k] = _essential(raw[k])
		for k in range(lines.size() - 1, -1, -1):   # no gap at the top or between two subtitles
			if lines[k].begins_with(SPACER) and (k == 0 or lines[k - 1].contains(SPACER)):
				lines[k] = lines[k].trim_prefix(SPACER + "\n")
		var body := "\n".join(lines)
		if i == selected and focus_term != "":
			var fl := _focus_rule(body)
			body = fl[0]
			focus_par = fl[1] + 2 if fl[1] >= 0 else -1   # + title and subtitle lines
			focus_line = fl[2]
		var name: String = s.t if selected >= 0 else "[url=sec:%d]%s[/url]" % [i, s.t]
		parts.append("%s [font_size=%d][b][i]%s[/i][/b][/font_size]\n[i][color=%s]%s[/color][/i]\n%s" % [
			Icons.img(main.hints.RULE_ICONS.get(s.t, "rules"), 28, UITheme.INK), UITheme.FS_H2, name, main.hex(UITheme.INK_SOFT), s.sub, body])
	section_btns[0].set_pressed_no_signal(selected < 0)
	_found.visible = q != "" or not phone()
	_found.text = "" if q == "" else ("%d résultat%s" % [total, "s" if total > 1 else ""] if total > 0 else "Aucun résultat")
	view.text = "\n\n".join(parts) if not parts.is_empty() else "Aucun résultat pour « %s »." % search.text.replace("[", "[lb]")
	(_nav.get_child(0) as CommandTile).refuse("" if selected > 0 else "C'est la première section.")
	(_nav.get_child(1) as CommandTile).refuse("" if selected < secs.size() - 1 else "C'est la dernière section.")
	(_nav.get_child(2) as CommandTile).visible = not _from.is_empty()
	view.scroll_to_line(0)
	if focus_par > 0:   # the targeted passage, a little below the top of the view
		(func() -> void:
			if is_instance_valid(view):
				view.scroll_to_paragraph(maxi(0, focus_par - 1))).call_deferred()


## Highlights q in the text of a rule, outside the BBCode tags.
func _mark(body: String, q: String) -> String:
	if q.length() < 2:
		return body
	var out := ""
	var last := 0
	for m in _tag.search_all(body):
		out += _mark_text(body.substr(last, m.get_start() - last), q) + m.get_string()
		last = m.get_end()
	return out + _mark_text(body.substr(last), q)


func _mark_text(t: String, q: String) -> String:
	var low := _fold(t)
	var out := ""
	var i := 0
	while true:
		var j := low.find(q, i)
		if j < 0:
			break
		out += t.substr(i, j - i) + "[bgcolor=%s]%s[/bgcolor]" % [main.hex(UITheme.GOLD), t.substr(j, q.length())]
		i = j + q.length()
	return out + t.substr(i)


## Lower case without accents, same length as t (the highlight reuses its indices).
static func _fold(t: String) -> String:
	var low := t.to_lower()
	var out := ""
	for c in low:
		var k := "àâäáãèéêëìíîïòóôöõùúûüçñÿ".find(c)
		out += "aaaaaeeeeiiiiooooouuuucny"[k] if k >= 0 else (" " if c == "\u00a0" else c)
	return out


## Number of times q appears in the text of a section (BBCode tags removed).
func _rule_hits(s: Dictionary, q: String) -> int:
	return _fold(_tag.sub(s.t + " " + s.sub + " " + s.body, "", true)).count(q) if q != "" else 0


## Formats a line of a rule (already passed through _mark): subtitles « [b]Name[/b] · detail »,
## bullets « • », sub-bullets « – », lines « [b]term[/b] : … ». The « [b]term » stays stuck
## together, _focus_rule looks for it afterwards.
func _rule_line(l: String) -> String:
	var gold := main.hex(UITheme.INK_GOLD)
	var m := RegEx.create_from_string("^\\[b\\]([^\\[]+)\\[/b\\](?: · (.*))?$").search(l)
	if m:
		var nm := m.get_string(1)
		var ic: String = Icons.img(main.hints.RULE_ICONS[nm], 22, UITheme.INK_GOLD) + " " if main.hints.RULE_ICONS.has(nm) else ""
		var det := "   [i][color=%s]%s[/color][/i]" % [main.hex(UITheme.INK_SOFT), m.get_string(2)] if m.get_string(2) != "" else ""
		return SPACER + "\n%s[font_size=%d][b]%s[/b][/font_size]%s" % [ic, UITheme.FS_VALUE, nm, det]
	if l.begins_with("• ") and l.contains("[color=#%s]" % UITheme.INK_DANGER.to_html(false)):   # a limit (Icons.LIMIT)
		return "%s  %s" % [Icons.img("lock", 16, UITheme.INK_DANGER), l.substr(2)]
	if l.begins_with("• "):
		return "[color=%s]•[/color]  %s" % [gold, l.substr(2)]
	if l.begins_with("    – "):
		return "        [color=%s]–[/color]  %s" % [gold, l.substr(6)]
	return l


## The band of BriefView, inside the text (still one paragraph: _focus_rule counts them).
func _essential(l: String) -> String:
	return "[table=2][cell bg=%s padding=2,0,3,0] [/cell][cell expand=1 bg=%s padding=10,6,10,6]%s[/cell][/table]" % [main.hex(UITheme.INK_GOLD), main.hex(UITheme.VELLUM_MARK), l]


## Rules opened from a term: its line (« • [b]term[/b] : … », otherwise the first one that
## cites it) on a tinted ground, marked ▶; it pulses first (focus_hot), then stays tinted.
## Returns [text, index of the line in the section (-1: not found), its bare text].
func _focus_rule(body: String) -> Array:
	var lines := body.split("\n")
	var bare: Array[String] = []
	for l in lines:
		bare.append(_tag.sub(l, "", true).to_lower().replace("\u00a0", " "))
	var want := focus_term.to_lower()
	var at := -1
	if FOCUS_LINES.has(focus_term):
		at = bare.find_custom(func(b: String) -> bool: return b.contains(FOCUS_LINES[focus_term]))
	if at < 0:
		for i in lines.size():
			if lines[i].to_lower().contains("[b]" + want):
				at = i
				break
	# otherwise the first line that cites the term, its definition, then its longest words
	var tries: Array[String] = [want]
	var desc: String = main.hints.term_index().get(focus_term, [""])[0]
	if desc.length() >= 12:
		tries.append(desc.left(28).to_lower())
	for w in want.replace("'", " ").replace("(", " ").replace(")", " ").split(" ", false):
		if w.length() >= 5:
			tries.append(w)
	for w in tries:
		if at >= 0:
			break
		at = bare.find_custom(func(b: String) -> bool: return b.contains(w))
	if at < 0:
		return [body, -1, ""]
	var l: String = lines[at]
	if focus_hot:
		l = "[pulse freq=1.4 color=#%s ease=-2.0]%s[/pulse]" % [UITheme.INK_GOLD.to_html(false) + "88", l]
	lines[at] = "[bgcolor=#%s][color=%s]▶[/color] %s[/bgcolor]" % [Color(UITheme.GOLD, 0.5 if focus_hot else 0.3).to_html(true), main.hex(UITheme.INK_GOLD), l]
	return ["\n".join(lines), at, _tag.sub(l, "", true)]
