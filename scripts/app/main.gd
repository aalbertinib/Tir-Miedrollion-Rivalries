class_name Main
extends Control
## Composition root of the game: one node for the whole screen. It owns the state
## (game, the selection, who plays which house, settings), builds the title, setup
## and game screens, and holds one component per concern; each component is a
## RefCounted made with X.new(self) that reaches the rest through `main`.
##
## Screens: the map fills the window during a game, with Hud over it (scripts/ui/hud/);
## everything else is a GameScreen opened by WindowManager (scripts/ui/screens/ and
## scripts/ui/book/), over the map or over the title. Questions are vellum sheets (AskSheet).
##
## Rules of the road for components:
## - every game order goes through act(method, args) (solo, host or sent to the host);
## - a node kept across an await or a timer is checked (== null / is_instance_valid)
##   before use: build_game_ui and the screen builders free the old screen's nodes;
## - a coroutine that outlives its game compares `game` with the one it started on.


# --- Layout constants ------------------------------------------------------------------------

## Smallest canvas the interface is drawn for: « Taille de l'interface » does not
## enlarge it past that (at 100 %, the canvas is at least 1600×900).
const MIN_CANVAS := Vector2(1280, 720)
## Smallest window (pixels): below that, the text becomes too small to read.
const MIN_WINDOW := Vector2i(1280, 720)
const END_BANNER_S := 2.2   # the ribbon is read before the crowning opens (TurnFeedback.ribbon)


# --- Game state ------------------------------------------------------------------------------

var game: Game
var game_id := ""         # name of the save file
var resume_data := {}     # save to resume ({}: new game)
var pending_load := {}   # {d, how}: game to resume after leaving the current one
var acting_house := ""
var player_house := ""            # the player's house ("": game master without a house)
var house_control := {}            # house -> "ai", "player" or "mj": who plays it
var learning := false        # learning game: map cut to the player's domain, other houses idle, not saved
var learn_camp := -1         # province of the Routiers to chase


# --- Selection and map mode ------------------------------------------------------------------

var map: MapView
var board_layer: Control   # what lies on the map: the Hud, the notices
var sel_prov := -1
var sel_kind := "prov"    # what the sheet and the ring show: "prov" or "hero"
var sel_hero := -1
var _last_capital := -1   # shown by next_capital()
var sel_units := {}
var mode := ""          # "", "hero_move", "mj_place"
var mode_hero := -1


# --- Online state (the net node itself: net) -------------------------------------------------

var net: Net                   # Node (scripts/net/net.gd): online game, keeps its links from one screen to the next
var net_msg := ""         # last disconnection reason, shown at setup
var player_name := ""     # name shown in the lobby
var is_mj := false
var lead_peer := 1        # lead: plays the houses set to "mj" (the game master, otherwise the host)
var last_cur := ""       # house whose turn it was at the last refresh
var seat_names := {}      # house -> name of its player (at launch); "": no name given
var mj_name := ""         # name of the game master ("": none)
var paused := false       # game master: game paused
var waiting := {}         # house -> name of its disconnected player: game suspended while the lead waits
var away := {}            # host: houses taken over by the computer when their player left


# --- Player settings -------------------------------------------------------------------------

## Player settings (SettingsController.SETTINGS_FILE); default values here.
var settings := {"fullscreen": false, "scale": Platform.first_scale(),
	"ai_pause": 0.7, "toast": 9.0, "confirm_end": true, "emblems": true, "map_cb": false, "first_steps": true,
	"scale_mode": "native", "sharp": true, "text": "net", "tip_delay": 0.5, "sound_volume": 0.7, "mute": false, "music_volume": 0.5, "mute_music": false,
	"anim": true, "follow_others": true, "follow_sel": true, "tutorial_ask": true, "tutorial_done": false, "dice": "manual", "voices": true, "beta": false, "map_mode": "", "cmd_follow": "fade", "names": false, "player_name": "", "hints": true, "hints_seen": ""}.merged(MapView.LOOK_DEFAULT)
var settings_io := true        # read and write SETTINGS_FILE (not during the tests)
var end_ask := true       # ask for confirmation if Actions remain


# --- Permanent nodes (kept from one screen to the next) --------------------------------------

var overlay: CanvasLayer
var overlay_root: Control       # layer root, carries the theme
var sfx: Sfx
var fx: Fx
var snackbar: Snackbar
var tips: TipLayer              # hover bubbles, above everything else
var sheets: Control             # layer of the vellum sheets (AskSheet, news, « Ordres encore possibles »)
var tutorial: Tutorial
var counsel: Hints              # one-time hints during play (HintFlow offers them)
var dice_table: DiceTable                # game-start dice table (scripts/ui/dice/dice_table.gd). Build/open/close/fill/save_state/load_state.
var updater: Updater               # Node (scripts/app/updater.gd): versions published on GitHub


# --- Components (RefCounted, each holds main): screens ---------------------------------------

var windows := WindowManager.new(self)          # opens one screen at a time
var ask := AskSheet.new(self)                   # questions, choices, events to read
var quest_sheet := QuestSheet.new(self)         # a quest of the map, read from its medallion
var title := TitleMenu.new(self)                # the screen at launch
var setup := SetupScreen.new(self)              # house, heroes, rivals; the online table
var pause := PauseScreen.new(self)              # Escape
var rules_win := RulesPage.new(self)            # the book: rules…
var settings_win := SettingsPage.new(self)      # … settings…
var keys_win := KeysPage.new(self)              # … keys…
var saves_win := SavesPage.new(self)            # … saved games
var exchange_win := ExchangeScreen.new(self)    # offers made to a computer house
var _held_snacks: Array[Array] = []
var mj_panel := GameMasterScreen.new(self)
var end_screen := EndScreen.new(self)
var err_win := ErrorWindow.new(self)            # error details, copy, report (CrashReport.watch)


