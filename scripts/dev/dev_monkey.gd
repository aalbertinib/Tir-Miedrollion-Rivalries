class_name DevMonkey
extends RefCounted
## Random player (godot -- --monkeytest, needs a window): seeded clicks, keys, drags, resizes on
## whatever is on screen, from the title to the end of a game. Script errors fail the run
## (tools/run_tests.sh); so do a blank screen, a broken state or a turn that never ends.
## --monkey-seed=N, --monkey-steps=N.

## Never pressed: they leave the program, open a system window or reach the network.
const FORBIDDEN := ["Dossier", "Rapport", "Installer", "Télécharger", "Ouvrir", "Rejoindre", "Revenir", "Plein écran", "Vérifier"]
const KEYS := [KEY_ESCAPE, KEY_TAB, KEY_ENTER, KEY_SPACE, KEY_ALT, KEY_DELETE, KEY_UP, KEY_DOWN]
const STUCK_MS := 45000
const ORPHANS := 5

## The main screen being driven.
var main: Main
var rng := RandomNumberGenerator.new()
var bad: Array[String] = []
var playing := ""   # house and turn at the last gesture
var same_at := ""   # screen of the last gesture, and for how many gestures
var same := 0
var errors := 0        # engine and script errors seen so far
var quiet_since := 0   # ms: last time the player could do something


func _init(m: Main) -> void:
	main = m


static func _arg(name: String, by_default: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.get_slice("=", 1).to_int()
	return by_default


func monkeytest() -> void:
	rng.seed = _arg("--monkey-seed", 1)
	seed(rng.seed)
	main.fights.test = true
	var steps := _arg("--monkey-steps", 400)
	RenderingServer.render_loop_enabled = false   # nobody watches; layout, input and _draw still run
	if _arg("--monkey-seed", 1) % 4 == 0:
		main.title.open()
		var first: String = ["", "house", "rivals", "join"][rng.randi_range(0, 3)]   # chance alone seldom gets to the later pages
		if first != "":
			main.setup.open("house")
			main.setup.pick_house = GameData.PLAYERS[0]
			main.setup.pick_heroes = {"str": true, "cha": true}
			main.setup.go(first)
	else:
		_start()
	await main.dev.frames(3)   # first layout done, or a tap falls on what was not there yet
	await walk(steps)
	await main.dev.frames(5)
	var lost := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if lost > ORPHANS:   # controls made, never shown nor freed: memory that only grows
		bad.append("%d nœuds orphelins" % lost)
		Node.print_orphan_nodes()
	for b in bad:
		print("monkeytest ÉCHEC : ", b)
	print("monkeytest : graine %d, %d gestes, %d échec(s)" % [rng.seed, steps, bad.size()])
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## Online: this seat plays at random once the game is started (--nettest-host/-join with
## --monkey-steps); the others' gestures arrive meanwhile.
func online() -> void:
	rng.seed = _arg("--monkey-seed", 1)
	main.fights.test = true
	await walk(_arg("--monkey-steps", 400))
	for b in bad:
		print("monkeytest ÉCHEC : ", b)
	print("monkeytest : en ligne, graine %d, %d échec(s)" % [rng.seed, bad.size()])
	main.net.leave()
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## Straight into a game, played for real by one house.
func _start() -> void:
	main.setup.pick_house = GameData.PLAYERS[rng.randi_range(0, GameData.PLAYERS.size() - 1)]
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.start_game()


func walk(steps: int) -> void:
	quiet_since = Time.get_ticks_msec()
	CrashReport.listen()
	errors = CrashReport.watch.count()
	for i in steps:
		var at: String = main.windows.open_key + main.setup.step
		same = same + 1 if at == same_at and at != "" else 0
		same_at = at
		if same > 12:   # enough of this screen
			same = 0
			_say(i, "Échap")
			await _key(KEY_ESCAPE)
		elif i % 25 == 24 and main.game != null:
			_say(i, "fin du tour")
			main.windows.close()
			await _key(KEY_ENTER)
			await _key(KEY_ENTER)
		elif i % 25 == 12 and main.game != null and main.net.role == "" and main.my_turn() and not main.windows.is_open() and not main.ask.is_open():
			await _enemy(i)
		else:
			await _gesture(i)
		_look(i)
		if bad.size() > 5:
			return


## A rival's troops and hero land on one of my heroes, battle or duel screen open: left to
## chance, fights are too rare.
func _enemy(i: int) -> void:
	var g := main.game
	var mine := g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house and h.prov >= 0)
	var foes := g.heroes.filter(func(h: Dictionary) -> bool: return h.fac != main.acting_house and g.alive.get(h.fac, false))
	if mine.is_empty() or foes.is_empty() or g.players[main.acting_house].acts < 1:
		return
	var h: Dictionary = mine[rng.randi_range(0, mine.size() - 1)]
	var foe: Dictionary = foes[rng.randi_range(0, foes.size() - 1)]
	_say(i, "ennemi : %s à %s" % [foe.name, g.provinces[h.prov].name])
	foe.prov = h.prov
	g._spawn("garde", foe.fac, h.prov)
	g._spawn("dhuir", main.acting_house, h.prov)
	main.select_province(h.prov, true)
	await main.dev.frames(2)
	if rng.randf() < 0.6:
		main.orders.attack(foe.fac)
	else:
		main.windows.open("duel", h.id)
	await main.dev.frames(2)


