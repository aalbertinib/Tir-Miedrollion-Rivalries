class_name CardRow
extends Container
## Cards side by side on one line; they overlap rather than leave the room they have.

const GAP := 8.0

var from_right := false


static func make(parent: Node, right := false) -> CardRow:
	var r := CardRow.new()
	r.from_right = right
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_END
	parent.add_child(r)
	return r


func _get_minimum_size() -> Vector2:
	var m := Vector2.ZERO
	for c in get_children():
		m = m.max((c as Control).get_combined_minimum_size())
	return m


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or get_child_count() == 0:
		return
	var one := (get_child(0) as Control).get_combined_minimum_size()
	var step := one.x + GAP
	if get_child_count() > 1:
		step = minf(step, (size.x - one.x) / (get_child_count() - 1))
	var x := size.x - one.x - step * (get_child_count() - 1) if from_right else 0.0
	for i in get_child_count():
		fit_child_in_rect(get_child(i) as Control, Rect2(Vector2(x + i * step, 0.0).round(), one))
