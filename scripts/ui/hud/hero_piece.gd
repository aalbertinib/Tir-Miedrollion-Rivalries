class_name HeroPiece
extends KitButton
## The large figure of the chosen hero on their base. A click centres the camera on them. Phone: a
## finger drags them to a lit province, which aims the journey there.

var main: Main
var _tex: Texture2D
var _dye := Color.WHITE
var _active := false
var _from := Vector2.INF   # finger down, and whether it carries the hero
var _carried := false
var _lifted := Vector2.INF

const PULL := 16.0


func _init(m: Main) -> void:
	super()
	main = m
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func() -> void: main.map.recentre(main.game.hero(main.sel_hero).get("prov", -1)))


func show_hero(h: Dictionary) -> void:
	var g := main.game
	_tex = Look.hero_tex(h)
	_dye = Look.col(h.fac)
	_active = g.active_hero == h.id and g.hap > 0
	say(h.name, tr("%s, à %s.\nClic : centrer la carte.") % [tr(GameData.HERO_TYPES[h.type].n), g.provinces[h.prov].name])
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if not main.hud.phone:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_from = ev.global_position
			_carried = false
		else:
			_from = Vector2.INF
			if _carried:
				_drop(ev.global_position)
	elif ev is InputEventMouseMotion and _from != Vector2.INF:
		if not _carried and ev.global_position.distance_to(_from) > PULL:
			_carried = true
			notification(NOTIFICATION_SCROLL_BEGIN)   # no longer a press
		if _carried:
			_over(ev.global_position)


## The province under the finger, -1 when the hero cannot go there.
func _under(at: Vector2) -> int:
	return main.map._pick(main.map.get_global_transform().affine_inverse() * at)


func _over(at: Vector2) -> void:
	main.hud.stage.carry(at)
	main.map.show_way(_under(at))


func _drop(at: Vector2) -> void:
	var id := _under(at)
	var hid := main.sel_hero
	_carried = false
	main.hud.stage.carry(Vector2.INF)
	main.map.show_way(-1)
	main.refresh()
	if id < 0 or id == main.game.hero(hid).get("prov", -1):
		return
	if main.map.reach.has(id):
		main.orders.on_province(id)
	else:
		var why := main.game.hero_move_reason(main.acting_house, hid, id)
		main.sfx.play("error")
		main.snack(why if why != "" else tr("%s est hors de portée.") % main.game.provinces[id].name, "warn")


## The figure drawn there instead of on its base (Vector2.INF: back on it).
func lift(at: Vector2) -> void:
	_lifted = at
	queue_redraw()


func _paint(_off: Vector2) -> void:
	var k := main.hud.stage_k()
	var feet := Vector2(size.x / 2.0, size.y - HeroStage.BASE * 0.5 * k)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, HeroStage.BASE * 1.42 * k, Color(UITheme.GOLD, 0.2), true, -1.0, true)
	draw_arc(Vector2.ZERO, HeroStage.BASE * 1.42 * k, 0, TAU, 96, UITheme.ETHER if _active else UITheme.GOLD_HI, 5.0, true)
	draw_set_transform(Vector2.ZERO)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MapTokens.base(self, feet, HeroStage.BASE * k, _dye)
	MapTokens.figure(self, _tex, feet if _lifted == Vector2.INF else _lifted + Vector2(0, -26), HeroStage.FIGURE * k)   # above the fingertip
