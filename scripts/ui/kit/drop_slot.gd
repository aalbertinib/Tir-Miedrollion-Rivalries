class_name DropSlot
extends Control
## Free place for a company: a dashed outline with a word in it, lit while a card is
## dragged over it and may be dropped (drops: func(data) -> String, "" when allowed).

var words := ""
var lit := false


static func make(t: String, box: Vector2, tip := "") -> DropSlot:
	var s := DropSlot.new()
	s.words = t
	s.custom_minimum_size = box
	s.tooltip_text = tip
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.mouse_exited.connect(func() -> void: s.light(false))
	return s


func light(on: bool) -> void:
	if on != lit:
		lit = on
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		light(false)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size).grow(-2.0)
	if lit:
		draw_style_box(UITheme.box(Color(UITheme.GOLD, 0.25), 7, Vector4.ZERO), r)
	Paint.dashed_box(self, r, 7.0, UITheme.GOLD_HI if lit else Color(UITheme.IVORY, 0.7))
	var lines := words.split("\n")
	var lh := UITheme.sans.get_height(UITheme.FS_SMALL)
	var y := (size.y - lh * lines.size()) / 2.0
	for l in lines:
		Paint.text(self, Vector2(0, y), l, UITheme.sans, UITheme.FS_SMALL, UITheme.IVORY, size.x, HORIZONTAL_ALIGNMENT_CENTER)
		y += lh