# --- Components: on the map ------------------------------------------------------------------

var hud := Hud.new(self)                        # everything that lies on the map
var todo_menu := TodoMenu.new(self)             # « Ordres encore possibles »
var notifs := Notifications.new(self)           # events, toasts, the news
var hints := RuleHints.new(self)                # rule terms on hover, rich-text builders
var feedback := TurnFeedback.new(self)          # marches, bursts, voices, ribbons
var order_list := OrderList.new(self)           # what the selection can be ordered to do
var explain := Explain.new(self)                # how each number is obtained
var recap := Recap.new(self)                    # what the others did during their turn


# --- Components: game flow, input, online ----------------------------------------------------

var prefs := SettingsController.new(self)       # settings.cfg: load, save, apply
var turns := TurnFlow.new(self)                 # end of turn, the computer's turns
var orders := MapOrders.new(self)               # province clicks, marches, attacks
var shortcuts := InputRouter.new(self)          # keys, Escape, right click, Escape menu
var undo := UndoStack.new(self)                 # solo Ctrl+Z
var dice := DiceFlow.new(self)                  # game-start turn-order dice
var fights := FightDice.new(self)               # dice of battles and duels, thrown on screen
var learn := LearningGame.new(self)             # learning game and its tutorial steps
var counsel_flow := HintFlow.new(self)          # when a one-time hint has its moment
var save_store := SaveStore.new(self)           # scripts/app/save_store.gd
var online := OnlineSession.new(self)           # hosting, joining, seats, players gone
var net_sync := NetSync.new(self)               # host order checks, state sync
var reconnect := AutoReconnect.new(self)        # scripts/net/auto_reconnect.gd
## Test and capture modes (--autotest, --shot…), see scripts/dev/dev_modes.gd.
var dev := DevModes.new(self)


# --- Lifecycle: launch, overlay, quitting ----------------------------------------------------

## Launch: theme and window, settings, permanent layer and nodes (net, updater),
## then the title screen, or the test / capture mode named on the command line.
func _ready() -> void:
	Lang.use()
	UserMigration.run()
	var args := OS.get_cmdline_user_args()
	get_window().theme = UITheme.build()
	settings_io = not DevModes.is_dev_run(args)
	if Platform.mobile():
		OS.low_processor_usage_mode_sleep_usec = 16667   # idle: 60 loops a second at most, not 145
	if not settings_io:
		SaveStore.save_dir = "user://test_saves/"   # tests never fill the player's saves list
		CrashReport.listen()
	_idle_timer = Timer.new()
	_idle_timer.wait_time = 5.0
	_idle_timer.autostart = true
	_idle_timer.timeout.connect(_idle_check)
	add_child(_idle_timer)
	_place_window()
	get_window().size_changed.connect(prefs.fit_scale)
	_build_overlay()
	prefs.load_file()
	_build_net()
	updater = Updater.new()
	updater.name = "Updater"
	updater.beta = settings.beta
	add_child(updater)
	updater.changed.connect(title.fill_notice)
	if settings_io:
		updater.check_latest()   # not during the tests (--autotest, --nettest-*, --shot)
	_open_first_screen(args)
	if Platform.mobile() and settings_io:
		RenderWarm.start(self, func(built: float, drawn: float) -> void: print("[tempo] préchauffage du rendu : %.0f ms + dessin %.0f ms" % [built, drawn]))


## Places the window: never smaller than the interface can take, out of sight for a quiet test.
func _place_window() -> void:
	var w := get_window()
	if not settings_io and ProjectSettings.get_setting("display/window/size/no_focus", false):
		# tools/godot_quiet.sh opens it on another monitor; with only one, out of sight
		# (moving it to another screen from here would take the focus)
		if DisplayServer.get_screen_count() == 1:
			w.position = Vector2i(-20000, -20000)
	if DisplayServer.get_name() != "headless":
		var scr := DisplayServer.screen_get_usable_rect(w.current_screen).size
		w.min_size = Vector2i(mini(MIN_WINDOW.x, scr.x), mini(MIN_WINDOW.y, scr.y))


## The online link, and who listens to it.
func _build_net() -> void:
	net = Net.new()
	net.name = "Net"
	add_child(net)
	net.lobby_changed.connect(setup.check)
	net.status_changed.connect(setup.check)
	net.started.connect(net_sync.on_started)
	net.state_received.connect(net_sync.on_state)
	net.act_received.connect(net_sync.on_act)
	net.peer_lost.connect(net_sync.on_peer_lost)
	net.closed.connect(online.on_net_closed)
	net.save_received.connect(save_store.on_save_received)
	net.peer_back.connect(net_sync.on_peer_back)
	net.key_received.connect(reconnect.on_key_received)
	net.chat_changed.connect(setup.on_chat)
	net.version_refused.connect(online.on_version_refused)


