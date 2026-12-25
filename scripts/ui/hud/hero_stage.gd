class_name HeroStage
extends Control
## Your chosen hero, large, standing on their place of the map: figure, then name, hearts,
## Combativité and objects under it. The ring of orders and the company cards lie around.

const FIGURE := 176.0
const BASE := 76.0        # radius of the base
const PLATE_Y := 120.0    # plate's centre, below the place
const CARDS_Y := 152.0    # top of the company cards, below the place

var main: Main
var hero := -1            # hero shown, -1 none
var plate: PanelContainer
var figure: HeroPiece
var _row: HBoxContainer
var region: Label         # the province, on the front of the base
var _naming: Array[Control] = []   # name, pencil, field
var ghost := Vector2.INF  # phone: under the finger that carries the hero
var _at := Vector2.INF
var _k := 0.0             # scale the figure was laid out at
var _veil := GradientTexture2D.new()   # the map darkens away from the hero


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.34, 0.8])
	g.colors = PackedColorArray([Color(UITheme.BG, 0.0), Color(UITheme.BG, 0.0), Color(UITheme.BG, 0.5)])
	_veil.gradient = g
	_veil.fill = GradientTexture2D.FILL_RADIAL
	_veil.fill_from = Vector2(0.5, 0.5)
	_veil.fill_to = Vector2(1.0, 0.5)
	_veil.width = 128
	_veil.height = 128
	figure = HeroPiece.new(main)
	add_child(figure)
	plate = PanelContainer.new()
	_row = GameScreen.row(plate, UITheme.SP_3)
	add_child(plate)
	region = GameScreen.line(self, "", "StrongLabel")
	region.add_theme_stylebox_override("normal", UITheme.box(UITheme.PLATE, 6, Vector4(10, 0, 10, 0)))


## True while the hero is staged: yours, chosen, and no journey being aimed.
func shows() -> bool:
	var h := main.game.hero(main.sel_hero) if main.game else {}
	if main.hud.phone and main.hud.away():
		return false
	return main.sel_kind == "hero" and main.mode == "" and h.get("fac", "") == main.acting_house


func fill() -> void:
	var before := hero
	hero = main.sel_hero if shows() else -1
	visible = hero >= 0
	ghost = Vector2.INF
	if main.map:
		main.map.staged = hero if not main.hud.alone else -1
		main.map.lay_names()
	main.clear_children(_row)
	if not visible:
		return
	var g := main.game
	var h := g.hero(hero)
	figure.show_hero(h)
	if main.hud.phone:   # said on the line under them (PeekLine)
		plate.visible = false
		region.visible = false
	var pad := 10 if main.hud.small else 18   # small window: clear of the orders' names
	plate.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG, 20, Vector4(pad, 4, pad, 4), UITheme.GOLD, 1))
	_row.add_theme_constant_override("separation", 5 if main.hud.small else UITheme.SP_3)
	var nm := GameScreen.line(_row, HeroFigure.short_name(g, h), "HeadingLabel")
	nm.tooltip_text = "%s\n%s, à %s.\n%s." % [h.name, GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name, GameData.HERO_TYPES[h.type].tal]
	nm.mouse_filter = Control.MOUSE_FILTER_PASS
	if main.my_turn():
		_rename(nm, h)
	var nth := main.hud.turns.count()
	region.text = g.provinces[h.prov].name + ("  " + nth if nth != "" else "")
	_row.add_child(Mark.hearts(h.pv, g.max_pv(h), 18.0))
	var force := GameScreen.row(_row, 4)
	force.add_child(Mark.sign("helm", 20.0, main.hints.tip("comb")))
	GameScreen.line(force, str(g.comb(h)), "StrongLabel")
	for it: String in h.get("items", []):
		_row.add_child(Mark.sign(Icons.ITEMS[it], 20.0, "%s\n%s" % [GameData.ITEMS[it].n, GameData.ITEMS[it].d]))
	if hero != before and main.settings.anim:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UITheme.T_SHEET)
	_at = Vector2.INF
	_k = 0.0
	follow()


