class_name DevTouchTests
extends RefCounted
## Touch screen (godot -- --mobile --touchtest, needs a window): fingers sent as the phone sends
## them. Two fingers spread on the map zoom it and choose nothing; a finger held on a tile shows
## its bubble and presses nothing; a tap presses it; the back gesture closes the screen on top,
## then opens the pause screen. Exit 1 on a failure.

var main: Main
var _bad: Array[String] = []


func _init(m: Main) -> void:
	main = m


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s : %s%s" % [name, "ok" if ok else "ÉCHEC", " (%s)" % detail if detail != "" else ""])
	if not ok:
		_bad.append(name)


func touchtest() -> void:
	await main.dev.play()
	_check("touchtest bulles au doigt", main.tips.touch)
	await _pinch()
	await _hold_and_tap()
	await _back()
	print("touchtest : %s" % ("ok" if _bad.is_empty() else "%d échec(s) : %s" % [_bad.size(), ", ".join(_bad)]))
	main.get_tree().quit(1 if not _bad.is_empty() else 0)


## Window pixel of a canvas point (Input takes window coordinates).
func _win(p: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * p


func _finger(i: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = _win(p)
	t.pressed = down
	Input.parse_input_event(t)


func _slide(i: int, p: Vector2, by: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	d.position = _win(p)
	d.relative = by
	Input.parse_input_event(d)


func _pinch() -> void:
	var m: MapView = main.map
	main.orders.cancel()
	m.reset_view()
	await main.dev.frames(5)
	var c := m.get_global_rect().get_center()
	var z0 := m.zoom
	var sel := [main.sel_kind, main.sel_prov]
	_finger(0, c - Vector2(60, 0), true)
	await main.dev.frames(2)
	_finger(1, c + Vector2(60, 0), true)
	await main.dev.frames(2)
	for k in 10:
		_slide(0, c - Vector2(60 + 10 * (k + 1), 0), Vector2(-10, 0))
		_slide(1, c + Vector2(60 + 10 * (k + 1), 0), Vector2(10, 0))
		await main.dev.frames(1)
	_finger(1, c + Vector2(160, 0), false)
	await main.dev.frames(2)
	_finger(0, c - Vector2(160, 0), false)
	await main.dev.frames(5)
	_check("touchtest pincer zoome", m.zoom > z0 * 1.8, "zoom %.2f -> %.2f" % [z0, m.zoom])
	_check("touchtest pincer ne choisit rien", [main.sel_kind, main.sel_prov] == sel, "%s -> %s" % [sel, [main.sel_kind, main.sel_prov]])


func _sound_tile() -> CommandTile:
	for n: Node in main.windows.stage.find_children("*", "CommandTile", true, false):
		if (n as CommandTile).caption == "Sons":
			return n
	return null


func _hold_and_tap() -> void:
	main.windows.open("pause")
	await main.dev.frames(20)
	var t := _sound_tile()
	_check("touchtest tuile Sons", t != null)
	if t == null:
		return
	var muted := main.prefs.sounds_muted()
	var at := t.get_global_rect().get_center()
	_finger(0, at, true)
	await main.dev.wait_s(TipLayer.HOLD + 0.3)
	_check("touchtest appui long : bulle", main.tips.showing())
	_finger(0, at, false)
	await main.dev.frames(5)
	_check("touchtest appui long : rien pressé", main.prefs.sounds_muted() == muted)
	_check("touchtest bulle reste après", main.tips.showing())
	t = _sound_tile()
	at = t.get_global_rect().get_center()
	_finger(0, at, true)
	await main.dev.frames(3)
	_finger(0, at, false)
	await main.dev.frames(5)
	_check("touchtest toucher : pressé", main.prefs.sounds_muted() != muted)
	_check("touchtest toucher : bulle partie", not main.tips.showing())
	if main.prefs.sounds_muted() != muted:
		main.prefs.toggle_mute()
	main.windows.close()
	await main.dev.frames(10)


func _back() -> void:
	main.windows.open("rules")
	await main.dev.frames(10)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.frames(10)
	_check("touchtest retour ferme le livre", main.windows.current() == null)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.frames(10)
	_check("touchtest retour ouvre la pause", main.windows.is_open("pause"))
	main.windows.close()
