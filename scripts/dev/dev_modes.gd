class_name DevModes
extends RefCounted
## Trial and screenshot modes launched from the command line (godot -- --x): screenshots
## (--shot, --shot-sizes, --shot-panels, --shot-catalog), computer-only games
## (--autotest), tutorial (--tutotest), update (--updatetest), headless network
## (--nettest-*). Nothing here serves the player: these modes drive the main screen
## (`main`) from outside, as a player would, and print what they see.
## This script dispatches (helpers frames, wait_s: main.dev.frames); the modes live in dev_shots.gd, dev_ui_tests.gd,
## dev_game_tests.gd and dev_net_tests.gd.

## Command-line flag -> "module.function" that runs it, in launch order (run). Each of these,
## like --autotest, --nettest-* and --trailer, keeps away from the player's files (is_dev_run).
const MODES := {
	"--shot": "shots.shot", "--shot-mine": "shots.shot_mine", "--shot-sizes": "shots.shot_sizes", "--shot-panels": "shots.shot_panels",
	"--shot-catalog": "shots.shot_catalog", "--shot-rules": "shots.shot_rules", "--shot-armies": "shots.shot_armies", "--shot-look": "shots.shot_look",
	"--shot-march": "shots.shot_march", "--shot-tuto": "shots.shot_tuto", "--tutotest": "game_tests.tutotest", "--lifetest": "game_tests.lifetest", "--paneltest": "game_tests.paneltest", "--watchtest": "game_tests.watchtest", "--savetest": "game_tests.savetest", "--ruletest": "game_tests.ruletest",
	"--routetest": "ui_tests.routetest", "--followtest": "ui_tests.followtest", "--edgetest": "ui_tests.edgetest", "--stilltest": "ui_tests.stilltest", "--toasttest": "ui_tests.toasttest", "--animtest": "ui_tests.animtest", "--dottest": "ui_tests.dottest", "--focustest": "ui_tests.focustest",
	"--clicktest": "ui_tests.clicktest", "--turnlocktest": "ui_tests.turnlocktest", "--updatetest": "game_tests.updatetest", "--unpacktest": "game_tests.unpacktest", "--cfgtest": "game_tests.cfgtest",
}

## The main screen being driven.
var main: Main

var shots: DevShots
var ui_tests: DevUiTests
var game_tests: DevGameTests
var net_tests: DevNetTests


func _init(m: Main) -> void:
	main = m
	shots = DevShots.new(m)
	ui_tests = DevUiTests.new(m)
	game_tests = DevGameTests.new(m)
	net_tests = DevNetTests.new(m)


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
