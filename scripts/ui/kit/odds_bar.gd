class_name OddsBar
extends Control
## Chances of a battle on one bar: won, undecided, lost, each with its share.

const TALL := 26.0

var _parts: Array[Array] = []   # [share out of 10, colour, word]


func _init() -> void:
	custom_minimum_size = Vector2(0, TALL + 24.0)
	mouse_filter = Control.MOUSE_FILTER_PASS


func show_odds(od: Dictionary) -> void:
	var win: int = od.win
	var lose: int = od.lose
	_parts = [[win, UITheme.INK_SUCCESS, tr("Victoire")], [10 - win - lose, UITheme.INK_SOFT, tr("Statu quo")], [lose, UITheme.INK_DANGER, tr("Défaite")]]
	queue_redraw()


func _draw() -> void:
	var x := 0.0
	for p in _parts:
		var w: float = size.x * p[0] / 10.0
		if w <= 0.0:
			continue
		draw_rect(Rect2(x, 0, w - 1.0, TALL), p[1])
		Paint.text(self, Vector2(x, 2), "%d %%" % (p[0] * 10), UITheme.sans_bold, UITheme.FS_SMALL, UITheme.IVORY, w, HORIZONTAL_ALIGNMENT_CENTER)
		if w > Paint.width(p[2], UITheme.sans, UITheme.FS_SMALL):
			Paint.text(self, Vector2(x, TALL + 1.0), p[2], UITheme.sans, UITheme.FS_SMALL, UITheme.INK, w, HORIZONTAL_ALIGNMENT_CENTER)
		x += w
