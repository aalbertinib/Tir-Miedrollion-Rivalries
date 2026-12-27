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
var _in_capital := false
var _naming: Array[Control] = []   # name, pencil, field
var ghost := Vector2.INF  # phone: under the finger that carries the hero
var _at := Vector2.INF
var _k := 0.0             # scale the figure was laid out at


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	figure = HeroPiece.new(main)
	add_child(figure)
	plate = PanelContainer.new()
	_row = GameScreen.row(plate, UITheme.SP_3)
	add_child(plate)
	region = GameScreen.line(self, "", "StrongLabel")
	region.draw.connect(func() -> void:
		if _in_capital:
			Paint.icon(region, Vector2(19, region.size.y / 2.0), "garrison", 18, region.get_theme_color("font_color")))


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
	nm.tooltip_text = tr("%s\n%s, à %s.\n%s.") % [h.name, tr(GameData.HERO_TYPES[h.type].n), g.provinces[h.prov].name, tr(GameData.HERO_TYPES[h.type].tal)]
	nm.mouse_filter = Control.MOUSE_FILTER_PASS
	if main.my_turn():
		_rename(nm, h)
	var nth := main.hud.turns.count()
	region.text = g.provinces[h.prov].name + ("  " + nth if nth != "" else "")
	_show_region(g.provinces[h.prov])
	_row.add_child(Mark.hearts(h.pv, g.max_pv(h), 18.0))
	var force := GameScreen.row(_row, 4)
	force.add_child(Mark.sign("helm", 20.0, main.hints.tip("comb")))
	GameScreen.line(force, str(g.comb(h)), "StrongLabel")
	for it: String in h.get("items", []):
		_row.add_child(Mark.sign(Icons.ITEMS[it], 20.0, "%s\n%s" % [tr(GameData.ITEMS[it].n), tr(GameData.ITEMS[it].d)]))
	if hero != before and main.settings.anim:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UITheme.T_SHEET)
	_at = Vector2.INF
	_k = 0.0
	follow()


## Label of the place: a capital keeps the look of its plate on the map.
func _show_region(p: Dictionary) -> void:
	_in_capital = p.capital
	var dye := Look.col(p.owner)
	region.add_theme_stylebox_override("normal", UITheme.box(dye, 6, Vector4(33, 0, 10, 0), UITheme.GOLD_HI, 2) if _in_capital
		else UITheme.box(UITheme.PLATE, 6, Vector4(10, 0, 10, 0)))
	region.add_theme_color_override("font_color", UITheme.ink_on(dye) if _in_capital else UITheme.TEXT)
	region.queue_redraw()


func carry(at: Vector2) -> void:
	ghost = at
	figure.lift(at - figure.global_position if at != Vector2.INF else Vector2.INF)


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
	pen.tooltip_text = tr("Renommer\nChange le nom de ce héros.")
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
