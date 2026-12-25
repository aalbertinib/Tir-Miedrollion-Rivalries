class_name PeekLine
extends KitButton
## Phone: what is chosen, on one line under it, on the map; a touch or a slide up opens its sheet, a
## slide aside goes to the next hero (of the region when they are several there) or place. While a march is aimed: where it goes and what it costs.

const TALL := 48.0         # under a sheet or at the bottom
const SLIM := 38.0         # under the hero
const MINI := Vector2(24, 30)

var main: Main
var _bits: Array[Array] = []   # [kind, what, colour]…, left to right


func _init(m: Main) -> void:
	super()
	main = m
	touch = 4.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pressed.connect(_press)
	Swipe.over(self, [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN], _slide)


func _press() -> void:
	if main.mode == "":
		main.hud.open_sheet(not main.hud.sheet_open)


func _slide(way: Vector2) -> void:
	if main.mode != "":
		return
	if way.y != 0.0:
		if main.hud.sheet_open != (way == Vector2.UP):
			main.hud.open_sheet(way == Vector2.UP)
	elif main.hud.turns.count() != "":
		main.hud.turns.turn(int(-way.x))
	elif main.sel_kind == "hero":
		main.orders.next_hero(int(-way.x))
	else:
		main.orders.step_province(int(-way.x), false)


## Under the hero or the place, with their orders; with the sheet open, under it; aiming, at the bottom.
func follow() -> void:
	var hud := main.hud
	var room := hud.layer.size
	var on_map := main.mode == "" and not hud.sheet_open
	fit(minf(340.0, room.x - 200.0) if on_map else room.x - 260.0, SLIM if on_map else TALL)
	modulate.a = 1.0
	if main.mode != "":
		position = Vector2((room.x - size.x) / 2.0, room.y - TALL - 8.0).round()
	elif hud.sheet_open:
		position = Vector2(hud.sheet.position.x, room.y - TALL - 8.0)
	else:
		var at := hud.focus_point()
		if at == Vector2.INF:
			return
		modulate.a = hud.commands_alpha()
		position = (at + Vector2(-size.x / 2.0, HeroStage.PLATE_Y * hud.reach() - SLIM / 2.0)).round()


func _process(_delta: float) -> void:
	if visible and main.game != null and main.map != null and main.mode == "" and not main.hud.sheet_open:
		follow()


func fill() -> void:
	_bits.clear()
	disabled = main.mode != ""
	if main.hud.away() or main.hud.hand.recruiting or main.hud.sheet.recap:
		pass
	elif main.mode in ["move", "hero_move"]:
		_aim()
	elif main.sel_kind == "hero":
		_hero(main.game.hero(main.sel_hero))
	elif main.sel_prov >= 0:
		_place(main.game.provinces[main.sel_prov])
	visible = not _bits.is_empty()
	if visible and main.mode == "":
		if main.hud.sheet_open:
			_bits.resize(1 if _bits[0][0] == "name" else 2)
			_bits.append(["word", "Fermer", UITheme.MUTED])
		if main.hud.sheet_open or main.hud.turns.count() == "":   # not beside the arrow to the next hero
			_bits.append(["icon", "down" if main.hud.sheet_open else "next", UITheme.MUTED])
	follow()


## Within `w`: the companies go first, then the hearts.
func fit(w: float, tall: float) -> void:
	var now := Vector2(minf(_width(), w), tall)
	if now != size:
		custom_minimum_size = now
		size = now
	queue_redraw()


func _hero(h: Dictionary) -> void:
	if h.is_empty():
		return
	var g := main.game
	_bits.append(["name", HeroFigure.short_name(g, h) if h.fac == main.acting_house else h.name, UITheme.TEXT])
	var nth := main.hud.turns.count()
	if nth != "":
		_bits.append(["word", nth, UITheme.GOLD])
	_bits.append(["hearts", [h.pv, g.max_pv(h)], UITheme.TEXT])
	if h.fac == main.acting_house and not main.hud.sheet_open:   # their companies lie under this line
		_bits.append(["icon", "helm", UITheme.TEXT])
		_bits.append(["word", str(g.comb(h)), UITheme.TEXT])
	else:
		var led := g.attached_to(h.id).map(func(u: Dictionary) -> Texture2D: return Look.unit_tex(u.fac, u.type))
		_bits.append(["led", [led, g.hero_cmd(h)], UITheme.TEXT])
	say(h.name, "%s, à %s.\nClic : sa fiche." % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name])


