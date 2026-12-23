class_name RuleHints
extends RefCounted
## Rule terms on hover and click: tooltips built from the game aid (RulesData), dotted
## [hint] links in rich text that open the rules window, stat icons, and the rich-text
## builder that wires those links (rich).

## Terms explained on hover: key -> [index entry, rules section].
## The texts come from the game aid (rules_data.gd): the aid's tooltips,
## then the « [b]Terme[/b] : … » lines of its tables.
const HINTS := {
	"turn": ["Début de tour", "Déroulé du tour"],
	"r": ["Richesses (R)", "Déroulé du tour"],
	"pr": ["Victoire au Prestige", "Prestige"],
	"cap": ["Victoire militaire", "Provinces et conquête"],
	"acts": ["Actions d'Autorité", "Actions d'Autorité"],
	"activ": ["Activation de héros", "Héros"],
	"dis": ["Cohésion", "Bataille"],
	"att": ["Attaque", "Troupes"],
	"def": ["Défense", "Troupes"],
	"comb": ["Combativité", "Héros"],
	"pv": ["Points de Vie", "Héros"],
	"bonus": ["Bonus de quête", "Quêtes"],
	"palier": ["Palier d'Influence", "Influence"],
	"move": ["Déplacer", "Actions d'Autorité"],
	"battle": ["Bataille", "Bataille"],
	"supply": ["Ravitailler", "Actions d'Autorité"],
	"recruit": ["Recruter", "Actions d'Autorité"],
	"routiers": ["Routiers", "Événements"],
}
const UNIT_TIP := {"arch": "Compagnie-libre d'Archers", "curie": "Dhuirs de la Curie", "rout": "Routiers"}

## Rule words linked in free text (toasts, short messages): word -> HINTS key; unit names are added.
const TERM_WORDS := {
	"Prestige": "pr", "bataille": "battle", "Bataille": "battle", "désorganisée": "dis", "désorganisées": "dis", "Cohésion": "dis", "cohésion": "dis",
	"Désorganisée": "dis", "Désorganisées": "dis", "Combativité": "comb", "PV": "pv", "palier": "palier",
	"Action d'Autorité": "acts", "Actions d'Autorité": "acts", "Richesses": "r", "Ravitailler": "supply",
}

## Tooltip-only notes that are not rule terms: key of a [url=tip:key] -> text.
const TIP_NOTES := {"moves": "Déplacements faits ce tour, sur 2"}

## Readings of the prototype, where the aid does not decide (keep in line with the code).
const PROTO := {"t": "Dans ce prototype", "sub": "lectures retenues", "body": "• [b]Victoire militaire[/b] : 7 capitales sur 12 (data.gd, CAPITAL_MAJORITY) ; l'aide ne chiffre pas ce seuil.\n• [b]Jet de bataille hors table[/b] : un résultat inférieur à 2 compte comme 2 ; supérieur à 10, comme 10.\n• [b]Héros à 0 PV[/b] : il rentre à sa capitale avec ses PV remis au maximum.\n• [b]Activation de héros[/b] : 1 par tour, +1 contre une Action d'Autorité. Pas d'étape « Activer » : la première action d'un héros l'active automatiquement.\n• [b]Actions de héros[/b] : chaque héros fait chaque action (Influence, duel, quête, Éther) au plus 1 fois par tour, jamais 2 fois dans la même activation ; seuls les déplacements se répètent. L'Influence « 1 fois par tour » se compte par héros : deux héros peuvent chacun gagner un palier. Le Défi du Champion compte comme son duel du tour.\n• Les maisons sans joueur humain sont jouées par l'ordinateur (en solo, les quatre autres ; en ligne, celles que personne n'a prises)."}

## Rules menu themes, in display order; a section not listed here goes to the last one.
const RULE_GROUPS := [
	["La partie", ["Mise en place", "Déroulé du tour", "Prestige", "Événements"]],
	["Armées et territoire", ["Actions d'Autorité", "Troupes", "Bataille", "Provinces et conquête"]],
	["Héros", ["Héros", "Quêtes"]],
	["Politique", ["Influence", "Maisons neutres", "Diplomatie"]],
	["Références", ["Lexique", "Choix de cette version", "Dans ce prototype"]],
]