func _draw() -> void:
	var r := maxf(size.x, size.y) * (0.75 if main.hud.phone else 1.1)
	var out := _off_screen()
	var f := clampf(1.0 - out / 300.0, 0.0, 1.0)   # the veil goes with the hero when the map carries it away
	if f <= 0.0:
		return
	var box := Rect2(_at - Vector2(r, r), Vector2(r, r) * 2.0)
	if ghost != Vector2.INF:   # the lit provinces must show
		return
	draw_texture_rect(_veil, box, false, Color(1, 1, 1, f))
	var dim := Color(UITheme.BG, 0.5 * f)   # the same dimming beyond the texture: no hard edge on screen
	draw_rect(Rect2(0, 0, size.x, maxf(box.position.y, 0.0)), dim)
	draw_rect(Rect2(0, box.end.y, size.x, maxf(size.y - box.end.y, 0.0)), dim)
	draw_rect(Rect2(0, box.position.y, maxf(box.position.x, 0.0), box.size.y), dim)
	draw_rect(Rect2(box.end.x, box.position.y, maxf(size.x - box.end.x, 0.0), box.size.y), dim)


func carry(at: Vector2) -> void:
	ghost = at
	queue_redraw()
	figure.lift(at - figure.global_position if at != Vector2.INF else Vector2.INF)


## How far the hero's spot lies outside the window, px.
func _off_screen() -> float:
	var d := Vector2(maxf(maxf(-_at.x, _at.x - size.x), 0.0), maxf(maxf(-_at.y, _at.y - size.y), 0.0))
	return d.length()


func _process(_delta: float) -> void:
	if visible and main.game != null and main.map != null:
		follow()


## Stays on the hero's spot of the map: leaves the screen with it.
func follow() -> void:
	var c := main.hud.spot()
	var k := main.hud.stage_k()
	if c == _at and k == _k:
		return
	_at = c
	_k = k
	queue_redraw()
	figure.queue_redraw()
	figure.size = Vector2(FIGURE * 0.8, FIGURE + 10.0) * k
	figure.position = (c + Vector2(-FIGURE * 0.4, -BASE - 32.0 - 4.0) * k).round()
	plate.size = plate.get_combined_minimum_size()
	plate.position = (c + Vector2(-plate.size.x / 2.0, PLATE_Y * main.hud.reach() - plate.size.y / 2.0)).round()
	region.size = region.get_combined_minimum_size()
	region.position = (Vector2(c.x - region.size.x / 2.0, plate.position.y - region.size.y - 6.0)).round()


## Pencil that turns the name into a field.
func _rename(nm: Label, h: Dictionary) -> void:
	var ed := LineEdit.new()
	ed.text = h.name
	ed.max_length = Game.HERO_NAME_MAX
	ed.select_all_on_focus = true
	ed.custom_minimum_size.x = 220.0
	ed.visible = false
	_row.add_child(ed)
	var pen := Button.new()
	pen.theme_type_variation = "BareButton"
	pen.icon = Icons.tex("feather", 18, Color.WHITE)
	pen.custom_minimum_size = Vector2(28, UITheme.HIT)
	pen.tooltip_text = "Renommer\nChange le nom de ce héros."
	_row.add_child(pen)
	_naming.assign([nm, pen, ed])
	pen.pressed.connect(func() -> void:
		_show_field(true)
		ed.grab_focus())
	ed.text_submitted.connect(func(t: String) -> void:
		if t.strip_edges() != h.name:
			main.act("rename_hero", [h.id, t])
		main.refresh.call_deferred())
	ed.focus_exited.connect(_show_field.bind(false))


func _show_field(on: bool) -> void:
	if _naming.all(func(c: Variant) -> bool: return is_instance_valid(c)):
		_naming[0].visible = not on
		_naming[1].visible = not on
		_naming[2].visible = on
