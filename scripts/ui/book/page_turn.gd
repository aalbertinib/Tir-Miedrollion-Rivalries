class_name PageTurn
extends Control
## A leaf of the book going over: the picture of the page left bends, lifts by its outer edge
## and comes down on the other side of the fold, over the live new page. On a phone the sheet
## goes over the side of the screen. Lies under the tabs, takes no click; removes itself.

const TIME := 0.28
const TABS := 104.0        # top of the right page, where the old tabs were
const ACROSS := 20         # strips of the bent leaf
const DOWN := 6
const LAG := 0.42          # how far the fold follows behind the outer edge
const SLANT := 0.12        # the lower corner leads
const LIFT := 0.09         # taller as it rises towards the eye

var _was: ImageTexture     # the page left, as last drawn
var _on := true            # towards the end of the book
var _fold := 0.5           # hinge, share of the width when going on (mirrored when going back)
var _t := 0.0


## The leaf over `area` of the book (its own coordinates), hinged at `fold`.
## Null when nothing can be pictured (headless).
static func make(book: Control, forward: bool, area: Rect2, fold := 0.5) -> PageTurn:
	if DisplayServer.get_name() == "headless" or not book.is_visible_in_tree():
		return null
	var vp := book.get_viewport()
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var xf := vp.get_final_transform() * book.get_global_transform_with_canvas()
	var px := Rect2i(xf * area).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if px.size.x < 8 or px.size.y < 8:
		return null
	var p := PageTurn.new()
	p._on = forward
	p._fold = fold
	img = img.get_region(px)
	if fold > 0.0:
		var edge := ceili(px.size.x / 2.0 + 36.0 * xf.get_scale().x)   # past the shadow of the fold
		img.fill_rect(Rect2i(edge, 0, px.size.x - edge, ceili((TABS - area.position.y) * xf.get_scale().y)), UITheme.VELLUM)
	p._was = ImageTexture.create_from_image(img)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = fold == 0.0
	var at := xf.affine_inverse() * Rect2(px)
	p.position = at.position
	p.size = at.size
	return p


func _process(delta: float) -> void:
	_t += minf(delta, 0.05) / TIME   # a slow first frame does not eat the turn
	if _t >= 1.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _t >= 1.0:
		return
	var way := 1.0 if _on else -1.0
	var hinge := size.x * (_fold if _on else 1.0 - _fold)
	var wide := size.x * (1.0 - _fold)
	var now := (1.0 - pow(1.0 - _t, 1.4)) * (1.0 + LAG + SLANT)
	var pts := PackedVector2Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var backs := PackedColorArray()
	var rim := PackedVector2Array()
	var near := PackedFloat32Array()   # per row, how far the leaf reaches over the other page
	var far := PackedFloat32Array()    # and over its own side
	var high := 0.0
	var turned: Array[bool] = []       # per strip corner: its back is seen
	var clear := 1.0 - smoothstep(0.68, 0.96, _t)   # the new page shows through as it lands
	for j in DOWN + 1:
		var v := float(j) / DOWN
		var x := 0.0
		var z := 0.0
		var least := 0.0
		var most := 0.0
		for i in ACROSS + 1:
			var s := float(i) / ACROSS
			var a := PI * smoothstep(0.0, 1.0, now - LAG * (1.0 - s) - SLANT * (1.0 - v))
			if i > 0:
				x += cos(a) / ACROSS
				z += sin(a) / ACROSS
			var y := 0.5 + (v - 0.5) * (1.0 + LIFT * z)
			pts.append(Vector2(hinge + way * x * wide, y * size.y))
			uvs.append(Vector2((hinge + way * s * wide) / size.x, v))
			tints.append(Color.WHITE.darkened(0.34 * sin(a)))
			backs.append(Color(UITheme.VELLUM.darkened(0.26 * sin(a) + 0.12 * (1.0 - s) * (1.0 - s)), clear))
			turned.append(a > PI / 2.0)
			least = minf(least, x)
			most = maxf(most, x)
			high = maxf(high, z)
		near.append(least)
		far.append(most)
		rim.append(pts[-1])
	if _fold > 0.0:
		_other_page(hinge, way, wide, near)
		_shade(hinge, way * wide, near, -way * (12.0 + 90.0 * high), 0.34 * high)
	_shade(hinge, way * wide, far, way * (12.0 + 90.0 * high), 0.34 * high)
	var front := PackedInt32Array()
	var back := PackedInt32Array()
	for j in DOWN:
		for i in ACROSS:
			var k := j * (ACROSS + 1) + i
			var six := PackedInt32Array([k, k + 1, k + ACROSS + 1, k + 1, k + ACROSS + 2, k + ACROSS + 1])
			if turned[k + 1]:
				back.append_array(six)
			else:
				front.append_array(six)
	if not front.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), front, pts, tints, uvs, PackedInt32Array(), PackedFloat32Array(), _was.get_rid())
	if not back.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), back, pts, backs)
	draw_polyline(rim, Color(UITheme.INK_SOFT, 0.55 * clear), 1.5, true)


## The page left on the other side, as far as the leaf has not come down on it.
func _other_page(hinge: float, way: float, wide: float, near: PackedFloat32Array) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in DOWN + 1:
		var y := float(j) / DOWN
		for x: float in [-1.0, near[j]]:
			pts.append(Vector2(hinge + way * x * wide, y * size.y))
			uvs.append(Vector2(pts[-1].x / size.x, y))
		if j < DOWN:
			idx.append_array([j * 2, j * 2 + 1, j * 2 + 2, j * 2 + 1, j * 2 + 3, j * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, PackedColorArray([Color.WHITE]), uvs, PackedInt32Array(), PackedFloat32Array(), _was.get_rid())


## Shadow falling from the edge of the leaf (its reach per row), `long` pixels to the right
## (left when negative), never past the pages.
func _shade(hinge: float, wide: float, reach: PackedFloat32Array, long: float, deep: float) -> void:
	var pts := PackedVector2Array()
	var tints := PackedColorArray()
	var idx := PackedInt32Array()
	for j in DOWN + 1:
		var x := clampf(hinge + reach[j] * wide, 0.0, size.x)
		var to := clampf(x + long, 0.0, size.x)
		var y := size.y * j / DOWN
		pts.append_array([Vector2(x, y), Vector2(to, y)])
		tints.append_array([Color(UITheme.INK, deep), Color(UITheme.INK, deep * (1.0 - absf(to - x) / absf(long)))])
		if j < DOWN:
			idx.append_array([j * 2, j * 2 + 1, j * 2 + 2, j * 2 + 1, j * 2 + 3, j * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, tints)
