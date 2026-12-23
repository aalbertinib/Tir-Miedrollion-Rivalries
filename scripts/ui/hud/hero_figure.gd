class_name HeroFigure
extends KitButton
## One hero of the bench: figure, name, hearts, and a sign for what they can still do.

var main: Main
var id := -1
var _tex: Texture2D
var _name := ""
var _pv := 0
var _most := 0
var _sign := ""
var _lit := false
var _chosen := false
var _ground := UITheme.VELLUM_MARK


func named() -> bool:
	return true


func _init(m: Main) -> void:
	super()
	main = m
	focus_mode = Control.FOCUS_ALL
	pressed.connect(func() -> void: main.show_hero(id))


func show_hero(h: Dictionary, w: float) -> void:
	var g := main.game
	id = h.id
	_tex = Look.hero_tex(h)
	_name = str(h.name).trim_suffix(" de " + g.fname(h.fac))   # « Stratège »: whose it is goes without saying here
	_pv = h.pv
	_most = g.max_pv(h)
	_chosen = main.sel_kind == "hero" and main.sel_hero == id
	var why := g.hero_ready_reason(main.acting_house, id) if main.my_turn() else "Ce n'est pas votre tour."
	var active: bool = g.active_hero == id and g.hap > 0
	_lit = why == "" or active
	_sign = "ether" if active else ("" if why == "" else "hourglass")
	_ground = UITheme.ETHER if active else UITheme.VELLUM_MARK
	if _pv <= 1 and _sign == "":
		_sign = "heart"
		_ground = UITheme.DANGER
	say(h.name, "%s, à %s.\nCombativité %d, %d points de vie sur %d.\n%s\nClic : le choisir et voir ses ordres." % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name, g.comb(h), _pv, _most,
		"Activé : il reste %s." % Game.nb(g.hap, "action") if active else ("Peut agir ce tour." if why == "" else why)])
	size = Vector2(w, HeroBench.FIGURE + HeroBench.PLATE - 16.0)
	custom_minimum_size = size
	queue_redraw()


func _paint(off: Vector2) -> void:
	var px := HeroBench.FIGURE
	var foot := size.y - HeroBench.PLATE + 14.0
	var c := Vector2(size.x / 2.0, foot - px / 2.0) + off
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _chosen or has_focus(true):
		draw_set_transform(Vector2(c.x, foot - 8.0), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, 46.0, Color(UITheme.GOLD, 0.75), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	if _tex:
		var tint := Color.WHITE if _lit or _chosen else Color(0.62, 0.64, 0.7)
		draw_texture_rect(_tex, Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false, tint)
	if _sign != "":
		Paint.badge(self, Vector2(c.x + px * 0.36, foot - px * 0.86), _sign, _ground, UITheme.INK, 13.0)
	var fs := UITheme.FS_VALUE
	while fs > UITheme.FS_SMALL and Paint.width(_name, UITheme.title_font, fs) > size.x - 4.0:
		fs -= 1
	Paint.text(self, Vector2(0, foot + 1.0), _name, UITheme.title_font, fs, UITheme.GOLD_HI if _chosen else (UITheme.TEXT if _lit else UITheme.MUTED), size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var w := _most * 20.0 - 4.0
	Paint.hearts(self, Vector2((size.x - w) / 2.0, foot + 32.0), _pv, _most, 16)
