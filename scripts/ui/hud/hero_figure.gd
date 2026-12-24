class_name HeroFigure
extends KitButton
## One hero of the line: portrait on their cloth, name, hearts, the companies they lead and
## what they can still do. The chosen one keeps only name and state: the map shows the rest.

const PORTRAIT := 62.0
const TALL := 66.0
const MINI := Vector2(28, 34)

var main: Main
var id := -1
var _tex: Texture2D
var _dye := Color.WHITE
var _name := ""
var _pv := 0
var _most := 0
var _cmd := 0
var _led: Array[Texture2D] = []
var _state: Array[String] = ["", ""]   # icon, words
var _lit := false
var _chosen := false
var tight := false   # no room for the companies: name, hearts and state only


func named() -> bool:
	return true


func _init(m: Main) -> void:
	super()
	main = m
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pressed.connect(func() -> void:
		main.sel_units.clear()
		main.show_hero(id))


## « Stratège » for « Stratège de Ceste »: whose it is goes without saying here.
static func short_name(g: Game, h: Dictionary) -> String:
	return str(h.name).replace(" de " + g.fname(h.fac), "")


func show_hero(h: Dictionary) -> void:
	var g := main.game
	id = h.id
	_tex = Look.hero_tex(h)
	_dye = Look.col(h.fac)
	_name = short_name(g, h)
	_pv = h.pv
	_most = g.max_pv(h)
	_cmd = g.hero_cmd(h)
	_led.assign(g.attached_to(id).map(func(u: Dictionary) -> Texture2D: return Look.unit_tex(u.fac, u.type)))
	_chosen = main.sel_kind == "hero" and main.sel_hero == id
	var why := g.hero_ready_reason(main.acting_house, id) if main.my_turn() else "Ce n'est pas votre tour."
	_lit = why == ""
	_state = _what_next(h, why)
	say(h.name, "%s, à %s.\nCombativité %d, %d points de vie sur %d. Commande %s sur %d.\n%s\nClic : voir ses ordres." % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name, g.comb(h), _pv, _most,
		Game.nb(_led.size(), "compagnie"), _cmd, main.hud.sheet.hero_cost(id)[1] if why == "" else why])
	custom_minimum_size = Vector2(_width(_chosen), TALL)
	size = custom_minimum_size
	queue_redraw()


func _what_next(h: Dictionary, why: String) -> Array[String]:
	var g := main.game
	if why != "":
		return ["hourglass", "A joué" if h.moves > 0 or not h.get("did", []).is_empty() else "Attend"]
	match g.hero_cost(main.acting_house, id):
		"action":
			return ["ether", Game.nb(g.hap, "action")]
		"free":
			return ["check", "Peut agir"]
	return ["crown", "1 Action"]


## Width lost while chosen: the line stays put when a hero is picked.
func slack() -> float:
	return _width(false) - _width(_chosen)


func _width(chosen: bool) -> float:
	var words := Paint.width(_state[1], UITheme.sans, UITheme.FS_SMALL) + 22.0
	var top := Paint.width(_name, UITheme.title_font, UITheme.FS_NOTE)
	if chosen:
		return PORTRAIT + 12.0 + maxf(top, words) + 14.0
	var hearts := _most * 18.0
	if tight:
		return PORTRAIT + 10.0 + maxf(top, words) + 8.0 + _most * 14.0 + 6.0
	return PORTRAIT + 12.0 + maxf(top, hearts + 6.0 + words) + 10.0 + _cmd * (MINI.x + 4.0) + 8.0


func _paint(off: Vector2) -> void:
	var box := Rect2(off, size)
	var edge := UITheme.GOLD_HI if _chosen else (UITheme.GOLD if _lift > 0.01 or has_focus(true) else UITheme.BORDER)
	var sb := UITheme.box(UITheme.CARD if _chosen else UITheme.SURFACE, UITheme.R_CTRL, Vector4.ZERO, edge, 2 if _chosen or has_focus(true) else 1)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 5
	draw_style_box(sb, box)
	var tint := Color.WHITE if _lit or _chosen else Color(0.62, 0.64, 0.7)
	var cloth := Rect2(box.position + Vector2(3, 3), Vector2(PORTRAIT - 4.0, TALL - 6.0))
	draw_texture_rect_region(Paint.CLOTH, cloth, Rect2(Vector2.ZERO, cloth.size), _dye.lightened(0.12) * tint)
	if _tex:   # head and shoulders
		var src := _tex.get_size()
		var part := Rect2(src * Vector2(0.08, 0.1), src * Vector2(0.62, 0.64))
		draw_texture_rect_region(_tex, cloth, part, tint)
	var x := box.position.x + PORTRAIT + 9.0
	var y := box.position.y + 7.0
	Paint.text(self, Vector2(x, y), _name, UITheme.title_font, UITheme.FS_NOTE, UITheme.GOLD_HI if _chosen else (UITheme.TEXT if _lit else UITheme.MUTED))
	y = box.position.y + 36.0
	if tight and not _chosen:
		Paint.hearts(self, Vector2(box.end.x - _most * 14.0 - 6.0, box.position.y + 11.0), _pv, _most, 10)
	elif not _chosen:
		Paint.hearts(self, Vector2(x, y + 3.0), _pv, _most, 14)
		x += _most * 18.0 + 6.0
	Paint.icon(self, Vector2(x + 8.0, y + 11.0), _state[0], 16, UITheme.ETHER if _state[0] == "ether" else UITheme.MUTED)
	Paint.text(self, Vector2(x + 20.0, y), _state[1], UITheme.sans, UITheme.FS_SMALL, UITheme.TEXT if _lit else UITheme.MUTED)
	if _chosen or tight:
		return
	x = box.end.x - 8.0 - _cmd * (MINI.x + 4.0) + 4.0
	for i in _cmd:
		var r := Rect2(Vector2(x + i * (MINI.x + 4.0), box.position.y + (TALL - MINI.y) / 2.0), MINI)
		if i < _led.size():
			draw_style_box(UITheme.box(UITheme.VELLUM, 4, Vector4.ZERO, UITheme.INK, 2), r)
			if _led[i]:
				var s := _led[i].get_size()
				draw_texture_rect_region(_led[i], r.grow(-2.0), Rect2(s * Vector2(0.08, 0.16), s * Vector2(0.62, 0.78)), tint)
		else:
			Paint.dashed_box(self, r, 4.0, UITheme.OFF_LINE)