## What the command line asks for: an invitation, a test, a capture; otherwise the title.
func _open_first_screen(args: PackedStringArray) -> void:
	# Launched by a tir-miedrollion:// link: its text arrives in the arguments; a booby-trapped link
	# must not be able to slip other options in there (open a game, tests…).
	var link: Array = Array(args).filter(func(a: String) -> bool: return a.begins_with("--join="))
	if not link.is_empty():
		setup.open()
		online.join_link(link[0].substr(7))
		online.register_link()
		return
	if "--autotest" in args:
		dev.game_tests.autotest()
		return
	if settings_io:
		var crashed := CrashReport.begin()
		var et := Timer.new()
		et.wait_time = 0.5
		et.autostart = true
		et.timeout.connect(err_win.check)
		overlay.add_child(et)   # main's own children go at each screen change (_clear)
		title.open()
		if crashed != "":
			_crash_dialog(crashed)
	else:
		setup.open()   # test and shot modes start on the setup screen
	dev.run(args)   # every test and capture mode named on the command line
	for arg in args:
		if arg.begins_with("--trailer"):   # presentation videos (scripts/dev/trailer.gd)
			# under the root: the game screen, built later, clears main's children
			var trailer := Trailer.new(self)
			get_tree().root.add_child.call_deferred(trailer)
			trailer.run.call_deferred(arg.get_slice("=", 1) if arg.contains("=") else "bande")
			return
	var test := false
	for arg in args:
		if arg == "--nettest-resume" or arg.begins_with("--nettest-host"):
			test = true
			dev.net_tests.nettest("resume" if arg == "--nettest-resume" else "host", arg.get_slice("=", 1) if arg.contains("=") else "2")
		elif arg.begins_with("--nettest-join=") or arg.begins_with("--nettest-mj=") or arg.begins_with("--nettest-rejoin="):
			test = true
			dev.net_tests.nettest(arg.get_slice("=", 0).trim_prefix("--nettest-"), arg.get_slice("=", 1))
	# no capture mode (--shot, --shot-sizes…): neither a registered link nor an
	# automatic return to an online game left by another test
	if not test and not DevModes.is_ui_run(args):
		online.register_link()
		reconnect.try_at_launch()


## Permanent CanvasLayer over every screen: sounds, effects, then from bottom to top the
## open screen, the lesson, the dice table, the vellum sheets, short messages and bubbles.
func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.name = "Overlay"
	overlay.layer = 10
	add_child(overlay)
	# the window theme does not cross a CanvasLayer: a root that carries it
	overlay_root = Control.new()
	overlay_root.name = "Racine"
	overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.theme = get_window().theme
	overlay.add_child(overlay_root)
	# icons rendered fine enough for the screen (2× at least, 3× on a 4K screen)
	if DisplayServer.get_name() != "headless":
		var sh := DisplayServer.screen_get_size(get_window().current_screen).y
		Icons.oversample = clampf(ceilf(sh / 900.0 * 1.25 * 2.0) / 2.0, 2.0, 4.0)
	sfx = Sfx.new()
	sfx.name = "Sfx"
	overlay.add_child(sfx)
	fx = Fx.new()
	fx.name = "Fx"
	fx.sfx = sfx
	fx.layer = overlay_root
	overlay.add_child(fx)
	fx.denied.connect(func(_b: Variant, r: Variant) -> void: snack(r, "warn"))
	windows.build(overlay_root)
	_register_screens()
	tutorial = Tutorial.new()
	tutorial.fx = fx
	tutorial.sfx = sfx
	overlay_root.add_child(tutorial)
	tutorial.busy = learn.tutorial_busy
	tutorial.safe = func() -> Variant: return hud.free_rect() if game != null and map != null else get_viewport_rect()
	tutorial.finished.connect(learn.on_tutorial_end)
	tutorial.step_changed.connect(learn.on_tutorial_step)
	counsel = Hints.new()
	overlay_root.add_child(counsel)
	counsel.busy = func() -> bool: return game == null or windows.is_open() or ask.is_open() or dice_table.is_open() or fights.playing() or not my_turn() or (tutorial.running() and (not tutorial.free_chapter() or tutorial._focus >= 0))
	counsel.avoid = func() -> Rect2: return tutorial._card.get_global_rect() if tutorial.running() and tutorial._card.visible else Rect2()
	counsel.read.connect(counsel_flow.mark)
	counsel.muted.connect(counsel_flow.mute)
	dice_table = DiceTable.new()
	dice_table.fx = fx
	dice_table.sfx = sfx
	dice_table.roll_requested.connect(dice.on_roll)
	dice_table.skip_requested.connect(dice.finish)
	dice_table.rule_requested.connect(dice.tell_rule)
	dice_table.busy = ask.is_open
	overlay_root.add_child(dice_table)
	fights.build(overlay_root)
	sheets = Control.new()
	sheets.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(sheets)
	snackbar = Snackbar.new()
	overlay_root.add_child(snackbar)
	tips = TipLayer.new()
	tips.touch = Platform.mobile()
	if Platform.mobile():
		overlay.add_child(KeyboardLift.new())
	tips.scope = func() -> Control: return get_tree().root.get_node_or_null(get_path()) as Control
	overlay_root.add_child(tips)


func _register_screens() -> void:
	for spec: Array in [["pause", pause], ["armies", CampScreen.new(self)], ["battle", BattleScreen.new(self)], ["duel", DuelScreen.new(self)],
			["quest", QuestScreen.new(self)], ["inf", InfluenceScreen.new(self)], ["embassy", EmbassyScreen.new(self)], ["exch", exchange_win],
			["lens", LensScreen.new(self)], ["mj", mj_panel], ["end", end_screen], ["journal", ChroniclePage.new(self)], ["info", RealmPage.new(self)],
			["stats", AccountsPage.new(self)], ["rules", rules_win], ["saves", saves_win], ["settings", settings_win], ["keys", keys_win],
			["look", LookScreen.new(self)], ["licences", CreditsPage.new(self)]]:
		windows.register(spec[0], spec[1])