func _gesture(i: int) -> void:
	if Platform.mobile() and rng.randf() < 0.12:
		await _phone_gesture(i)
		return
	for p: PopupMenu in main.get_tree().root.find_children("*", "PopupMenu", true, false):
		if p.visible and p.item_count > 0:
			_say(i, "liste, choix")
			var n := rng.randi_range(0, p.item_count - 1)
			p.hide()
			p.id_pressed.emit(p.get_item_id(n))   # as a click on the line
			p.index_pressed.emit(n)
			await main.dev.frames(2)
			return
	var x := rng.randf()
	if x < 0.55:
		var all := _targets()
		if not all.is_empty():
			var orders := all.filter(func(c: Control) -> bool: return c is CommandTile or c is WaxSeal)
			if not orders.is_empty() and rng.randf() < 0.6:   # the few orders among the many cards
				all.assign(orders)
			await _press(i, all[rng.randi_range(0, all.size() - 1)])
			return
	if x < 0.75 and main.map != null:
		var p := rng.randi_range(0, main.game.provinces.size() - 1)
		if main.mode in ["move", "hero_move"] and not main.map.reach.is_empty() and rng.randf() < 0.8:
			p = main.map.reach.keys()[rng.randi_range(0, main.map.reach.size() - 1)]
		_say(i, "carte %s" % main.game.provinces[p].name)
		await _click_at(main.map.to_screen(main.game.provinces[p].pos) + main.map.global_position, MOUSE_BUTTON_LEFT)
	elif x < 0.90:
		await _any_key(i)
	elif x < 0.95:
		var b: int = [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN][rng.randi_range(0, 3)]
		_say(i, "bouton %d" % b)
		await _click_at(_anywhere(), b)
	elif x < 0.97:
		await _drag(i)
	elif x < 0.985 and not Platform.mobile():
		var to: Vector2i = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1450, 1000), Vector2i(900, 900), Vector2i(2500, 700)][rng.randi_range(0, 5)]
		_say(i, "fenêtre %s" % to)
		main.get_window().size = to
		await main.dev.frames(3)
	else:
		_say(i, "attente")
		await main.dev.wait_s(0.4)


