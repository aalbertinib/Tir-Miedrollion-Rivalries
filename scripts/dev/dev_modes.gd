class_name DevModes
extends RefCounted
## Trial and screenshot modes launched from the command line (godot -- --x): screenshots
## (--shot, --shot-sizes, --shot-catalog…), computer-only games
## (--autotest), tutorial (--tutotest), update (--updatetest), headless network
## (--nettest-*). Nothing here serves the player: these modes drive the main screen
## (`main`) from outside, as a player would, and print what they see.
## This script dispatches (helpers frames, wait_s: main.dev.frames); the modes live in dev_shots.gd, dev_ui_tests.gd,
## dev_game_tests.gd, dev_rule_tests.gd and dev_net_tests.gd.

## Command-line flag -> "module.function" that runs it, in launch order (run). Each of these,
## like --autotest, --nettest-* and --trailer, keeps away from the player's files (is_dev_run).
const MODES := {
	"--shot": "shots.shot", "--shot-sizes": "shots.shot_sizes", "--shot-catalog": "shots.shot_catalog", "--shot-look": "shots.shot_look",
	"--shot-march": "shots.shot_march", "--shot-tuto": "shots.shot_tuto", "--shot-mine": "shots.shot_mine",
	"--tutotest": "game_tests.tutotest", "--lifetest": "game_tests.lifetest", "--paneltest": "game_tests.paneltest", "--watchtest": "game_tests.watchtest",
	"--savetest": "game_tests.savetest", "--ruletest": "rule_tests.ruletest", "--updatetest": "game_tests.updatetest", "--unpacktest": "game_tests.unpacktest",
	"--cfgtest": "game_tests.cfgtest", "--langtest": "game_tests.langtest", "--routetest": "ui_tests.routetest", "--followtest": "ui_tests.followtest", "--edgetest": "ui_tests.edgetest",
	"--stilltest": "ui_tests.stilltest", "--toasttest": "ui_tests.toasttest", "--animtest": "ui_tests.animtest", "--tiptest": "ui_tests.tiptest",
	"--focustest": "ui_tests.focustest", "--questtest": "ui_tests.questtest", "--clicktest": "ui_tests.clicktest", "--turnlocktest": "ui_tests.turnlocktest",
	"--dragtest": "ui_tests.dragtest", "--zonetest": "ui_tests.zonetest", "--zonefilm": "ui_tests.zonefilm", "--monkeytest": "monkey.monkeytest", "--touchtest": "touch_tests.touchtest", "--playtest": "play_test.playtest",
}

## The main screen being driven.
var main: Main

var shots: DevShots
var ui_tests: DevUiTests
var game_tests: DevGameTests
var rule_tests: DevRuleTests
var net_tests: DevNetTests
var monkey: DevMonkey
var touch_tests: DevTouchTests
var play_test: DevPlayTest


## Seed of the next new game (0: chance). The picture runs play the same game every time.
var game_seed := 0


func _init(m: Main) -> void:
	main = m
	shots = DevShots.new(m)
	ui_tests = DevUiTests.new(m)
	game_tests = DevGameTests.new(m)
	rule_tests = DevRuleTests.new(m)
	net_tests = DevNetTests.new(m)
	monkey = DevMonkey.new(m)
	touch_tests = DevTouchTests.new(m)
	play_test = DevPlayTest.new(m)


## A test, capture or video run: settings, layout and saves of the player are left alone.
static func is_dev_run(args: PackedStringArray) -> bool:
	if "--autotest" in args:
		return true
	return Array(args).any(func(a: String) -> Variant: return MODES.has(a) or a.begins_with("--nettest") or a.begins_with("--trailer"))


## A run that drives the interface (test or capture, not online): no tir-miedrollion:// link
## registered, no automatic return to an online game.
static func is_ui_run(args: PackedStringArray) -> bool:
	return Array(args).any(func(a: String) -> bool: return (MODES.has(a) and a != "--updatetest") or a.begins_with("--shot"))