## Quitting the game: the crash marker is cleared (a clean exit).
func _exit_tree() -> void:
	if not settings_io and CrashReport.watch != null and CrashReport.watch.count() > 0:
		print("ERREUR DU MOTEUR (%d), dernière : %s" % [CrashReport.watch.count(), CrashReport.watch.recent()[-1]])   # run_tests.sh fails on it
	CrashReport.finish()


## The last run crashed (engine backtrace in its log): say where its report is.
func _crash_dialog(zip: String) -> void:
	ask.confirm("warn", tr("Le jeu s'est arrêté"), tr("Un rapport a été créé. Il reste sur votre %s tant que vous ne l'envoyez pas.\n%s") % ["appareil" if Platform.mobile() else "ordinateur", zip.get_file()],
		tr("Rapport"), CrashReport.open_folder.bind(zip), tr("Ignorer"))


## Online, your turn and no input for IDLE_NUDGE seconds: pendulum sound and the
## taskbar entry flashes, again every IDLE_REPEAT seconds (the others are waiting).
const IDLE_NUDGE := 90.0
const IDLE_REPEAT := 45.0
var _idle_since := 0.0
var _idle_timer: Timer   # kept across screens (_clear)
## Every 5 s (online, your turn, no input for IDLE_NUDGE s): pendulum sound and a taskbar flash.
func _idle_check() -> void:
	if game == null or game.over or not net.is_online() or not my_turn() or turns.ai_running or online.halted():
		_idle_since = Time.get_ticks_msec() / 1000.0
		return
	var idle := Time.get_ticks_msec() / 1000.0 - _idle_since
	if idle >= IDLE_NUDGE and fmod(idle - IDLE_NUDGE, IDLE_REPEAT) < 5.0:   # timer ticks every 5 s
		sfx.play("clock")
		DisplayServer.window_request_attention()


## Save name of a new game: date, time and a random suffix.
func new_game_id() -> String:
	return "%s_%06x" % [Time.get_datetime_string_from_system(false, false).replace(":", "").replace("T", "-"), randi() & 0xffffff]


## Leaves the game (what: "main" title, "quit" the program, "load" pending_load), after a
## question if one is running.
func ask_quit(what: String) -> void:
	if what != "load":
		pending_load = {}
	if game == null:
		leave_game(what)
		return
	var head: String = {"quit": tr("Quitter le jeu ?"), "load": tr("Reprendre une autre partie ?")}.get(what, tr("Quitter la partie ?"))
	var yes: String = {"quit": tr("Quitter"), "load": tr("Reprendre")}.get(what, tr("Écran titre"))
	var msg := tr("Tour %d enregistré. Vous pourrez reprendre depuis l'écran titre.") % game.turn
	if net.role == "client":
		msg = tr("Vous quittez la partie en ligne. L'hôte peut garder votre place ou confier votre maison à l'ordinateur.")
	elif learning:
		msg = tr("La partie d'apprentissage ne s'enregistre pas.")
	elif net.role == "host":
		msg = tr("Vous êtes l'hôte : la partie s'arrête pour tous. Elle est enregistrée et vous pourrez la reprendre.")
	elif game.over:
		msg = tr("La partie est terminée.")
	ask.confirm({"quit": "quit", "load": "folder"}.get(what, "title"), head, msg, yes, leave_game.bind(what), tr("Rester"))


## Saves the game if it can be, then quits, sets up another one ("again"), resumes
## pending_load ("load") or goes back to the title.
func leave_game(what: String) -> void:
	if game != null and net.role != "client" and not game.over and game_id != "" and settings_io:
		save_store.save_game()
	if what == "quit":
		get_tree().quit()
		return
	clear_overlay()
	reconnect.stop()
	net.leave()
	if what == "load" and not pending_load.is_empty():
		var pl := pending_load
		pending_load = {}
		save_store.resume(pl.d, pl.how)
	elif what == "again":
		setup.open()
	else:
		title.open()


## Nothing of the screen being left stays over the next one.
func clear_overlay() -> void:
	tutorial.stop(false, true)
	counsel.clear()
	dice_table.close(false)
	fights.reset()
	windows.reset()
	ask.clear()
	notifs.reset()
	todo_menu.close()
	feedback.reset()


# --- Engine input callbacks (the work is in InputRouter and MapOrders) -----------------------

## Phone: the back gesture is Escape; the game is saved when the app leaves the screen.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		shortcuts.back_gesture()
	elif what == NOTIFICATION_APPLICATION_PAUSED and Platform.mobile() and game != null and not game.over and net.role != "client" and game_id != "":
		save_store.save_game()


## Before the interface: idle clock, shortcut capture, right click closing the topmost
## thing, mouse-button shortcuts, middle click pinning the tooltip under the mouse.
func _input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton or ev is InputEventKey) and ev.is_pressed():
		_idle_since = Time.get_ticks_msec() / 1000.0
	if keys_win.capturing != "":
		keys_win.capture_input(ev)
		return
	# Enter after a click on an order ends the turn instead of playing the order again;
	# a tile reached with Tab keeps it
	if ev is InputEventKey and ev.pressed and Keybinds.find(ev) == "end_turn":
		var fo := get_viewport().gui_get_focus_owner()
		if fo is BaseButton and not fo.has_focus(true) and not sheets.is_ancestor_of(fo):
			fo.release_focus()
	var mb := ev as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT and not shortcuts.owns_right_click(get_viewport().gui_get_hovered_control()) and shortcuts.close_top():
		get_viewport().set_input_as_handled()
		return
	# shortcut bound to a mouse button other than left / right (wheel, middle, 4, 5)
	if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and shortcuts.run_action(Keybinds.find(mb)):
		get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_MIDDLE:
		return
	if tips.pin():
		get_viewport().set_input_as_handled()


