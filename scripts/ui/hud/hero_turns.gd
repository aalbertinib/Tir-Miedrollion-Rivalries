class_name HeroTurns
extends Control
## An arrow on each side of the chosen hero's region (phone: of their name), when several of yours stand in the same
## region: goes round those heroes only. On the phone a slide on the name does the same.

const GAP := 4.0

var main: Main
var before: Arrow
var after: Arrow


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	before = Arrow.new("prev")
	after = Arrow.new("next")
	before.pressed.connect(turn.bind(-1))
	after.pressed.connect(turn.bind(1))
	add_child(before)
	add_child(after)


## Your heroes in the region of the chosen one, in the order of the line of heroes.
func here() -> Array:
	var h := main.game.hero(main.sel_hero) if main.sel_kind == "hero" else {}
	if h.get("fac", "") != main.acting_house or not main.my_turn():
		return []
	return main.hud.bench.mine().filter(func(x: Dictionary) -> bool: return x.prov == h.prov)


## « 1/3 »; "" when the hero is alone there.
func count() -> String:
	var all := here()
	return "%d/%d" % [_rank(all) + 1, all.size()] if all.size() > 1 else ""


func turn(dir: int) -> void:
	var all := here()
	if all.size() > 1:
		main.show_hero(_other(all, dir).id)


func _rank(all: Array) -> int:
	return all.find_custom(func(x: Dictionary) -> bool: return x.id == main.sel_hero)


func _other(all: Array, dir: int) -> Dictionary:
	return all[posmod(_rank(all) + dir, all.size())]


func fill() -> void:
	var all := here()
	visible = all.size() > 1 and main.mode == "" and not main.hud.hand.recruiting and _line().visible
	if not visible:
		return
	for a: Arrow in [before, after]:
		var h := _other(all, -1 if a == before else 1)
		a.say(tr("Héros précédent") if a == before else tr("Héros suivant"), tr("%s : dans la même province.") % (h.name if h.name.contains(tr(GameData.HERO_TYPES[h.type].n)) else "%s (%s)" % [h.name, tr(GameData.HERO_TYPES[h.type].n)]))
	follow()


## What the arrows stand beside.
func _line() -> Control:
	return main.hud.peek if main.hud.phone else main.hud.stage.region


func follow() -> void:
	var r := _line().get_rect()
	var y := r.get_center().y - Arrow.SIDE / 2.0
	modulate.a = _line().modulate.a
	after.position = Vector2(r.end.x + GAP, y).round()
	before.position = Vector2(r.position.x - GAP - Arrow.SIDE, y).round()
	for a: Arrow in [before, after]:
		a.position.x = _clear_of_orders(a)


## Where the arrow stands across: beside the name, past the order of the ring that covers it.
func _clear_of_orders(a: Arrow) -> float:
	var x := a.position.x
	if main.hud.phone:
		return x
	for t: CommandTile in main.hud.ring.tokens:
		var box := Rect2(global_position + Vector2(x, a.position.y), a.size)
		var at := t.get_global_rect()
		if t.visible and at.intersects(box):
			x = (at.end.x + GAP if a == after else at.position.x - GAP - a.size.x) - global_position.x
	return x


func _process(_delta: float) -> void:
	if visible and main.game != null and main.map != null:
		follow()


class Arrow extends KitButton:
	const SIDE := 36.0

	var icon: String

	func _init(i: String) -> void:
		super()
		icon = i
		touch = 6.0
		size = Vector2(SIDE, SIDE)

	func _paint(off: Vector2) -> void:
		var c := size / 2.0 + off
		var on := _lift != 0.0 or has_focus(true)
		draw_circle(c, SIDE / 2.0, UITheme.GOLD if on else UITheme.BORDER, true, -1.0, true)
		draw_circle(c, SIDE / 2.0 - 1.5, UITheme.PLATE if not on else UITheme.CARD, true, -1.0, true)
		Paint.icon(self, c, icon, 22, UITheme.TEXT)
