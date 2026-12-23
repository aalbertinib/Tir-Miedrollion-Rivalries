class_name FavourLadder
extends Control
## The favour of one neutral house: its cloth cut in ten tiers, a counter per house that
## courts it. The next tier within reach is a dashed ring.

const TIERS := 10

var house := ""
var tiers := {}          # player house -> tier
var me := ""
var next := 0            # tier within reach, 0: none
var fallen := false


func _draw() -> void:
	var step := size.y / TIERS
	var base := UITheme.VELLUM_MARK if fallen else Look.col(house).darkened(0.12)
	draw_rect(Rect2(Vector2.ZERO, size), base)
	for i in 6:   # folds of the cloth
		draw_rect(Rect2(size.x * i / 6.0, 0, size.x / 12.0, size.y), Color(0, 0, 0, 0.07))
	for i in range(1, TIERS):
		draw_line(Vector2(0, step * i), Vector2(size.x, step * i), Color(UITheme.IVORY, 0.45), 1.5)
	if fallen:
		return
	var at := {}   # tier -> houses there
	for pid: String in tiers:
		if tiers[pid] > 0:
			at.get_or_add(mini(tiers[pid], TIERS), []).append(pid)
	var r := minf(step * 0.44, 19.0)
	for t: int in at:
		var list: Array = at[t]
		var gap := minf(r * 2.0 + 2.0, (size.x - r * 2.0) / maxf(list.size() - 1, 1.0))
		var x := size.x / 2.0 - gap * (list.size() - 1) / 2.0
		for pid: String in list:
			Paint.house_disc(self, Vector2(x, size.y - step * (t - 0.5)), pid, r, UITheme.IVORY if pid == me else UITheme.INK)
			x += gap
	if next > 0:
		var c := Vector2(size.x / 2.0, size.y - step * (next - 0.5))
		for i in 12:
			draw_arc(c, r, TAU * i / 12.0, TAU * (i + 0.55) / 12.0, 4, UITheme.IVORY, 2.5, true)
