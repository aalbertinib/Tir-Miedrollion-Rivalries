class_name Swipe
extends Node
## Phone: a straight slide of one finger over `on` (its parent by default). What lies
## under the finger is not pressed. Sliders, text fields, rows that scroll sideways and
## controls in the group `keeps_slide` keep their own slides.

signal swiped(dir: Vector2)   # Vector2.LEFT, RIGHT, UP or DOWN

const FAR := 44.0        # px before a slide counts

var on: Control
var ways: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
var _from := Vector2.INF
var _held := false


static func over(c: Control, ways_in: Array[Vector2], cb: Callable) -> Swipe:
	var s := Swipe.new()
	s.on = c
	s.ways = ways_in
	s.swiped.connect(cb)
	c.add_child(s)
	return s


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_held = false
			_from = _start(ev.position)
			return
		var by: Vector2 = ev.position - _from
		var way := _way(by)
		_from = Vector2.INF
		if _held and way in ways:
			swiped.emit.call_deferred(way)
	elif ev is InputEventMouseMotion and _from != Vector2.INF and not _held and _way(ev.position - _from) in ways:
		_held = true
		on.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)   # buttons let go
		on.propagate_notification(Control.NOTIFICATION_SCROLL_END)


func _start(p: Vector2) -> Vector2:
	if not on.is_visible_in_tree() or not on.get_global_rect().has_point(p):
		return Vector2.INF
	return Vector2.INF if _keeps(on, p) else p


## A touch gives no hover first: the controls under the point are searched, not asked.
static func _keeps(n: Node, p: Vector2) -> bool:
	for c in n.get_children():
		var k := c as Control
		if k == null or not k.visible or not k.get_global_rect().has_point(p):
			continue
		if k is Range or k is LineEdit or k.is_in_group("keeps_slide"):
			return true
		if k is ScrollContainer and (k as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		if _keeps(k, p):
			return true
	return false


## Direction of a slide that is long and straight enough, else zero.
static func _way(by: Vector2) -> Vector2:
	if not by.is_finite() or by.length() < FAR or by.length() > 5000.0:   # TipLayer ends a long press far away
		return Vector2.ZERO
	if absf(by.x) > absf(by.y) * 1.8:
		return Vector2.RIGHT if by.x > 0.0 else Vector2.LEFT
	if absf(by.y) > absf(by.x) * 1.8:
		return Vector2.DOWN if by.y > 0.0 else Vector2.UP
	return Vector2.ZERO