## Keyboard shortcuts the interface did not take (Escape first).
func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE:   # menu, or close whatever is open (see shortcuts.escape)
		shortcuts.escape()
		get_viewport().set_input_as_handled()
		return
	if keys_win.capturing != "":
		return   # Escape alone cancels the capture (handled in _input)
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit:
		return   # typing: no shortcut
	if shortcuts.run_action(Keybinds.find(k)):
		get_viewport().set_input_as_handled()


## Shortcuts bound to a mouse button: left and right click only where
## the interface did not take them (the other buttons in _input, before it).
func _unhandled_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb == null or keys_win.capturing != "" or mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if shortcuts.run_action(Keybinds.find(mb)):
		get_viewport().set_input_as_handled()


# --- Starting a game (new or resumed) and building its screen --------------------------------

## Solo or host: sets the game up (new or resumed) with the lobby's choices.
## Client: the same button says "I'm ready".
func start_game() -> void:
	if net.role == "client":
		setup.pick_ready = not setup.pick_ready
		setup.check()
		return
	var fresh := resume_data.is_empty()
	var picks: Dictionary = net.lobby if net.role == "host" else {1: net_sync.pick()}
	var claimed := {}
	for id: Variant in picks:
		if picks[id].get("house", "") != "":
			claimed[picks[id].house] = id
	is_mj = picks[1].get("mj", false)
	paused = false
	# player names, for the saves; a resume keeps those of the houses not taken over
	seat_names = Dictionary(resume_data.get("names", {})).duplicate()
	mj_name = ""
	for id: Variant in picks:
		var nm := str(picks[id].get("name", "")).strip_edges()
		if picks[id].get("mj", false):
			mj_name = nm if nm != "" else tr("sans nom")
		if picks[id].get("house", "") != "":
			seat_names[picks[id].house] = nm
	if fresh:
		_new_game(picks, claimed)
	else:
		_load_game(resume_data)
	_seat_houses(claimed)
	player_house = picks[1].get("house", "")
	acting_house = player_house if player_house != "" else game.order[0]
	lead_peer = net.lead_peer() if net.role == "host" else 1
	last_cur = ""
	resume_data = {}
	if net.role == "host":
		net_sync.reset()
		away = {}
		waiting = {}
		net.start({"state": game.to_state(), "ctrl": house_control, "id": game_id, "lead": lead_peer, "fresh": fresh}.merged(Look.to_state()))
	learn.next_game = false
	build_game_ui()
	prefs.play_music()
	sel_prov = my_capital()
	refresh()
	if map and learning:
		map.follow.call_deferred(map.scope.keys(), 1.6, 0.6)
	elif map:
		map.focus.call_deferred(sel_prov, 1.4)
	if learning:
		tutorial.reset()
	await _open_first_turn(fresh)


## A new game from what each player chose. picks: peer -> choices; claimed: house -> peer.
func _new_game(picks: Dictionary, claimed: Dictionary) -> void:
	var hh := {}
	var sets := {}
	for pid: Variant in claimed:
		var p: Dictionary = picks[claimed[pid]]
		hh[pid] = p.heroes
		if p.set != "":
			sets[pid] = p.set
	Look.reset()
	for pid: Variant in sets:
		Look.assign(pid, sets[pid])
	game = Game.new()
	learning = learn.next_game and net.role == "" and claimed.size() == 1
	learn.seen = {}
	learn_camp = -1
	if learning:
		learn_camp = game.setup_learning(hh, claimed.keys()[0])
	else:
		game.setup(hh, dev.game_seed, true)   # turn order: die by die, at the dice table (_show_dice)
	AI.assign(game, net.ai_styles if net.role == "host" else setup.ai_styles)
	for h: Dictionary in game.heroes:
		if claimed.has(h.fac):
			Look.genders[h.id] = picks[claimed[h.fac]].genders.get(h.type, "m")
	game_id = "" if learning else new_game_id()
	save_store.saved_turn = -1


## A saved game, as its file holds it (SaveStore.pack).
func _load_game(d: Dictionary) -> void:
	learning = false
	game = Game.new()
	game.load_saved(d.state)
	game.popups = []
	game.rng.seed = d.seed
	game.rng.state = d.rng
	Look.load_state(d)
	game_id = str(d.id) if SaveStore.id_ok(d.get("id")) else new_game_id()
	save_store.saved_turn = game.turn
	game.log_msg("Partie reprise au tour %d." % game.turn, "", -1, "turn")


## Who plays each house: a player, the computer, the game master, or nobody (lesson).
func _seat_houses(claimed: Dictionary) -> void:
	house_control = {}
	for pid: String in game.order:
		var c := "ai"
		if claimed.has(pid):
			c = "player"
		elif learning:
			c = "idle"
		elif net.role == "host":
			c = net.seat(pid)
		house_control[pid] = c
		game.humans[pid] = c in ["player", "mj"]


## Dice for the turn order, computer houses that play first, then the lesson or its offer.
func _open_first_turn(fresh: bool) -> void:
	dice.done_peers = {}
	var shown: bool = fresh and not game.start_rolls.is_empty() and (settings_io or dice.test)   # as _show_dice
	if not fresh:
		dice.finish()   # game resumed mid-draw: the remaining dice drawn from here
	var guided := learning
	var started := game   # every await below can outlive this game (left, or another one started)
	if fresh and (not await dice.show() or game != started):
		return
	if net.role == "host" and shown:
		await dice.wait_all()
		if game != started:
			return
	await turns.run_ai()
	if game != started:
		return
	refresh()
	while is_inside_tree() and ask.is_open("event"):  # turn-order draw read first
		await get_tree().process_frame
	if game == started and game != null and not game.over:
		if guided:
			learn.start_tutorial()
		elif game.turn <= 1:
			learn.offer()


