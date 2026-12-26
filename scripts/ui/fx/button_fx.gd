class_name ButtonFx
extends Control
## Light inside a themed button: ripple from the press, sheen over going-on and showing buttons
## when the mouse arrives, slow breath on the button the game waits for. Display only;
## off with the setting « Animations » (KitButton.animate).

const KINDS := ["", "GoButton", "ShowButton", "StrongButton", "HelpButton", "SoftButton", "DangerButton"]
const SHEEN_KINDS := ["GoButton", "ShowButton", "StrongButton"]

var _button: Button
var _at := Vector2.ZERO
var _ripple := -1.0   # 0..1 while it spreads
var _sheen := -1.0    # 0..1 while it crosses
var _breath := 0.0
var _breathing := false
var _tw_breath: Tween


## Whether Fx gives b these effects: a plain themed button, not a list line, check box or bare sign.
static func fits(b: BaseButton) -> bool:
	return b.get_class() == "Button" and b.get_script() == null and b.theme_type_variation in KINDS


static func attach(b: Button) -> ButtonFx:
	if b.has_meta("button_fx"):
		return b.get_meta("button_fx")
	var f := ButtonFx.new()
	f._button = b
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.clip_contents = true
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.set_meta("button_fx", f)
	b.add_child(f)
	b.button_down.connect(f._press)
	b.mouse_entered.connect(f._enter)
	return f


## The game waits for this button: it breathes (on) or rests (off).
static func breathe(b: Button, on: bool) -> void:
	attach(b)._breathe(on)


func _press() -> void:
	if not KitButton.animate or _button.disabled:
		return
	_at = get_local_mouse_position()
	_ripple = 0.0
	create_tween().tween_method(func(v: float) -> void:
		_ripple = v if v < 1.0 else -1.0
		queue_redraw(), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _enter() -> void:
	if not KitButton.animate or _button.disabled or not _button.theme_type_variation in SHEEN_KINDS:
		return
	create_tween().tween_method(func(v: float) -> void:
		_sheen = v if v < 1.0 else -1.0
		queue_redraw(), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _breathe(on: bool) -> void:
	if on == _breathing:
		return
	_breathing = on
	if _tw_breath and _tw_breath.is_valid():
		_tw_breath.kill()
	_breath = 0.0
	queue_redraw()
	if on and KitButton.animate and is_inside_tree():
		_tw_breath = create_tween().set_loops()
		_tw_breath.tween_method(_set_breath, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
		_tw_breath.tween_method(_set_breath, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE)


func _set_breath(v: float) -> void:
	_breath = v
	queue_redraw()


func _draw() -> void:
	if _ripple >= 0.0:
		var r := maxf(size.x, size.y) * 1.2 * _ripple
		draw_circle(_at, r, Color(UITheme.IVORY, 0.32 * (1.0 - _ripple)), true, -1.0, true)
	if _sheen >= 0.0:
		var x := lerpf(-size.x * 0.35, size.x * 1.15, _sheen)
		var w := size.x * 0.22
		var sk := size.y * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x + sk, 0), Vector2(x + sk + w, 0), Vector2(x + w, size.y), Vector2(x, size.y)]), Color(UITheme.IVORY, 0.35))
	if _breathing and not _button.is_hovered():
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), Color(UITheme.GOLD_HI, 0.2 + 0.6 * _breath), false, 3.0, true)
