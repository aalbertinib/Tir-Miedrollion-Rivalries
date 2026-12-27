class_name HeroFigure
extends KitButton
## One hero of the line: portrait on their cloth, name, hearts, the companies they lead and
## what they can still do. The chosen one is lit, and says as much as the others.

const PORTRAIT := 62.0
const TALL := 66.0
const UNDER := 76.0       # phone: widest name under a portrait
const MINI := Vector2(28, 34)
const MINI_GAP := 6.0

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
var named_under := false   # phone, in a row: their name under the portrait
var tight := false   # little room: the companies are a number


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
	var why := g.hero_ready_reason(main.acting_house, id) if main.my_turn() else tr("Ce n'est pas votre tour.")
	_lit = why == ""
	_state = _what_next(h, why)
	say(h.name, tr("%s, à %s.\nCombativité %d, %s sur %d. Commande %s sur %d.\n%s\nClic : voir ses ordres.") % [tr(GameData.HERO_TYPES[h.type].n), g.provinces[h.prov].name, g.comb(h), Game.pv(_pv), _most,
		Game.nb(_led.size(), "compagnie"), _cmd, main.hud.sheet.hero_cost(id)[1] if why == "" else why])
	set_tight(tight)


func set_tight(on: bool) -> void:
	tight = on
	if main.hud.phone:
		touch = Hud.PHONE_SIDE
		custom_minimum_size = Vector2(HeroBench.TILE, HeroBench.TILE)
		if named_under:
			custom_minimum_size = Vector2(maxf(HeroBench.TILE, Paint.width(_under(), UITheme.sans_bold, UITheme.FS_SMALL)) + 12.0, HeroBench.TILE + 5.0 + UITheme.sans_bold.get_height(UITheme.FS_SMALL))
		size = custom_minimum_size
		queue_redraw()
		return
	custom_minimum_size = Vector2(_width(), TALL)
	size = custom_minimum_size
	queue_redraw()


func _what_next(h: Dictionary, why: String) -> Array[String]:
	var g := main.game
	if why != "":
		return ["hourglass", tr("A joué") if h.get("used", false) else tr("Attend")]
	match g.hero_cost(main.acting_house, id):
		"action":
			return ["ether", Game.nb(g.hap, "action")]
	return ["check", tr("Peut agir")]


## Companies led, out of those they can lead.
func _led_text() -> String:
	return "%d/%d" % [_led.size(), _cmd]


func _width() -> float:
	var words := Paint.width(_state[1], UITheme.sans, UITheme.FS_SMALL) + 22.0
	var top := Paint.width(_name, UITheme.title_font, UITheme.FS_NOTE)
	var hearts := _most * 18.0
	if tight:
		return PORTRAIT + 10.0 + maxf(top + _most * 14.0, words + 20.0 + Paint.width(_led_text(), UITheme.sans_bold, UITheme.FS_SMALL)) + 14.0
	return PORTRAIT + 12.0 + maxf(top, hearts + 6.0 + words) + 10.0 + _cmd * (MINI.x + MINI_GAP) + 8.0


## Phone: the portrait alone, a gold dot while they can act.
func _paint_tile(box: Rect2) -> void:
	var tint := Color.WHITE if _lit or _chosen else Color(0.62, 0.64, 0.7)
	draw_style_box(UITheme.box(UITheme.CARD, UITheme.R_CTRL, Vector4.ZERO, UITheme.GOLD_HI if _chosen else UITheme.BORDER, 3 if _chosen else 2), box)
	var inner := box.grow(-3.0)
	Paint.cloth(self, inner, _dye * tint, 0.0)
	if _tex:
		var src := _tex.get_size()
		draw_texture_rect_region(_tex, inner, Rect2(src * Vector2(0.08, 0.1), src * Vector2(0.64, 0.64)), tint)
	if _lit:
		var c := Vector2(box.end.x - 3.0, box.position.y + 3.0)
		draw_circle(c, 8.0, UITheme.BG, true, -1.0, true)
		draw_circle(c, 6.0, UITheme.GOLD, true, -1.0, true)


## Their name, cut short past UNDER.
func _under() -> String:
	var t := _name
	while t.length() > 3 and Paint.width(t, UITheme.sans_bold, UITheme.FS_SMALL) > UNDER:
		t = t.trim_suffix("…").left(-1).strip_edges() + "…"
	return t


