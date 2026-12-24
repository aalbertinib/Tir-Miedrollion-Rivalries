class_name Snackbar
extends Control
## Answers to a gesture (« Lien copié », why an order is refused, game saved…): slate pills
## with a coloured edge at the bottom centre. They leave after `hold` seconds, wait while the
## mouse is over them, and close at once on a click. Not kept in the news.

const MAX := 3
const WIDTH := 620.0     # longest line before it wraps
## Kind -> [icon, edge colour].
const KINDS := {"info": ["info", UITheme.OUTLINE], "ok": ["check", UITheme.SUCCESS], "warn": ["warn", UITheme.GOLD],
	"error": ["warn", UITheme.DANGER], "copy": ["copy", UITheme.SUCCESS]}

var low := 36.0          # room kept free under them
var clear_left := 0.0    # width taken beside them: the sheet of the place, the notices
var clear_right := 0.0
var top := -1.0          # an open screen: they hang from there instead (-1: at the bottom)
var middle := 0.5        # their centre then, share of the width
var hold := 9.0
var anim := true
var _box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	resized.connect(place)
	UITheme.keep_fitted(_box, place)


## Shows text; the same text again only starts its time over.
func show_msg(text: String, kind := "info") -> void:
	if text.strip_edges() == "":
		return
	for c in _live():
		if c.get_meta("text") == text:
			(c.get_meta("timer") as Timer).start(hold)
			return
	while _live().size() >= MAX:
		_close(_live()[0], false)
	var k: Array = KINDS.get(kind, KINDS.info)
	var pill := PanelContainer.new()
	pill.set_meta("text", text)
	pill.set_meta("kind", kind)
	pill.set_meta("own_right_click", true)
	pill.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG, 22, Vector4(18, 8, 22, 8), k[1], 2))
	pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := GameScreen.row(pill)
	row.add_child(Mark.sign(k[0], 22.0, "", k[1]))
	var l := GameScreen.text(row, text)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.set_meta("label", l)
	var tm := Timer.new()
	tm.one_shot = true
	pill.add_child(tm)
	pill.set_meta("timer", tm)
	tm.timeout.connect(_close.bind(pill))
	pill.mouse_entered.connect(func() -> void: tm.paused = true)
	pill.mouse_exited.connect(func() -> void: tm.paused = false)
	pill.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_close(pill))
	_box.add_child(pill)
	tm.start(hold)
	place()
	if anim:
		pill.modulate.a = 0.0
		pill.create_tween().tween_property(pill, "modulate:a", 1.0, UITheme.T_SHEET)


## Closes them all now.
func dismiss() -> void:
	for c in _live():
		_close(c, false)


## Closes the plain news and confirmations, keeps the warnings.
func dismiss_plain() -> void:
	for c in _live():
		if c.get_meta("kind", "info") in ["ok", "info"]:
			_close(c, false)


## Where they are (empty if none shows).
func rect() -> Rect2:
	return _box.get_global_rect() if _box != null and not _live().is_empty() else Rect2()


func place() -> void:
	if _box == null:
		return
	var room := size.x - clear_left - clear_right - 2.0 * UITheme.SP_4
	for pill in _live():
		var l: Label = pill.get_meta("label")
		l.custom_minimum_size.x = minf(Paint.width(l.text, UITheme.sans, UITheme.FS_BODY) + 4.0, minf(WIDTH, room - 80.0))
	_box.size = _box.get_combined_minimum_size()
	var x := minf((size.x - _box.size.x) / 2.0, size.x - clear_right - _box.size.x - UITheme.SP_4)
	if top >= 0.0:
		_box.position = Vector2(clampf(size.x * middle - _box.size.x / 2.0, 8.0, maxf(8.0, size.x - _box.size.x - 8.0)), top).round()
		return
	_box.position = Vector2(maxf(x, clear_left + UITheme.SP_4), size.y - low - _box.size.y).round()


func _live() -> Array[Node]:
	return _box.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())


func _close(pill: Node, fade := true) -> void:
	if not is_instance_valid(pill) or pill.is_queued_for_deletion():
		return
	if not anim or not fade:
		pill.queue_free()
		return
	var tw := pill.create_tween()
	tw.tween_property(pill, "modulate:a", 0.0, 0.2)
	tw.tween_callback(pill.queue_free)
