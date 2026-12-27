class_name Paint
extends RefCounted
## Drawing helpers shared by the components of the kit: every function draws on the
## CanvasItem given, inside its _draw(). No state, no layout.

## Painted diamond: from its middle to where an icon must stop, in widths of it.
const DIAMOND_IN := 0.38
const DRAWN_IN := 0.4     # largest drawing in it, in widths too
const FOLDS: Array[float] = [-0.12, 0.0, 0.04, 0.0, -0.04, 0.0, -0.12]   # light across a hanging cloth, odd: the middle is a point
const DASH := 6.0        # dashed outline: a dash and the space after it
const DASH_GAP := 4.5


## Text on one line; at: left end of the baseline box top. align: horizontal alignment in w (-1: free).
static func text(ci: CanvasItem, at: Vector2, t: String, font: Font, fs: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, halo := false) -> void:
	var base := at + Vector2(0, font.get_ascent(fs))
	if halo:   # over the map: a dark edge keeps the word readable on any ground
		ci.draw_string_outline(font, base, t, align, w, fs, 6, Color(UITheme.BG, 0.85))
	ci.draw_string(font, base, t, align, w, fs, col)


static func width(t: String, font: Font, fs: int) -> float:
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Icon centred on c. shade: a picture too in shades of col (Icons.tex).
static func icon(ci: CanvasItem, c: Vector2, name: String, px: int, col: Color, shade := false) -> void:
	if Icons.painted(name):
		px = int(px * 1.2)   # finer than a drawing: a little larger
	ci.draw_texture_rect(Icons.tex(name, px, col, shade), Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false)


## Painted diamond behind an icon, `wide` across, centred on c. light: its tint; fill: plain colour inside its frame.
static func diamond(ci: CanvasItem, c: Vector2, wide: float, light := Color.WHITE, fill := Color(0, 0, 0, 0)) -> void:
	ci.draw_texture_rect(Icons.tex("diamond", int(ceilf(wide / 16.0)) * 16, Color.WHITE), Rect2(c - Vector2(wide, wide) / 2.0, Vector2(wide, wide)), false, light)
	if fill.a > 0.0:
		ci.draw_colored_polygon(rhomb(c, wide * 0.4), fill)


static func rhomb(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])


## Icon as large as fits a diamond, corner to middle `reach`, centred on c.
static func icon_in(ci: CanvasItem, c: Vector2, name: String, reach: float, col: Color) -> void:
	var s := Icons.span(name)
	var px := 2.0 * reach / s.z
	if not Icons.painted(name):
		px = minf(px, reach / DIAMOND_IN * DRAWN_IN)
	ci.draw_texture_rect(Icons.tex(name, ceili(px / 8.0) * 8, col), Rect2(c - (Vector2(1, 1) + Vector2(s.x, s.y)) * px / 2.0, Vector2(px, px)), false)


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
		icon(ci, c, icon_name, int(r * 1.05), UITheme.COIN_INK, true)
	else:
		var fs := int(r * (0.95 if t.length() < 3 else 0.75))
		text(ci, c - Vector2(r, UITheme.sans_bold.get_height(fs) / 2.0), t, UITheme.sans_bold, fs, UITheme.COIN_INK, r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)


## Plate of a capital's name: pointed ends inside r, a gold line on a dark edge. k: scale of its lines.
static func name_plate(ci: CanvasItem, r: Rect2, dye: Color, line: Color, k := 1.0) -> void:
	var tip := 7.0 * k
	var mid := r.get_center().y
	var pts := PackedVector2Array([r.position + Vector2(tip, 0), Vector2(r.end.x - tip, r.position.y), Vector2(r.end.x, mid),
		r.end - Vector2(tip, 0), Vector2(r.position.x + tip, r.end.y), Vector2(r.position.x, mid)])
	ci.draw_colored_polygon(pts, dye)
	pts.append_array([pts[0], pts[1]])   # past the start: the first corner is joined too
	ci.draw_polyline(pts, UITheme.BG, 5.0 * k, true)
	ci.draw_polyline(pts, line, 2.0 * k, true)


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
		icon(ci, c, "heart", px, col if i < pv else Color(col.darkened(0.25), 0.5))


