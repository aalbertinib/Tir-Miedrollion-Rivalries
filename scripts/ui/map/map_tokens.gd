class_name MapTokens
extends RefCounted
## Pieces on the map. A hero is the large figure, with one slot under them per company they
## can lead (full, or dashed when free). The name of a capital lies on a plate dyed by its owner. Companies without a hero there are a small tag:
## tower (garrison) or pennant, and their number.

const HERO := MapView.SPRITE * 1.5    # hero's figure, map pixels
const STEP := 56.0                    # between two heroes of a province
const SLOT := Vector2(10, 13)
const TAG := Vector2(46, 22)
const TAG_MIN_PX := 21.0              # least height of a tag on the screen
const PLATE_H := 30.0                 # plate of a capital's name, at the size of the name
const PLATE_SHIFT := 14.0             # its name stands this far right of its middle: castle on the left
const CASTLE := 27.0                  # its castle, wider than tall
const ASIDE := 118.0                  # screen pixels: pieces beside the hero staged by the Hud

var map: MapView
var _tags := {}   # province: rectangles of its tags, map pixels
var _plates := {}   # capital: rectangle of its plate as drawn, map pixels


func _init(m: MapView) -> void:
	map = m


## Heroes drawn in province p: the one staged by the Hud is not.
func _heroes(p: int) -> Array:
	return map.game.heroes_in(p).filter(func(h: Dictionary) -> bool: return h.id != map.staged)


func staged_here(p: int) -> bool:
	return map.staged >= 0 and map.game.hero(map.staged).get("prov", -1) == p


## Feet of hero i among n in province p.
func _feet(p: Dictionary, i: int, n: int) -> Vector2:
	if staged_here(p.id):
		return p.pos + Vector2(ASIDE / map.view_scale() + i * STEP, 14.0)
	return p.pos + Vector2((i - (n - 1) / 2.0) * STEP, 14.0)


## Own hero (house fac) whose figure is under map point m, -1 if none.
func hero_at(m: Vector2, p: int, fac: String) -> int:
	if p < 0:
		return -1
	var hs := _heroes(p)
	for i in range(hs.size() - 1, -1, -1):
		var f := _feet(map.game.provinces[p], i, hs.size())
		if hs[i].fac == fac and Rect2(f - Vector2(HERO * 0.35, HERO * 0.8), Vector2(HERO * 0.7, HERO)).has_point(m):
			return hs[i].id
	return -1


## Province whose tag of companies or capital's plate is under map point m (a tag may lie over the next province), else p.
func tag_at(m: Vector2, p: int) -> int:
	for q: int in _tags:
		if (map.scope.is_empty() or map.scope.has(q)) and _tags[q].any(func(r: Rect2) -> bool: return r.has_point(m)):
			return q
	for q: int in _plates:
		if (map.scope.is_empty() or map.scope.has(q)) and _plates[q].has_point(m):
			return q
	return p


## Bottom of what lies under the heroes of province p, map pixels (0: none there).
func feet_low(p: Dictionary) -> float:
	var hs := _heroes(p.id)
	return _feet(p, 0, hs.size()).y + HERO * 0.17 + (SLOT.y + 3.0) * _slot_k() if not hs.is_empty() else 0.0


## Right side of the heroes drawn in province p, map pixels from its middle (0: none there).
func heroes_right(p: int) -> float:
	var hs := _heroes(p)
	if hs.is_empty():
		return 0.0
	var at: Dictionary = map.game.provinces[p]
	return _feet(at, hs.size() - 1, hs.size()).x - at.pos.x + HERO * 0.35


func _slot_k() -> float:
	return maxf(1.0, 11.0 / (SLOT.y * map.view_scale()))


## Top of the heads in capital p when its name at `at` would cover them (INF: it does not).
func heads_top(p: Dictionary, at: Vector2, l: Label) -> float:
	var hs := _heroes(p.id)
	var half := _plate_size(l) / 2.0
	for i in hs.size():
		var f := _feet(p, i, hs.size())
		if Rect2(at - half, half * 2.0).intersects(Rect2(f - Vector2(HERO * 0.25, HERO * 0.75), Vector2(HERO * 0.5, HERO * 0.75))):
			return f.y - HERO * 0.75
	return INF


