class_name BookFrame
extends Control
## The open book: leather binding, two vellum pages and the shadow of the fold.

const BINDING := 12.0
const LEATHER := Color("#5c2a1c")

var plain := false        # phone: a sheet to the edges, without binding nor fold
var fold := true          # false: one page, a thin line between its two parts (inset, gap, share)
var inset := 0.0
var gap := 0.0
var share := 0.5
var _shadow: StyleBoxFlat
var _fold: GradientTexture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shadow = UITheme.box(LEATHER, 8, Vector4.ZERO, LEATHER.darkened(0.45), 2)
	_shadow.shadow_color = UITheme.SHADOW
	_shadow.shadow_size = 26
	_shadow.shadow_offset = Vector2(0, 10)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(UITheme.INK, 0.0), Color(UITheme.INK, 0.2), Color(UITheme.INK, 0.0)])
	_fold = GradientTexture2D.new()
	_fold.gradient = g
	_fold.width = 64
	_fold.height = 4


func _draw() -> void:
	if plain:
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.VELLUM)
		return
	draw_style_box(_shadow, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-BINDING), UITheme.VELLUM)
	if fold:
		draw_texture_rect(_fold, Rect2(size.x / 2.0 - 18.0, BINDING, 36.0, size.y - BINDING * 2.0), false)
	else:
		var x := inset + (size.x - inset * 2.0 - gap) * share + gap / 2.0
		draw_line(Vector2(x, BINDING + 24.0), Vector2(x, size.y - BINDING - 24.0), UITheme.INK_LINE, 1.5)
