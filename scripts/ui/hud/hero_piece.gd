class_name HeroPiece
extends KitButton
## The large figure of the chosen hero on their base. A click goes to the place itself.

var main: Main
var _tex: Texture2D
var _dye := Color.WHITE
var _active := false


func _init(m: Main) -> void:
	super()
	main = m
	focus_mode = Control.FOCUS_NONE
	pressed.connect(func() -> void: main.select_province(main.game.hero(main.sel_hero).prov, false))


func show_hero(h: Dictionary) -> void:
	var g := main.game
	_tex = Look.hero_tex(h)
	_dye = Look.col(h.fac)
	_active = g.active_hero == h.id and g.hap > 0
	say(h.name, "%s, à %s.\nClic : le lieu, ses compagnies et ses ordres." % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name])
	queue_redraw()


func _paint(_off: Vector2) -> void:
	var k := main.hud.reach()
	var feet := Vector2(size.x / 2.0, size.y - HeroStage.BASE * 0.5 * k)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, HeroStage.BASE * 1.42 * k, Color(UITheme.GOLD, 0.2), true, -1.0, true)
	draw_arc(Vector2.ZERO, HeroStage.BASE * 1.42 * k, 0, TAU, 96, UITheme.ETHER if _active else UITheme.GOLD_HI, 5.0, true)
	draw_set_transform(Vector2.ZERO)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MapTokens.base(self, feet, HeroStage.BASE * k, _dye)
	MapTokens.figure(self, _tex, feet, HeroStage.FIGURE * k)