## Builds the game screen from scratch (old screen freed): the map, the Hud, the toasts.
func build_game_ui() -> void:
	clear_children(self)
	clear_overlay()
	setup.leave_screen()
	sel_kind = "prov"
	sel_hero = -1
	recap.clear()
	map = MapView.new()
	map.game = game
	map.scope = learn.scope() if learning else {}
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	map.banner_y = 70.0
	map.province_clicked.connect(orders.on_province)
	map.hero_clicked.connect(orders.on_hero)
	map.hovered.connect(orders.on_map_hover)
	map.quest_clicked.connect(quest_sheet.open)
	map.quest_hovered.connect(orders.on_quest_hover)
	map.cancel_requested.connect(orders.cancel)
	map.home_requested.connect(next_capital)
	map.settled.connect(notifs.place)   # beside where the hero or place has come to
	map.mode_changed.connect(func(m: Variant) -> void: prefs.set_value("map_mode", m))
	add_child(map)
	map.set_mode(settings.map_mode)
	MapView.set_look(map.board_mat, settings)
	end_ask = settings.confirm_end
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	board_layer = layer
	Platform.keep_safe(layer, true)
	hud.build(layer)
	notifs.build(layer)
	feedback.seen = {}
	feedback.cue_top = null
	fights.reset()
	map.anim = settings.anim
	sync_view_offset.call_deferred()


## An opaque screen, the dice table or a fight covers the whole map: the map and what lies on
## it are not drawn (half of a frame or more, the heavier part on a phone).
func _process(_delta: float) -> void:
	if not is_instance_valid(map) or not is_instance_valid(board_layer):
		return
	var hid := windows.covers() or dice_table.covers() or fights.playing()
	if map.visible == hid:
		map.visible = not hid
		board_layer.modulate.a = 0.0 if hid else 1.0   # not drawn, its layout left alone


# --- Selection: province, hero, capital ------------------------------------------------------

## Capital to recentre on: the starting one if held, otherwise the first held.
func my_capital() -> int:
	var caps := game.capitals_in_order(acting_house)
	return caps[0] if not caps.is_empty() else game.capital_of(acting_house)


## Selects your capital and centres the map on it.
func go_capital() -> void:
	if game == null:
		return
	var c := my_capital()
	if c >= 0:
		select_province(c, true)


## « Capitale »: your capital, or the latest taken if it is lost; pressed again, the next one you hold.
func next_capital() -> void:
	if game == null:
		return
	var caps := game.capitals_in_order(acting_house)
	if caps.is_empty():
		sfx.play("error")
		snack(tr("Vous ne possédez plus aucune capitale."), "warn")
		return
	var again := sel_kind == "prov" and sel_prov == _last_capital
	_last_capital = caps[(caps.find(sel_prov) + 1) % caps.size()] if again else caps[0]
	select_province(_last_capital, true)


## Ticked companies standing in the chosen province (ticks elsewhere count only for a march).
func sel_here() -> Array:
	return sel_units.keys().filter(func(id: Variant) -> bool: return game.unit(id).get("prov", -1) == sel_prov)


## Selects province p (-1: none); focus: also centres the map on it. Already chosen: the camera centres on it.
func select_province(p: int, focus: bool) -> void:
	var again := mode == "" and sel_kind == "prov" and sel_prov == p
	orders.cancel_mode()
	sel_prov = p
	sel_kind = "prov"
	windows.close()
	hud.sheet.recap = false
	hud.sheet.fill()
	sync_view_offset()
	if again:
		map.recentre(p)
	elif focus:
		map.focus(p, map.SEL_ZOOM if settings.follow_sel else 0.0)
	elif settings.follow_sel:
		map.ensure_visible(p, hud.free_rect())
	sfx.play("select")
	refresh()


## Chooses hero hid: their sheet and their orders. Already chosen: the camera centres on them.
func show_hero(hid: int) -> void:
	var h: Dictionary = game.hero(hid)
	if h.is_empty() or (h.get("fac", "") == acting_house and not my_turn()):
		return
	var again := mode == "" and sel_kind == "hero" and sel_hero == hid
	sel_kind = "hero"
	sel_hero = hid
	sel_prov = h.prov
	windows.close()
	hud.hand.recruiting = false   # its band would shift the free part of the map
	hud.sheet.recap = false
	hud.sheet.fill()
	sync_view_offset()
	if again:
		map.recentre(h.prov)
	else:
		map.focus(h.prov, map.SEL_ZOOM if settings.follow_sel else 0.0)
	sfx.play("select")
	refresh()


# --- Refresh: everything shown follows the game ----------------------------------------------

## Refills everything shown from the game. Called after every change, whatever made it.
func refresh() -> void:
	if game == null:
		return
	if fights.hold():   # dice are thrown: what they changed shows after them (FightDice)
		save_store.autosave()
		net_sync.push()
		return
	if not game.over and game.cur_pid() != last_cur:
		_turn_changed()
	feedback.update()
	feedback.log_cues()
	save_store.autosave()
	net_sync.push()
	_drop_stale_selection()
	_fill_map()
	hud.fill()
	windows.refresh()
	todo_menu.refresh()
	feedback.fill_ribbon()
	online.fill_away()
	notifs.show_popups()
	counsel_flow.check()


