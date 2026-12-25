class_name Brief
extends RefCounted
## A long text in blocks: what is said, and the figures it is made of. `plain()` gives the
## sentences; a drawn panel reads `kind` and `data` instead.

## Kinds of blocks and their data.
## line: {}.
## total: {label, value, rows: [{key, name, n, value, hero}]}.
## die: {gap}.
## odds: {key: win | draw | lose, share, of, faces}.
## amount: {label, value}.
## warn: {}.
## click: {}, what a click does.

var title := ""
var blocks: Array[Dictionary] = []   # {kind, said, data}


static func make(t := "") -> Brief:
	var b := Brief.new()
	b.title = t
	return b


func add(kind: String, said: String, data := {}) -> Brief:
	blocks.append({"kind": kind, "said": said, "data": data})
	return self


func line(said: String) -> Brief:
	return add("line", said)


func plain() -> String:
	var lines: Array[String] = []
	if title != "":
		lines.append(title)
	for b in blocks:
		lines.append(b.said)
	return "\n".join(lines)
