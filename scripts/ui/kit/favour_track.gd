class_name FavourTrack
extends Control
## The favour of one house on ten cells: yours filled with gold, a sign where a gain waits,
## the counter of each rival over its tier. Dashed: what a hero there can win now.

const TIERS := 10
const SIGNS := {3: "recruit", 5: "treaty", 10: "crown"}
const CURIE_SIGNS := {3: "move", 5: "recruit", 10: "treaty"}   # never integrated: no crown
const RIVAL := 11.0      # radius of a counter

var house := ""
var me := ""
var tiers := {}          # player house -> tier
var next := 0            # tier within reach, 0: none
var cell := 26.0         # height of a cell
var low := false         # counters lie half over the cells: little height


func _get_minimum_size() -> Vector2:
	return Vector2(180, _top() + cell)


func _top() -> float:
	return RIVAL + 1.0 if low else RIVAL * 2.0 + 4.0


func _draw() -> void:
	var gold := UITheme.COIN if UITheme.kit(self, "ground") == UITheme.VELLUM else UITheme.GOLD
	var step := size.x / TIERS
	var mine: int = tiers.get(me, 0)
	var signs: Dictionary = CURIE_SIGNS if house == "curie" else SIGNS
	for i in range(1, TIERS + 1):
		var r := Rect2(step * (i - 1) + 1.5, _top(), step - 3.0, cell)
		var gain := signs.has(i)
		draw_style_box(UITheme.box(gold if i <= mine else UITheme.kit(self, "field"), 4, Vector4.ZERO, UITheme.kit(self, "edge" if gain else "off_line"), 2 if gain else 1), r)
		if i > mine and i <= next:
			draw_style_box(UITheme.box(Color(gold, 0.35), 4), r.grow(-2.0))
			Paint.dashed_box(self, r.grow(-1.0), 4.0, UITheme.kit(self, "gold"))
		if gain:
			Paint.icon(self, r.get_center(), signs[i], int(minf(cell, step) - 6.0), UITheme.COIN_INK if i <= mine else UITheme.kit(self, "muted"))
	var at := {}   # tier -> rivals there
	for pid: String in tiers:
		if pid != me and tiers[pid] > 0:
			at.get_or_add(mini(tiers[pid], TIERS), []).append(pid)
	for t: int in at:
		var list: Array = at[t]
		var gap := minf(RIVAL * 2.0 - 4.0, step / list.size() + 4.0)
		var x := clampf(step * (t - 0.5) - gap * (list.size() - 1) / 2.0, RIVAL, size.x - RIVAL - gap * (list.size() - 1))
		for pid: String in list:
			Paint.house_disc(self, Vector2(x, RIVAL + 1.0), pid, RIVAL, UITheme.kit(self, "edge"))
			x += gap