## What only a phone does: two fingers, a finger held or slid, the back gesture, another app in
## front and back (a finger may be left down), the screen folded or turned.
func _phone_gesture(i: int) -> void:
	var a := _anywhere()
	var b := _anywhere()
	match rng.randi_range(0, 9):
		7, 8, 9:
			var on := _targets()
			if rng.randf() < 0.6 and not on.is_empty():
				a = on[rng.randi() % on.size()].get_global_rect().get_center()
			if rng.randf() < 0.3:   # a flick, a sideways turn of the page
				b = a + Vector2(rng.randf_range(-400, 400), rng.randf_range(-60, 60))
			_say(i, "doigt glissé %s → %s" % [a.round(), b.round()])
			_finger(0, a, true)
			await main.dev.frames(rng.randi_range(1, 12))
			for k in 5:
				_slide(0, a.lerp(b, (k + 1) / 5.0), (b - a) / 5.0)
				await main.dev.frames(1)
			if rng.randf() < 0.15:   # the app leaves mid-drag
				main.get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			_finger(0, b, false)
		0, 1:
			_say(i, "deux doigts")
			_finger(0, a, true)
			_finger(1, b, true)
			for k in 6:
				_slide(0, a.lerp(b, k / 14.0))
				_slide(1, b.lerp(a, k / 14.0))
				await main.dev.frames(1)
			_finger(rng.randi_range(0, 1), b, false)
			await main.dev.frames(1)
			_finger(0, a, false)
			_finger(1, b, false)
		2:
			_say(i, "doigt gardé %s" % a.round())
			_finger(0, a, true)
			await main.dev.wait_s(TipLayer.HOLD + 0.2)
			_finger(0, a, false)
		3:
			_say(i, "geste retour")
			if main.game != null or main.windows.is_open():
				main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		4, 5:
			_say(i, "autre application, puis retour")
			var held := rng.randf() < 0.5
			if held:
				_finger(0, a, true)
				await main.dev.frames(1)
			for n: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN]:
				main.get_tree().root.propagate_notification(n)
				await main.dev.frames(1)
			if main.map and not main.map._fingers.is_empty():
				_fail(i, "un doigt reste posé sur la carte après le retour")
			_finger(0, a, false)
		6:
			var to: Vector2i = [Vector2i(2400, 1080), Vector2i(1600, 720), Vector2i(2208, 1840), Vector2i(2316, 904), Vector2i(1080, 1080)][rng.randi_range(0, 4)]
			_say(i, "écran %s" % to)
			main.get_window().size = to
	await main.dev.frames(3)