## Another house plays: who acts on this screen, what the others did, the cue of my turn.
func _turn_changed() -> void:
	last_cur = game.cur_pid()
	undo.clear()   # one can only undo within one's own turn
	if house_control.get(last_cur, "") == "mj" and online.is_lead():
		acting_house = last_cur
	elif player_house != "":
		acting_house = player_house
	if last_cur == acting_house and recap.since != null and not turns.ai_running and recap.build():
		hud.sheet.recap = true
	if my_turn() and not turns.ai_running:
		feedback.turn_cue()
	feedback.maybe_voice()


## Raised cards of companies gone, the place of the hero chosen, and anything of ours selected while someone else plays.
func _drop_stale_selection() -> void:
	for id: Variant in sel_units.keys():
		if game.unit(id).is_empty() or game.ctrl(game.unit(id).fac) != acting_house:
			sel_units.erase(id)
	if not my_turn():
		sel_units.clear()
		if mode == "hero_move":
			mode = ""
		if sel_kind == "hero" and game.hero(sel_hero).get("fac", "") == acting_house:
			sel_kind = "prov"
	if sel_kind == "hero":   # moved by a march, a duel or an undo: the place follows
		var h := game.hero(sel_hero)
		if h.is_empty():
			sel_kind = "prov"
		else:
			sel_prov = h.prov


## What the map lights up: the selection, where the march being aimed can go, its banner.
func _fill_map() -> void:
	map.selected = sel_prov
	map.ready_pid = acting_house if my_turn() and not turns.ai_running else ""
	map.viewer = acting_house
	map.emblems = settings.emblems
	map.orders_open = mode != ""
	map.reach = {}
	map.reach_starts = []
	map.why = {}
	map.limits = {}
	map.reach_solo = false
	map.soft = false
	map.marked = []
	if mode == "":
		orders.aim = -1
	map.aimed = orders.aim
	if orders.aim >= 0:
		map.hover = orders.aim
	if not turns.ai_running:
		map.flash = recap.flash() if hud.sheet.recap and my_turn() else {}
	hud.seat_banner()
	match mode:
		"hero_move":
			var h: Dictionary = game.hero(mode_hero)
			map.reach = game.hero_reach(h)
			map.reach_col = UITheme.GOLD
			map.reach_starts = [h.prov]
			map.marked = [mode_hero]
			map.reach_fac = acting_house
			map.reach_solo = game.travels_alone(h)
			map.limits = game.hero_limits(h)
			orders.banner_base = tr("Destination de %s ? %s") % [h.name, hud.sheet.hero_cost(mode_hero)[0]]
			orders.move_banner()
		"mj_place":
			map.set_banner(tr("Maître du jeu : cliquez sur la province où placer %s. Échap : annuler.") % (tr("la compagnie") if mj_panel.placing.get("kind") == "unit" else tr("le héros")), true)
		_:
			map.set_banner("", true)
			if hud.phone and sel_kind == "hero":
				_light_journey()
	map.queue_redraw()


## Phone: where the hero chosen can go is lit at once, and they are ringed.
func _light_journey() -> void:
	var h := game.hero(sel_hero)
	map.marked = [sel_hero]
	if h.get("fac", "") != acting_house or not my_turn() or turns.ai_running or game.hero_move_reason(acting_house, sel_hero, -1) != "":
		return
	map.reach = game.hero_reach(h)
	map.reach_col = UITheme.GOLD
	map.reach_starts = [h.prov]
	map.reach_fac = acting_house
	map.reach_solo = game.travels_alone(h)
	map.limits = game.hero_limits(h)
	map.soft = true


# --- Orders: the one gateway to the engine (solo, host or sent to the host) ------------------

## True when this screen may give orders now (its house, or the lead playing a "mj" house).
func my_turn() -> bool:
	if game.over or online.halted() or game.cur_pid() != acting_house:
		return false
	var c: String = house_control.get(acting_house, "player")
	return (c == "player" and acting_house == player_house) or (c == "mj" and online.is_lead())


## Player's order: applied here (solo or host), otherwise sent to the host.
## On the client, returns true if the order seems allowed: the host decides.
func act(method: String, args: Array = []) -> Variant:
	if method == "close_orders" and not my_turn():
		return false
	var why := learn.hold(method, args)
	if why == "":
		why = refusal(method, args)
	if why != "":   # refused: we say why (error sound and banner), nothing is played or sent
		sfx.play("error")
		snack(why, "warn")
		return false
	if net.role == "client":
		net_sync.send(method, args)
		return true
	if method == "close_orders":
		game.close_orders()
		return true
	var snap := undo.snap(method)
	CrashReport.note("tour %d %s %s %s" % [game.turn, acting_house, method, JSON.stringify(args)])
	var ok: Variant = game.callv(method, [acting_house] + args)
	if learning and ok:
		learn.note(method, args)
		learn.after.call_deferred(method)
	if snap and not ok:
		undo.drop_last()
	return ok


