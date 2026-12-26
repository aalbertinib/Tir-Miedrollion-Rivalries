class_name HeroBench
extends BoxContainer
## Line at the bottom, in the middle: your heroes, what they lead and what they can still do, then
## how many companies have no hero.

var main: Main
var figures: Array[HeroFigure] = []
var alone: Button         # companies without a hero
var _count := 0
var _gap: Control         # phone: keeps the line off the camera

const TILE := 46.0        # phone: side of a tile of the line, as in the row of screens
const GAP := 8.0


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	alone = Button.new()
	alone.theme_type_variation = "ChipButton"
	alone.custom_minimum_size.y = HeroFigure.TALL
	for s: String in ["normal", "hover"]:
		alone.add_theme_stylebox_override(s, UITheme.box(UITheme.SURFACE, UITheme.R_CTRL, Vector4(14, 4, 14, 4), UITheme.BORDER if s == "normal" else UITheme.GOLD, 1))
	alone.icon = Icons.tex("garrison", 22, Color.WHITE)
	alone.focus_mode = Control.FOCUS_ALL
	alone.pressed.connect(_next_alone)
	add_child(alone)
	vertical = main.hud.phone
	if vertical:
		add_theme_constant_override("separation", int(GAP))
		_gap = Control.new()
		_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gap.visible = false
		add_child(_gap)


## The most told that holds in `room`: everything, then the tile down to its number, then the
## companies of each hero down to their number.
func fit(room: float) -> void:
	for step in 3:
		alone.text = "%d sans héros" % _count if step == 0 else str(_count)
		for f in figures:
			f.set_tight(step == 2)
		reset_size()
		if size.x <= room:
			return


## Left edge that centres the line across a window `wide`, short of `limit`.
func seat(wide: float, limit: float, edge: float) -> float:
	return roundf(maxf(edge, minf((wide - size.x) / 2.0, limit - size.x)))


## Phone: the heroes with their name under them or not; width of them all side by side.
func name_all(on: bool) -> float:
	var w := 0.0
	for f in figures:
		f.named_under = on
		f.set_tight(f.tight)
		w += f.custom_minimum_size.x
	return w


## Phone: the heroes side by side from x, on `low`.
func lie(x: float, low: float) -> void:
	vertical = false
	_gap.visible = false
	add_theme_constant_override("separation", 0)
	reset_size()
	position = Vector2(x, low - size.y).round()


## Phone: the line stands above the capital on `low` at the left edge x, its tiles above the cameras `cams`.
func stand(x: float, low: float, cams: Array[Rect2]) -> void:
	vertical = true
	add_theme_constant_override("separation", int(GAP))
	_gap.visible = false
	move_child(_gap, -1)
	var tiles := get_children().filter(func(c: Node) -> bool: return c != _gap and (c as Control).visible)
	var y := low
	for i in range(tiles.size() - 1, -1, -1):
		var r := Rect2(x, y - TILE, TILE, TILE)
		for cam in cams:
			if cam.grow(4.0).intersects(r):
				_gap.custom_minimum_size.y = maxf(0.0, r.end.y - cam.position.y - GAP)
				_gap.visible = true
				move_child(_gap, (tiles[i] as Node).get_index() + 1)
				y = cam.position.y - 4.0
		y -= TILE + GAP
	reset_size()
	position = Vector2(x, low - size.y)


func mine() -> Array:
	return main.game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)


## Provinces where companies of yours stand without a hero.
func places_alone() -> Array[int]:
	var out: Array[int] = []
	for u: Dictionary in _alone():
		if not out.has(u.prov):
			out.append(u.prov)
	return out


func _alone() -> Array:
	return main.game.units.filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house and u.get("hero", -1) < 0)


func _next_alone() -> void:
	var ps := places_alone()
	if not ps.is_empty():
		main.sel_units.clear()
		main.select_province(ps[(ps.find(main.sel_prov) + 1) % ps.size()] if main.sel_kind == "prov" else ps[0], true)


func fill() -> void:
	var heroes := mine()
	while figures.size() > heroes.size():
		var f: HeroFigure = figures.pop_back()
		remove_child(f)
		f.queue_free()
	while figures.size() < heroes.size():
		var f := HeroFigure.new(main)
		add_child(f)
		figures.append(f)
	move_child(alone, -1)
	for i in heroes.size():
		figures[i].show_hero(heroes[i])
	var n := _alone().size()
	alone.visible = n > 0 and not main.hud.phone
	_count = n
	alone.tooltip_text = "Compagnies sans héros\nElles ne marchent pas : %s.\nClic : les voir l'une après l'autre." % ", ".join(places_alone().map(func(p: int) -> String: return main.game.provinces[p].name))
