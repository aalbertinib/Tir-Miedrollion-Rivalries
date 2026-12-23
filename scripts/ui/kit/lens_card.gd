class_name LensCard
extends KitButton
## One way to read the map, shown on the player's own corner of the realm: who holds what,
## tiers of Influence, or threats.

const MAP := preload("res://assets/map/carte.png")
const REACH := 760.0   # map pixels shown across

var mode := ""
var map: MapView
var _ground: Control


static func make(m: String, view: MapView) -> LensCard:
	var c := LensCard.new()
	c.mode = m
	c.map = view
	c.custom_minimum_size = Vector2(280, 190)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.clip_contents = true
	c._ground = Control.new()
	c._ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	c._ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c._ground.show_behind_parent = true
	c._ground.material = view.lens_material(m)
	c._ground.draw.connect(c._draw_ground)
	c.add_child(c._ground)
	return c


## Part of the map shown, in map pixels.
func _view() -> Rect2:
	var g := map.game
	var span := Vector2(REACH, REACH * size.y / size.x)
	var home: Vector2 = g.provinces[g.capital_of(map.viewer)].pos if g.players.has(map.viewer) else MapData.SIZE / 2.0
	return Rect2((home - span / 2.0).clamp(Vector2.ZERO, MapData.SIZE - span), span)


func _draw_ground() -> void:
	var v := _view()
	var ratio := MAP.get_size() / MapData.SIZE
	_ground.draw_texture_rect_region(MAP, Rect2(Vector2.ZERO, size), Rect2(v.position * ratio, v.size * ratio))


func _paint(_off: Vector2) -> void:
	var g := map.game
	var me := map.viewer
	var from := _view().position
	var k := size.x / REACH
	for p: Dictionary in g.provinces:
		var at: Vector2 = (p.pos - from) * k
		if not Rect2(Vector2(24, 20), size - Vector2(48, 40)).has_point(at):
			continue
		match mode:
			"":
				if p.owner != "":
					Paint.house_disc(self, at, p.owner, 17.0, UITheme.IVORY if p.owner == me else UITheme.INK)
			"inf":
				if g.allies.has(p.owner) and p.capital and g.players.has(me):
					Paint.text(self, at - Vector2(30, 16), str(g.players[me].inf.get(p.owner, 0)), UITheme.title_font, UITheme.FS_H2, UITheme.INFLUENCE, 30.0, HORIZONTAL_ALIGNMENT_RIGHT, true)
					Paint.icon(self, at + Vector2(14, 2), "influence_fill", 22, UITheme.INFLUENCE)
			"threat":
				if p.owner == me:
					var w := map.threat(p.id)
					if w > 0.0:
						draw_circle(at, 24.0, Color(UITheme.THREAT_LOW.lerp(UITheme.THREAT_HIGH, w), 0.6), true, -1.0, true)
						Paint.icon(self, at, "warn", 26, UITheme.IVORY)
	var on := map.mode == mode
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.GOLD if on or has_focus(true) or _lift > 0.3 else UITheme.OUTLINE, false, 6.0 if on else 3.0)
