class_name Platform
extends RefCounted
## Phone or tablet: touch screen, no window, no files of its own to show. On a computer
## `--mobile` plays one (with `--dpi=N`, screen density), for captures and tests.

## Logical pixel aimed at on a touch screen, in millimetres: the 17 px of the smallest text
## come out about 2.2 mm tall, a 70 px tile about 9 mm (Android's 48 dp).
const MM_PER_PX := 0.13
## Smallest canvas the touch layout is drawn for.
const MIN_CANVAS := Vector2(960, 430)

static var _mobile := -1
static var _dpi := -1.0


static func mobile() -> bool:
	if _mobile < 0:
		_mobile = 1 if OS.has_feature("mobile") or "--mobile" in OS.get_cmdline_user_args() else 0
	return _mobile == 1


## Screen density (dots per inch), `--dpi=N` first.
static func dpi(screen: int) -> float:
	if _dpi < 0.0:
		_dpi = 0.0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--dpi="):
				_dpi = a.get_slice("=", 1).to_float()
	if _dpi > 0.0:
		return _dpi
	return float(DisplayServer.screen_get_dpi(screen))


## Canvas factor that gives MM_PER_PX on this screen (1 where the density is unknown).
static func touch_factor(screen: int) -> float:
	var d := dpi(screen)
	if d <= 0.0:
		return 1.0
	return maxf(1.0, d / 25.4 * MM_PER_PX)


## Notch, rounded corners and gesture bar, in window pixels.
static func safe_rect(w: Window) -> Rect2:
	if not mobile() or DisplayServer.get_name() == "headless":
		return Rect2(Vector2.ZERO, Vector2(w.size))
	var r := Rect2(DisplayServer.get_display_safe_area())
	return r if r.size.x > 0.0 else Rect2(Vector2.ZERO, Vector2(w.size))


## Notch, rounded corners and gesture bar as margins in canvas units: left, top, right, bottom.
## « --cutout=L,T,R,B » (window pixels) stands in for a phone's on a computer.
static func insets(vp: Viewport) -> Vector4:
	if not mobile():
		return Vector4.ZERO
	var w := vp.get_window()
	var px := Vector4.ZERO
	var fake := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cutout="):
			fake = a.get_slice("=", 1)
	if fake != "":
		var p := fake.split(",")
		px = Vector4(p[0].to_float(), p[1].to_float(), p[2].to_float(), p[3].to_float())
	else:
		var r := safe_rect(w)
		px = Vector4(r.position.x, r.position.y, w.size.x - r.end.x, w.size.y - r.end.y)
	var k := vp.get_visible_rect().size.x / maxf(float(w.size.x), 1.0)
	return (px * k).max(Vector4.ZERO).round()


## Keeps a full-window layer, already in the tree, clear of the notch and the gesture bar,
## also after the phone is turned.
static func keep_safe(c: Control) -> void:
	if not mobile():
		return
	var fit := func() -> void:
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
		var m := insets(c.get_viewport())
		c.offset_left = m.x
		c.offset_top = m.y
		c.offset_right = -m.z
		c.offset_bottom = -m.w
	fit.call()
	var root := c.get_tree().root
	root.size_changed.connect(fit)
	c.tree_exiting.connect(func() -> void: root.size_changed.disconnect(fit), CONNECT_ONE_SHOT)
