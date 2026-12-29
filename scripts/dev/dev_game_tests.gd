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
	# signature: the right rk passes; a changed archive, no signature, another rk, the empty built-in rk fail
	var cy := Crypto.new()
	var rk := cy.generate_rsa(2048)
	var pk := rk.save_to_string(true)
	var sg := cy.sign(HashingContext.HASH_SHA256, FileAccess.get_sha256(zip).hex_decode(), rk)
	check.call("signature bonne", Updater.sig_ok(zip, sg, pk))
	check.call("sans signature refusé", not Updater.sig_ok(zip, PackedByteArray(), pk))
	check.call("autre clé refusée", not Updater.sig_ok(zip, sg, cy.generate_rsa(2048).save_to_string(true)))
	check.call("sans clé du jeu refusé", not Updater.sig_ok(zip, sg, ""))
	var sb := sg.duplicate()
	sb[10] = sb[10] ^ 1
	check.call("signature abîmée refusée", not Updater.sig_ok(zip, sb, pk))
	var fz := FileAccess.open(zip, FileAccess.READ_WRITE)
	fz.seek_end()
	fz.store_8(0)
	fz.close()
	check.call("archive changée refusée", not Updater.sig_ok(zip, sg, pk))
	var rb := "https://github.com/o/r/"
	var rl := {"tag_name": "v9.0.0", "html_url": rb + "releases/tag/v9.0.0", "assets": [
		{"name": "T-v9.0.0-windows.zip", "browser_download_url": rb + "releases/download/v9.0.0/T-v9.0.0-windows.zip", "digest": "sha256:" + "a".repeat(64)},
		{"name": "T-v9.0.0-windows.zip.sig", "browser_download_url": rb + "releases/download/v9.0.0/T-v9.0.0-windows.zip.sig"},
		{"name": "T-v9.0.0-linux.zip.sig", "browser_download_url": "https://evil.example/x.sig"}]}
	var ent := Updater._entry(rl, "9.0.0", "windows", rb)
	check.call("signature trouvée avec son archive", ent.sig == rb + "releases/download/v9.0.0/T-v9.0.0-windows.zip.sig" and ent.zip.ends_with("-windows.zip"))
	var b64 := Marshalls.raw_to_base64(cy.sign(HashingContext.HASH_SHA256, FileAccess.get_sha256(zip).hex_decode(), rk))
	rl["body"] = "Notes.\n<!-- tm-sig T-v9.0.0-linux.zip AAAAAAAAAAAAAAAAAAAA -->\n<!-- tm-sig T-v9.0.0-windows.zip %s -->" % b64
	ent = Updater._entry(rl, "9.0.0", "windows", rb)
	check.call("signature lue dans les notes", ent.sig_b64 == b64 and Updater.sig_ok(zip, Marshalls.base64_to_raw(ent.sig_b64), pk))
	check.call("notes : signature d'une autre archive ignorée", Updater.note_sig(rl.body, "T-v9.0.0-macos.zip") == "")
	check.call("signature d'une archive absente ignorée", Updater._entry(rl, "9.0.0", "linux", rb).sig == "")
	var al := {"tag_name": "v9.0.0", "html_url": rb + "releases/tag/v9.0.0", "assets": [
		{"name": "T-v9.0.0-windows.zip", "browser_download_url": rb + "releases/download/v9.0.0/T-v9.0.0-windows.zip", "digest": "sha256:" + "a".repeat(64)},
		{"name": "T-v9.0.0-android.apk", "browser_download_url": rb + "releases/download/v9.0.0/T-v9.0.0-android.apk", "digest": "sha256:" + "b".repeat(64)}]}
	ent = Updater._entry(al, "9.0.0", "android", rb)
	check.call("android : l'apk de la version est choisi, pas le zip", ent.zip.ends_with("-android.apk") and ent.digest == "sha256:" + "b".repeat(64))
	al["assets"].append({"name": "T-v9.0.0-android.apk.sig", "browser_download_url": rb + "releases/download/v9.0.0/T-v9.0.0-android.apk.sig"})
	check.call("android : signature de l'apk trouvée", Updater._entry(al, "9.0.0", "android", rb).sig.ends_with("-android.apk.sig"))
	check.call("android : sans digest, pas d'apk", Updater._entry({"assets": [{"name": "T-android.apk", "browser_download_url": rb + "releases/download/v9.0.0/T-android.apk"}]}, "9.0.0", "android", rb).zip == "")
	var sha := FileAccess.get_sha256(zip)
	var hs := cy.sign(HashingContext.HASH_SHA256, sha.hex_decode(), rk)
	check.call("android : sha256 annoncé et signé accepté", Updater.hash_sig_ok(sha, hs, pk))
	check.call("android : autre sha256 refusé", not Updater.hash_sig_ok("c".repeat(64), hs, pk))
	check.call("android : sans signature, refusé", not Updater.hash_sig_ok(sha, PackedByteArray(), pk))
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