func _plate_size(l: Label) -> Vector2:
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	return Vector2(w + 62.0, PLATE_H) * l.scale


## Plate of capital p, points included, map pixels (empty: not a capital, or named under the large hero).
func plate_rect(p: int) -> Rect2:
	var l: Label = map.name_labels[p][0]
	if not map.game.provinces[p].capital or not l.visible:
		return Rect2()
	var s := _plate_size(l)
	return Rect2(l.position + l.size / 2.0 - Vector2(PLATE_SHIFT * l.scale.x, 0) - s / 2.0, s)


func draw_plates(ci: CanvasItem) -> void:
	_plates.clear()
	for p: Dictionary in map.game.provinces:
		var r := plate_rect(p.id)
		if not r.has_area():
			continue
		_plates[p.id] = r
		var k := r.size.y / PLATE_H
		var dark := map.veiled(p)
		var dye := Look.col(p.owner)
		Paint.name_plate(ci, r, dye.lerp(UITheme.BG, dark), UITheme.GOLD_HI.lerp(UITheme.BG, dark * 0.7), k)
		_sign(ci, r.position + Vector2(27, 14.5) * k, "garrison", CASTLE * k, Color.WHITE, false, Color.WHITE.darkened(dark * 0.7))


## Icon centred on c, side map pixels wide, drawn for the screen: clear at every zoom.
func _sign(ci: CanvasItem, c: Vector2, icon: String, side: float, col: Color, shade: bool, light := Color.WHITE) -> void:
	var px := int(ceilf(side * map.view_scale() / 8.0)) * 8
	ci.draw_texture_rect(Icons.tex(icon, px, col, shade), Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), false, light)


func draw(ci: CanvasItem, p: Dictionary, font: Font) -> void:
	var hs := _heroes(p.id)
	for i in hs.size():
		_draw_hero(ci, hs[i], _feet(p, i, hs.size()), map.facing.get(p.id, 1.0))
	_draw_tags(ci, p, hs.size(), font)


func _draw_hero(ci: CanvasItem, h: Dictionary, feet: Vector2, dir: float) -> void:
	var g := map.game
	var waits: bool = h.fac == map.ready_pid and g.hero_ready_reason(h.fac, h.id) != ""
	base(ci, feet, HERO * 0.4, Look.col(h.fac))
	if map.marked.has(h.id):
		ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.42))
		ci.draw_arc(Vector2.ZERO, HERO * 0.52, 0.0, TAU, 48, UITheme.GOLD_HI, 7.0, true)
		ci.draw_set_transform(Vector2.ZERO)
	figure(ci, Look.hero_tex(h), feet, HERO, dir, Color(0.62, 0.64, 0.7) if waits else Color.WHITE)
	var n: int = g.hero_cmd(h)
	var led := g.attached_to(h.id).size()
	var k := _slot_k()
	for i in n:
		var r := Rect2(feet + Vector2((i - n / 2.0) * (SLOT.x + 3.0) * k + 1.5 * k, HERO * 0.17), SLOT * k)
		if i < led:
			ci.draw_rect(r, UITheme.VELLUM)
			ci.draw_rect(r, UITheme.INK, false, 1.5 * k)
		else:
			ci.draw_rect(r, Color(UITheme.BG, 0.8))
			ci.draw_rect(r, Color(UITheme.TEXT, 0.75), false, k)
	if waits:
		Paint.badge(ci, feet + Vector2(HERO * 0.36, -HERO * 0.7), "hourglass", UITheme.VELLUM_MARK, UITheme.INK, 9.0 * k)


## Dyed base a figure stands on.
static func base(ci: CanvasItem, feet: Vector2, r: float, dye: Color) -> void:
	ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.36))
	ci.draw_circle(Vector2(0, r * 0.12), r * 1.06, Color(0, 0, 0, 0.4), true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, r, UITheme.BG, true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, r * 0.93, dye, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)