## Cloth hanging in r: dyed, its foot cut in a swallowtail `cut` px deep.
static func cloth(ci: CanvasItem, r: Rect2, dye: Color, cut: float) -> void:
	var top := PackedVector2Array()
	var foot := PackedVector2Array()
	for i in FOLDS.size():
		var u := i / float(FOLDS.size() - 1)
		var x := r.position.x + r.size.x * u
		top.append(Vector2(x, r.position.y))
		foot.append(Vector2(x, r.end.y - cut * (1.0 - absf(u * 2.0 - 1.0))))
	if cut > 0.0:
		dyed(ci, top, foot, dye, FOLDS, 0.35)
	else:
		dyed(ci, top, foot, dye, FOLDS)


## Dyed cloth between two edges, point facing point: plain colour, softly shaded by `shades`
## from one pair to the next. No picture, so nothing to stretch. drop: strength of its shadow.
static func dyed(ci: CanvasItem, a: PackedVector2Array, b: PackedVector2Array, dye: Color, shades: Array[float], drop := 0.0) -> void:
	var back := b.duplicate()
	back.reverse()
	var rim := a + back
	if drop > 0.0:
		ci.draw_colored_polygon(Transform2D(0.0, Vector2(0, 5)) * rim, Color(0, 0, 0, drop))
	var tone: Array[Color] = []
	for k in shades:
		tone.append(dye.lightened(k) if k > 0.0 else dye.darkened(-k))
	for i in a.size() - 1:
		ci.draw_polygon(PackedVector2Array([a[i], a[i + 1], b[i + 1], b[i]]), PackedColorArray([tone[i], tone[i + 1], tone[i + 1], tone[i]]))
	if drop > 0.0:
		rim.append(rim[0])
		var dark := UITheme.contrast(dye, UITheme.BG) < 1.6   # lost on the slate: light edge
		ci.draw_polyline(rim, dye.lightened(0.35) if dark else dye.darkened(0.25), 1.5, true)


## Small round sign on a corner: why something is out of reach, or its state.
static func badge(ci: CanvasItem, c: Vector2, icon_name: String, ground: Color, ink: Color, r := 12.0) -> void:
	ci.draw_circle(c, r, ink, true, -1.0, true)
	ci.draw_circle(c, r - 1.5, ground, true, -1.0, true)
	icon(ci, c, icon_name, int(r * (1.35 if Icons.painted(icon_name) else 1.15)), ink, true)


## Dashed outline of a rounded rectangle: something free, or that cannot be used now. Same
## drawing on opposite sides: whole corners, then even dashes between them.
static func dashed_box(ci: CanvasItem, r: Rect2, radius: float, col: Color, w := 2.0) -> void:
	r = snapped_box(ci, r)
	for k in 4:
		var c := Vector2(r.position.x + radius if k in [2, 3] else r.end.x - radius, r.position.y + radius if k in [0, 3] else r.end.y - radius)
		var arc := PackedVector2Array()
		for i in 7:
			arc.append(c + Vector2.from_angle(-PI / 2.0 + k * PI / 2.0 + i * PI / 12.0) * radius)
		ci.draw_polyline(arc, col, w, true)
		# the side that follows this corner, clockwise
		var along := Vector2.from_angle(k * PI / 2.0 + PI / 2.0)
		var side := (r.size.y if k in [0, 2] else r.size.x) - radius * 2.0
		var n := maxi(1, roundi((side - DASH_GAP) / (DASH + DASH_GAP)))
		var unit := side / (n * DASH + (n + 1) * DASH_GAP)
		for i in n:
			var a := arc[6] + along * unit * (DASH_GAP + i * (DASH + DASH_GAP))
			ci.draw_line(a, a + along * unit * DASH, col, w, true)


## r moved and sized to whole pixels of the screen: boxes in a row all look the same at any
## window size. Left as it is when tilted.
static func snapped_box(ci: CanvasItem, r: Rect2) -> Rect2:
	var t := ci.get_viewport().get_final_transform() * ci.get_global_transform_with_canvas()
	var k := t.get_scale()
	if absf(t.get_rotation()) > 0.001 or k.x < 0.01 or k.y < 0.01:
		return r
	return Rect2(t.affine_inverse() * (t * r.position).round(), (r.size * k).round() / k)