## Texts (godot --headless -- --langtest): French at launch, the French plural rule (0 and 1
## singular) for every tr_n() of locale/fr.po, French unchanged by tr(), and a translation
## (tests/locale/zz.po) that replaces the French and goes away again. Exit 1 on a failure.
func langtest() -> void:
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("langtest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	check.call("français au lancement", TranslationServer.get_locale() == Lang.SOURCE)
	var fr: Translation = TranslationServer.get_translation_object(Lang.SOURCE)
	check.call("locale/fr.po chargé", fr != null)
	if fr != null:
		fr.add_plural_message("%d essai", PackedStringArray(["%d essai", "%d essais"]))
		check.call("règle française : 0 et 1 au singulier", main.tr_n("%d essai", "%d essais", 0) == "%d essai" and main.tr_n("%d essai", "%d essais", 1) == "%d essai" and main.tr_n("%d essai", "%d essais", 2) == "%d essais")
		fr.erase_message("%d essai")
	var plurals := 0
	if fr != null:
		for id: String in fr.get_message_list():
			var one := fr.get_message(id)
			var many := fr.get_plural_message(id, "", 2)
			if one == "" or many == "":
				continue
			plurals += 1
			check.call("pluriel « %s »" % id, main.tr_n(id, many, 0) == one and main.tr_n(id, many, 1) == one and main.tr_n(id, many, 2) == many)
	print("langtest : %d pluriel(s) dans locale/fr.po" % plurals)
	var names := []
	for d: Dictionary in [GameData.FACTIONS, GameData.UNITS, GameData.HERO_TYPES, GameData.ITEMS]:
		for k: String in d:
			names.append(d[k].n)
	check.call("français inchangé par tr()", names.all(func(n: String) -> bool: return main.tr(n) == n))
	var zz: Translation = load("res://tests/locale/zz.po")
	TranslationServer.add_translation(zz)
	Lang.use("zz")
	check.call("traduction chargée", main.tr("Clan Dhuir") == "Dhuir clan" and main.tr("Clan Dhuir", "test") == "Dhuir clan (context)")
	check.call("pluriel de la traduction", main.tr_n("%d partie", "%d parties", 0) == "%d games" and main.tr_n("%d partie", "%d parties", 1) == "%d game")
	check.call("texte non traduit reste en français", main.tr("Diplomate") == "Diplomate")
	TranslationServer.remove_translation(zz)
	Lang.use("zz")
	check.call("langue inconnue : retour au français", TranslationServer.get_locale() == Lang.SOURCE and main.tr("Clan Dhuir") == "Clan Dhuir")
	for f: Variant in fails:
		print("ÉCHEC : ", f)
	print("langtest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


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
	for old: Array in [[{"scale": 1.0}, false], [{"scale": 1.25}, true], [{"scale": 1.0, "touch_scale": true}, true]]:
		SettingsController.drop_old_scale(old[0])
		check.call("taille d'un ancien fichier de téléphone %s" % old[0], old[0].has("scale") == old[1])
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
func _end_turn_idle(bad: Array, others_at: Dictionary, lesson_on := true) -> void:
	var t0: int = main.game.turn
	await main.turns.end_turn(true)
	for k in 3000:
		if main.my_turn() and main.game.turn != t0:
			break
		await _hide_popups(1)
	if main.game.turn == t0 or (lesson_on and not main.tutorial.running()):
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
		var lead: Dictionary = tg.heroes.filter(func(h: Dictionary) -> bool: return h.fac == pid)[0]
		if k < 0 or tg.provinces[k].owner != pid or not tg.hero_reach(lead).has(k):
			bad.append("apprentissage %s : camp %d mal placé ou hors de portée" % [pid, k])
		elif tg.own_units(pid).any(func(u: Dictionary) -> bool:
			u.erase("garrison")
			u.prov = k
			u["hero"] = lead.id
			return tg.battle_odds(pid, k, [u.id], "routiers", -1).win != 10):
			bad.append("apprentissage %s : une compagnie seule n'est pas sûre de gagner contre les Routiers" % pid)
	var T := main.tutorial
	var lead_id: int = main.learn._lead().id
	var mate_id: int = main.learn._mate().get("id", -1)
	var garrison_uid := -1
	for u: Dictionary in g.own_units(me):
		if u.get("garrison", false) and int(u.prov) == cap:
			garrison_uid = u.id
	var n: int = T.steps.size()
	if n != 12 or T.chapters.size() != 3:
		bad.append("leçon : %d étapes, %d chapitres (attendu 12, 3)" % [n, T.chapters.size()])
	# what the bubble shows at a step: its number, its target on screen, the card fitting and off it
	var look := func(tag: String, want: int, target := true) -> void:
		await main.dev.wait_s(0.7)   # the camera's glide, the orders fading back in
		if T.idx != want:
			bad.append("%s : étape %d (attendu %d)" % [tag, T.idx + 1, want + 1])
		if not T._card.visible:
			bad.append("%s : bulle cachée" % tag)
			return
		var view := main.get_viewport_rect()
		var why := UITheme.fit_issue(T._card, view)
		if why != "":
			bad.append("%s : bulle %s" % [tag, why])
		if target and not T._hole.has_area():
			bad.append("%s : cible introuvable (« %s »)" % [tag, T.guide.get("say", "")])
		elif target and not view.encloses(T._hole.grow(-9.0)):
			bad.append("%s : cible hors de l'écran" % tag)
		elif target and T._card.get_global_rect().intersection(T._hole).get_area() > 0.15 * T._hole.get_area():
			bad.append("%s : bulle sur la cible" % tag)
	# the opening pages: each points at its part of the table; « Retour » goes back a page, « Passer » skips them
	await look.call("présentation 1", 0)
	if T._why.get_child_count() == 0:
		bad.append("présentation 1 : le « Pourquoi » n'est pas ouvert d'emblée")
	T._next.pressed.emit()
	await look.call("présentation 2", 1)
	if not T.can_back():
		bad.append("présentation 2 : pas de retour")
	T.go_back()
	await look.call("présentation, retour", 0)
	T.skip_intro()
	await look.call("début", 2)
	# chapter 1 takes only its own orders: the rest is refused, and the lesson shows the way
	var acts0: int = g.players[me].acts
	var turn0: int = g.turn
	var some: int = (g.hero_reach(g.hero(mate_id)).keys() as Array).filter(func(p: int) -> bool: return p != camp)[0] if mate_id >= 0 else -1
	var wrong: int = (g.hero_reach(g.hero(lead_id)).keys() as Array).filter(func(p: int) -> bool: return p != camp)[0]
	if main.act("hero_move", [lead_id, wrong]):
		bad.append("chapitre 1 : le Stratège part ailleurs que chez les Routiers")
	main.turns.on_turn_button()
	await main.dev.frames(3)
	if g.turn != turn0 or g.players[me].acts != acts0:
		bad.append("chapitre 1 : fin du tour ou Action jouée (tour %d, %d Actions)" % [g.turn, g.players[me].acts])
	if T._nudge <= 0.0:
		bad.append("chapitre 1 : un ordre refusé ne relance pas la leçon")
	# an order that does not break the lesson goes through; one that spends the battle's Action is undone
	if not main.act("recruit", [cap, GameData.RECRUITABLE[0]]):
		bad.append("chapitre 1 : une recrue refusée alors qu'une Action reste pour la bataille")
	main.act("recruit", [cap, GameData.RECRUITABLE[0]])
	await main.dev.frames(3)
	if int(g.players[me].acts) != 1 or g.players[me].pending.size() != 1:
		bad.append("chapitre 1 : la dernière Action n'est pas rendue (%d Actions, %d recrues)" % [g.players[me].acts, g.players[me].pending.size()])
	main.undo.undo_last()
	await main.dev.frames(2)
	# step 1 then 2: the hero, his « Armée », a company of the garrison dragged onto him
	main.show_hero(lead_id)
	await look.call("héros choisi", 3)
	main.windows.open("armies")
	await look.call("Armées ouvert", 3)
	if not main.hud.phone and not T._from.has_area():
		bad.append("Armées : la main n'a pas d'où partir")
	if not main.act("assign_company", [garrison_uid, lead_id]):
		bad.append("Armées : compagnie refusée au héros (%d)" % garrison_uid)
	main.refresh()
	await look.call("compagnie donnée, Armées encore ouvert", 4)
	if T._cheer == "":
		bad.append("compagnie donnée : pas de « Bien joué »")
	main.windows.close()
	main.show_hero(lead_id)
	await look.call("Voyager", 4)
	main.mode = "hero_move"
	main.mode_hero = lead_id
	main.refresh()
	await look.call("trajet visé", 4)
	main.orders.cancel()
	if not main.act("hero_move", [lead_id, camp]):
		bad.append("voyage vers les Routiers refusé (%s)" % g.hero_move_reason(me, lead_id, camp))
	main.refresh()
	await main.dev.wait_s(1.0)
	main.show_hero(lead_id)
	await look.call("arrivé chez les Routiers", 5)
	# « Retour » undoes the march: the step before is back, then the march again
	if not T.can_back():
		bad.append("arrivé : pas de retour")
	T.go_back()
	await main.dev.frames(4)
	if int(main.game.hero(lead_id).prov) != cap or T.idx != 4:
		bad.append("retour sur le voyage : étape %d (attendu 5), héros à %d" % [T.idx + 1, int(main.game.hero(lead_id).prov)])
	main.act("hero_move", [lead_id, camp])
	main.refresh()
	await main.dev.wait_s(1.0)
	# quit and resume: same step
	T.stop(false)
	await main.dev.frames(2)
	var again := _answer("Reprendre")
	if again == null:
		bad.append("leçon quittée : pas de « Reprendre »")
	else:
		again.pressed.emit()
		await main.dev.frames(4)
		if not T.running() or T.idx != 5:
			bad.append("reprise : %s, étape %d (attendu 6)" % ["active" if T.running() else "fermée", T.idx + 1])
	main.select_province(camp, true)
	main.show_hero(lead_id)
	await main.dev.frames(2)
	main.orders.attack("routiers")
	await look.call("écran de bataille", 6)
	main.orders.do_attack(camp, [], "routiers", lead_id)
	main.windows.close()
	for k in 600:
		if not main.fights.playing() and not main.ask.is_open():
			break
		await _hide_popups(1)
	if g.units.any(func(u: Dictionary) -> bool: return u.fac == "routiers"):
		bad.append("bataille d'apprentissage : les Routiers sont encore là")
	# chapter 3, free: goals in any order, « Montrer » guides to one
	main.select_province(cap, true)
	await look.call("le royaume", 7, false)
	if not T.free_chapter():
		bad.append("le royaume : pas libre")
	if T.can_back():
		bad.append("le royaume : un retour avant la bataille")
	if main.counsel.showing() == "":
		bad.append("le royaume : aucun conseil (file %s, réglage %s, pr %s, actions %s)" % [main.counsel.queue.map(func(e: Dictionary) -> String: return e.key), main.settings.hints, g.players[me].pr, g.players[me].acts])
	T.show_goal(7)
	await look.call("montrer : recruter", 7)
	var hired := false
	for t: Variant in GameData.RECRUITABLE:
		if not hired and g.recruit_reason(me, cap, t) == "":
			hired = main.act("recruit", [cap, t])
	if not hired:
		bad.append("le royaume : aucun recrutement possible")
	main.refresh()
	await main.dev.frames(3)
	if T._focus != -1 or T._cheer == "" or T._cheer_t <= 0.0:
		bad.append("recrue : objectif montré encore là ou pas de « Bien joué »")
	if mate_id >= 0 and not main.act("hero_move", [mate_id, some]):
		bad.append("le royaume : le voyage de l'autre héros est refusé (%s)" % g.hero_move_reason(me, mate_id, some))
	main.refresh()
	await main.dev.frames(3)
	main.windows.open("inf")
	await main.dev.frames(3)
	if T._card.visible:
		bad.append("le royaume : la bulle reste sur Influence")
	main.windows.close()
	await main.dev.frames(3)
	if T.idx != 10:
		bad.append("le royaume : recrue, Influence et voyage faits → étape %d (attendu 11)" % (T.idx + 1))
	await _end_turn_idle(bad, others_at)
	await main.dev.frames(3)
	if main.tutorial.running():
		main.select_province(cap, true)
		await main.dev.frames(3)
		if main.hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.has_focus()):
			bad.append("un ordre prend le focus tout seul : Entrée pourrait le rejouer")
	await _end_turn_idle(bad, others_at, false)
	await main.dev.frames(4)
	# turn 3: the quest, always doable, ends the lesson
	var lq: Dictionary = main.learn._quest(me)
	if not main.tutorial.running() or T.idx != 11 or lq.is_empty():
		bad.append("tour 3 : leçon %s, étape %d (attendu 12), quête %s" % [main.tutorial.running(), T.idx + 1, lq])
	else:
		var doer := -1
		for h: Dictionary in g.heroes:
			if h.fac == me and g.quest_reason(me, h.id) == "":
				doer = h.id
		if doer < 0:
			for h: Dictionary in g.heroes:
				if doer < 0 and h.fac == me and main.act("hero_move", [h.id, lq.prov]):
					doer = h.id
			await _end_turn_idle(bad, others_at, false)
			await main.dev.frames(4)
		if doer < 0 or g.quest_reason(me, doer) != "":
			bad.append("quête d'apprentissage impossible à %s (%s)" % [g.provinces[lq.prov].name, g.quest_reason(me, doer) if doer >= 0 else "aucun héros"])
		else:
			main.show_hero(doer)
			main.windows.open("quest", doer)
			await main.dev.frames(4)
			var gd: Dictionary = main.learn._quest_guide(me, main.hud.phone)
			if not (gd.target as Rect2).has_area():
				bad.append("quête : la leçon ne montre pas les récompenses (« %s »)" % gd.say)
			main.windows.close()
			main.act("do_quest", [doer, "cb"])
			main.refresh()
			await main.dev.frames(4)
	# Finish: the learning game becomes a free game
	if main.tutorial.running():
		bad.append("quête remplie : la leçon ne se termine pas")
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
