class_name FitBox
extends Container
## Phone: holds a page without a scroll; shrinks it to the room there is, never grows it.

const LEAST := 0.62

const TRIES := 6

var k := 1.0
var _over := 1.0       # smallest scale seen too large
var _fits := 0.0       # largest one that held everything
var _tries := 0
var _again := 3         # frames it may start over, when the words settled late
var _room := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	return Vector2.ZERO


## Words wrap less on a smaller page, so its need depends on the scale: looked for by halves,
## within the frame.
func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() == 0:
		return
	if size != _room:
		_room = size
		_over = 1.0
		_fits = 0.0
		_tries = 0
		_again = 3
	var c := get_child(0) as Control
	var need := c.get_combined_minimum_size()
	var want := clampf(minf(size.x / maxf(need.x, 1.0), size.y / maxf(need.y, 1.0)), LEAST, 1.0)
	if want < k - 0.005:   # too large
		_over = k
		k = want if _fits <= 0.0 or _fits >= k else (_fits + k) / 2.0 if _tries < TRIES else _fits
		_tries += 1
		queue_sort.call_deferred()
	elif k < 1.0 and _tries < TRIES and c.size.x > 1.0:
		_fits = k
		_tries += 1
		if _over - k > 0.02:
			k = minf(want, (k + _over) / 2.0)
			queue_sort.call_deferred()
		elif want > k + 0.05 and _again > 0:
			_look_again()
	elif want > k + 0.05 and _again > 0:
		_look_again()
	c.scale = Vector2.ONE * k
	c.position = Vector2.ZERO
	var to := Vector2(size.x / k, maxf(need.y, size.y / k))
	if not c.size.is_equal_approx(to):
		c.size = to


## What was measured too large may have been words not wrapped yet: from here up again, next frame.
func _look_again() -> void:
	_again -= 1
	_over = 1.0
	_tries = 0
	if not get_tree().process_frame.is_connected(queue_sort):
		get_tree().process_frame.connect(queue_sort, CONNECT_ONE_SHOT)


## Part of the page cut off at the bottom, in pixels of the page.
func cut() -> float:
	if get_child_count() == 0:
		return 0.0
	return maxf(0.0, (get_child(0) as Control).get_combined_minimum_size().y * k - size.y)
