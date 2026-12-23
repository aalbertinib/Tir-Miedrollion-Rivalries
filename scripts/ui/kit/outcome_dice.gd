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
			var at := clampf((from + x - GAP - w) / 2.0, 0.0 if k == "lose" else from, size.x - w)
			if n * (FACE + GAP) < w and k == "draw":
				t = "%d %%" % (n * 10)
			Paint.text(self, Vector2(at, FACE + 6.0), t, UITheme.sans_bold, UITheme.FS_NOTE, col)