func _place(p: Dictionary) -> void:
	var g := main.game
	_bits.append(["house", p.owner, UITheme.TEXT])
	_bits.append(["name", p.name, UITheme.TEXT])
	_bits.append(["icon", "coin", UITheme.GOLD])
	_bits.append(["word", "+%d" % p.inc, UITheme.TEXT])
	var foes := g.battle_targets(main.acting_house, p.id)
	var near := main.hud.sheet.threats(p)
	if not foes.is_empty():
		_bits.append(["icon", "attack", UITheme.DANGER])
		_bits.append(["word", g.fname(foes[0]), UITheme.DANGER])
	elif not near.is_empty():
		_bits.append(["icon", "warn", UITheme.DANGER])
		_bits.append(["word", near[0].get_slice(",", 0), UITheme.DANGER])
	say(p.name, "Clic : sa fiche.")


func _aim() -> void:
	var g := main.game
	var to := main.orders.aim
	if to < 0:
		_bits.append(["icon", "target", UITheme.GOLD])
		_bits.append(["word", "Touchez une province éclairée", UITheme.TEXT])
		return
	_bits.append(["name", g.provinces[to].name, UITheme.TEXT])
	if main.mode == "move":
		_bits.append(["word", Game.nb(main.sel_units.size(), "compagnie"), UITheme.MUTED])
	else:
		var e := g.hero_escort(main.mode_hero, to)
		_bits.append(["word", "sans son armée" if not e.stay.is_empty() and e.go.is_empty() else "avec %s" % Game.nb(e.go.size(), "compagnie") if not e.go.is_empty() else "seul", UITheme.MUTED])
		if g.hero_cost(main.acting_house, main.mode_hero) not in ["action", "free"]:
			_bits.append(["icon", "crown", UITheme.GOLD])
			_bits.append(["word", "1 Action", UITheme.TEXT])
	var lim: Dictionary = main.map.limits.get(to, {})
	if lim.get("text", "") != "":
		_bits.append(["word", str(lim.text).left(1).to_upper() + str(lim.text).substr(1), UITheme.GOLD])


# --- Drawing ---------------------------------------------------------------------------------

func _wide(b: Array) -> float:
	match b[0]:
		"name":
			return Paint.width(b[1], UITheme.title_font, UITheme.FS_VALUE)
		"word":
			return Paint.width(b[1], UITheme.sans_bold, UITheme.FS_SMALL)
		"hearts":
			return b[1][1] * 20.0 - 4.0
		"led":
			return b[1][1] * (MINI.x + 4.0) - 4.0
		"house":
			return 30.0
	return 20.0


func _width() -> float:
	var w := 28.0
	for b in _bits:
		w += _wide(b) + _space(b)
	return w


func _space(b: Array) -> float:
	return 6.0 if b[0] in ["icon", "house"] else 12.0


func _paint(_off: Vector2) -> void:
	draw_style_box(UITheme.box(UITheme.PLATE, UITheme.R_CARD, Vector4.ZERO, UITheme.GOLD if has_focus(true) else UITheme.BORDER, 1), Rect2(Vector2.ZERO, size))
	var over := _width() - size.x
	var x := 14.0
	var y := size.y / 2.0
	for b in _bits:
		if over > 1.0 and b[0] in ["led", "hearts"]:   # not enough room: said in the sheet
			over -= _wide(b) + _space(b)
			continue
		match b[0]:
			"name", "word":
				var f: Font = UITheme.title_font if b[0] == "name" else UITheme.sans_bold
				var fs := UITheme.FS_VALUE if b[0] == "name" else UITheme.FS_SMALL
				Paint.text(self, Vector2(x, y - f.get_height(fs) / 2.0), b[1], f, fs, b[2], maxf(20.0, size.x - x - 8.0))
			"hearts":
				Paint.hearts(self, Vector2(x, y - 8.0), b[1][0], b[1][1], 16)
			"house":
				Paint.house_disc(self, Vector2(x + 15.0, y), b[1], 15.0)
			"icon":
				Paint.icon(self, Vector2(x + 10.0, y), b[1], 20, b[2])
			"led":
				_draw_led(x, y, b[1][0], b[1][1])
		x += _wide(b) + _space(b)


func _draw_led(x: float, y: float, led: Array, places: int) -> void:
	for i in places:
		var r := Paint.snapped_box(self, Rect2(Vector2(x + i * (MINI.x + 4.0), y - MINI.y / 2.0), MINI))
		if i >= led.size():
			CardSlot.outline(self, r, 4.0, UITheme.MUTED)
			continue
		draw_style_box(UITheme.box(UITheme.VELLUM, 4, Vector4.ZERO, UITheme.INK, 1), r)
		var t: Texture2D = led[i]
		if t:
			var s := t.get_size()
			draw_texture_rect_region(t, r.grow(-2.0), Rect2(s * Vector2(0.08, 0.16), s * Vector2(0.62, 0.78)))
