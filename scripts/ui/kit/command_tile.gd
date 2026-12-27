class_name CommandTile
extends KitButton
## A command as an icon with its name under it. TILE (rounded square) opens, sets or goes
## back; TOKEN (round counter) is an order on the map, that can be undone or refused.

enum Shape { TILE, TOKEN }

var shape := Shape.TILE
var icon := ""
var caption := ""
var sub := ""            # second line, secondary
var danger := false
var side := 54.0         # icon box
var count := ""          # red counter on the corner (unread news)
var halo := false        # over the map: words on a dark plate
var inside := ""         # TOKEN: figure under the icon (chances of an attack)
var hue := Color(0, 0, 0, 0)   # TOKEN: its ground, for the order that matters most
var flat := false         # phone: icon and name on one line
var lean := false         # icon at the left end of its name, for the side of a screen
var short := false        # flat: the icon alone, the name is in the bubble
var help := false        # rules and calculation: steel blue, apart from the exits
var keycap := ""         # shortcut under the icon, instead of the name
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
	t.side = 62.0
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
	if caption == "" and keycap != "":
		return Vector2(maxf(side, Paint.width(keycap, UITheme.sans_bold, UITheme.FS_SMALL) + 14.0), side + 30.0)
	if caption == "":
		return Vector2(side, side) if bare else Vector2(maxf(side, UITheme.HIT), maxf(side, UITheme.HIT))
	var f := UITheme.sans_bold
	var w := side
	for line: String in caption.split("\n") + sub.split("\n"):
		w = maxf(w, Paint.width(line, f, UITheme.FS_SMALL))
	var n := caption.split("\n").size() + (sub.split("\n").size() if sub != "" else 0)
	return Vector2(maxf(w + (12.0 if halo else 4.0), UITheme.HIT), side + 5.0 + n * f.get_height(UITheme.FS_SMALL))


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
		Paint.icon(self, c - Vector2(0, side * 0.16), icon, int(side * 0.36), ink)
		var fh := UITheme.sans_bold.get_height(UITheme.FS_SMALL)
		Paint.text(self, Vector2(c.x - side / 2.0, c.y + side * 0.2 - fh / 2.0), inside, UITheme.sans_bold, UITheme.FS_SMALL, ink, side, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		Paint.icon(self, c, icon, int(side * 0.52), ink)
	if has_focus(true):
		var focus := UITheme.kit(self, "focus")
		if shape == Shape.TOKEN:
			draw_arc(c, side / 2.0 + 5.0, 0, TAU, 48, focus, 3.0, true)
		else:
			draw_style_box(get_theme_stylebox("focus", "Button"), box)
	if keycap != "":
		_paint_keycap(off)
	var corner := box.position + Vector2(side - (6.0 if shape == Shape.TOKEN else 2.0), 6.0 if shape == Shape.TOKEN else 2.0)
	_paint_lock(corner)
	if count != "":
		draw_circle(corner, 12.0, UITheme.WAX, true, -1.0, true)
		Paint.text(self, corner - Vector2(12, 10), count, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.IVORY, 24.0, HORIZONTAL_ALIGNMENT_CENTER)
	_paint_words(word)


func _paint_keycap(off: Vector2) -> void:
	var kw := Paint.width(keycap, UITheme.sans_bold, UITheme.FS_SMALL) + 14.0
	var kr := Rect2(Vector2((size.x - kw) / 2.0, side + 8.0) + off, Vector2(kw, 24.0))
	draw_style_box(UITheme.box(Color(UITheme.SUNKEN, 0.92), 6, Vector4.ZERO, UITheme.OFF_LINE, 1), kr)
	Paint.text(self, kr.position, keycap, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.MUTED, kw, HORIZONTAL_ALIGNMENT_CENTER)


func _paint_flat() -> void:
	var on := toggle_mode and button_pressed
	var ink := UITheme.kit(self, "off" if disabled else "chosen_ink" if on else "danger" if danger else "text")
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
	var y := side + 5.0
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
	var r := side / 2.0
	draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.4), true, -1.0, true)
	if disabled:
		draw_circle(c, r, Color("#20272f"), true, -1.0, true)
		for i in 16:
			draw_arc(c, r - 1.5, TAU * i / 16.0, TAU * (i + 0.6) / 16.0, 5, UITheme.OFF_LINE, 2.5, true)
		return
	draw_circle(c, r, UITheme.GOLD if hot else UITheme.TOKEN_RIM, true, -1.0, true)
	if hue.a > 0.0:
		draw_circle(c, r - 2.0, hue.lightened(0.12) if hot else hue, true, -1.0, true)
		return
	draw_circle(c, r - 3.0, Color("#e9dcbc") if on else (UITheme.TOKEN_HI if hot else UITheme.TOKEN), true, -1.0, true)

