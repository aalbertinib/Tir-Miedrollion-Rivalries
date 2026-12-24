class_name Paint
extends RefCounted
## Drawing helpers shared by the components of the kit: every function draws on the
## CanvasItem given, inside its _draw(). No state, no layout.

const CLOTH := preload("res://assets/ui/drap.png")


## Text on one line; at: left end of the baseline box top. align: horizontal alignment in w (-1: free).
static func text(ci: CanvasItem, at: Vector2, t: String, font: Font, fs: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, halo := false) -> void:
	var base := at + Vector2(0, font.get_ascent(fs))
	if halo:   # over the map: a dark edge keeps the word readable on any ground
		ci.draw_string_outline(font, base, t, align, w, fs, 6, Color(UITheme.BG, 0.85))
	ci.draw_string(font, base, t, align, w, fs, col)


static func width(t: String, font: Font, fs: int) -> float:
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Icon (Icons.SHAPES) centred on c.
static func icon(ci: CanvasItem, c: Vector2, name: String, px: int, col: Color) -> void:
	ci.draw_texture_rect(Icons.tex(name, px, col), Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false)


## Emblem of a house in one flat colour, centred on c.
static func crest(ci: CanvasItem, c: Vector2, f: String, px: float, col := UITheme.IVORY) -> void:
	var r := Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px))
	if Look.has_crest(f):
		ci.draw_texture_rect(Look.tex("res://assets/houses/%s.png" % f), r, false, col)
	else:
		ci.draw_texture_rect(Icons.tex(Look.emblem_icon(f), int(px), Color.WHITE), r, false, col)


## Round counter in a house's dye with its emblem.
static func house_disc(ci: CanvasItem, c: Vector2, f: String, r: float, rim := UITheme.INK) -> void:
	ci.draw_circle(c, r, rim, true, -1.0, true)
	ci.draw_circle(c, r - 2.0, Look.col(f), true, -1.0, true)
	crest(ci, c, f, r * 1.25)


## Coin with a number (or a sign) on it.
static func coin(ci: CanvasItem, c: Vector2, r: float, t: String, icon_name := "") -> void:
	ci.draw_circle(c + Vector2(0, 2), r, UITheme.SHADOW, true, -1.0, true)
	ci.draw_circle(c, r, UITheme.COIN_RIM, true, -1.0, true)
	ci.draw_circle(c, r - 2.0, UITheme.COIN.lightened(0.25), true, -1.0, true)
	ci.draw_circle(c, r - 4.5, UITheme.COIN, true, -1.0, true)
	if icon_name != "":
		icon(ci, c, icon_name, int(r * 1.05), UITheme.COIN_INK)
	else:
		var fs := int(r * (0.95 if t.length() < 3 else 0.75))
		text(ci, c - Vector2(r, UITheme.sans_bold.get_height(fs) / 2.0), t, UITheme.sans_bold, fs, UITheme.COIN_INK, r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)


## Row or column of diamonds: n filled out of m.
static func pips(ci: CanvasItem, at: Vector2, n: int, m: int, col: Color, s := 6.0, down := true) -> void:
	var step := Vector2(0, s * 2.1) if down else Vector2(s * 2.1, 0)
	for i in m:
		var c := at + step * i
		var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)])
		if i < n:
			ci.draw_colored_polygon(pts, col)
		pts.append(pts[0])
		ci.draw_polyline(pts, col, 1.5, true)


## Hearts: pv full out of m.
static func hearts(ci: CanvasItem, at: Vector2, pv: int, m: int, px := 16, on_vellum := false) -> void:
	var col := UITheme.INK_DANGER if on_vellum else Color("#e2604f")
	for i in m:
		var c := at + Vector2(px / 2.0 + i * (px + 4.0), px / 2.0)
		icon(ci, c, "heart" if i < pv else "heart_line", px, col)


## Cloth hanging in r: dyed, folded, its foot cut in a swallowtail `cut` px deep.
static func cloth(ci: CanvasItem, r: Rect2, dye: Color, cut: float) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.get_center().x, r.end.y - cut), Vector2(r.position.x, r.end.y)])
	var shade := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in pts:
		shade.append(p + Vector2(0, 5))
		uv.append(Vector2((p.x - r.position.x) / r.size.x, (p.y - r.position.y) / 300.0))
	ci.draw_colored_polygon(shade, Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(pts, dye.lightened(0.12), uv, CLOTH)


## Small round sign on a corner: why something is out of reach, or its state.
static func badge(ci: CanvasItem, c: Vector2, icon_name: String, ground: Color, ink: Color, r := 12.0) -> void:
	ci.draw_circle(c, r, ink, true, -1.0, true)
	ci.draw_circle(c, r - 1.5, ground, true, -1.0, true)
	icon(ci, c, icon_name, int(r * 1.15), ink)


## Dashed outline of a rounded rectangle: something that cannot be used now.
static func dashed_box(ci: CanvasItem, r: Rect2, radius: float, col: Color, w := 2.0) -> void:
	var pts := PackedVector2Array()
	for k in 4:
		var c := Vector2(r.position.x + radius if k in [2, 3] else r.end.x - radius, r.position.y + radius if k in [0, 3] else r.end.y - radius)
		for i in 7:
			var a := -PI / 2.0 + k * PI / 2.0 + i * PI / 12.0
			pts.append(c + Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	var left := 6.0
	var on := true
	for i in pts.size() - 1:
		var a := pts[i]
		var rest := a.distance_to(pts[i + 1])
		while rest > 0.01:
			var step := minf(left, rest)
			var b := a.move_toward(pts[i + 1], step)
			if on:
				ci.draw_line(a, b, col, w, true)
			a = b
			rest -= step
			left -= step
			if left <= 0.01:
				on = not on
				left = 6.0 if on else 4.5
