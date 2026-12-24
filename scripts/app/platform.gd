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
