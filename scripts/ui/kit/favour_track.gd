class_name FavourTrack
extends Control
## The favour of one house on ten cells: yours filled with gold, a sign where a gain waits,
## the counter of each rival over its tier. Dashed: what a hero there can win now.

const TIERS := 10
const SIGNS := {3: "recruit", 5: "treaty", 10: "crown"}
const CURIE_SIGNS := {3: "move", 5: "recruit", 10: "treaty"}   # never integrated: no crown
const RIVAL := 11.0      # radius of a counter
const HEAD := 15.0       # centred cells: room kept above for the counters, and as much below
const TALLEST := 44.0

var house := ""
var me := ""
var tiers := {}          # player house -> tier
var next := 0            # tier within reach, 0: none
var cell := 26.0         # height of a cell
var low := false         # counters lie half over the cells: little height
var centred := false     # cells in the middle of the height, taller when there is room


func _get_minimum_size() -> Vector2:
	return Vector2(180, cell + HEAD * 2.0 if centred else _top() + cell)


func _tall() -> float:
	return clampf(size.y - HEAD * 2.0, cell, TALLEST) if centred else cell


func _top() -> float:
	if centred:
		return roundf((size.y - _tall()) / 2.0)
	return RIVAL + 1.0 if low else RIVAL * 2.0 + 4.0


func _draw() -> void:
	var gold := UITheme.COIN if UITheme.kit(self, "ground") == UITheme.VELLUM else UITheme.GOLD
	var step := size.x / TIERS
	var tall := _tall()
	var rival_y := _top() + RIVAL + 1.0 - HEAD if centred else RIVAL + 1.0
	var mine: int = tiers.get(me, 0)
	var signs: Dictionary = CURIE_SIGNS if house == "curie" else SIGNS
	for i in range(1, TIERS + 1):
		var r := Rect2(step * (i - 1) + 1.5, _top(), step - 3.0, tall)
		var gain := signs.has(i)
		draw_style_box(UITheme.box(gold if i <= mine else UITheme.kit(self, "field"), 4, Vector4.ZERO, UITheme.kit(self, "edge" if gain else "off_line"), 2 if gain else 1), r)
		if i > mine and i <= next:
			draw_style_box(UITheme.box(Color(gold, 0.35), 4), r.grow(-2.0))
			Paint.dashed_box(self, r.grow(-1.0), 4.0, UITheme.kit(self, "gold"))
		if gain:
			Paint.icon(self, r.get_center(), signs[i], int(minf(minf(tall, step) - 6.0, tall * 0.62 if centred else 24.0)), UITheme.COIN_INK if i <= mine else UITheme.kit(self, "muted"))
	var at := {}   # tier -> rivals there
	for pid: String in tiers:
		if pid != me and tiers[pid] > 0:
			at.get_or_add(mini(tiers[pid], TIERS), []).append(pid)
	for t: int in at:
		var list: Array = at[t]
		var gap := minf(RIVAL * 2.0 - 4.0, step / list.size() + 4.0)
		var x := clampf(step * (t - 0.5) - gap * (list.size() - 1) / 2.0, RIVAL, size.x - RIVAL - gap * (list.size() - 1))
		for pid: String in list:
			Paint.house_disc(self, Vector2(x, rival_y), pid, RIVAL, UITheme.kit(self, "edge"))
			x += gap