## Why an order would be refused ("": allowed), from the engine's *_reason(). Each
## screen knows it before playing or sending the order: the player reads the reason instead of a
## click with no effect.
func refusal(method: String, a: Array) -> String:
	if game == null:
		return ""
	if not my_turn() and method != "close_orders":
		return tr("Ce n'est pas votre tour : %s joue.") % player_label(game.cur_pid())
	match method:
		"recruit":
			return game.recruit_reason(acting_house, a[0], a[1])
		"resupply":
			return game.resupply_reason(acting_house, a[0], a[1] if a.size() > 1 else [])
		"influence":
			return game.influence_reason(acting_house, a[0], a[1] if a.size() > 1 else -1)
		"levy":
			return game.levy_reason(acting_house, a[0])
		"curie_dhuir":
			return game.curie_reason(acting_house)
		"hero_move":
			return game.hero_move_reason(acting_house, a[0], a[1])
		"do_quest":
			return game.quest_reason(acting_house, a[0])
		"duel":
			return game.duel_reason(acting_house, a[0], a[1], a[2])
		"ether":
			return game.ether_reason(acting_house, a[0], a[1])
		"battle":
			return game.battle_reason(acting_house, a[0], a[2])
		"rename_hero":
			return game.rename_hero_reason(acting_house, a[0], a[1])
		"propose_truce":
			return game.diplo_reason(acting_house, a[0], a[1])
		"sell_company":
			return game.sell_company_reason(acting_house, a[0], a[1])
		"exchange":
			return game.exchange_reason(acting_house, a[0], a[1], a[2])
		"sell_province":
			return game.sell_province_reason(acting_house, a[0], a[1])
		"assign_company":
			return game.assign_reason(acting_house, a[0], a[1])
		"detach_company":
			return game.detach_reason(acting_house, a[0])
		"garrison":
			return game.garrison_reason(acting_house, a[0])
		"use_potion":
			return game.potion_reason(acting_house, a[0])
		"give_item":
			return game.give_item_reason(acting_house, a[0], a[1], a[2])
	return ""


# --- Players and seats: names shown for houses -----------------------------------------------

## Players (other than this screen) who have not finished their turn yet in this round:
## the house playing and those after it, when a human holds them. Offline: none.
func still_to_play() -> Array:
	var out := []
	if game == null or game.over or not net.is_online():
		return out
	for i in range(game.cur, game.order.size()):
		var pid: String = game.order[i]
		if pid != acting_house and pid != player_house and house_control.get(pid, "ai") in ["player", "mj"]:
			out.append(pid)
	return out


## « Bérénice (Contus) »: a house's player, otherwise the house alone.
func player_label(pid: String) -> String:
	var nm := ""
	if house_control.get(pid, "") == "mj":
		nm = "MJ"
	else:
		for id: Variant in net.lobby:
			if net.lobby[id].get("house", "") == pid:
				nm = net.name_of(id)
		if nm == "":
			nm = seat_names.get(pid, "")
	return "%s (%s)" % [nm, game.fname(pid)] if nm != "" else game.fname(pid)


## Name of a house's player ("": no named human player).
func seat_name(pid: String) -> String:
	for id: Variant in net.lobby:
		if net.lobby[id].get("house", "") == pid:
			return net.name_of(id)
	var nm: String = seat_names.get(pid, "")
	if nm == "" and pid == player_house and not net.is_online():
		nm = player_name.strip_edges()
	return nm


## Who plays the house, in plain words: [text, icon, colour].
func seat_who(pid: String) -> Array:
	if waiting.has(pid):
		return [tr("%s · déconnecté") % waiting[pid], "warn", UITheme.DANGER]
	match house_control.get(pid, "ai"):
		"player":
			var nm := seat_name(pid)
			if pid == player_house:
				nm = ("%s (vous)" % nm) if nm != "" else tr("Vous")
			return [nm if nm != "" else tr("Joueur"), "player", UITheme.TEXT]
		"mj":
			return ["MJ" + ((" · %s" % mj_name) if mj_name != "" else ""), "crown", UITheme.GOLD_HI]
		"idle":
			return [tr("Vide"), "close", UITheme.FAINT]
	return [tr("Ordinateur") + (" (absent)" if away.has(pid) else ""), "bot", UITheme.MUTED]


# --- Screen helpers: banners, map area, small UI bricks (the rest: Widgets) ------------------

## Short message as a closable notification card (see scripts/ui/components/snackbar.gd).
## Phone: the short messages held while a screen was open.
func flush_snacks() -> void:
	var held := _held_snacks
	_held_snacks = []
	for m: Array in held:
		snack(m[0], m[1])


func snack(text: String, kind := "info") -> void:
	if snackbar == null:
		return
	if Platform.mobile() and windows.is_open() and kind in ["ok", "info"]:   # phone: a full screen has no room; it waits for the map
		_held_snacks.append([text, kind])
		return
	notifs.snack_spot()
	snackbar.show_msg(text, kind)
	if kind == "ok" or kind == "copy":
		sfx.play("copy" if kind == "copy" else "confirm")


## Copy to the clipboard, with visible and audible feedback.
func copy_text(text: String, what: String) -> void:
	if text == "":
		snack(tr("Rien à copier pour l'instant."), "warn")
		return
	DisplayServer.clipboard_set(text)
	snack(what, "copy")


## Tells the map which part of the window stays free, so it centres there.
func sync_view_offset() -> void:
	if map == null:
		return
	var s := hud.free_rect()
	map.view_offset = s.get_center() - map.size / 2.0
	# overscroll only as far as the Hud hides the map
	var cov := Vector2(maxf(s.position.x, map.size.x - s.end.x), maxf(s.position.y, map.size.y - s.end.y))
	map.pan_pad = (cov / (map.size / 2.0).max(Vector2.ONE)).clamp(Vector2.ZERO, Vector2(map.PAN_PAD, map.PAN_PAD))
	map.relayout()


## Global rectangle of a control shown on screen; empty if it is gone or hidden.
func rect_of(c: Variant) -> Rect2:
	return c.get_global_rect() if c is Control and is_instance_valid(c) and c.is_visible_in_tree() else Rect2()


## Frees the children of n, except the nodes kept across screens (net, overlay, updater, idle timer).
func clear_children(n: Node) -> void:
	for c in n.get_children():
		if c == net or c == overlay or c == updater or c == _idle_timer:
			continue
		n.remove_child(c)
		c.queue_free()


## Colour as BBCode hex ("#rrggbb").
func hex(c: Color) -> String:
	return "#" + c.to_html(false)
