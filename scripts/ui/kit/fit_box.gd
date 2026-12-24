class_name FitBox
extends Container
## Phone: holds a page without a scroll; shrinks it to the room there is, never grows it.

const LEAST := 0.62

var k := 1.0
var _frame := -1
var _swings := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2.ZERO


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() == 0:
		return
	var c := get_child(0) as Control
	var need := c.get_combined_minimum_size()
	var want := clampf(minf(size.x / maxf(need.x, 1.0), size.y / maxf(need.y, 1.0)), LEAST, 1.0)
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_swings = 0
	if absf(want - k) > 0.005 and (_swings < 4 or want < k):   # wrapped text can make it swing: then it settles on the smaller
		k = want
		_swings += 1
	c.scale = Vector2.ONE * k
	c.position = Vector2.ZERO
	var to := Vector2(size.x / k, maxf(need.y, size.y / k))
	if not c.size.is_equal_approx(to):
		c.size = to


## Part of the page cut off at the bottom, in pixels of the page.
func cut() -> float:
	if get_child_count() == 0:
		return 0.0
	return maxf(0.0, (get_child(0) as Control).get_combined_minimum_size().y * k - size.y)
