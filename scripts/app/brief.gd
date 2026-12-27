class_name Brief
extends RefCounted
## A long text in blocks, what matters first: what is said, and the figures it is made of.
## `BriefView` draws it, `plain()` gives its sentences.

## Kinds of blocks and their data.
## verdict: {key: win | draw | lose, big, under}, a result, first of all.
## key: {icon, big, under}, what to remember, first of all.
## total: {label, icon or house, value, rows: [{key, name, n, value, hero, tex}]}; two in a row lie side by side.
## die: {gap}, between two totals; what is said goes under them.
## odds: {key, word, share, of}: the parts of one bar.
## amount: {label, value: String, icon, house}.
## line, warn, note: {icon}. lore: {}. click: {}, what a click does.

## Sentences that limit or forbid: told apart at the end of a text.
const LIMIT := "^(?:Impossible|Une seule fois|Attention|Cette action|Une action scellée).*|.*ne s'annule(?:nt)? pas\\.$"
static var _limit_re: RegEx
static var _cut_re: RegEx

var title := ""
var blocks: Array[Dictionary] = []   # {kind, said, data}


static func make(t := "") -> Brief:
	var b := Brief.new()
	b.title = t
	return b


## The sentences of a text, one by one.
static func sentences(text: String) -> PackedStringArray:
	if _cut_re == null:
		_cut_re = RegEx.create_from_string(Lang.t("(?<=[.!?])\\s+(?=[A-ZÀ-ÖØ-Ý«0-9])"))
	return PackedStringArray(_cut_re.sub(text, "\n", true).split("\n", false))


## A text of several sentences as points, one a line, each with its dot.
static func points(text: String) -> Brief:
	var b := read("\n".join(sentences(text)))
	if b.blocks.size() > 1:
		for e: Dictionary in b.blocks:
			if e.kind == "line":
				e.data.icon = "dot"
	return b


## The blocks of a text written as sentences: one line each, mood lines and limits apart.
static func read(text: String, t := "") -> Brief:
	if _limit_re == null:
		_limit_re = RegEx.create_from_string(LIMIT)
	var out := Brief.make(t)
	for l in text.split("\n", false):
		if Widgets.lore(l) == "[i]%s[/i]" % l:
			out.add("lore", l)
			continue
		var warns: Array[String] = []
		var parts := l.split(". ")
		while parts.size() > 1 or (parts.size() == 1 and warns.is_empty()):
			var last := parts[-1]
			if _limit_re.search(last) == null:
				break
			warns.push_front(last)
			parts.remove_at(parts.size() - 1)
		if not parts.is_empty():
			var rest := ". ".join(parts)
			out.line(rest if warns.is_empty() else rest + ".")
		for i in warns.size():
			out.add("warn", warns[i] if i == warns.size() - 1 else warns[i] + ".")
	return out


func add(kind: String, said: String, data := {}) -> Brief:
	blocks.append({"kind": kind, "said": said, "data": data})
	return self


func line(said: String, icon := "") -> Brief:
	return add("line", said, {"icon": icon})


## What comes first: a result, or what to remember. Its words are told again by the blocks
## under it (said is then empty) or only here.
func lead(kind: String, big: String, under := "", data := {}, said := "") -> Brief:
	data.merge({"big": big, "under": under})
	return add(kind, said, data)


func plain() -> String:
	var lines: Array[String] = []
	if title != "":
		lines.append(title)
	for b in blocks:
		if b.said != "":
			lines.append(b.said)
	return "\n".join(lines)


## The bubble of control c.
func hang(c: Control) -> void:
	c.tooltip_text = plain()
	c.set_meta("brief", self)


## The brief hung on c, if its bubble still says the same.
static func of(c: Control) -> Brief:
	if not c.has_meta("brief"):
		return null
	var b: Brief = c.get_meta("brief")
	return b if b.plain() == c.tooltip_text else null
