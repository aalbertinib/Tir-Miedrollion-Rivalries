class_name TurnTrack
extends Control
## Top centre: « Tour 7 » and one mark per turn: a flag for an event, a compass for a quest,
## a crown on the current one. Small window: « Tour 7 sur 20 » alone.

var small := false:
	set(on):
		if on != small:
			small = on
			update_minimum_size()
			queue_redraw()
var main: Main
var _at := 0      # turn under the mouse


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _head() -> String:
	return "Tour %d" % main.game.turn + (" sur %d" % GameData.MAX_TURN if small else "")


func _get_minimum_size() -> Vector2:
	return Vector2(210.0, 50.0) if small else Vector2(760.0, 60.0)


func fill() -> void:
	_tip()
	queue_redraw()


## x of turn t's mark.
func _x(t: int) -> float:
	var a := 128.0
	return a + (size.x - a - 26.0) * (t - 1) / float(GameData.MAX_TURN - 1)


func _tip() -> void:
	main.explain.turn_brief(_at if _at > 0 else main.game.turn).hang(self)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var t := 0
		if not small and ev.position.x > _x(1) - 14.0:
			t = clampi(roundi((ev.position.x - _x(1)) / (_x(2) - _x(1))) + 1, 1, GameData.MAX_TURN)
		if t != _at:
			_at = t
			_tip()
			queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		main.windows.open_rule("Déroulé du tour")


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _at != 0:
		_at = 0
		queue_redraw()


func _draw() -> void:
	var sb := UITheme.box(UITheme.SURFACE, 10, Vector4.ZERO, UITheme.BORDER, 1)
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.border_width_top = 0
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var fs := UITheme.FS_H2
	var y := (size.y - UITheme.title_font.get_height(fs)) / 2.0
	if small:
		Paint.text(self, Vector2(0, y), _head(), UITheme.title_font, fs, UITheme.TEXT, size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	Paint.text(self, Vector2(20, y), _head(), UITheme.title_font, fs, UITheme.TEXT)
	var now := main.game.turn
	for t in range(1, GameData.MAX_TURN + 1):
		var c := Vector2(_x(t), 28.0)
		var past := t < now
		var col := UITheme.FAINT if past else UITheme.TEXT
		if t == _at:
			draw_circle(c, 15.0, UITheme.RAISED_HI, true, -1.0, true)
		if t == now:
			Paint.icon(self, c - Vector2(0, 5), "crown", 24, UITheme.GOLD)
			draw_circle(c + Vector2(0, 18), 5.0, UITheme.GOLD, true, -1.0, true)
		elif GameData.EVENTS.has(t):
			Paint.icon(self, c, "flag_down", 20, col if past else UITheme.ETHER)
		elif t % 3 == 0:
			Paint.icon(self, c, "quest", 19, col if past else UITheme.GOLD)
		else:
			draw_circle(c, 4.0, UITheme.GOLD if past else UITheme.OUTLINE, true, -1.0, true)
		if t == _at or t in [5, 10, 15, 20]:
			Paint.text(self, Vector2(c.x - 15.0, 39.0), str(t), UITheme.sans, UITheme.FS_SMALL, UITheme.MUTED, 30.0, HORIZONTAL_ALIGNMENT_CENTER)
