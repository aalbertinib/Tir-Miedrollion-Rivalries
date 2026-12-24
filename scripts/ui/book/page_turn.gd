class_name PageTurn
extends Control
## A leaf of the book going over: the picture of the pages left lies on the new ones, one half
## folds to the spine, then the other half is covered. Lies under the tabs; removes itself.

const TIME := 0.3
const TABS := 104.0        # top of the right page, where the old tabs were

var _was: ImageTexture     # the pages left, as last drawn
var _on := true            # towards the end of the book
var _t := 0.0


## Null when nothing can be pictured (headless).
static func make(book: Control, forward: bool) -> PageTurn:
	if DisplayServer.get_name() == "headless" or not book.is_visible_in_tree():
		return null
	var vp := book.get_viewport()
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var xf := vp.get_final_transform() * book.get_global_transform_with_canvas()
	var px := Rect2i(xf * Rect2(Vector2.ZERO, book.size).grow(-BookFrame.BINDING))
	if px.size.x < 8 or px.size.y < 8 or not Rect2i(Vector2i.ZERO, img.get_size()).encloses(px):
		return null
	var p := PageTurn.new()
	p._on = forward
	img = img.get_region(px)
	var half := floori(px.size.x / 2.0)
	var edge := ceili(half + 36.0 * xf.get_scale().x)   # past the shadow of the fold
	img.fill_rect(Rect2i(edge, 0, px.size.x - edge, ceili((TABS - BookFrame.BINDING) * xf.get_scale().y)), UITheme.VELLUM)
	p._was = ImageTexture.create_from_image(img)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: Side in [SIDE_LEFT, SIDE_TOP]:
		p.set_offset(side, BookFrame.BINDING)
	for side: Side in [SIDE_RIGHT, SIDE_BOTTOM]:
		p.set_offset(side, -BookFrame.BINDING)
	return p


func _process(delta: float) -> void:
	_t += minf(delta, 0.05) / TIME   # a slow first frame does not eat the turn
	if _t >= 1.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _t >= 1.0:
		return
	var half := size.x / 2.0
	var k := smoothstep(0.0, 1.0, _t) * 2.0
	if k < 1.0:   # the leaf folds to the spine, the other page has not moved
		_half(not _on, half)
		var wide := half * cos(k * PI / 2.0)
		_shade(half + (wide if _on else -wide), 46.0 if _on else -46.0)
		_leaf(_on, wide, 0.3 * k)
	else:         # it comes down on the other side
		var bare := half * (1.0 - sin((k - 1.0) * PI / 2.0))
		_half(not _on, bare)
		_shade(bare if _on else size.x - bare, 46.0 if not _on else -46.0)


## Old page (right or left), only `wide` pixels from its outer edge.
func _half(right: bool, wide: float) -> void:
	var r := Rect2(size.x - wide if right else 0.0, 0.0, wide, size.y)
	draw_texture_rect_region(_was, r, _src(r))


## Old page squeezed against the spine.
func _leaf(right: bool, wide: float, dark: float) -> void:
	var half := size.x / 2.0
	var r := Rect2(half if right else half - wide, 0.0, wide, size.y)
	draw_texture_rect_region(_was, r, _src(Rect2(half if right else 0.0, 0.0, half, size.y)), Color.WHITE.darkened(dark))


func _src(r: Rect2) -> Rect2:
	var s := _was.get_size() / size
	return Rect2(r.position * s, r.size * s)


## Shadow falling from x, `long` pixels to the right (left when negative).
func _shade(x: float, long: float) -> void:
	var dark := Color(UITheme.INK, 0.4)
	var clear := Color(UITheme.INK, 0.0)
	var to := clampf(x + long, 0.0, size.x)
	if absf(to - x) < 1.0:
		return
	draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(to, 0), Vector2(to, size.y), Vector2(x, size.y)]), PackedColorArray([dark, clear, clear, dark]))
