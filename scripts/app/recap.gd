class_name Recap
extends RefCounted
## What the other houses did since the end of the player's turn, read from the journal.

## Kinds told one by one (the others are only counted).
const TOLD := ["battle", "conquest", "duel", "influence", "quest", "event", "end", "mj"]
const SKIPPED := ["turn", "income", ""]
const NOUN := {"battle": "bataille", "conquest": "conquête", "duel": "duel", "move": "marche",
	"recruit": "recrue", "influence": "Influence", "hero": "voyage de héros", "quest": "quête",
	"supply": "ravitaillement", "ether": "Éther", "event": "événement", "mj": "intervention du maître du jeu", "end": "fin"}
const INVARIABLE := ["influence", "hero", "ether", "mj"]
const MOST := 80

## The main screen.
var main: Main
var since: Variant = null     # newest journal entry at the end of my turn
var entries: Array = []


func _init(m: Main) -> void:
	main = m


func clear() -> void:
	entries = []
	since = null


## My turn ends: what follows in the journal will be told.
func mark() -> void:
	entries = []
	since = main.game.logs[0].duplicate() if not main.game.logs.is_empty() else null


## My turn starts: keeps what the others did. True if there is something to tell.
func build() -> bool:
	entries = []
	for l: Dictionary in main.game.logs:
		if l == since:
			break
		if not l.k in SKIPPED and l.f != main.acting_house:
			entries.push_front(l)
	since = null
	if entries.size() > MOST:
		entries = entries.slice(entries.size() - MOST)
	return not entries.is_empty()


## Province -> colour of the house that did something there.
func flash() -> Dictionary:
	var out := {}
	for l: Dictionary in entries:
		if l.p >= 0 and l.k in TOLD:
			out[l.p] = Look.col(l.f) if l.f != "" else UITheme.GOLD
	return out


func about_me(l: Dictionary) -> bool:
	return main.game.fname(main.acting_house) in str(l.m)


## Per house ("" last: events): {house, counts: String, lines: [[entry, times]…]}.
func houses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: String in main.game.order + [""]:
		var mine := entries.filter(func(l: Dictionary) -> bool: return l.f == f)
		if mine.is_empty():
			continue
		var n := {}
		var told := {}   # sentence without its figures in brackets -> [latest entry, times]
		for l: Dictionary in mine:
			n[l.k] = n.get(l.k, 0) + 1
			if l.k in TOLD or about_me(l):
				var key: String = l.m.get_slice(" (", 0)
				told[key] = [l, told[key][1] + 1 if told.has(key) else 1]
		var parts := n.keys().map(func(k: String) -> String: return "%d %s%s" % [n[k], NOUN.get(k, k), "s" if n[k] > 1 and not k in INVARIABLE else ""])
		out.append({"house": f, "counts": ", ".join(parts), "lines": told.values()})
	return out
