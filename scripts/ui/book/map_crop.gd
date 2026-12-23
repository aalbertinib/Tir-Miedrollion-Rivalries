class_name MapCrop
extends Control
## A piece of the painted map around a province, with its name.

const MAP := preload("res://assets/map/carte.png")
const REACH := 420.0   # map pixels shown across

var _at := Vector2.ZERO
var _name := ""


static func make(p: Dictionary, h := 180.0) -> MapCrop:
	var c := MapCrop.new()
	c._at = p.pos
	c._name = p.name
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var span := Vector2(REACH, REACH * size.y / maxf(size.x, 1.0))
	var from := (_at - span / 2.0).clamp(Vector2.ZERO, MapData.SIZE - span)
	var k := size.x / span.x
	var ratio := MAP.get_size() / MapData.SIZE
	draw_texture_rect_region(MAP, Rect2(Vector2.ZERO, size), Rect2(from * ratio, span * ratio))
	var c := (_at - from) * k
	draw_circle(c, 15.0, UITheme.INK, false, 5.0, true)
	draw_circle(c, 15.0, UITheme.GOLD_HI, false, 2.5, true)
	Paint.text(self, Vector2(0, c.y + 18.0), _name, UITheme.title_font, UITheme.FS_VALUE, UITheme.IVORY, c.x * 2.0, HORIZONTAL_ALIGNMENT_CENTER, true)
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.INK, false, 2.0)
