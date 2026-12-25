class_name DropMark
extends Control
## Laid over a row while a company card is dragged: greyed with its reason when the row can't
## take the card, a gold outline when it can. why: func(company) -> String, "" when it can.

var why: Callable
var reason := ""


static func over(row: Control, ask: Callable) -> DropMark:
	var m := DropMark.new()
	m.why = ask
	m.visible = false
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(m)
	return m


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and data.has("company"):
			reason = why.call(data.company)
			visible = true
			queue_redraw()
	elif what == NOTIFICATION_DRAG_END:
		visible = false


## Covers the whole parent, whose margins may keep this node smaller.
func _draw() -> void:
	var r := Rect2(-position, (get_parent() as Control).size)
	if reason == "":
		draw_style_box(UITheme.box(Color(UITheme.GOLD, 0.08), UITheme.R_CTRL, Vector4.ZERO, UITheme.GOLD_HI, 3), r)
		return
	draw_style_box(UITheme.box(Color(UITheme.BG, 0.78), UITheme.R_CTRL), r)
	var f := UITheme.sans_bold
	var fs := UITheme.FS_BODY if r.size.y > 80.0 else UITheme.FS_SMALL
	var w := minf(Paint.width(reason, f, fs), r.size.x - 58.0)
	var h := f.get_height(fs)
	var pill := Rect2(r.get_center() - Vector2(w + 50.0, h + 10.0) / 2.0, Vector2(w + 50.0, h + 10.0))
	if r.size.x < 500.0:   # a short row: at the right, clear of its name and of the card held
		pill.position.x = r.end.x - pill.size.x - 8.0
	draw_style_box(UITheme.box(UITheme.BG, UITheme.R_CTRL, Vector4.ZERO, Color(UITheme.IVORY, 0.5), 1), pill)
	Paint.icon(self, pill.position + Vector2(20.0, pill.size.y / 2.0), "lock", 18, UITheme.IVORY)
	Paint.text(self, pill.position + Vector2(36.0, 5.0), reason, f, fs, UITheme.IVORY, w + 2.0)
