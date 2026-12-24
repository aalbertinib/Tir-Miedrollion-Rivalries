class_name CardRow
extends Container
## Cards side by side, on one line or more; they overlap rather than leave the room they have.

const GAP := 8.0
const LINE_GAP := 16.0      # a sign on the corner of a card stays clear of the line above

var from_right := false
var lines := 1


static func make(parent: Node, right := false, rows := 1) -> CardRow:
	var r := CardRow.new()
	r.from_right = right
	r.lines = rows
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_END if rows == 1 else Control.SIZE_SHRINK_BEGIN
	parent.add_child(r)
	return r


func _get_minimum_size() -> Vector2:
	var m := Vector2.ZERO
	for c in get_children():
		m = m.max((c as Control).get_combined_minimum_size())
	var used := ceili(float(get_child_count()) / _per_line()) if get_child_count() > 0 else 0
	return Vector2(m.x, m.y * used + LINE_GAP * maxi(used - 1, 0))


func _per_line() -> int:
	return maxi(ceili(float(get_child_count()) / lines), 1)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() == 0:
		return
	var one := (get_child(0) as Control).get_combined_minimum_size()
	var step := one.x + GAP
	var per := _per_line()
	if per > 1:
		step = minf(step, (size.x - one.x) / (per - 1))
	for i in get_child_count():
		var line := floori(float(i) / per)
		var here := mini(per, get_child_count() - line * per)
		var x := size.x - one.x - step * (here - 1) if from_right else 0.0
		fit_child_in_rect(get_child(i) as Control, Rect2(Vector2(x + (i % per) * step, line * (one.y + LINE_GAP)).round(), one))
