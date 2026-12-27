class_name CommandTile
extends KitButton
## A command as an icon with its name under it. TILE (rounded square) opens, sets or goes
## back; TOKEN (painted diamond) is an order on the map, that can be undone or refused.

enum Shape { TILE, TOKEN }

var shape := Shape.TILE
var icon := ""
var caption := ""
var sub := ""            # second line, secondary
var danger := false
var side := 54.0         # icon box; TOKEN: its diamond, tip to tip
var count := ""          # red counter on the corner (unread news)
var halo := false        # over the map: words on a dark plate
var inside := ""         # TOKEN: figure under the icon (chances of an attack)
var hue := Color(0, 0, 0, 0)   # TOKEN: its ground, for the order that matters most
var flat := false         # phone: icon and name on one line
var lean := false         # icon at the left end of its name, for the side of a screen
var short := false        # flat: the icon alone, the name is in the bubble
var help := false        # rules and calculation: steel blue, apart from the exits
var bare := false        # small: may be less than UITheme.HIT, `touch` makes up for it


## Tile: icon, name under it, action; body: sentence of its bubble; key: Keybinds action.
static func make(icon_name: String, name_under: String, cb: Callable, body := "", why := "", key := "") -> CommandTile:
	var t := CommandTile.new()
	t.icon = icon_name
	t.caption = name_under
	t.pressed.connect(cb)
	t.say(name_under, body, key)
	t.refuse(why)
	return t


## Order token for the ring around a place of the map.
static func token(icon_name: String, name_under: String, cb: Callable, body := "", why := "", key := "") -> CommandTile:
	var t := make(icon_name, name_under, cb, body, why, key)
	t.shape = Shape.TOKEN
	t.side = 92.0
	t.halo = true
	return t


## The same tile in red: it erases or makes someone leave; always asks before acting.
func red() -> CommandTile:
	danger = true
	return self


## Steel blue: it opens a rule or a calculation, not an exit or an order.
func helped() -> CommandTile:
	help = true
	return self


func sized(s: float) -> CommandTile:
	side = s
	update_minimum_size()
	return self


func toggled_on(on: bool) -> CommandTile:
	toggle_mode = true
	set_pressed_no_signal(on)
	return self


func set_caption(t: String) -> void:
	if t != caption:
		caption = t
		update_minimum_size()
		queue_redraw()


func named() -> bool:
	return caption != ""


## Icon and name on one line (a phone has more width than height).
func laid_flat(icon_alone := false) -> CommandTile:
	flat = true
	short = icon_alone
	update_minimum_size()
	return self


func _get_minimum_size() -> Vector2:
	if flat:
		return Vector2(46.0 if short else 50.0 + Paint.width(caption, UITheme.sans_bold, UITheme.FS_SMALL), 46.0)
	if caption == "":
		return Vector2(side, side) if bare else Vector2(maxf(side, UITheme.HIT), maxf(side, UITheme.HIT))
	var f := UITheme.sans_bold
	var w := side
	for line: String in caption.split("\n") + sub.split("\n"):
		w = maxf(w, Paint.width(line, f, UITheme.FS_SMALL))
	var n := caption.split("\n").size() + (sub.split("\n").size() if sub != "" else 0)
	return Vector2(maxf(w + (12.0 if halo else 4.0), UITheme.HIT), side + (1.0 if shape == Shape.TOKEN else 5.0) + n * f.get_height(UITheme.FS_SMALL))


## What it covers and answers to: its box, or its diamond and the words under it.
func outline(grown := 0.0) -> Array[PackedVector2Array]:
	if shape != Shape.TOKEN or flat:
		return [_corners(Rect2(Vector2.ZERO, size).grow(grown))]
	var out: Array[PackedVector2Array] = [Paint.rhomb(Vector2(size.x, side) / 2.0, side / 2.0 + grown * 1.4)]
	if caption != "":
		var w := 0.0
		for line in caption.split("\n"):
			w = maxf(w, Paint.width(line, UITheme.sans_bold, UITheme.FS_SMALL))
		out.append(_corners(Rect2((size.x - w) / 2.0 - 6.0, side, w + 12.0, size.y - side).grow(grown)))
	return out


static func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _has_point(p: Vector2) -> bool:
	return outline(touch).any(func(o: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, o))