## Icon of each rules section (exact title), and of the subtitles that name an action.
const RULE_ICONS := {
	"Déroulé du tour": "hourglass", "Actions d'Autorité": "orders", "Bataille": "attack",
	"Provinces et conquête": "map", "Troupes": "recruit", "Héros": "heroes", "Quêtes": "quest",
	"Influence": "influence", "Maisons neutres": "crown", "Prestige": "prestige",
	"Événements": "ether", "Diplomatie": "chat", "Mise en place": "play", "Lexique": "journal",
	"Choix de cette version": "info", "Dans ce prototype": "game",
	"Début de tour": "hourglass", "Revenus": "coin", "Fin de tour": "end_turn",
	"Recruter": "recruit", "Déplacer": "move", "Ravitailler": "supply", "Duel": "duel",
}

## The main screen.
var main: Main

var terms := {}   # term -> [description, section] (index built on demand)


func _init(m: Main) -> void:
	main = m


## Rich text of one or more lines (colours in BBCode, [hint] on hover), height adjusted.
func rich(t: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel scrolls the panel
	r.text = t
	r.theme_type_variation = "NoteRich"
	r.meta_underlined = false
	r.meta_clicked.connect(on_rule_meta)
	wire_tips(r)
	return r


## Tooltip-only words ([url=tip:key], no underline): the label shows their tooltip while the mouse is over one.
func wire_tips(r: RichTextLabel) -> void:
	r.meta_hover_started.connect(func(m: Variant) -> void:
		if str(m).begins_with("tip:"):
			if not r.has_meta("tip0"):
				r.set_meta("tip0", r.tooltip_text)
			r.tooltip_text = tip_text(str(m).substr(4)))
	r.meta_hover_ended.connect(func(_m: Variant) -> void:
		if r.has_meta("tip0"):
			r.tooltip_text = r.get_meta("tip0")
			r.remove_meta("tip0"))


## Tooltip of a tip: link: a rule term, or one of TIP_NOTES.
func tip_text(key: String) -> String:
	return TIP_NOTES.get(key, tip(key).get_slice("\n\nClic", 0))


## Rules sections of the game aid plus PROTO, in RULE_GROUPS order.
func rule_sections() -> Array:
	var all: Array = RulesData.SECTIONS + [PROTO]
	var out := []
	for g: Variant in RULE_GROUPS:
		for t: Variant in g[1]:
			out.append_array(all.filter(func(s: Variant) -> bool: return s.t == t))
	out.append_array(all.filter(func(s: Variant) -> bool: return not out.has(s)))
	return out


## Theme of a rules section (RULE_GROUPS).
func rule_group(title: String) -> String:
	for g: Variant in RULE_GROUPS:
		if title in g[1]:
			return g[0]
	return RULE_GROUPS[-1][0]


## Term -> [description, section], from the aid's bold table lines and its tooltips (built once).
func term_index() -> Dictionary:
	if not terms.is_empty():
		return terms
	var bb := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	var line_re := RegEx.create_from_string("^(?:• )?\\[b\\]([^\\[]+)\\[/b\\] : (.+)$")
	for s: Variant in rule_sections():
		for line: Variant in s.body.split("\n"):
			var m := line_re.search(line)
			if m and not terms.has(m.get_string(1)):
				terms[m.get_string(1)] = [bb.sub(m.get_string(2), "", true), s.t]
	for k: Variant in RulesData.TIPS:
		terms[k] = [RulesData.TIPS[k], terms.get(k, ["", ""])[1]]
	return terms


## Tooltip of a term: key of HINTS, unit name or term from the aid.
func tip(key: String) -> String:
	var idx := term_index()
	var term_name := key
	var sec := ""
	if HINTS.has(key):
		term_name = HINTS[key][0]
		sec = HINTS[key][1]
	elif GameData.UNITS.has(key):
		term_name = UNIT_TIP.get(key, GameData.UNITS[key].n)
		sec = "Troupes"
	var e: Array = idx.get(term_name, ["", ""])
	if e[0] == "":
		return ""
	if sec == "":
		sec = e[1]
	var title: String = term_name.replace("R = ", "")
	var txt: String = e[0]
	if key == "cap":
		txt += " Ce prototype : %d capitales sur 12." % GameData.CAPITAL_MAJORITY
	if GameData.UNITS.has(key):
		var ut: Dictionary = GameData.UNITS[key]
		title = "%s · Attaque %d · Défense %d%s" % [ut.n, ut.a, ut.d, (" · %d R" % ut.c) if ut.c > 0 else ""]
	return "%s\n%s%s" % [title, txt, ("\n\nClic : règle « %s »" % sec) if sec != "" else ""]


## The term as the rule writes it (to find its passage): « Richesses (R) »…
func tip_name(key: String) -> String:
	if HINTS.has(key):
		return HINTS[key][0]
	if GameData.UNITS.has(key):
		return UNIT_TIP.get(key, GameData.UNITS[key].n)
	return key


## Rules section a term's click opens ("": none).
func tip_section(key: String) -> String:
	if HINTS.has(key):
		return HINTS[key][1]
	if GameData.UNITS.has(key):
		return "Troupes"
	return term_index().get(key, ["", ""])[1]


## Term underlined with dots in rich text: only when a click opens its rule (the [hint] tag
## draws the dots, so a tooltip-only term stays plain).
func bbh(text: String, key: String) -> String:
	var t := tip(key).replace("\"", "'").replace("]", ")").replace("[", "(")
	if t == "":
		return text
	if tip_section(key) == "":
		return tipped(text, key)
	return "[url=regle:%s][hint=\"%s\"]%s[/hint][/url]" % [key, t + " — Clic : la règle", text]


## Free text with its rule words as links (bbh), the first time each one appears;
## text inside [url], [hint], [img] and [i] (lore) tags is left alone, and so are amounts ("+3\u00a0Prestige" after Icons.rich).
func link_terms(bb: String) -> String:
	if _term_re == null:
		var words := TERM_WORDS.duplicate()
		for t: String in GameData.UNITS:
			words[GameData.UNITS[t].n] = t
		_term_keys = words
		var alts: Array = words.keys()
		alts.sort_custom(func(a: Variant, b: Variant) -> bool: return a.length() > b.length())
		_term_re = RegEx.create_from_string("(?<![\\p{L}\\x{00A0}])(%s)(?![\\p{L}])" % "|".join(PackedStringArray(alts.map(func(w: Variant) -> Variant: return _re_escape(w)))))
	var tag := RegEx.create_from_string("\\[[^\\]]*\\]")
	var out := ""
	var depth := 0
	var at := 0
	var done := {}
	for m in tag.search_all(bb):
		var chunk := bb.substr(at, m.get_start() - at)
		out += _link_chunk(chunk, done) if depth == 0 else chunk
		var t := m.get_string()
		if t.begins_with("[url") or t.begins_with("[hint") or t.begins_with("[img") or t == "[i]":
			depth += 1
		elif t in ["[/url]", "[/hint]", "[/img]", "[/i]"]:
			depth = maxi(depth - 1, 0)
		out += t
		at = m.get_end()
	return out + (_link_chunk(bb.substr(at), done) if depth == 0 else bb.substr(at))


var _term_re: RegEx
var _term_keys := {}


func _link_chunk(chunk: String, done: Dictionary) -> String:
	var out := ""
	var at := 0
	for m in _term_re.search_all(chunk):
		var key: String = _term_keys[m.get_string(1)]
		if done.has(key):
			continue
		done[key] = true
		out += chunk.substr(at, m.get_start() - at) + bbh(m.get_string(1), key)
		at = m.get_end()
	return out + chunk.substr(at)


static func _re_escape(w: String) -> String:
	var out := ""
	for ch in w:
		out += ("\\" + ch) if ch in ".^$*+?()[]{}|\\" else ch
	return out


## Text with a tooltip only, no underline (needs a label wired with wire_tips).
func tipped(text: String, key: String) -> String:
	return "[url=tip:%s]%s[/url]" % [key, text] if tip_text(key) != "" else text


## Click on an underlined term of a rich text (bbh): the rule section; hero:<id>: his sheet.
func on_rule_meta(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("hero:"):
		main.show_hero(int(m.substr(5)))
		return
	if m.begins_with("regle:"):
		var sec := tip_section(m.substr(6))
		if sec != "":
			main.rules_win.open(sec, tip_name(m.substr(6)))
