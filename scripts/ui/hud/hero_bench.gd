class_name HeroBench
extends BoxContainer
## Line at the bottom, in the middle: your heroes, what they lead and what they can still do, then
## how many companies have no hero.

var main: Main
var figures: Array[HeroFigure] = []
var alone: Button         # companies without a hero

const TILE := 46.0        # phone: side of a tile of the line, as in the row of screens
const GAP := 8.0
const GAP_LEAST := 4.0   # to stay clear of a camera


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	alone = Button.new()
	alone.theme_type_variation = "ChipButton"
	alone.custom_minimum_size.y = HeroFigure.TALL
	for s: String in ["normal", "hover", "pressed", "hover_pressed"]:   # its own dark box in every state: the number keeps its ink
		alone.add_theme_stylebox_override(s, UITheme.box(UITheme.SURFACE, UITheme.R_CTRL, Vector4(14, 4, 14, 4), UITheme.BORDER if s == "normal" else UITheme.GOLD, 1))
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		alone.add_theme_color_override(s, UITheme.TEXT)
	Icons.put(alone, "garrison", 22)
	alone.focus_mode = Control.FOCUS_ALL
	alone.pressed.connect(_next_alone)
	add_child(alone)
	vertical = main.hud.phone
	if vertical:
		add_theme_constant_override("separation", int(GAP))


## The most told that holds in `room`: everything, then the companies of each hero down to
## their number.
func fit(room: float) -> void:
	for step in 3:
		for f in figures:
			f.set_tight(step == 2)
		reset_size()
		if size.x <= room:
			return


## Left edge that centres the line across a window `wide`, short of `limit`.
func seat(wide: float, limit: float, edge: float) -> float:
	return roundf(maxf(edge, minf((wide - size.x) / 2.0, limit - size.x)))


## Phone: the heroes with their name under them or not; width of them all side by side, as lie() sets them.
func name_all(on: bool) -> float:
	var w := 0.0
	for f in figures:
		f.named_under = on
		f.set_tight(f.tight)
		w += f.custom_minimum_size.x
	return w if on or figures.is_empty() else w + GAP * (figures.size() - 1)


## Phone: the heroes side by side from x, on `low`, `gap` apart.
func lie(x: float, low: float, gap: float) -> void:
	vertical = false
	add_theme_constant_override("separation", int(gap))
	reset_size()
	position = Vector2(x, low - size.y).round()


## Phone: the heroes stand above the capital, from `low` up at the left edge x, `gap` apart.
func stand(x: float, low: float, gap: float) -> void:
	vertical = true
	add_theme_constant_override("separation", int(gap))
	reset_size()
	position = Vector2(x, low - size.y)


## Phone: how tall the heroes stand, `gap` apart.
func tall(gap: float) -> float:
	return figures.size() * (TILE + gap) - gap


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
	alone.text = str(n)
	alone.tooltip_text = tr("Compagnies sans héros\nElles restent sur place : %s.\nClic : les voir l'une après l'autre.") % ", ".join(places_alone().map(func(p: int) -> String: return main.game.provinces[p].name))