func _paint(off: Vector2) -> void:
	if flat:
		_paint_flat()
		return
	var box := Rect2(Vector2(0.0 if lean else (size.x - side) / 2.0, 0) + off, Vector2(side, side))
	var c := box.get_center()
	var hot := _lift > 0.01
	var on := toggle_mode and button_pressed
	var ink := UITheme.kit(self, "text")
	var word := ink
	if shape == Shape.TOKEN:
		ink = UITheme.INK if on or hue == UITheme.GOLD else UITheme.TEXT
		word = UITheme.TEXT if halo else word
	elif on:
		ink = UITheme.kit(self, "chosen_ink")
	elif help and not disabled:
		ink = UITheme.kit(self, "help_ink")
		word = UITheme.kit(self, "text")
	elif danger:
		ink = UITheme.kit(self, "danger")
		word = ink
	if disabled:
		ink = UITheme.DISABLED if shape == Shape.TOKEN else UITheme.kit(self, "off")
		word = Color("#c3cbd2") if halo else ink
	if shape == Shape.TOKEN:
		_paint_token(c, on, hot)
	else:
		_paint_tile(box, on, hot)
	if inside != "":
		Paint.icon_in(self, c - Vector2(0, side * 0.15), icon, side * (Paint.DIAMOND_IN - 0.15), ink)
		var fh := UITheme.sans_bold.get_height(UITheme.FS_SMALL)
		Paint.text(self, Vector2(c.x - side / 2.0, c.y + side * 0.08 - fh / 2.0), inside, UITheme.sans_bold, UITheme.FS_SMALL, ink, side, HORIZONTAL_ALIGNMENT_CENTER)
	elif shape == Shape.TOKEN:
		Paint.icon_in(self, c, icon, side * Paint.DIAMOND_IN, ink)
	else:
		Paint.icon(self, c, icon, int(side * (0.62 if Icons.painted(icon) else 0.52)), ink)
	if has_focus(true):
		var focus := UITheme.kit(self, "focus")
		if shape == Shape.TOKEN:
			var ring := Paint.rhomb(c, side / 2.0 + 4.0)
			ring.append(ring[0])
			draw_polyline(ring, focus, 3.0, true)
		else:
			draw_style_box(get_theme_stylebox("focus", "Button"), box)
	var corner := c + Vector2(1, -1) * (side / 4.0 + 10.0) if shape == Shape.TOKEN else box.position + Vector2(side - 2.0, 2.0)   # beside the diamond, off its edge
	_paint_lock(corner)
	if count != "":
		draw_circle(corner, 12.0, UITheme.WAX, true, -1.0, true)
		Paint.text(self, corner - Vector2(12, 10), count, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.IVORY, 24.0, HORIZONTAL_ALIGNMENT_CENTER)
	_paint_words(word)


func _paint_flat() -> void:
	var on := toggle_mode and button_pressed
	var ink := UITheme.kit(self, "off" if disabled else "chosen_ink" if on else "help_ink" if help else "danger" if danger else "text")
	var box := Rect2(Vector2.ZERO, size)
	_paint_tile(box, on, _lift > 0.01)
	Paint.icon(self, Vector2(23.0, size.y / 2.0), icon, 22, ink)
	if not short:
		Paint.text(self, Vector2(40.0, (size.y - UITheme.sans_bold.get_height(UITheme.FS_SMALL)) / 2.0), caption, UITheme.sans_bold, UITheme.FS_SMALL, ink)
	if has_focus(true):
		draw_style_box(get_theme_stylebox("focus", "Button"), box)
	_paint_lock(Vector2(size.x - 4.0, 4.0))


func _paint_words(word: Color) -> void:
	if caption == "":
		return
	var y := side + (1.0 if shape == Shape.TOKEN else 5.0)
	if halo:
		_paint_plate(y)
	var lh := UITheme.sans_bold.get_height(UITheme.FS_SMALL)
	for line in caption.split("\n"):
		Paint.text(self, Vector2(0, y), line, UITheme.sans_bold, UITheme.FS_SMALL, word, size.x, HORIZONTAL_ALIGNMENT_CENTER)
		y += lh
	if sub != "":
		for line in sub.split("\n"):
			Paint.text(self, Vector2(0, y), line, UITheme.sans, UITheme.FS_SMALL, UITheme.MUTED if halo else UITheme.kit(self, "muted"), size.x, HORIZONTAL_ALIGNMENT_CENTER)
			y += lh


## Dark ground under the name: no province name shows through it.
func _paint_plate(y: float) -> void:
	var w := 0.0
	var lines := caption.split("\n") + (sub.split("\n") if sub != "" else PackedStringArray())
	for t in lines:
		w = maxf(w, Paint.width(t, UITheme.sans_bold, UITheme.FS_SMALL))
	var r := Rect2((size.x - w) / 2.0 - 6.0, y, w + 12.0, lines.size() * UITheme.sans_bold.get_height(UITheme.FS_SMALL) + 1.0)
	draw_style_box(UITheme.box(UITheme.PLATE, 6, Vector4.ZERO), r)


func _paint_tile(box: Rect2, on: bool, hot: bool) -> void:
	if disabled:
		Paint.dashed_box(self, box.grow(-1), UITheme.R_CTRL, UITheme.kit(self, "off_line"))
		return
	var fill := UITheme.kit(self, "chosen" if on else ("fill_down" if _lift < -0.01 else ("fill_hi" if hot else "fill")))
	var edge := UITheme.kit(self, "focus") if hot else UITheme.kit(self, "danger_line" if danger else "edge")
	if help and not on:
		fill = UITheme.kit(self, "help_down" if _lift < -0.01 else ("help_hi" if hot else "help"))
		edge = UITheme.kit(self, "help_edge")
	var sb := UITheme.box(fill, UITheme.R_CTRL, Vector4.ZERO, edge, 2)
	if hot or halo:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, box)


func _paint_token(c: Vector2, on: bool, hot: bool) -> void:
	Paint.diamond(self, c + Vector2(0, 4), side, Color(0, 0, 0, 0.4))
	if disabled:
		Paint.diamond(self, c, side, Color("#8a939c"))
	elif on or hue.a > 0.0:
		var dye := hue if hue.a > 0.0 else Color("#e9dcbc")
		Paint.diamond(self, c, side, Color.WHITE, dye.lightened(0.12) if hot else dye)
	else:
		Paint.diamond(self, c, side, Color(1.35, 1.3, 1.2) if hot else Color.WHITE)
