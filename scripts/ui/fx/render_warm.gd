class_name RenderWarm
extends Node
## Phone: draws once, in a tiny hidden viewport, one of each kind of thing the screens draw
## (lines, circles, polygons, boxes, textures, text in every font and size), so the graphics driver
## compiles its shaders and the fonts fill their glyph atlases at launch, not on the first open of a screen.

const SAMPLE := "AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz 0123456789 éèêàçùôî « » ★ → % + − :"

var _vp: SubViewport


## Draws the samples on the next frames, then frees itself; `log` gets the time it took.
static func start(host: Node, log: Callable) -> void:
	var w := RenderWarm.new()
	host.add_child(w)
	w._run(log)


func _run(log: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	_vp = SubViewport.new()
	_vp.size = Vector2i(16, 16)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var c := Sheet.new()
	_vp.add_child(c)
	add_child(_vp)
	var t1 := Time.get_ticks_usec()
	await get_tree().process_frame
	await get_tree().process_frame
	log.call((t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0)
	queue_free()


## What is drawn: the kinds of command the screens use, at a corner of the viewport.
class Sheet extends Control:
	func _draw() -> void:
		var r := Rect2(0, 0, 16, 16)
		var cols := PackedColorArray([UITheme.GOLD, UITheme.INK, UITheme.GOLD_HI, UITheme.INK_SOFT])
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(5, 9), Vector2(10, 3), Vector2(15, 12)])
		draw_rect(r, UITheme.VELLUM)
		draw_rect(r, UITheme.INK, false, 2.0)
		draw_line(Vector2.ZERO, Vector2(16, 16), UITheme.INK, 2.0, true)
		draw_line(Vector2.ZERO, Vector2(16, 8), UITheme.INK, 1.0)
		draw_polyline(pts, UITheme.GOLD, 5.0, true)
		draw_polyline(pts, UITheme.GOLD, 3.0)
		draw_polyline_colors(pts, cols, 2.0, true)
		draw_multiline(pts, UITheme.INK, 1.5)
		draw_circle(Vector2(8, 8), 5.0, UITheme.GOLD, true, -1.0, true)
		draw_circle(Vector2(8, 8), 5.0, UITheme.INK, false, 2.0, true)
		draw_arc(Vector2(8, 8), 6.0, 0.0, 4.0, 12, UITheme.INK, 2.0, true)
		var tri := PackedVector2Array([Vector2(1, 1), Vector2(14, 3), Vector2(7, 14)])
		draw_colored_polygon(tri, UITheme.INK)
		draw_polygon(tri, PackedColorArray([UITheme.GOLD, UITheme.INK, UITheme.GOLD_HI]))
		draw_style_box(UITheme.box(UITheme.VELLUM, 8, Vector4.ZERO, UITheme.INK, 2), r)
		var sb := UITheme.box(UITheme.INK, 8, Vector4.ZERO, UITheme.GOLD, 2)
		sb.shadow_color = UITheme.SHADOW
		sb.shadow_size = 12
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var g := Gradient.new()
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 8
		gt.height = 4
		draw_texture_rect(gt, r, false)
		draw_texture_rect(Icons.tex("home", 16, Color.WHITE), r, false, UITheme.GOLD)
		draw_texture_rect_region(Icons.tex("attack", 16, Color.WHITE), r, Rect2(0, 0, 16, 16))
		draw_set_transform(Vector2(8, 8), 0.5, Vector2(1.2, 0.8))
		draw_rect(Rect2(-4, -4, 8, 8), UITheme.INK_SOFT)
		draw_set_transform(Vector2.ZERO)
		for f: Font in [UITheme.sans, UITheme.sans_bold, UITheme.title_font, UITheme.game_font, UITheme.serif, UITheme.serif_bold, UITheme.serif_italic]:
			if f == null:
				continue
			for fs: int in [UITheme.FS_SMALL, UITheme.FS_NOTE, UITheme.FS_BODY, UITheme.FS_VALUE, UITheme.FS_H3, UITheme.FS_H2, UITheme.FS_H1, UITheme.FS_TITLE]:
				draw_string(f, Vector2(0, 8), RenderWarm.SAMPLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.INK)
		draw_string_outline(UITheme.sans_bold, Vector2(0, 8), RenderWarm.SAMPLE, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_SMALL, 6, UITheme.BG)