## Sprite px wide standing on `feet`: the drawings lean left and end above their frame.
static func figure(ci: CanvasItem, tex: Texture2D, feet: Vector2, px: float, dir := 1.0, tint := Color.WHITE) -> void:
	if tex == null:
		return
	ci.draw_set_transform(feet, 0.0, Vector2(dir, 1.0))
	ci.draw_texture_rect(tex, Rect2(Vector2(-px * 0.38, -px * 0.9), Vector2(px, px)), false, tint)
	ci.draw_set_transform(Vector2.ZERO)


## Tags of the companies no hero leads there, one per house, then your recruits on the way.
func _draw_tags(ci: CanvasItem, p: Dictionary, heroes: int, font: Font) -> void:
	var g := map.game
	var groups := {}
	_tags[p.id] = [] as Array[Rect2]
	for u: Dictionary in g.units_in(p.id):
		var h := g.hero(u.get("hero", -1))
		if not h.is_empty() and h.prov == p.id:
			continue
		var grp: Dictionary = groups.get_or_add(u.fac, {"n": 0, "kept": 0, "worn": false})
		grp.n += 1
		grp.kept += 1 if u.get("garrison", false) else 0
		grp.worn = grp.worn or u.dis
	var coming: int = 0
	if g.players.has(map.viewer):
		coming = g.players[map.viewer].pending.filter(func(d: Dictionary) -> bool: return d.cap == p.id).size()
	var rows := groups.size() + (1 if coming > 0 else 0)
	if rows == 0:
		return
	var k := maxf(1.0, TAG_MIN_PX / (TAG.y * map.view_scale()))
	var at: Vector2 = p.pos
	if heroes > 0:
		at = _feet(p, heroes - 1, heroes) + Vector2(HERO * 0.42 + TAG.x * k / 2.0, 0)
	elif staged_here(p.id):
		at += Vector2((ASIDE + 30.0) / map.view_scale(), 0)
	at.y -= (rows - 1) * (TAG.y + 4.0) * k / 2.0
	var order: Array = groups.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return a == "routiers" and b != "routiers")
	for f: String in order:
		var grp: Dictionary = groups[f]
		_tags[p.id].append(Rect2(at - TAG * k / 2.0, TAG * k))
		if f == "routiers":
			var feet := at - Vector2(0, TAG.y * k / 2.0 + 2.0 * k)
			base(ci, feet, HERO * 0.3 * k, Look.col(f))
			figure(ci, Look.unit_tex(f, "rout"), feet, HERO * 0.75 * k)
		_tag(ci, at, k, Look.col(f), "garrison" if grp.kept == grp.n else "flag_down", str(grp.n) + ("*" if grp.worn else ""), font, f if map.emblems else "")
		at.y += (TAG.y + 4.0) * k
	if coming > 0:
		_tags[p.id].append(Rect2(at - TAG * k / 2.0, TAG * k))
		_tag(ci, at, k, UITheme.PLATE, "hourglass", "+%d" % coming, font)


func _tag(ci: CanvasItem, c: Vector2, k: float, dye: Color, icon: String, word: String, font: Font, house := "") -> void:
	var r := Rect2(c - TAG * k / 2.0, TAG * k)
	var ink := UITheme.ink_on(dye) if dye.a == 1.0 else UITheme.TEXT
	ci.draw_rect(r, dye)
	ci.draw_rect(r, UITheme.BG, false, 2.0 * k)
	var castle := icon == "garrison"   # its stones read on every dye, the flag takes the ink
	_sign(ci, r.position + Vector2(13, 11) * k, icon, (20.0 if castle else 23.0) * k, Color.WHITE if castle else ink, not castle)
	ci.draw_string(font, r.position + Vector2(20, 17) * k, word, HORIZONTAL_ALIGNMENT_CENTER, (TAG.x - 22) * k, int(round(17 * k)), ink)
	if house != "":
		Look.draw_emblem(ci, house, r.position + Vector2(-5 * k, r.size.y / 2.0), 7.0 * k, dye if UITheme.contrast(dye, UITheme.BG) >= 1.6 else UITheme.IVORY, UITheme.BG)