func _finger(n: int, at: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = n
	t.position = main.get_viewport().get_final_transform() * at
	t.pressed = down
	Input.parse_input_event(t)


func _slide(n: int, at: Vector2, by := Vector2.ZERO) -> void:
	var d := InputEventScreenDrag.new()
	d.index = n
	d.position = main.get_viewport().get_final_transform() * at
	d.relative = main.get_viewport().get_final_transform().basis_xform(by)
	Input.parse_input_event(d)


func _say(i: int, what: String) -> void:
	print("monkey %d [%s %s %s t%s] %s" % [i, main.windows.open_key, main.setup.step, main.mode, main.game.turn if main.game != null else "-", what])


## Everything that can be pressed on what is on top.
func _targets() -> Array[Control]:
	var out: Array[Control] = []
	var view := main.get_viewport_rect()
	for c: Control in main.get_tree().root.find_children("*", "Control", true, false):
		var line := c as LineEdit
		var b := c as BaseButton
		if (b == null or b.disabled) and line == null and not (c is Slider):
			continue
		if not c.is_visible_in_tree() or c.is_queued_for_deletion() or main.dev._covered(c) or not view.has_point(c.get_global_rect().get_center()):
			continue
		var name := DevModes.words_of(c)
		if name in FORBIDDEN or c.tooltip_text.get_slice("\n", 0) in FORBIDDEN or (name == "Quitter" and _quits()):
			continue
		out.append(c)
	return out


## « Quitter » closes the program here.
func _quits() -> bool:
	return main.title.shown() or main.windows.is_open("pause") or (main.ask.is_open() and main.setup.step != "table")


func _press(i: int, c: Control) -> void:
	_say(i, "%s « %s »" % [c.get_class(), DevModes.words_of(c).replace("\n", " ").left(40)])
	var line := c as LineEdit
	var r := c.get_global_rect()
	await _click_at(r.get_center() if not c is CommandTile else r.position + Vector2(r.size.x / 2.0, (c as CommandTile).side / 2.0), MOUSE_BUTTON_LEFT)
	if line and is_instance_valid(line) and line.has_focus():
		for ch: String in ["", "Zoé", "[b]x", "é%s%d", "12"][rng.randi_range(0, 4)]:
			await _key(KEY_NONE, false, false, ch.unicode_at(0))
		if rng.randf() < 0.5:
			await _key(KEY_ENTER)


func _any_key(i: int) -> void:
	if rng.randf() < 0.35:
		var k: Key = KEYS[rng.randi_range(0, KEYS.size() - 1)]
		_say(i, "touche %s" % OS.get_keycode_string(k))
		await _key(k)
		return
	var a: Array = Keybinds.ACTIONS[rng.randi_range(0, Keybinds.ACTIONS.size() - 1)]
	_say(i, "touche de « %s »" % a[1])
	var s: Dictionary = a[3][0]
	await _key(s.k, s.get("ctrl", false), s.get("shift", false))


## From one card (or anywhere) to another place.
func _drag(i: int) -> void:
	var cards := _targets().filter(func(c: Control) -> bool: return c is UnitCard)
	var from: Vector2 = cards[rng.randi_range(0, cards.size() - 1)].get_global_rect().get_center() if not cards.is_empty() else _anywhere()
	var to := _anywhere()
	_say(i, "glisser %s → %s" % [from.round(), to.round()])
	_mouse(from, MOUSE_BUTTON_LEFT, true)
	await main.dev.frames(1)
	for k in 6:
		var mv := InputEventMouseMotion.new()
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		mv.position = from.lerp(to, (k + 1) / 6.0)
		mv.global_position = mv.position
		mv.relative = (to - from) / 6.0
		main.get_viewport().push_input(mv)
		await main.dev.frames(1)
	_mouse(to, MOUSE_BUTTON_LEFT, false)
	await main.dev.frames(2)


func _anywhere() -> Vector2:
	var v := main.get_viewport_rect().size
	return Vector2(rng.randf() * v.x, rng.randf() * v.y)


func _click_at(at: Vector2, button: MouseButton) -> void:
	if Platform.mobile() and button == MOUSE_BUTTON_LEFT:
		_finger(0, at, true)
		await main.dev.frames(2)
		_finger(0, at, false)
		await main.dev.frames(2)
		return
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	mv.relative = Vector2(2, 2)
	main.get_viewport().push_input(mv)
	await main.dev.frames(1)
	_mouse(at, button, true)
	await main.dev.frames(1)
	_mouse(at, button, false)
	await main.dev.frames(2)


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	ev.button_mask = ((1 << (button - 1)) if down else 0) as MouseButtonMask
	ev.position = at
	ev.global_position = at
	main.get_viewport().push_input(ev)


func _key(k: Key, ctrl := false, shift := false, unicode := 0) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.ctrl_pressed = ctrl
		ev.shift_pressed = shift
		ev.unicode = unicode if down else 0
		ev.pressed = down
		Input.parse_input_event(ev)
		await main.dev.frames(1)
	await main.dev.frames(1)


## What must hold after any gesture.
func _look(i: int) -> void:
	var n := CrashReport.watch.count()
	if n > errors:   # the player would see the error window
		errors = n
		_fail(i, "erreur du moteur : %s" % CrashReport.watch.recent()[-1])
	var g := main.game
	var now := Time.get_ticks_msec()
	if g == null:
		quiet_since = now
		if not main.title.shown() and not main.setup.shown():
			_fail(i, "écran vide")
		return
	for pid: String in g.order:
		if g.players[pid].r < 0 or g.players[pid].acts < 0:
			_fail(i, "%s : %d Richesses, %d Actions" % [pid, g.players[pid].r, g.players[pid].acts])
	for u: Dictionary in g.units:
		if u.prov < 0 or u.prov >= g.provinces.size() or (u.has("hero") and g.hero(u.hero).is_empty()):
			_fail(i, "compagnie perdue %s" % u)
	var who := "%s %d" % [g.cur_pid(), g.turn]
	if who != playing or g.over or main.my_turn() or main.dice_table.is_open() or main.ask.is_open():
		quiet_since = now
		playing = who
	elif now - quiet_since > STUCK_MS:
		_fail(i, "tour figé : %s joue, ordinateur en cours %s" % [g.cur_pid(), main.turns.ai_running])
		quiet_since = now


func _fail(i: int, what: String) -> void:
	bad.append("geste %d : %s" % [i, what])
	print("monkey ÉCHEC geste %d : %s" % [i, what])