func _paint_name(y: float) -> void:
	var w := Paint.width(_under(), UITheme.sans_bold, UITheme.FS_SMALL)
	draw_style_box(UITheme.box(UITheme.PLATE, 6, Vector4.ZERO), Rect2((size.x - w) / 2.0 - 6.0, y, w + 12.0, size.y - y + 1.0))
	Paint.text(self, Vector2(0, y), _under(), UITheme.sans_bold, UITheme.FS_SMALL, UITheme.TEXT, size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _paint(off: Vector2) -> void:
	if main.hud.phone:
		_paint_tile(Rect2((size.x - HeroBench.TILE) / 2.0, 0, HeroBench.TILE, HeroBench.TILE))
		if named_under:
			_paint_name(HeroBench.TILE + 5.0)
		return
	var box := Rect2(off, size)
	var edge := UITheme.GOLD_HI if _chosen else (UITheme.GOLD if _lift > 0.01 or has_focus(true) else UITheme.BORDER)
	var sb := UITheme.box(UITheme.CARD if _chosen else UITheme.SURFACE, UITheme.R_CTRL, Vector4.ZERO, edge, 2 if _chosen or has_focus(true) else 1)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 5
	draw_style_box(sb, box)
	var tint := Color.WHITE if _lit or _chosen else Color(0.62, 0.64, 0.7)
	var cloth := Rect2(box.position + Vector2(3, 3), Vector2(PORTRAIT - 4.0, TALL - 6.0))
	Paint.cloth(self, cloth, _dye * tint, 0.0)
	if _tex:   # head and shoulders
		var src := _tex.get_size()
		var part := Rect2(src * Vector2(0.08, 0.1), src * Vector2(0.62, 0.64))
		draw_texture_rect_region(_tex, cloth, part, tint)
	var x := box.position.x + PORTRAIT + 9.0
	var y := box.position.y + 7.0
	Paint.text(self, Vector2(x, y), _name, UITheme.title_font, UITheme.FS_NOTE, UITheme.GOLD_HI if _chosen else (UITheme.TEXT if _lit else UITheme.MUTED))
	y = box.position.y + 36.0
	if tight:
		Paint.hearts(self, Vector2(box.end.x - _most * 14.0 - 6.0, box.position.y + 11.0), _pv, _most, 10)
	else:
		Paint.hearts(self, Vector2(x, y + 3.0), _pv, _most, 14)
		x += _most * 18.0 + 6.0
	Paint.icon(self, Vector2(x + 8.0, y + 11.0), _state[0], 16, UITheme.ETHER if _state[0] == "ether" else UITheme.MUTED)
	Paint.text(self, Vector2(x + 20.0, y), _state[1], UITheme.sans, UITheme.FS_SMALL, UITheme.TEXT if _lit else UITheme.MUTED)
	if tight:
		var wide := Paint.width(_led_text(), UITheme.sans_bold, UITheme.FS_SMALL)
		Paint.text(self, Vector2(box.end.x - 8.0 - wide, y), _led_text(), UITheme.sans_bold, UITheme.FS_SMALL, UITheme.TEXT if _lit else UITheme.MUTED)
		Paint.icon(self, Vector2(box.end.x - 18.0 - wide, y + 11.0), "flag_down", 15, UITheme.MUTED)
		return
	x = box.end.x - 8.0 - _cmd * (MINI.x + MINI_GAP) + MINI_GAP
	for i in _cmd:
		var r := Paint.snapped_box(self, Rect2(Vector2(x + i * (MINI.x + MINI_GAP), box.position.y + (TALL - MINI.y) / 2.0), MINI))
		if i < _led.size():
			draw_style_box(UITheme.box(UITheme.VELLUM, 4, Vector4.ZERO, UITheme.INK, 2), r)
			if _led[i]:
				var s := _led[i].get_size()
				draw_texture_rect_region(_led[i], r.grow(-2.0), Rect2(s * Vector2(0.08, 0.16), s * Vector2(0.62, 0.78)), tint)
		else:
			CardSlot.outline(self, r, 4.0, UITheme.MUTED)
			Paint.icon(self, r.get_center(), "plus", 14, UITheme.MUTED)
