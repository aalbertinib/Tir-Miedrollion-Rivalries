class_name Mark
extends Control
## Small drawn sign inside a layout: a house's counter, a coin with its number, a row of
## hearts or diamonds, a figure. Shows a bubble; `clicked` makes it a link.

signal clicked

enum Kind { HOUSE, COIN, HEARTS, PIPS, FIGURE, ICON }

var kind := Kind.HOUSE
var house := ""
var text := ""
var icon := ""
var n := 0
var most := 0
var px := 34.0
var tex: Texture2D
var dye := Color(0, 0, 0, 0)    # FIGURE: a disc of this colour behind
var mirrored := false
var tint := Color(0, 0, 0, 0)   # ICON: its colour; none: the text's


static func of_house(f: String, side := 34.0, tip := "") -> Mark:
	var m := _new(Kind.HOUSE, side, tip)
	m.house = f
	return m


## A coin: a number, or an icon instead.
static func coin(t: String, side := 40.0, tip := "", icon_name := "") -> Mark:
	var m := _new(Kind.COIN, side, tip)
	m.text = t
	m.icon = icon_name
	return m


static func hearts(pv: int, m_pv: int, side := 18.0) -> Mark:
	var m := _new(Kind.HEARTS, side, Lang.t("Points de vie\n%d sur %d.") % [pv, m_pv])
	m.n = pv
	m.most = m_pv
	return m


static func figure(t: Texture2D, side := 110.0, tip := "", flip := false) -> Mark:
	var m := _new(Kind.FIGURE, side, tip)
	m.tex = t
	m.mirrored = flip
	m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return m


static func sign(icon_name: String, side := 24.0, tip := "", col := Color(0, 0, 0, 0)) -> Mark:
	var m := _new(Kind.ICON, side, tip)
	m.icon = icon_name
	m.tint = col
	return m


static func _new(k: Kind, side: float, tip: String) -> Mark:
	var m := Mark.new()
	m.kind = k
	m.px = side
	m.tooltip_text = tip
	m.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return m


## A click calls cb.
func linked(cb: Callable) -> Mark:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clicked.connect(cb)
	return self


func _get_minimum_size() -> Vector2:
	if kind == Kind.HEARTS:
		return Vector2(most * (px + 4.0) - 4.0, px)
	return Vector2(px, px)


func _gui_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not clicked.get_connections().is_empty():
		clicked.emit()
		accept_event()


func _draw() -> void:
	var c := size / 2.0
	match kind:
		Kind.HOUSE:
			Paint.house_disc(self, c, house, px / 2.0)
		Kind.COIN:
			Paint.coin(self, c, px / 2.0, text, icon)
		Kind.HEARTS:
			Paint.hearts(self, Vector2(0, (size.y - px) / 2.0), n, most, int(px), UITheme.kit(self, "ground") == UITheme.VELLUM)
		Kind.FIGURE:
			if dye.a > 0.0:
				draw_circle(c, px / 2.0, dye, true, -1.0, true)
			if tex:
				draw_set_transform(c, 0.0, Vector2(-1 if mirrored else 1, 1))
				draw_texture_rect(tex, Rect2(-Vector2(px, px) / 2.0, Vector2(px, px)), false)
				draw_set_transform(Vector2.ZERO)
		Kind.ICON:
			Paint.icon(self, c, icon, int(px), tint if tint.a > 0.0 else UITheme.kit(self, "text"))
