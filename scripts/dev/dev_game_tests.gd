class_name DevGameTests
extends RefCounted
## Headless game tests: --autotest (computer-only games), --tutotest (learning game),
## --lifetest (screens built, left and rebuilt), --updatetest (self-update).

## Screens that need to be told what they are about.
const ABOUT := ["battle", "duel", "quest", "embassy", "exch", "end"]

## The main screen being driven.
var main: Main


func _init(m: Main) -> void:
	main = m


## Self-update unpack (godot --headless -- --unpacktest): an archive replaces the files of a
## folder (old ones kept as .old, listed for cleanup); an unpack cut short (journal left, no
## cleanup list) is rolled back at the next launch. Works in a test folder only. Exit 1 on a failure.
func unpacktest() -> void:
	var u: Updater = main.updater
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("unpacktest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	var root := ProjectSettings.globalize_path("user://test_unpack/game")
	var put := func(path: String, text: String) -> void:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	put.call(root.path_join("game.pck"), "old pck")
	put.call(root.path_join("keep.txt"), "untouched")
	var zip := ProjectSettings.globalize_path("user://test_unpack/update.zip")
	var zp := ZIPPacker.new()
	zp.open(zip)
	for e: Variant in [["game.pck", "new pck"], ["data/extra.txt", "new file"]]:
		zp.start_file(e[0])
		zp.write_file(e[1].to_utf8_buffer())
		zp.close_file()
	zp.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Updater.DIR))
	var mac := OS.get_name() == "macOS"   # archives hold a .app there: not this layout
	if not mac:
		check.call("déballage", u._unpack(zip, root) == "")
		check.call("fichier remplacé", FileAccess.get_file_as_string(root.path_join("game.pck")) == "new pck")
		check.call("nouveau fichier", FileAccess.get_file_as_string(root.path_join("data/extra.txt")) == "new file")
		check.call("ancien gardé en .old", FileAccess.get_file_as_string(root.path_join("game.pck.old")) == "old pck")
		check.call("journal effacé, liste de nettoyage écrite", not FileAccess.file_exists(Updater.JOURNAL) and FileAccess.file_exists(Updater.CLEANUP))
		u._cleanup()
		check.call("nettoyage : .old effacé", not FileAccess.file_exists(root.path_join("game.pck.old")))
	# cut short: game.pck replaced (old aside), extra.txt written, no cleanup list
	put.call(root.path_join("game.pck"), "new pck")
	put.call(root.path_join("game.pck.old"), "old pck")
	put.call(root.path_join("data/extra.txt"), "new file")
	put.call(root.path_join("data/half.txt.new"), "half")
	put.call(ProjectSettings.globalize_path(Updater.JOURNAL), "%s\t1\n%s\t0\n%s\t0" % [root.path_join("game.pck"), root.path_join("data/extra.txt"), root.path_join("data/half.txt")])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Updater.CLEANUP))
	u._recover()
	check.call("coupure : ancien fichier remis", FileAccess.get_file_as_string(root.path_join("game.pck")) == "old pck" and not FileAccess.file_exists(root.path_join("game.pck.old")))
	check.call("coupure : fichier ajouté retiré", not FileAccess.file_exists(root.path_join("data/extra.txt")))
	check.call("coupure : .new retiré", not FileAccess.file_exists(root.path_join("data/half.txt.new")))
	check.call("coupure : fichier hors archive intact", FileAccess.get_file_as_string(root.path_join("keep.txt")) == "untouched")
	check.call("coupure : journal effacé", not FileAccess.file_exists(Updater.JOURNAL))
	_rm_tree(ProjectSettings.globalize_path("user://test_unpack"))
	for f: Variant in fails:
		print("unpacktest ÉCHEC : ", f)
	print("unpacktest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


func _rm_tree(path: String) -> void:
	for d in DirAccess.get_directories_at(path):
		_rm_tree(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## Hand-edited settings (godot --headless -- --cfgtest): a text setting outside its choices, of
## another type or unknown is refused, a good one is read. Exit 1 on a failure.
func cfgtest() -> void:
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("cfgtest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	check.call("choix inconnu refusé", not SettingsController.allowed("dice", "pipés"))
	check.call("choix connu accepté", SettingsController.allowed("dice", "auto"))
	check.call("mode de carte inconnu refusé", not SettingsController.allowed("map_mode", "rose"))
	check.call("réglage numérique laissé libre", SettingsController.allowed("scale", 1.33))
	var was: Dictionary = main.settings.duplicate()
	main.prefs.read({"dice": "pipés", "toast": "long", "anim": 1, "layout": "rail", "tip_delay": 1, "map_mode": "threat"})
	check.call("mauvais choix : garde le réglage", main.settings.dice == was.dice)
	check.call("autre type : garde le réglage", main.settings.toast == was.toast and main.settings.anim == was.anim)
	check.call("réglage disparu ignoré", not main.settings.has("layout"))
	main.prefs.read({"player_name": 12})
	check.call("nom d'un autre type refusé", main.player_name == "")
	main.prefs.read({"player_name": " Zoé "})
	check.call("nom du joueur retrouvé", main.player_name == "Zoé")
	main.prefs.reset()
	check.call("nom gardé par la remise à zéro", main.settings.player_name == "Zoé")
	main.prefs.read({"tip_delay": 1, "map_mode": "threat"})
	check.call("bons réglages lus", main.settings.tip_delay == 1.0 and main.settings.map_mode == "threat")
	for f: Variant in fails:
		print("cfgtest ÉCHEC : ", f)
	print("cfgtest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## Update trial (exported game: godot -- --updatetest): looks for the latest published version,
## installs it if it is newer (like the « Mettre à jour » button), the game
## restarts. Without a newer version, or outside an exported game, says why and stops.
func updatetest() -> void:
	print("updatetest : version %s, dépôt « %s », actif %s" % [Version.current(), main.updater.repo(), main.updater.enabled()])
	await main.updater.check_latest()
	if main.updater.offer.is_empty():
		print("updatetest : aucune version plus récente")
		main.get_tree().quit(2)
		return
	print("updatetest : proposée %s, archive %s, empreinte %s" % [main.updater.offer.v, main.updater.offer.zip, main.updater.offer.digest])
	main.updater.changed.connect(func() -> void: print("updatetest : %s · %s" % [main.updater.state, main.updater.message]))
	await main.updater.install()
	if main.updater.state == "error":
		main.get_tree().quit(1)


## Frames with the dice and the sheets dismissed (they make the lesson step aside).
func _hide_popups(n: int) -> void:
	for k in n:
		main.dev.hush()
		await main.get_tree().process_frame


## The answer of the open sheet that bears this name, null if none.
func _answer(name: String) -> CommandTile:
	if not main.ask.is_open():
		return null
	for t: CommandTile in main.ask.top().find_children("*", "CommandTile", true, false):
		if t.caption == name:
			return t
	return null


## Ends the player's turn in a learning game: the other houses pass, nothing of theirs moves.
func _end_turn_idle(bad: Array, others_at: Dictionary) -> void:
	var t0: int = main.game.turn
	await main.turns.end_turn(true)
	for k in 3000:
		if main.my_turn() and main.game.turn != t0:
			break
		await _hide_popups(1)
	if main.game.turn == t0 or not main.tutorial.running():
		bad.append("fin du tour : tour %d, tutoriel %s" % [main.game.turn, "actif" if main.tutorial.running() else "fermé"])
	for u: Dictionary in main.game.units:
		if others_at.has(u.id) and u.fac != "routiers" and others_at[u.id] != u.prov:
			bad.append("fin du tour : une compagnie de %s a bougé" % u.fac)
			return


## Screen lifecycle trial (godot --headless -- --lifetest): solo games started, left and
## resumed in one run, left mid computer turn, every screen opened, window resized across the
## small-window limit. A stale node from an old screen crashes the run (exit != 0).
func lifetest() -> void:
	var fails := []
	for pass_n in 3:
		main.setup.pick_house = GameData.PLAYERS[pass_n % GameData.PLAYERS.size()]
		main.setup.pick_heroes = {"str": true, "cha": true}
		main.start_game()
		await main.dev.frames(5)
		for i in 2:
			await main.dev.my_turn(20.0)
			main.act("recruit", [main.my_capital(), "dhuir"])
			main.refresh()
			main.turns.end_turn(true)
			await main.dev.frames(3)
		for k: String in main.windows.screens:
			if k in ABOUT:
				continue
			main.windows.open(k)
			await main.dev.frames(1)
			_resize([Vector2i(1280, 720), Vector2i(1600, 900)][pass_n % 2])
			await main.dev.frames(2)
		main.windows.close()
		_resize(Vector2i(1600, 900))
		await main.dev.frames(3)
		main.save_store.save_game()
		main.turns.end_turn(false)   # left while the computer plays
		await main.dev.frames(2)
		main.leave_game("main")
		await main.dev.frames(5)
		_resize(Vector2i(1280, 720))
		await main.dev.frames(30)
		_resize(Vector2i(1600, 900))
		if main.turns.ai_running:
			fails.append("tour %d : ordinateur toujours « en cours » après retour au menu" % pass_n)
		var saves: Array = main.save_store.list_all()
		if saves.is_empty():
			fails.append("tour %d : aucune sauvegarde" % pass_n)
			break
		main.save_store.resume(saves[0], "solo")
		await main.dev.frames(30)
		if main.game == null:
			fails.append("tour %d : reprise sans partie" % pass_n)
			continue
		await _life_resume_over(saves[0], fails)
		main.windows.open("rules")
		main.leave_game("main")   # left with a screen open
		await main.dev.frames(10)
		if main.windows.is_open():
			fails.append("tour %d : écran « %s » resté ouvert sur le titre" % [pass_n, main.windows.open_key])
	for f: Variant in fails:
		print("lifetest ÉCHEC : ", f)
	print("lifetest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## Another save resumed over a running game: two human houses, then online on a port nobody can open.
func _life_resume_over(d: Dictionary, fails: Array) -> void:
	var two := d.duplicate(true)
	two.ctrl[GameData.PLAYERS[3]] = "player"
	two.ctrl[GameData.PLAYERS[4]] = "player"
	main.save_store.resume(two, "solo")
	await main.dev.frames(5)
	if main.game != null or main.setup.step != "house" or not main.setup.shown():
		fails.append("reprise à plusieurs maisons depuis une partie : pas de choix de maison")
	var busy := ENetMultiplayerPeer.new()
	busy.create_server(47123)
	main.setup.port = "47123"
	main.save_store.resume(d, "host")
	await main.dev.frames(5)
	if main.net_msg == "" or main.setup.step != "join" or not main.resume_data.is_empty():
		fails.append("reprise en ligne, port pris : raison pas montrée (%s, page %s)" % [main.net_msg, main.setup.step])
	busy.close()
	main.net_msg = ""
	main.player_name = ""
	main.save_store.resume(d, "host")
	await main.dev.frames(5)
	if not main.net.is_online() or not main.ask.is_open("name"):
		fails.append("reprise en ligne sans nom : nom pas demandé (%s)" % main.net_msg)
	main.net.leave()
	main.save_store.resume(d, "solo")
	await main.dev.frames(30)
	if main.game == null or main.ask.is_open("name"):
		fails.append("reprise seul après la table : partie absente")


func _resize(to: Vector2i) -> void:
	main.get_window().size = to
	main.get_window().size_changed.emit()


## A game with no human house (every house to the computer, as a game master watching):
## the computer plays to the end of turn 20 without stopping (run_ai had a 50-turn cap).
func watchtest() -> void:
	await main.dev.play()
	var g := main.game
	for pid: String in g.order:
		main.house_control[pid] = "ai"
		g.humans[pid] = false
	main.turns.ai_fast = true
	var done := [false]
	(func() -> void:
		await main.turns.run_ai()
		done[0] = true).call()
	var t0 := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 60000:
		main.dev.hush()
		await main.dev.frames(1)
	var ok: bool = main.game == g and g.over and g.turn <= GameData.MAX_TURN   # a military victory may end it early
	print("watchtest : %s (tour %d, finie %s)" % ["ok" if ok else "ÉCHEC", g.turn, g.over])
	main.get_tree().quit(0 if ok else 1)


## The place sheet and the turn lock (godot --headless -- --paneltest): the sheet follows the
## selection, Escape lets go one thing at a time, and nothing can be ordered outside the
## player's turn. Exit 1 on a failure.
func paneltest() -> void:
	await main.dev.play()
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("paneltest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	var cap: int = main.my_capital()
	main.select_province(cap, false)
	await main.dev.frames(2)
	check.call("sélection : la fiche s'ouvre", main.hud.sheet.is_visible_in_tree() and main.hud.ring.place() == cap)
	check.call("sélection : les ordres entourent le lieu", main.hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.visible))
	main.windows.open("rules")
	check.call("Échap : ferme l'écran ouvert", main.shortcuts.close_top() and not main.windows.is_open() and main.sel_prov == cap)
	main.ask.confirm("info", "Essai", "Essai.", "Oui", func() -> void: pass)
	check.call("Échap : ferme la feuille", main.shortcuts.close_top() and not main.ask.is_open() and main.sel_prov == cap)
	main.orders.cancel()
	await main.dev.frames(2)
	check.call("désélection : plus d'ordres", main.sel_prov == -1 and not main.hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.is_visible_in_tree()))
	var mine: Array = main.game.heroes.filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house)
	main.show_hero(mine[0].id)
	check.call("tour : héros choisi", main.sel_kind == "hero")
	var g := main.game
	main.hud.show_all(false)
	check.call("carte seule : le héros choisi reste sur la carte", main.map.staged == -1)
	main.hud.show_all(true)
	check.call("tout réaffiché : le héros choisi en grand", main.map.staged == mine[0].id)
	var from: int = mine[0].prov
	var near: Array = g.provinces.filter(func(p: Dictionary) -> bool: return g.hero_move_reason(main.acting_house, mine[0].id, p.id) == "")
	main.mode_hero = mine[0].id
	main.orders._do_hero_move(near[0].id)
	check.call("voyage : le lieu choisi suit le héros", main.sel_prov == near[0].id)
	main.undo.undo_last()
	check.call("voyage annulé : le lieu revient avec le héros", main.sel_kind == "hero" and main.sel_prov == from and g.hero(mine[0].id).prov == from)
	var at := g.cur
	main.mode = "hero_move"
	g.cur = (at + 1) % g.order.size()   # another house plays
	main.refresh()
	check.call("hors tour : sélection et ordre lâchés", main.sel_kind != "hero" and main.mode == "")
	main.show_hero(mine[0].id)
	check.call("hors tour : héros non sélectionnable", main.sel_kind != "hero")
	check.call("hors tour : close_orders ignoré", main.act("close_orders") == false)
	var cur: String = main.game.cur_pid()
	main.turns.end_turn()
	main.turns.on_turn_button()
	check.call("hors tour : fin de tour ignorée", main.game.cur_pid() == cur)
	check.call("hors tour : ordres refusés", main.act("assign_company", [-1, -1]) == false and main.act("recruit", ["levee", main.my_capital()]) == false)
	g.cur = at
	for f: Variant in fails:
		print("paneltest ÉCHEC : ", f)
	print("paneltest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## Saves (godot --headless -- --savetest): written through a checked .tmp then swapped in, the
## previous one kept as .bak and read when the save is cut short or gone; saves missing a key,
## of a newer format, of another map or with a mistyped state are unreadable. Exit 1 on a failure.
func savetest() -> void:
	await main.dev.play()
	var st := main.save_store
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("savetest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	var file: String = main.game_id + ".save"
	var path := SaveStore.save_dir + file
	check.call("première sauvegarde", st.save_game() == "" and not st.read_file(file).is_empty())
	check.call("pas de .tmp restant", not FileAccess.file_exists(path + ".tmp"))
	main.game.turn += 1
	check.call("deuxième sauvegarde", st.save_game() == "" and FileAccess.file_exists(path + ".bak"))
	check.call("la .bak est le tour précédent", st._read(file + ".bak").get("turn", -1) == main.game.turn - 1)
	var bytes := FileAccess.get_file_as_bytes(path)
	var w := FileAccess.open(path, FileAccess.WRITE)
	w.store_buffer(bytes.slice(0, bytes.size() / 2))
	w.close()
	check.call("sauvegarde tronquée : la .bak prend le relais", st.read_file(file).get("turn", -1) == main.game.turn - 1)
	check.call("sauvegarde tronquée : toujours dans la liste", st.list_all().any(func(d: Variant) -> bool: return d.id == main.game_id))
	DirAccess.remove_absolute(path)
	check.call("sauvegarde disparue : la .bak est listée", st.list_all().any(func(d: Variant) -> bool: return d.id == main.game_id and d.file == file))
	var good: Dictionary = st._read(file + ".bak")
	var bad := func(name: String, change: Callable) -> void:
		var d: Dictionary = good.duplicate(true)
		change.call(d)
		var f := FileAccess.open_compressed(SaveStore.save_dir + "zz_bad.save", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		f.store_var(d)
		f.close()
		check.call("illisible : " + name, st.read_file("zz_bad.save").is_empty())
	bad.call("sans seed", func(d: Variant) -> void: d.erase("seed"))
	bad.call("format plus récent", func(d: Variant) -> void: d.merge({"v": SaveStore.SAVE_V + 1, "rv": SaveStore.SAVE_V + 1}, true))
	bad.call("format plus récent, rv absent", func(d: Variant) -> void:
		d.v = SaveStore.SAVE_V + 1
		d.erase("rv"))
	bad.call("format 0", func(d: Variant) -> void: d.merge({"v": 0, "rv": 0}, true))
	bad.call("autre carte", func(d: Variant) -> void: d.state.provinces.pop_back())
	bad.call("province inconnue", func(d: Variant) -> void: d.state.provinces[0].name = "Nulle-part")
	bad.call("tour d'un autre type", func(d: Variant) -> void: d.state.turn = "3")
	bad.call("sets d'un autre type", func(d: Variant) -> void: d.sets = [])
	bad.call("noms d'un autre type", func(d: Variant) -> void: d.names = [])
	bad.call("résumé d'un autre type", func(d: Variant) -> void: d.sum = "x")
	bad.call("propriétaire d'un autre type", func(d: Variant) -> void: d.state.provinces[0].owner = 3)
	bad.call("voisins d'un autre type", func(d: Variant) -> void: d.state.provinces[1].adj = {})
	bad.call("compagnie hors carte", func(d: Variant) -> void: d.state.units[0].prov = 999)
	bad.call("héros sans faction", func(d: Variant) -> void: d.state.heroes[0].erase("fac"))
	var newer: Dictionary = good.duplicate(true)   # a newer game that only added things: readable, its keys kept
	newer.v = SaveStore.SAVE_V + 1
	newer.state["zz_new"] = {"a": 1}
	newer.state.heroes[0]["zz_new"] = 2
	var nf := FileAccess.open_compressed(SaveStore.save_dir + "zz_newer.save", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	nf.store_var(newer)
	nf.close()
	var nd := st.read_file("zz_newer.save")
	check.call("format plus récent, rv lisible : ouvert", not nd.is_empty())
	if not nd.is_empty():
		var ng := Game.new()
		ng.load_saved(nd.state)
		var back := ng.to_state()
		check.call("format plus récent : clés inconnues réécrites", back.get("zz_new", {}).get("a", 0) == 1 and back.heroes[0].get("zz_new", 0) == 2)
	st.delete_files([file, "zz_bad.save", "zz_newer.save"])
	check.call("suppression : .bak aussi", not FileAccess.file_exists(path + ".bak") and not FileAccess.file_exists(path))
	for fx: String in DirAccess.get_files_at("res://tests/saves/"):
		if fx.ends_with(".save"):
			await _fixture(fx, check)
	for f: Variant in fails:
		print("savetest ÉCHEC : ", f)
	print("savetest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## A save of a published format (tests/saves/, .claude/rules/godot/saves.md): read and migrated
## twice the same way, resumed, played to the end by the computer, saved and read back.
func _fixture(fx: String, check: Callable) -> void:
	var rv := SaveStore.raw_format("res://tests/saves/" + fx)
	if rv < SaveStore.READABLE_FROM:
		check.call(fx + " : ancien format refusé proprement", rv > 0 and SaveStore.read_path("res://tests/saves/" + fx).is_empty())
		return
	var d := SaveStore.read_path("res://tests/saves/" + fx)
	check.call(fx + " : lu", not d.is_empty() and d.get("v", 0) == SaveStore.SAVE_V)
	if d.is_empty():
		return
	var once: Dictionary = d.duplicate(true)   # a newer save re-saved by an older game goes through the steps again
	var same := true
	for v: int in range(SaveStore.READABLE_FROM, SaveStore.SAVE_V):
		same = same and SaveMigrate._step(v, once)
	var twice: Dictionary = once.duplicate(true)
	for v: int in range(SaveStore.READABLE_FROM, SaveStore.SAVE_V):
		same = same and SaveMigrate._step(v, twice)
	check.call(fx + " : migrations rejouées sans effet", same and once.hash() == twice.hash())
	var hs := main.online.save_houses(d)
	main.resume_data = d
	main.setup.pick_house = hs[0] if hs.size() == 1 else ""
	await main.start_game()
	await main.dev.frames(3)
	if main.dice_table.is_open():
		main.dice_table.close(true)
	var g := main.game
	check.call(fx + " : repris au bon tour", g != null and g.turn == d.turn)
	if g == null:
		return
	for pid: String in g.order:
		main.house_control[pid] = "ai"
		g.humans[pid] = false
	main.turns.ai_fast = true
	var done := [false]
	(func() -> void:
		await main.turns.run_ai()
		done[0] = true).call()
	var t0 := Time.get_ticks_msec()
	while not done[0] and Time.get_ticks_msec() - t0 < 60000:
		main.dev.hush()
		await main.dev.frames(1)
	check.call(fx + " : joué jusqu'au bout", main.game == g and g.over)
	var err := main.save_store.save_game()
	var back := main.save_store.read_file(main.game_id + ".save")
	check.call(fx + " : réenregistré au format actuel", err == "" and back.get("v", 0) == SaveStore.SAVE_V and back.get("rv", 0) == SaveStore.SAVE_READ_V)
	main.save_store.delete_files([main.game_id + ".save"])


## Rules of 0.7.0 on a bare game (godot --headless -- --ruletest): garrison, items, potion,
## swap, third hero, command cap, truce, pact, sales, stranded army, neutral attack.
func ruletest() -> void:
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("ruletest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	var g := Game.new()
	g.setup({}, 11)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	var mine: Array = g.units.filter(func(u: Variant) -> bool: return u.fac == pid)
	var heroes: Array = g.heroes.filter(func(h: Variant) -> bool: return h.fac == pid)
	var u: Dictionary = mine[0]
	P.acts = 3
	check.call("garnison : ordre", g.garrison(pid, u.id) and u.get("garrison", false))
	check.call("garnison : ne bouge pas", g.move_reason(pid, [u.id], -1) != "")
	check.call("garnison : hors commandement", g.field_count(pid) == mine.size() - 1)
	check.call("garnison : lever", g.ungarrison(pid, u.id) and not u.get("garrison", false))
	var cmd := g.command_cap(pid)
	check.call("commandement : somme des héros", cmd == heroes.reduce(func(a: int, h: Variant) -> int: return a + g.hero_cmd(h), 0))
	P.r = 99
	var guard := 0
	while g.field_count(pid) < cmd and guard < 20:
		P.pending.append({"type": "levee", "cap": cap})
		guard += 1
	check.call("commandement : pas de plafond global au recrutement", g.recruit_reason(pid, cap, "dhuir") == "" or g.count_type(pid, "dhuir") >= g.type_limit(pid, "dhuir"))
	P.pending.clear()
	var h: Dictionary = heroes[0]
	var h2: Dictionary = heroes[1]
	h["items"] = ["potion", "arme"]
	h.pv = 1
	check.call("potion : +1 PV et consommée", g.use_potion(pid, h.id) and h.pv == 2 and not g.has_item(h, "potion"))
	check.call("potion : refusée sans objet", g.potion_reason(pid, h.id) != "")
	check.call("échange : même province", h.prov != h2.prov or g.give_item(pid, h.id, h2.id, "arme") and g.has_item(h2, "arme"))
	h2["items"] = ["armure", "bottes"]
	h["items"] = ["arme"]
	check.call("échange : plein refusé", g.give_item_reason(pid, h.id, h2.id, "arme") != "")
	h2["items"] = []
	h.prov = cap
	h2.prov = cap
	check.call("échange : objet donné", g.give_item(pid, h.id, h2.id, "arme") and g.has_item(h2, "arme") and not g.has_item(h, "arme"))
	var base: int = g.hero_range(h)
	h["items"] = ["bottes"]
	g.units = g.units.filter(func(x: Variant) -> bool: return x.fac != pid)
	check.call("bottes : +1 sans armée", g.hero_range(h) == base + 1)
	g.units.append(u)
	u.prov = h.prov
	check.call("bottes : pas avec une armée", g.hero_range(h) == base)
	var before := g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid).size()
	g._third_heroes()
	var after := g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	check.call("troisième héros", after.size() == before + 1)
	var kinds := {}
	for x: Variant in after:
		kinds[x.type] = kinds.get(x.type, 0) + 1
	check.call("troisième héros : jamais trois du même type", kinds.values().all(func(n: Variant) -> bool: return n <= 2))
	P.acts = 3
	P.r = 50
	g.players[o].r = 50
	var t0: int = P.r
	check.call("trêve : achetée", g.propose_truce(pid, o, "truce") and g.at_truce(pid, o) and P.r < t0)
	check.call("trêve : déjà en cours", g.diplo_reason(pid, o, "truce") != "")
	g.truces.clear()
	check.call("alliance : sympathie requise", g.diplo_reason(pid, o, "pact") != "")
	g.sym["%s>%s" % [o, pid]] = 3
	check.call("alliance : achetée", g.propose_truce(pid, o, "pact") and g.truce_with(pid, o).kind == "pact")
	g.units.append({"id": 9001, "type": "dhuir", "fac": o, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	g.units.append({"id": 9002, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	check.call("trêve : bataille refusée", g.battle_reason(pid, cap, o) != "")
	g.truces.clear()
	g.units = g.units.filter(func(x: Variant) -> bool: return x.id < 9001)
	g.sym.clear()
	var ids := g.units.filter(func(x: Variant) -> bool: return x.fac == pid).map(func(x: Variant) -> Variant: return x.id)
	var r0: int = P.r
	g.players[o].pending.clear()
	var cap_o: int = g.capital_of(o)
	var held: Array = g.units.filter(func(x: Variant) -> bool: return x.fac == o)
	while g.field_count(o) >= g.command_cap(o) and not held.is_empty():
		g.units.erase(held.pop_back())
	check.call("vente de compagnie", g.sell_company(pid, o, ids[0]) and g.unit(ids[0]).fac == o and P.r > r0)
	var sold: Array = g.provinces.filter(func(p: Variant) -> bool: return p == null or not p.capital and p.owner == pid)
	if sold.is_empty():
		g.provinces[g.regions[g.provinces[cap].region].provs.back()].owner = pid
		sold = g.provinces.filter(func(p: Variant) -> bool: return p == null or not p.capital and p.owner == pid)
	var sp: int = sold[0].id
	P.acts = 3
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != sp)
	g.heroes.filter(func(x: Variant) -> bool: return x.prov == sp).map(func(x: Variant) -> void: x.prov = cap)
	check.call("vente de province", g.sell_province(pid, o, sp) and g.provinces[sp].owner == o)
	check.call("vente de capitale refusée", g.sell_province_reason(pid, o, cap) != "")
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != cap)
	var hero: Dictionary = h
	hero.prov = cap
	g.units.append({"id": 9101, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	hero.pv = 1
	g._hurt_hero(hero, 1)
	var st := g.unit(9101)
	check.call("0 PV : héros à la capitale, PV pleins", hero.pv == g.max_pv(hero))
	check.call("0 PV : armée immobilisée", st.is_empty() or st.get("stuck", false))
	if not st.is_empty():
		check.call("0 PV : ne bouge pas", g.move_reason(pid, [9101], -1) != "")
		hero.prov = st.prov
		P.acts = 3
		g.begin_turn()
		check.call("0 PV : libérée au retour d'un héros", not g.unit(9101).get("stuck", false))
	var g2 := Game.new()
	g2.setup({}, 17)
	var p2: String = g2.cur_pid()
	var hs: Array = g2.heroes.filter(func(x: Variant) -> bool: return x.fac == p2)
	var us: Array = g2.units.filter(func(x: Variant) -> bool: return x.fac == p2)
	check.call("rattachement : compagnies de départ sous un héros", us.all(func(x: Variant) -> bool: return x.get("hero", -1) >= 0))
	var cap2: int = g2.capital_of(p2)
	g2.players[p2].acts = 3
	var first: Dictionary = us[0]
	var boss: Dictionary = g2.hero(first.hero)
	var other: Dictionary = hs[0] if hs[0].id != boss.id else hs[1]
	check.call("rattachement : plafond du héros", g2.attached_to(other.id).size() <= g2.hero_cmd(other))
	check.call("rattachement : détacher", g2.detach_company(p2, first.id) and not first.has("hero"))
	check.call("rattachement : rattacher", g2.assign_company(p2, first.id, boss.id) and first.hero == boss.id)
	check.call("rattachement : héros d'un autre", g2.assign_reason(p2, first.id, 999999) != "")
	check.call("rattachement : bonus du héros avec compagnie", g2.hero_bonus(p2, cap2).b > 0)
	for x: Variant in us:
		x.erase("hero")
	check.call("rattachement : pas de bonus sans compagnie", g2.hero_bonus(p2, cap2).b == 0)
	g2.assign_company(p2, first.id, boss.id)
	var away: int = g2.provinces[cap2].adj[0]
	boss.prov = away
	g2._sync_attachments()
	check.call("rattachement : fin si le héros s'éloigne", not first.has("hero"))
	var full: Array = []
	boss.prov = cap2
	for i in g2.hero_cmd(boss) + 1:
		full.append(g2._spawn("levee", p2, cap2))
	var n_ok := 0
	for x: Variant in full:
		if g2.assign_company(p2, x.id, boss.id):
			n_ok += 1
	check.call("rattachement : jamais au-delà du commandement", g2.attached_to(boss.id).size() <= g2.hero_cmd(boss))
	var nf := "danebois"
	g.players[pid].inf[nf] = 4
	g._drop_investments(nf)
	check.call("neutre attaquée : Influence perdue", g.players[pid].inf[nf] == 0)
	_ruletest_holes(check)
	_ruletest_influence(check)
	_ruletest_regions(check)
	_ruletest_tie(check)
	_ruletest_truce_moves(check)
	_ruletest_march_limits(check)
	_ruletest_secret_events(check)
	_ruletest_exchange(check)
	_ruletest_capitals(check)
	_ruletest_cohesion(check)
	_ruletest_audit_choices(check)
	for f: Variant in fails:
		print("ruletest ÉCHEC : ", f)
	print("ruletest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## Audit cases: cap after ungarrison, truce holds against capture and duel, garrison leaves on retreat or stranding.
func _ruletest_tie(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 15)
	var pid: String = g.cur_pid()
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	P.acts = 3
	var hs: Array = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	var h: Dictionary = hs[0]
	var mine: Array = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)
	var a: Dictionary = mine[0]
	var b: Dictionary = mine[1]
	var dest: int = g.provinces[cap].adj[0]
	for x: Dictionary in mine:
		x.erase("hero")
	check.call("lien : compagnie sans héros ne bouge pas", g.move_reason(pid, [a.id], dest) != "")
	check.call("lien : sans héros n'attaque pas", g.attackers(pid, cap, []).is_empty())
	check.call("lien : rattachement", g.assign_company(pid, a.id, h.id) and g.assign_company(pid, b.id, h.id))
	var nxt: int = -1
	for n: Variant in g.provinces[cap].adj:
		if g.hostile_in(n, pid).is_empty() and g.units_in(n).is_empty() and g.heroes_in(n).is_empty():
			nxt = n
			break
	check.call("lien : province libre trouvée", nxt >= 0)
	check.call("lien : compagnie rattachée avance", g.move_reason(pid, [a.id], nxt) == "")
	g.move_units(pid, [a.id], nxt)
	check.call("lien : le héros suit sa compagnie", h.prov == nxt and a.prov == nxt)
	check.call("lien : compagnie laissée détachée", not b.has("hero") and b.prov == cap)
	check.call("lien : la compagnie laissée ne bouge plus", g.move_reason(pid, [b.id], nxt) != "")
	var c: Dictionary = g._spawn("levee", pid, nxt)
	g._auto_assign(pid, nxt)
	check.call("lien : arrivée auto-rattachée si place", c.has("hero") or g.attached_to(h.id).size() >= g.hero_cmd(h))
	h.pv = 1
	g.provinces[nxt].owner = pid
	var lost: String = g._hurt_hero(h, 1)
	check.call("lien : KO en territoire ami, l'armée reste", a.prov == nxt and a.get("stuck", false) and lost.contains("immobilisée"))


func _ruletest_truce_moves(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var mine: int = g.capital_of(pid)
	var border: int = g.provinces[mine].adj[0]
	g.provinces[border].owner = o
	check.call("trêve et marche : ouvert sans trêve", g.reach_from(mine, 1, pid, true).has(border))
	g.truces[g._pair(pid, o)] = {"until": 99, "kind": "truce"}
	check.call("trêve : entrée chez le partenaire interdite", not g.reach_from(mine, 1, pid, true).has(border))
	g.truces[g._pair(pid, o)] = {"until": 99, "kind": "pact"}
	check.call("alliance : entrée permise", g.reach_from(mine, 1, pid, true).has(border))
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	h.prov = mine
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	u.prov = mine
	u["hero"] = h.id
	check.call("alliance : bonus du héros allié", g.hero_bonus(pid, mine, -2, "a").b >= 2)
	g.truces.clear()
	check.call("sans alliance : pas de bonus d'un héros étranger", g.hero_bonus(pid, mine, -2, "a").b == 0 or g.hero_bonus(pid, mine, -2, "a").h.fac == pid)


## What the map says of a march (move_limits, hero_limits) is what the orders accept, everywhere.
func _ruletest_march_limits(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var pid: String = g.cur_pid()
	var o: String = g.order.filter(func(x: String) -> bool: return x != pid)[0]
	var cap: int = g.capital_of(pid)
	var kinds := {}
	var wrong := []
	for turn in 3:
		if turn == 1:   # a foreign company next door
			g._spawn("levee", o, g.provinces[cap].adj[0])
		elif turn == 2:   # and a truce on the other side
			g.provinces[g.provinces[cap].adj[1]].owner = o
			g.truces[g._pair(pid, o)] = {"until": 99, "kind": "truce"}
		var mine: Array = g.units.filter(func(u: Dictionary) -> bool: return u.fac == pid and u.has("hero")).map(func(u: Dictionary) -> int: return u.id)
		for ids: Array in [mine.slice(0, 1), mine.slice(0, 2)]:
			var lim := g.move_limits(pid, ids)
			var reach := g.unit_reach(pid, ids)
			for p: Dictionary in g.provinces:
				var refused: bool = lim.has(p.id) and not lim[p.id].ok
				if ids.all(func(id: int) -> bool: return g.unit(id).prov == p.id):
					continue
				if refused == reach.has(p.id) or (refused and lim[p.id].text == "") or refused == (g.move_reason(pid, ids, p.id) == ""):
					wrong.append("compagnies %s > %s" % [ids, p.name])
				if lim.has(p.id):
					kinds[lim[p.id].kind] = true
		for h: Dictionary in g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == pid):
			var lim := g.hero_limits(h)
			var reach := g.hero_reach(h)
			for p: Dictionary in g.provinces:
				if p.id == h.prov:
					continue
				var w: Dictionary = lim.get(p.id, {})
				if (w.is_empty() or w.ok) != reach.has(p.id):
					wrong.append("%s > %s" % [h.name, p.name])
				elif reach.has(p.id) and w.is_empty() != g.hero_escort(h.id, p.id).stay.is_empty():
					wrong.append("%s > %s : suite" % [h.name, p.name])
				if not w.is_empty():
					kinds[w.kind] = true
	check.call("limites de marche : la carte dit ce que la règle refuse %s" % [wrong.slice(0, 5)], wrong.is_empty())
	check.call("limites de marche : arrêt, trêve, trop loin, suite vus (%s)" % [kinds.keys()], kinds.has_all(["stop", "truce", "far", "leave"]))


func _ruletest_secret_events(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var a: String = g.order[0]
	var b: String = g.order[1]
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == a)[0]
	var q := {"ann": 1, "closed": false, "done": [], "kind": "prov", "prov": h.prov, "req": "any", "title": "", "text": "", "for": b}
	g.quests.append(q)
	check.call("quête secrète : invisible aux autres", not g.quest_seen(q, a) and g.quest_seen(q, b))
	check.call("quête secrète : pas faisable par les autres", g.quest_here(h).is_empty())
	q["for"] = a
	check.call("quête secrète : faisable par son destinataire", not g.quest_here(h).is_empty())
	var r0: int = g.players[a].r
	g.fire_event(7)
	check.call("événement récolte : +3 R", g.players[a].r == r0 + 3)
	g.players[a].r = 1
	g.fire_event(13)
	check.call("événement disette : plancher à 0", g.players[a].r == 0)
	h["items"] = []
	g.fire_event(18)
	check.call("événement largesse : un objet", h.items.size() == 1 or g.heroes.filter(func(x: Variant) -> bool: return x.fac == a).size() > 1)


func _ruletest_exchange(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 21)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	g.players[pid].r = 10
	g.players[o].r = 10
	check.call("échange : vide refusé", g.exchange_reason(pid, o, [], []) != "")
	check.call("échange : R contre R", g.exchange_reason(pid, o, [["r", 5]], [["r", 3]]) == "")
	check.call("échange : offre trop faible refusée", g.exchange_reason(pid, o, [["r", 2]], [["r", 6]]) != "")
	check.call("échange : plus de R qu'on n'en a", g.exchange_reason(pid, o, [["r", 50]], []) != "")
	g.exchange(pid, o, [["r", 5]], [["r", 3]])
	check.call("échange : R transférés", g.players[pid].r == 8 and g.players[o].r == 12)
	var mine: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var theirs: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	g.exchange(pid, o, [["u", mine.id]], [["u", theirs.id]])
	check.call("échange : compagnies échangées", mine.fac == o and theirs.fac == pid)
	check.call("échange : dernière capitale refusée", g.exchange_reason(pid, o, [["c", g.capital_of(pid)]], []) != "")
	g._conquer(g.provinces[g.capital_of(o)].region, pid)
	var cap: int = g.capital_of(o)
	check.call("échange : capitale cédée", g.exchange_reason(pid, o, [["c", cap]], []) == "" and g.exchange(pid, o, [["c", cap]], []) and g.provinces[cap].owner == o)
	g.players[pid].acts = 3
	g.recruit(pid, g.capital_of(pid), "dhuir", true)
	g.players[pid].pending[0].cap = g.capital_of(pid)
	g._deploy(pid)
	check.call("recrutement en garnison", g.units.any(func(x: Variant) -> bool: return x.fac == pid and x.get("garrison", false) and x.type == "dhuir" and x.id > mine.id + 5))
	g.turn = 3
	g.quests.clear()
	g._secret_quests()
	var provs := {}
	var fors := {}
	for q: Dictionary in g.quests:
		provs[q.prov] = true
		fors[q["for"]] = true
	check.call("quêtes secrètes : une par maison, provinces distinctes", g.quests.size() == g.order.size() and provs.size() == g.order.size() and fors.size() == g.order.size())


func _ruletest_cohesion(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 22)
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.type == "garde")[0]
	var a0: int = GameData.UNITS.garde.a
	var d0: int = GameData.UNITS.garde.d
	g._set_coh(u, 4)
	check.call("cohésion 4 : −1 Attaque", g.strength([u], "a") == a0 - 1 and g.strength([u], "d") == d0)
	g._set_coh(u, 3)
	check.call("cohésion 3 : −1 Défense", g.strength([u], "a") == a0 - 1 and g.strength([u], "d") == d0 - 1)
	g._set_coh(u, 1)
	check.call("cohésion 1 : −2 / −2", g.strength([u], "a") == maxi(0, a0 - 2) and g.strength([u], "d") == maxi(0, d0 - 2))
	g._set_coh(u, 5)
	check.call("cohésion pleine : stats de base", g.strength([u], "a") == a0 and not u.dis)
	var old := {"type": "garde", "dis": true}
	check.call("ancienne sauvegarde : désorganisée = 4", g.coh_of(old) == 4)


func _ruletest_regions(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 14)
	var dem: int = g.capital_of("curie")
	var aul: int = g.capital_of("beuvron")
	check.call("Curie : réduite à Demetras", g.provinces[dem].name == "Demetras" and g.regions[g.provinces[dem].region].provs.size() == 1)
	check.call("Beuvron : capitale Aulps, 4 provinces", g.provinces[aul].name == "Aulps" and g.regions[g.provinces[aul].region].provs.size() == 4)
	check.call("Beuvron : neutre, indépendante", g.kind("beuvron") == "neutral" and g.alive.get("beuvron", false) and g.allies.has("beuvron"))
	var pid: String = g.cur_pid()
	check.call("Beuvron : compteur d'Influence", g.players[pid].inf.has("beuvron") and g.players[pid].inf.has("curie"))
	var owners := {}
	for p: Dictionary in g.provinces:
		owners[p.owner] = owners.get(p.owner, 0) + 1
	check.call("Provinces : Curie 1, Beuvron 4", owners.get("curie", 0) == 1 and owners.get("beuvron", 0) == 4)


func _ruletest_influence(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 13)
	var pid: String = g.cur_pid()
	var P: Dictionary = g.players[pid]
	var f := ""
	for k: String in g.alive:
		if g.kind(k) == "neutral":
			f = k
			break
	var cap_f: int = g.capital_of(f)
	var hs: Array = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	var dip: Dictionary = hs[0]
	dip.type = "dip"
	dip.prov = cap_f
	P.acts = 3
	P.r = 50
	P.inf[f] = 0
	check.call("influence : plus d'ordre du joueur", g.influence_reason(pid, f) != "" and not g.influence(pid, f))
	g.units = g.units.filter(func(x: Variant) -> bool: return x.fac != pid)
	dip.items = []
	check.call("influence : Diplomate 2 R pour 2 paliers", g.influence(pid, f, dip.id) and P.inf[f] == 2 and P.r == 48)
	check.call("influence : une fois par tour", g.influence_reason(pid, f, dip.id) != "")
	dip["did"] = []
	P.inf[f] = 4
	check.call("influence : Diplomate s'arrête au palier 5", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 6
	check.call("influence : Diplomate 1 palier dès le 5", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 10
	check.call("influence : palier 10 refusé", g.influence_reason(pid, f, dip.id) != "")
	P.inf[f] = 2
	dip.type = "cha"
	check.call("influence : Champion sans armée 1 palier", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 7
	check.call("influence : Champion 1 palier à tout niveau", g.hero_infl_steps(dip, f) == 1)
	var camp: Dictionary = g._spawn("levee", pid, cap_f)
	g.assign_company(pid, camp.id, dip.id)
	check.call("influence : Champion avec armée refusé", g.hero_infl_steps(dip, f) == 0 and g.influence_reason(pid, f, dip.id) != "")
	dip.type = "str"
	check.call("influence : Stratège ne peut pas", g.hero_infl_steps(dip, f) == 0)


## Capitals in order: one's own, then from the latest taken; the rank survives a save.
func _ruletest_capitals(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 11)
	var pid := g.cur_pid()
	var home := g.capital_of(pid)
	var others: Array = g.provinces.filter(func(p: Dictionary) -> bool: return p.capital and p.id != home).map(func(p: Dictionary) -> int: return p.id)
	check.call("capitales : la sienne seule", g.capitals_in_order(pid) == [home])
	g._conquer(g.provinces[others[3]].region, pid)
	g._conquer(g.provinces[others[1]].region, pid)
	check.call("capitales : la sienne, puis la dernière prise", g.capitals_in_order(pid) == [home, others[1], others[3]])
	g._conquer(g.provinces[home].region, "framee" if pid != "framee" else "ceste")
	check.call("capitales : la sienne perdue, la dernière prise d'abord", g.capitals_in_order(pid) == [others[1], others[3]])
	var back := Game.new()
	back.load_state(g.to_state())
	check.call("capitales : ordre gardé dans l'état", back.capitals_in_order(pid) == [others[1], others[3]])


func _ruletest_holes(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 12)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	P.acts = 3
	g.garrison(pid, u.id)
	while g.field_count(pid) < g.command_cap(pid):
		P.pending.append({"type": "levee", "cap": cap})
	check.call("garnison : levée sans plafond global", g.garrison_reason(pid, u.id, false) == "")
	P.pending.clear()
	var cap_o: int = g.capital_of(o)
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != cap_o)
	g.truces[Game._pair(pid, o)] = {"until": g.turn + 3, "kind": "truce"}
	g.units.append({"id": 9201, "type": "dhuir", "fac": pid, "prov": cap_o, "dis": false, "moves": 0, "abroad": false})
	g.check_capture(cap_o, pid)
	check.call("trêve : pas de prise de capitale", g.provinces[cap_o].owner == o)
	var hm: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var ho: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	ho.prov = hm.prov
	check.call("trêve : duel refusé", g.duel_reason(pid, hm.id, ho.id, false).begins_with("Trêve"))
	g.truces.clear()
	g.units.append({"id": 9202, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false, "garrison": true})
	g._retreat([g.unit(9202)], pid, cap)
	check.call("repli : garnison levée", not g.unit(9202).is_empty() and not g.unit(9202).get("garrison", false))
	g.units.append({"id": 9203, "type": "dhuir", "fac": pid, "prov": hm.prov, "dis": false, "moves": 0, "abroad": false, "garrison": true})
	g._strand_army(hm, [])
	check.call("0 PV : la garnison reste", g.unit(9203).prov == hm.prov and not g.unit(9203).get("stuck", false))
	var qs := [{"for": "ceste"}, {"for": "framee"}, {"for": ""}, {}]
	var worn: Dictionary = g.unit(9203)
	g._set_coh(worn, 2)
	check.call("carte : Attaque et Défense comptent la Cohésion", UnitCard.of(g, worn).attack == g.strength([worn], "a") and UnitCard.of(g, worn).defence == g.strength([worn], "d") and g.stat_of(worn, "a") == GameData.UNITS.dhuir.a - 2)
	var ns := main.net_sync
	check.call("en ligne : échange accepté par l'hôte", ns._args_ok("exchange", [o, [["r", 5], ["u", 3]], [["c", 2]]]) and ns._args_ok("exchange", [o, [["r", 5]], []]))
	check.call("en ligne : échange mal formé refusé", not ns._args_ok("exchange", [o, [["r", "5"]], []]) and not ns._args_ok("exchange", [o, [5], []]) and not ns._args_ok("exchange", [o, [["x", 5]], []]))
	check.call("en ligne : quêtes secrètes des autres retirées", NetSync.quests_for(qs, {"house": "ceste"}).size() == 3 and NetSync.quests_for(qs, {"mj": true}).size() == 4)


## Tutorial trial (godot --headless -- --tutotest): the learning game (scenario, no save,
## other houses idle, map cut), then each step subjected to what could break it (Escape
## menu, centre windows, hide all, theme change, a dialog over it, a cancelled march,
## Previous), gestures made out of order and early, a turn ended mid-tutorial, quit and
## resume, Enter on a focused button, then Finish into a free game. Prints the failures.
func tutotest() -> void:
	var bad := []
	await main.dev.frames(2)
	main.setup.pick_house = GameData.PLAYERS[0]
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	main.dice.test = true
	main.settings.dice = "manual"
	# first-game offer, accepted: same house and heroes, the abandoned game's save gone
	main.setup.open()
	main.setup.pick_house = "contus"
	main.setup.pick_heroes = {"dip": true, "cha": true}
	main.start_game()
	for k in 3000:
		if main.game != null and main.my_turn() and not main.turns.ai_running and not main.dice_table.is_open():
			break
		if main.dice_table.is_open() and main.dice_table._waiting:
			main.dice_table._throw_mine()
		elif main.dice_table.is_open() and main.dice_table._done:
			main.dice_table.close(true)
		await _hide_popups(1)
	var gid0: String = main.game_id
	main.save_store.save_game()
	main.learn.offer(true)
	await main.dev.frames(2)
	var yes := _answer("Apprendre")
	if yes == null:
		bad.append("proposition de la partie d'apprentissage absente")
	else:
		yes.pressed.emit()
		for k in 600:
			if main.tutorial.running():
				break
			await main.get_tree().process_frame
		var hs: Array = main.game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house).map(func(h: Variant) -> Variant: return h.type)
		hs.sort()
		if not main.learning or main.acting_house != "contus" or hs != ["cha", "dip"]:
			bad.append("proposition acceptée : apprentissage %s, maison %s, héros %s (attendu contus, dip + cha)" % [main.learning, main.acting_house, hs])
		if FileAccess.file_exists(SaveStore.save_dir + gid0 + ".save"):
			bad.append("proposition acceptée : la sauvegarde de la partie abandonnée reste")
	main.setup.pick_house = GameData.PLAYERS[0]
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.title.open()
	await main.dev.frames(2)
	main.setup.open()
	main.learn.start()
	var dice_seen := false
	for i in 600:
		if main.tutorial.running():
			break
		dice_seen = dice_seen or main.dice_table.is_open()
		await main.get_tree().process_frame
	if not main.tutorial.running():
		print("tutotest : ÉCHEC, le tutoriel ne démarre pas")
		main.get_tree().quit(1)
		return
	var g: Game = main.game
	var me: String = main.acting_house
	var cap: int = g.capital_of(me)
	var camp: int = main.learn_camp
	# the scenario
	if dice_seen:
		bad.append("partie d'apprentissage : la table des dés s'ouvre")
	if not main.learning or main.game_id != "":
		bad.append("partie d'apprentissage : learning %s, game_id « %s » (attendu vide : pas de sauvegarde)" % [main.learning, main.game_id])
	if main.save_store.save_game() == "":
		bad.append("partie d'apprentissage : « Sauvegarder » écrit un fichier")
	if g.order[0] != me or not main.my_turn():
		bad.append("début : ce n'est pas le tour du joueur (ordre %s)" % [g.order])
	if camp < 0 or not g.provinces[cap].adj.has(camp) or not g.units_in(camp).any(func(u: Variant) -> bool: return u.fac == "routiers"):
		bad.append("Routiers absents de la province voisine de la capitale (%d)" % camp)
	for pid: String in g.order:
		if pid != me and main.house_control.get(pid, "") != "idle":
			bad.append("maison %s jouée par « %s » (attendu inactive)" % [pid, main.house_control.get(pid, "")])
	var sc: Dictionary = main.map.scope
	if sc.is_empty() or not sc.has(cap) or not sc.has(camp) or sc.size() >= g.provinces.size():
		bad.append("carte réduite : %d provinces sur %d" % [sc.size(), g.provinces.size()])
	var others_at := {}
	for u: Dictionary in g.units:
		if u.fac != me:
			others_at[u.id] = u.prov
	for pid: String in GameData.PLAYERS:   # every house gets a camp it can reach on turn 1
		var tg := Game.new()
		var k := tg.setup_learning({pid: ["str", "cha"]}, pid, 7)
		var ids: Array = tg.units.filter(func(u: Dictionary) -> bool: return u.fac == pid).map(func(u: Variant) -> Variant: return u.id)
		if k < 0 or tg.provinces[k].owner != pid or not tg.unit_reach(pid, ids).has(k):
			bad.append("apprentissage %s : camp %d mal placé ou hors de portée" % [pid, k])
		elif ids.any(func(id: Variant) -> bool: return tg.move_units(pid, [id], k) and tg.battle_odds(pid, k, [id], "routiers", -1).win != 10):
			bad.append("apprentissage %s : une compagnie seule n'est pas sûre de gagner contre les Routiers" % pid)
	var tag0 := "étape 1"
	# off script, before the steps ask: march on the Routiers and attack them
	main.orders.on_province(cap)
	main.sel_units.clear()
	var mine: Array = g.units_in(cap).filter(func(u: Variant) -> bool: return u.fac == me).map(func(u: Variant) -> Variant: return u.id)
	for id: Variant in mine:
		main.sel_units[id] = true
	main.orders.begin_move()   # cancelled march: the Action is given back, the tutorial unmoved
	main.orders.cancel()
	await main.dev.frames(2)
	if main.tutorial.idx != 0 or g.players[me].acts != 3:
		bad.append("%s : marche annulée → étape %d, %d Actions" % [tag0, main.tutorial.idx + 1, g.players[me].acts])
	if not main.act("move_units", [mine, camp]):
		bad.append("%s : marche vers les Routiers refusée (%s)" % [tag0, g.move_reason(me, mine, camp)])
	main.refresh()
	main.select_province(camp, true)
	main.orders.attack("routiers")   # the battle screen: the lesson steps aside
	await main.dev.frames(3)
	if not main.windows.is_open("battle"):
		bad.append("%s : pas d'écran de bataille" % tag0)
	elif main.tutorial._card.visible:
		bad.append("%s : la fiche reste par-dessus l'écran de bataille" % tag0)
	main.windows.close()
	await main.dev.frames(2)
	if not main.act("battle", [camp, [], "routiers", -1]):
		bad.append("%s : attaque refusée (%s)" % [tag0, g.battle_reason(me, camp, "routiers")])
	main.refresh()
	await main.dev.frames(2)
	if main.tutorial._card.visible and main.ask.is_open():
		bad.append("%s : la fiche reste par-dessus la fenêtre du résultat" % tag0)
	if main.tutorial.idx != 0:
		bad.append("%s : un geste fait en avance fait quitter l'accueil (étape %d)" % [tag0, main.tutorial.idx + 1])
	var n: int = main.tutorial.steps.size()
	var i := 0
	while i < n and main.tutorial.running():
		var s: Dictionary = main.tutorial.steps[i]
		var tag := "étape %d « %s »" % [i + 1, s.t]
		if main.tutorial.idx != i:
			main.tutorial.go(i)
		await _hide_popups(3)
		if s.has("target") and not main.tutorial._hole.has_area():
			bad.append("%s : élément montré introuvable" % tag)
		if s.has("target") and main.tutorial._hole.has_area() and not main.tutorial._hole.intersects(main.get_viewport_rect()):
			bad.append("%s : élément hors de l'écran" % tag)
		var misfit := UITheme.fit_issue(main.tutorial._card, main.get_viewport_rect())
		if misfit != "":
			bad.append("%s : fiche %s" % [tag, misfit])
		var early: bool = main.tutorial.done.has(i)
		if not early:
			# what could break the step: menu, centre windows, hide all, a dialog
			for k: String in main.windows.screens:
				if k in ABOUT:
					continue
				main.windows.open(k)
				await main.dev.frames(2)
				if main.tutorial._card.visible:
					bad.append("%s : la fiche reste visible sous l'écran « %s »" % [tag, k])
			main.windows.close()
			if main.tutorial.done.has(i) != early and s.t != "L'Influence":
				bad.append("%s : ouvrir les écrans coche l'étape" % tag)
			main.shortcuts.run_action("hide")
			await main.dev.frames(2)
			main.shortcuts.run_action("hide")
			main.ask.confirm("info", "Essai", "Essai.", "Oui", func() -> void: pass)
			await main.dev.frames(2)
			if main.tutorial._card.visible or main.tutorial._hole.has_area():
				bad.append("%s : fiche ou cadre par-dessus une feuille" % tag)
			main.ask.clear()
			await main.dev.frames(3)
			if not main.tutorial.running() or main.tutorial.idx != i:
				bad.append("%s : fenêtres ouvertes / fermées → tutoriel %s, étape %d" % [tag, "actif" if main.tutorial.running() else "fermé", main.tutorial.idx + 1])
				break
			if s.has("target") and not main.tutorial._hole.has_area():
				bad.append("%s : élément perdu après menus / fenêtres" % tag)
		if s.has("wait"):
			if not early:
				match s.t:
					"Recruter":
						var ok := false
						for t: Variant in GameData.RECRUITABLE:
							if not ok and g.recruit_reason(me, cap, t) == "":
								ok = main.act("recruit", [cap, t])
						if not ok:
							bad.append("%s : aucun recrutement possible (%s)" % [tag, g.recruit_reason(me, cap, "levee")])
						main.refresh()
					"Vos héros":
						var hs: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me)
						if not hs.is_empty():
							main.show_hero(hs[0].id)
					"Choisir un lieu":
						main.orders.on_province(cap)
					"L'Influence":
						main.windows.open("inf")
						await main.dev.frames(3)
						main.windows.close()
					"Finir le tour":
						await _end_turn_idle(bad, others_at)
					_:
						bad.append("%s : pas encore fait alors que le geste a été fait plus tôt" % tag)
			for k in 240:
				if main.tutorial.idx != i:
					break
				await _hide_popups(1)
			if main.tutorial.idx != i + 1:
				bad.append("%s : %s ne fait pas avancer (étape %d)" % [tag, "le geste fait plus tôt" if early else "le geste", main.tutorial.idx + 1])
				main.tutorial.go(i + 1)
			# going back to a step already done: it waits for « Suivant »
			main.tutorial.go(i)
			await main.dev.wait_s(1.6)
			if main.tutorial.idx != i:
				bad.append("%s : Précédent puis repart seule à l'étape %d" % [tag, main.tutorial.idx + 1])
		if i == 4 and main.tutorial.running():   # quit with ×, then « Reprendre le tutoriel »
			main.tutorial.stop(false)
			await main.dev.frames(2)
			var back := _answer("Reprendre")
			if back == null:
				bad.append("%s : quitter la leçon ne propose rien" % tag)
				main.learn.start_tutorial()
			else:
				back.pressed.emit()
				await main.dev.frames(2)
			if not main.tutorial.running() or main.tutorial.idx != main.tutorial.first_open():
				bad.append("%s : reprise → %s, étape %d (attendu %d)" % [tag, "actif" if main.tutorial.running() else "fermé", main.tutorial.idx + 1, main.tutorial.first_open() + 1])
			main.tutorial.go(i)
		i += 1
	# Enter when an order button has focus: no second order
	if main.tutorial.running():
		main.select_province(cap, true)
		await main.dev.frames(3)
		if main.hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.has_focus()):
			bad.append("un ordre prend le focus tout seul : Entrée pourrait le rejouer")
	# Finish: the learning game becomes a free game
	if main.tutorial.running():
		main.tutorial.go(main.tutorial.steps.size())
		await main.dev.frames(2)
		if main.tutorial.running():
			bad.append("Terminer ne ferme pas le tutoriel")
		var free := _answer("Partie libre")
		if free == null:
			bad.append("Terminer : pas de choix partie libre / menu")
		else:
			free.pressed.emit()
			await main.dev.frames(2)
			if main.learning or main.game_id == "" or not main.map.scope.is_empty() or main.house_control.values().has("idle"):
				bad.append("partie libre : learning %s, game_id « %s », carte réduite %s, contrôle %s" % [main.learning, main.game_id, not main.map.scope.is_empty(), main.house_control])
		main.learn.start_tutorial()
		await main.dev.frames(2)
		if main.tutorial.running():
			bad.append("le tutoriel démarre hors partie d'apprentissage")
	if g.units.any(func(u: Dictionary) -> bool: return u.fac == "routiers"):
		bad.append("bataille d'apprentissage : les Routiers sont encore là")
	# voices between turns: 100 house turns, rules kept, all three heard
	var seq := []
	for t in 100:
		seq.append(main.feedback.voice_at(t))
	var played := []
	var last_at := -99
	for t in seq.size():
		if seq[t] >= 0:
			if t - last_at < main.feedback.VOICE_GAP:
				bad.append("voix : deux voix à moins de %d tours de maison (%d et %d)" % [main.feedback.VOICE_GAP, last_at, t])
			if not played.is_empty() and played[-1] == seq[t]:
				bad.append("voix : la même voix deux fois de suite (tour de maison %d)" % t)
			played.append(seq[t])
			last_at = t
	for k in main.feedback.VOICE_FILES.size():
		if not played.has(k):
			bad.append("voix %d jamais tirée sur 100 tours de maison" % (k + 1))
		if load(main.feedback.VOICE_FILES[k]) == null:
			bad.append("voix %d : fichier illisible" % (k + 1))
	print("tutotest : voix sur 100 tours de maison : %d jouées, %d silences" % [played.size(), seq.size() - played.size()])
	print("tutotest : %d étapes, %s" % [n, "ok" if bad.is_empty() else "%d échec(s)" % bad.size()])
	for b: Variant in bad:
		print("  - " + b)
	main.get_tree().quit(0 if bad.is_empty() else 1)


func autotest() -> void:
	var seeds := [11, 22, 33, 44, 55]
	var level := AI.LEVEL_DEFAULT
	for a in OS.get_cmdline_user_args():   # --autotest-seeds=20: more games, to tune the AI profiles; --autotest-level=facile
		if a.begins_with("--autotest-seeds="):
			seeds = range(1, int(a.split("=")[1]) + 1).map(func(i: int) -> Variant: return i * 11)
		elif a.begins_with("--autotest-level="):
			level = a.split("=")[1]
	var wins := {}    # profile -> games won
	var seats := {}   # profile -> houses played
	for s: Variant in seeds:
		var t := Game.new()
		t.setup({}, s)
		AI.assign(t, {AI.LEVEL_KEY: level})
		var guard := 0
		while not t.over and guard < 200:
			guard += 1
			AI.play_turn(t, t.cur_pid())
			t.end_turn()
		var bat: int = t.logs.filter(func(l: Variant) -> bool: return l.m.contains("attaque")).size()
		var duel: int = t.logs.filter(func(l: Variant) -> bool: return l.m.begins_with("Duel")).size()
		var conq: int = t.logs.filter(func(l: Variant) -> bool: return l.m.contains(" prend ")).size()
		var inf: int = t.logs.filter(func(l: Variant) -> bool: return l.m.contains("palier")).size()
		var qu: int = t.logs.filter(func(l: Variant) -> bool: return l.m.contains("accomplit")).size()
		print("seed %d | tour %d | %s | batailles %d, duels %d, conquêtes %d, paliers %d, quêtes %d, compagnies %d" % [s, t.turn, t.win_reason.split("\n")[0], bat, duel, conq, inf, qu, t.units.size()])
		for pid: Variant in t.order:
			var pk: String = t.players[pid].ai
			seats[pk] = seats.get(pk, 0) + 1
			if t.winner == pid:
				wins[pk] = wins.get(pk, 0) + 1
			print("   %s (%s): %d Prestige, %d R, %d capitales, %d compagnies" % [t.fname(pid), AI.PROFILES[pk].n, t.players[pid].pr, t.players[pid].r, t.owned_capitals(pid).size(), t.own_units(pid).size()])
			print("      relevés %d · compteurs %s" % [t.hist.pr[pid].size(), t.tally.get(pid, {})])
	print("profils (victoires / maisons jouées) : %s" % ", ".join(AI.PROFILES.keys().map(func(k: Variant) -> String: return "%s %d/%d" % [AI.PROFILES[k].n, wins.get(k, 0), seats.get(k, 0)])))
	main.get_tree().quit()


func _ruletest_audit_choices(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 23)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	g.players[pid].r = 10
	g.players[o].r = 10
	g._conquer(g.provinces[g.capital_of(o)].region, pid)
	check.call("échange : capitale demandée à la maison automatique refusée", g.exchange_reason(pid, o, [["r", 10]], [["c", g.capital_of(o)]]) != "")
	var s0: int = g.sympathy(o, pid)
	g.exchange(pid, o, [["r", 1]], [])
	check.call("cadeau de 1 R : sympathie inchangée", g.sympathy(o, pid) == s0)
	g.exchange(pid, o, [["r", 3]], [])
	check.call("cadeau de 3 R : +1 sympathie", g.sympathy(o, pid) == s0 + 1)
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var att: Array = g.attached_to(h.id)
	check.call("départ : le héros commande des compagnies", not att.is_empty())
	var dest: int = g.hero_reach(h).keys()[0]
	var esc: Dictionary = g.hero_escort(h.id, dest)
	check.call("escorte : les compagnies mobiles suivent", esc.go.size() == att.size() and esc.stay.is_empty())
	g.unit(att[0].id)["moves"] = 2
	esc = g.hero_escort(h.id, dest)
	check.call("escorte : une compagnie sans déplacement reste", esc.stay.has(att[0].id))
	g.unit(att[0].id)["moves"] = 0
	var from: int = h.prov
	check.call("héros déplacé", g.hero_move(pid, h.id, dest))
	check.call("escorte : compagnies arrivées avec lui", att.all(func(u: Variant) -> bool: return g.unit(u.id).prov == dest and g.unit(u.id).get("hero", -1) == h.id))
	check.call("escorte : rien ne reste à l'ancien endroit", g.units_in(from).filter(func(u: Variant) -> bool: return u.get("hero", -1) == h.id).is_empty())
	var h2: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid and x.id != h.id)[0]
	for u: Dictionary in g.attached_to(h2.id):
		u.erase("hero")
	check.call("héros sans compagnie : pas de bonus", g.hero_bonus(pid, h2.prov).b == 0 or g.hero_bonus(pid, h2.prov).h.id != h2.id)
	var gu: Dictionary = g.units_in(h2.prov).filter(func(u: Variant) -> bool: return u.fac == pid)[0] if not g.units_in(h2.prov).filter(func(u: Variant) -> bool: return u.fac == pid).is_empty() else {}
	if not gu.is_empty():
		gu["garrison"] = true
		gu.erase("hero")
		check.call("héros avec garnison : bonus", g.hero_bonus(pid, h2.prov, h2.id).b > 0)
	var g2 := Game.new()
	g2.setup({}, 23)
	var p2: String = g2.cur_pid()
	var h3: Dictionary = g2.heroes.filter(func(x: Variant) -> bool: return x.fac == p2)[0]
	var gar: Dictionary = g2.attached_to(h3.id)[0]
	g2.garrison(p2, gar.id)
	check.call("garnison : quitte le commandement du héros", not gar.has("hero"))
	var gfrom: int = gar.prov
	g2.hero_move(p2, h3.id, g2.hero_reach(h3).keys()[0])
	check.call("escorte : la garnison reste dans sa capitale", g2.unit(gar.id).prov == gfrom)
