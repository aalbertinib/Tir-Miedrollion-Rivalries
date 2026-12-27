class_name Platform
extends RefCounted
## Phone or tablet: touch screen, no window, no files of its own to show. On a computer
## `--mobile` plays one (with `--dpi=N`, screen density), for captures and tests.

## Logical pixel aimed at on a touch screen, in millimetres: the 17 px of the smallest text
## come out about 2.2 mm tall, a 70 px tile about 9 mm (Android's 48 dp).
const MM_PER_PX := 0.13
## Smallest canvas the touch layout is drawn for.
const MIN_CANVAS := Vector2(960, 430)
## « Taille de l'interface » of a first launch.
const SCALE := 0.8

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


## Interface size of a first launch, `--ui=N` first (tests).
static func first_scale() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui="):
			return a.get_slice("=", 1).to_float()
	return SCALE if mobile() else 1.0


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


## Cameras and notches as they are, in canvas units (empty: none told). « --camera=X,Y,W,H »
## (window pixels) stands in for one.
static func cutouts(vp: Viewport) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not mobile():
		return out
	var w := vp.get_window()
	var k := vp.get_visible_rect().size.x / maxf(float(w.size.x), 1.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--camera="):
			var p := a.get_slice("=", 1).split(",")
			out.append(Rect2(p[0].to_float() * k, p[1].to_float() * k, p[2].to_float() * k, p[3].to_float() * k))
	if out.is_empty() and OS.has_feature("mobile"):
		for r: Rect2 in DisplayServer.get_display_cutouts():
			if r.has_area():
				out.append(Rect2(r.position * k, r.size * k))
	return out


## The insets without the sides where only a small camera is: what lies there goes round it
## (cutouts) instead of leaving the whole side empty.
static func edge_insets(vp: Viewport) -> Vector4:
	var m := insets(vp)
	var v := vp.get_visible_rect().size
	for c in cutouts(vp):
		var tall := c.size.y < v.y * 0.45
		if tall and c.position.x < m.x:
			m.x = 0.0
		if tall and c.end.x > v.x - m.z:
			m.z = 0.0
	return m


## Keeps a full-window layer, already in the tree, clear of the notch and the gesture bar,
## also after the phone is turned. hug: only the camera itself is avoided, by what lies in it.
static func keep_safe(c: Control, hug := false) -> void:
	if not mobile():
		return
	var fit := func() -> void:
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
		var m := edge_insets(c.get_viewport()) if hug else insets(c.get_viewport())
		c.offset_left = m.x
		c.offset_top = m.y
		c.offset_right = -m.z
		c.offset_bottom = -m.w
	fit.call()
	var root := c.get_tree().root
	root.size_changed.connect(fit)
	c.tree_exiting.connect(func() -> void: root.size_changed.disconnect(fit), CONNECT_ONE_SHOT)


## A sentence in the words of a finger: nothing is clicked on a touch screen.
static func words(t: String) -> String:
	if not mobile() or not (t.contains("lic") or t.contains("liquez")):
		return t
	for w: Array in [["liquez dessus", "Touchez-le"], ["liquez ensuite sur ", Lang.t("Touchez ensuite ")], ["liquez sur ", "Touchez "], ["liquez", Lang.t("Touchez")]]:
		t = t.replace("C" + w[0], w[1]).replace("c" + w[0], str(w[1]).to_lower())
	return t.replace(" Clic droit : fermer.", "").replace("Clic ou Entrée : ", "Toucher : ").replace("Clic : ", "Toucher : ")