## Windowed runs: every 0.15 s, a visible wrapping label squeezed under 40 px (text one letter per
## line) on two scans in a row prints « ÉCRASÉ: » once; tools/run_tests.sh turns it into a failure.
func watch_squeezed() -> void:
	var seen := {}
	var prev := {}
	var t := Timer.new()
	t.wait_time = 0.15
	t.timeout.connect(func() -> void:
		var now := {}
		for node in main.get_tree().root.find_children("*", "Label", true, false):
			if not is_instance_valid(node):
				continue
			var lb: Label = node
			if lb.is_visible_in_tree() and lb.autowrap_mode != TextServer.AUTOWRAP_OFF and lb.text.length() >= 4 and lb.size.x > 0.0 and lb.size.x < 40.0:
				now[lb.get_instance_id()] = true
				if prev.has(lb.get_instance_id()) and not seen.has(lb.text):
					seen[lb.text] = true
					print("ÉCRASÉ: « %s » (%d px) dans %s" % [lb.text.substr(0, 40), int(lb.size.x), lb.get_path()])
		prev.clear()
		prev.merge(now))
	main.get_tree().root.add_child.call_deferred(t)   # main's own children go at each screen change
	t.autostart = true


## Starts every mode named in args (MODES), in table order.
func run(args: PackedStringArray) -> void:
	if DisplayServer.get_name() != "headless" and is_dev_run(args):
		watch_squeezed()
	if "--norender" in args:   # tests that save no picture: no frame drawn; needs --fixed-fps (waits in frames), off with GPU particles
		RenderingServer.render_loop_enabled = false
	for a in args:
		if a.begins_with("--game-seed="):
			game_seed = a.get_slice("=", 1).to_int()
		elif game_seed == 0 and (a.begins_with("--shot") or a == "--playtest"):
			game_seed = 11
	if is_dev_run(args):   # hints would sit over what the tests click; the lesson tests turn them on
		main.settings.hints = "--tutotest" in args or "--shot-tuto" in args
	for flag: Variant in MODES:
		if flag in args:
			var target: Array = MODES[flag].split(".")
			get(target[0]).call(target[1])


## Waits n frames.
func frames(n: int) -> void:
	for i in n:
		await main.get_tree().process_frame


## Waits until the map camera has not moved for 5 frames (at most max_frames).
func settle(m: MapView, max_frames: int) -> void:
	var still := 0
	var last := [m.center, m.zoom, m.board.position]
	for i in max_frames:
		await main.get_tree().process_frame
		var now := [m.center, m.zoom, m.board.position]
		still = still + 1 if now == last else 0
		last = now
		if still >= 5:
			return


## Waits s seconds (scene-tree timer).
func wait_s(s: float) -> void:
	await main.get_tree().create_timer(s).timeout


## Starts a solo game and waits for the player's turn, dice and events out of the way.
func play(house := "ceste", heroes: Array = ["str", "cha"]) -> void:
	main.setup.pick_house = house
	main.setup.pick_heroes = {}
	for k: String in heroes:
		main.setup.pick_heroes[k] = true
	main.turns.ai_fast = true
	main.start_game.call_deferred()
	while main.game == null:
		await main.get_tree().process_frame
	await my_turn()


## Waits for the player's turn, reading the events; false after s seconds.
func my_turn(s := 30.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while main.game != null and not main.game.over and (not main.my_turn() or main.turns.ai_running):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		main.turns.ai_fast = true
		hush()
		await main.get_tree().process_frame
	await frames(3)
	hush()
	return true


## Closes the dice, the events, the sheets and the notices.
func hush() -> void:
	if main.dice_table.is_open():
		main.dice_table.close(true)
	if main.game != null:
		main.game.popups.clear()
	main.ask.clear()
	if is_instance_valid(main.notifs.toasts):
		main.clear_children(main.notifs.toasts)


## The screen now; draws it first when --norender stopped the drawing.
func grab() -> Image:
	if not RenderingServer.render_loop_enabled:
		RenderingServer.force_draw(false)
	return main.get_viewport().get_texture().get_image()


## The screen as a PNG in the user data folder.
func snap(name: String) -> void:
	grab().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])


## Least shrink of a phone page: its smallest text stays near 12 sp (1.9 mm).
const LEAST_K := 0.86


