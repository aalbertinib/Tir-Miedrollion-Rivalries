class_name OutcomeDice
extends Control
## The ten faces of the battle die, each with the sign of what it brings, then how many
## faces in ten make each outcome.

const FACE := 44.0
const GAP := 6.0
const KINDS := {
	"lose": {"icon": "close", "word": "repli", "col": UITheme.DANGER},
	"draw": {"icon": "minus", "word": "statu quo", "col": UITheme.GOLD_HI},
	"win": {"icon": "check", "word": "victoire", "col": UITheme.SUCCESS}}

var _odds := {}


func show_odds(od: Dictionary) -> void:
	_odds = od
	custom_minimum_size = Vector2(10 * FACE + 9 * GAP, FACE + 34.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	queue_redraw()


func _draw() -> void:
	var x := 0.0
	var words: Array[Dictionary] = []   # {t, col, w, x}
	for k: String in KINDS:
		var spec: Dictionary = KINDS[k]
		var col: Color = spec.col
		var from := x
		for face: int in _odds.get("rolls", {}).get(k, []):
			var r := Rect2(x, 0, FACE, FACE)
			draw_style_box(UITheme.box(UITheme.CARD, 6, Vector4.ZERO, col, 2), r)
			Paint.text(self, r.position + Vector2(0, 1), str(face), UITheme.title_font, UITheme.FS_VALUE, UITheme.TEXT, FACE, HORIZONTAL_ALIGNMENT_CENTER)
			Paint.icon(self, r.position + Vector2(FACE / 2.0, FACE - 9.0), spec.icon, 13, col)
			x += FACE + GAP
		var n: int = _odds.get(k, 0)
		if n > 0:
			var t := "%d %% %s" % [n * 10, spec.word]
			var w := Paint.width(t, UITheme.sans_bold, UITheme.FS_NOTE)
			words.append({"t": t, "col": col, "w": w, "x": clampf((from + x - GAP - w) / 2.0, 0.0, size.x - w)})
	for i in range(1, words.size()):   # each under its faces, pushed aside rather than one on the other
		words[i].x = maxf(words[i].x, words[i - 1].x + words[i - 1].w + 16.0)
	var most := size.x
	for i in range(words.size() - 1, -1, -1):
		words[i].x = minf(words[i].x, most - words[i].w)
		most = words[i].x - 16.0
		Paint.text(self, Vector2(words[i].x, FACE + 6.0), words[i].t, UITheme.sans_bold, UITheme.FS_NOTE, words[i].col)
