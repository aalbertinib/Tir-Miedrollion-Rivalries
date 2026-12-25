class_name HeroVeil
extends Control
## The map darkens away from your chosen hero. Apart from the stage: it stays when another hero
## takes the place, and glides to them.

const DARK := 0.5

var main: Main
var strength := 0.0       # 0 no veil, 1 full
var _prov := -1
var _hero := -1
var _at := Vector2.INF    # its middle on screen
var _late := Vector2.ZERO # still to glide to the hero
var _tex := GradientTexture2D.new()


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.34, 0.8])
	g.colors = PackedColorArray([Color(UITheme.BG, 0.0), Color(UITheme.BG, 0.0), Color(UITheme.BG, DARK)])
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 128
	_tex.height = 128


func _process(delta: float) -> void:
	if main.game == null or main.map == null:
		return
	var stage := main.hud.stage
	var on := stage.visible and stage.ghost == Vector2.INF   # carried: the lit provinces must show
	var step := delta / UITheme.T_SHEET if main.settings.anim else 1.0
	if on:
		var p: int = main.game.hero(stage.hero).prov
		if (stage.hero != _hero or p != _prov) and strength > 0.0 and _at != Vector2.INF:
			_late = _at - main.map.to_screen(main.game.provinces[p].pos)
		_hero = stage.hero
		_prov = p
	if _prov < 0:
		return
	var k := move_toward(strength, 1.0 if on else 0.0, step)
	_late = Vector2.ZERO if k == 0.0 or _late.length() < 1.0 else _late * maxf(0.0, 1.0 - step)
	var at := main.map.to_screen(main.game.provinces[_prov].pos) + _late
	if at == _at and k == strength:
		return
	_at = at
	strength = k
	queue_redraw()


func _draw() -> void:
	if _at == Vector2.INF:
		return
	var out := Vector2(maxf(maxf(-_at.x, _at.x - size.x), 0.0), maxf(maxf(-_at.y, _at.y - size.y), 0.0)).length()
	var f := strength * clampf(1.0 - out / 300.0, 0.0, 1.0)   # it goes with the hero when the map carries them away
	if f <= 0.0:
		return
	var r := maxf(size.x, size.y) * (0.75 if main.hud.phone else 1.1)
	var box := Rect2(_at - Vector2(r, r), Vector2(r, r) * 2.0)
	draw_texture_rect(_tex, box, false, Color(1, 1, 1, f))
	var dim := Color(UITheme.BG, DARK * f)   # the same dimming beyond the texture: no hard edge on screen
	draw_rect(Rect2(0, 0, size.x, maxf(box.position.y, 0.0)), dim)
	draw_rect(Rect2(0, box.end.y, size.x, maxf(size.y - box.end.y, 0.0)), dim)
	draw_rect(Rect2(0, box.position.y, maxf(box.position.x, 0.0), box.size.y), dim)
	draw_rect(Rect2(box.end.x, box.position.y, maxf(size.x - box.end.x, 0.0), box.size.y), dim)
