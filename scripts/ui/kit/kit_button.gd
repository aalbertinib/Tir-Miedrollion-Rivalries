class_name KitButton
extends BaseButton
## Base of everything drawn that the player can press: tile, order token, wax seal,
## banner, company card. Holds the states they share: under the mouse, pressed, focused,
## chosen (toggle), out of reach with its reason. Subclasses draw in _paint().

## Setting « Animations » (SettingsController.apply).
static var animate := true

## Why it cannot be used now ("": it can). Shown first in its bubble.
var reason := ""
## Out of reach only because it is another house's turn: hourglass instead of the lock.
var waiting := false

## Phone: a finger this far out of the drawing still presses it.
var touch := 0.0

var _lift := 0.0   # 0 at rest, 1 under the mouse, -1 pressed
var _wob := 1.0    # 0..1 while the lock shakes after a refusal
var _tween: Tween


func _init() -> void:
	set_meta("kit", true)   # Fx leaves the scale alone
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	mouse_entered.connect(_settle)
	mouse_exited.connect(_settle)
	button_down.connect(_settle)
	button_up.connect(_settle)


## Sets what the bubble says: a short name, then one sentence; key: a Keybinds action.
func say(title: String, body := "", key := "") -> KitButton:
	tooltip_text = title + ("\n" + body if body != "" else "")
	if key != "":
		set_meta("key", key)
	return self


## Out of reach with its reason, or usable again ("").
func refuse(why: String) -> KitButton:
	reason = why
	waiting = why.begins_with(tr("Ce n'est pas votre tour")) or why.begins_with(tr("Pas votre tour"))
	disabled = why != ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if why == "" else Control.CURSOR_ARROW
	if why != "":
		set_meta("reason", why)
	else:
		remove_meta("reason")
	_settle()
	queue_redraw()
	return self


## Its name is written on it: Alt does not repeat it.
func named() -> bool:
	return false


func _settle() -> void:
	var to := 0.0
	if not disabled:
		to = -1.0 if is_pressed() and not toggle_mode or get_draw_mode() == DRAW_PRESSED and not toggle_mode else (1.0 if is_hovered() else 0.0)
	if _tween and _tween.is_valid():
		_tween.kill()
	if not animate or not is_inside_tree():
		_set_lift(to)
		return
	_tween = create_tween()
	_tween.tween_method(_set_lift, _lift, to, UITheme.T_PRESS if to < 0.0 else UITheme.T_HOVER)


func _set_lift(v: float) -> void:
	_lift = v
	queue_redraw()


## The lock shakes: the press was refused.
func wobble() -> void:
	if not animate or reason == "" or not is_inside_tree():
		return
	_wob = 0.0
	create_tween().tween_method(func(v: float) -> void:
		_wob = v
		queue_redraw(), 0.0, 1.0, 0.45)


## Plays step(0 → 1) over dur seconds, `gone` of them already past (a page filled again
## while it plays). Straight to 1 without animations.
func play(step: Callable, dur: float, gone := 0.0, late := 0.0) -> void:
	if not animate or not is_inside_tree() or gone >= dur + late:
		step.call(1.0)
		return
	step.call(clampf((gone - late) / dur, 0.0, 1.0))
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, dur).set_delay(late)
	if gone > 0.0:
		tw.custom_step(gone)


func _has_point(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(touch).has_point(p)


func _draw() -> void:
	_paint(Vector2(0, -2.0 * _lift))


## Draws the control, moved by `off` (lifted or pressed).
func _paint(_off: Vector2) -> void:
	pass


## Lock or hourglass on corner c when it cannot be used.
func _paint_lock(c: Vector2, r := 12.0) -> void:
	if disabled and reason != "":
		if _wob < 1.0:
			draw_set_transform(c, sin(_wob * TAU * 2.0) * 0.45 * (1.0 - _wob), Vector2.ONE)
			c = Vector2.ZERO
		Paint.badge(self, c, "hourglass" if waiting else "lock", UITheme.kit(self, "ground"), UITheme.kit(self, "off"), r)
		draw_set_transform_matrix(Transform2D.IDENTITY)