## What is laid out wrong now: commands and texts past the edges of the screen, words cut
## without a bubble, commands lying on each other.
func misfits() -> Array[String]:
	var out: Array[String] = []
	var view := main.get_viewport_rect().grow(1.0)
	var hits: Array[Control] = []
	for n: Node in main.get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.1 or c.size.x < 1.0 or not (c is Label or c is BaseButton) or _covered(c):
			continue
		var r := c.get_global_rect()
		var seen := view
		var up := c.get_parent()
		while up is Control:
			if up is ScrollContainer or (up as Control).clip_contents:
				seen = seen.intersection((up as Control).get_global_rect())
			up = up.get_parent()
		var scrolled := seen != view
		var words := words_of(c)
		if not scrolled and not view.encloses(r):
			out.append("hors de l'écran : %s « %s » %s" % [c.get_class(), words.left(30), r])
		if c is BaseButton and seen.encloses(r):
			for o in hits:
				if _shared(c, o) > 60.0 and not (c is UnitCard and o is UnitCard) and not c is HeroPiece and not o is HeroPiece and not c.is_ancestor_of(o) and not o.is_ancestor_of(c) and _front(c) == _front(o):
					out.append("l'un sur l'autre : « %s » et « %s »" % [words.left(24), words_of(o).left(24)])
			hits.append(c)
	if Platform.mobile():
		out.append_array(scrolls())
	return out


## Area two commands share on screen, px²: their boxes, or the diamond and words of an order.
static func _shared(a: Control, b: Control) -> float:
	var both := a.get_global_rect().intersection(b.get_global_rect())
	if not a is CommandTile and not b is CommandTile or not both.has_area():
		return both.get_area()
	var sum := 0.0
	for p in _shapes(a):
		for q in _shapes(b):
			for part in Geometry2D.intersect_polygons(p, q):
				for i in part.size():
					sum += part[i].cross(part[(i + 1) % part.size()]) / 2.0
	return absf(sum)


static func _shapes(c: Control) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for o in (c as CommandTile).outline() if c is CommandTile else [CommandTile._corners(Rect2(Vector2.ZERO, c.size))]:
		out.append(c.get_global_transform() * o)
	return out


## Phone: main screens and the panels on the map that hide part of their content behind a
## scroll (the book, menus and the game master's tools may scroll).
func scrolls() -> Array[String]:
	var out: Array[String] = []
	var main_parts: Array[Control] = []
	var s := main.windows.current()
	if s and s.is_open() and not s is GameMasterScreen and not s is BookPage:
		main_parts.append(s.root)
	if main.hud and is_instance_valid(main.hud.layer):
		main_parts.append(main.hud.layer)
	var fronts: Array = [main.title] + main.setup.pages.values()
	for f: Variant in fronts:
		if f is GameScreen and is_instance_valid((f as GameScreen).root):
			main_parts.append((f as GameScreen).root)
	for n: Node in main.get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if not sc.is_visible_in_tree() or sc.get_child_count() == 0 or _covered(sc):
			continue
		if not main_parts.any(func(c: Control) -> bool: return c.is_ancestor_of(sc)):
			continue
		var inner := sc.get_child(0) as Control
		var more := inner.get_combined_minimum_size().y - sc.size.y
		if more > 4.0:
			var by := sc.get_parent()
			while by and not (by.get_script() and (by.get_script() as Script).get_global_name() != ""):
				by = by.get_parent()
			out.append("défile : %s +%d px" % [(by.get_script() as Script).get_global_name() if by else "?", int(more)])
	for n: Node in main.get_tree().root.find_children("*", "FitBox", true, false):
		var f := n as FitBox
		if f.is_visible_in_tree() and not _covered(f):
			if f.cut() > 2.0:
				out.append("coupé : page ×%.2f, %d px cachés" % [f.k, int(f.cut())])
			elif f.k < LEAST_K:
				out.append("trop petit : page ×%.2f, besoin %s, place %s" % [f.k, (f.get_child(0) as Control).get_combined_minimum_size(), f.size])
	return out


static func words_of(c: Control) -> String:
	for k: String in ["caption", "words", "name_under", "text"]:
		if c.get(k) is String and c.get(k) != "":
			return c.get(k)
	return c.tooltip_text.get_slice("\n", 0)


## Behind an open screen, a sheet or the dice.
func _covered(c: Control) -> bool:
	var over := func(n: Node) -> bool: return n == c or n.is_ancestor_of(c)
	if main.ask.is_open():
		return not over.call(main.ask.top())
	if main.dice_table.is_open():
		return not over.call(main.dice_table)
	return main.windows.is_open() and not over.call(main.windows.stage)


## Layer a control belongs to: what lies on another layer may cover it.
func _front(c: Control) -> Node:
	var n: Node = c
	while n.get_parent() != null:
		var up := n.get_parent()
		if up == main or up == main.sheets or up == main.windows.stage or up == main.overlay_root or up is CanvasLayer:
			return n
		n = up
	return n
