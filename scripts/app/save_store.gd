class_name SaveStore
extends RefCounted
## Saved games: user://saves/<id>.save (zstd, store_var) written solo or by the
## host at each new turn, read for the saves window (SavesMenu) and the setup
## frame; resume and delete from that window.

## Saves folder, one file per game; test runs keep theirs apart.
static var save_dir := "user://saves/"   # test runs: user://test_saves/ (main.gd _ready)

## Save format written ("v"). Raise it with a SaveMigrate step: .claude/rules/godot/saves.md.
const SAVE_V := 3
## Oldest format a reader must know to open a save written now ("rv"): stays below
## SAVE_V while every change since is one an older game can ignore safely.
const SAVE_READ_V := 3
## Oldest format still opened. 0.7.0 changed the rules (Curie split, heroes, Influence): earlier saves are refused.
const READABLE_FROM := 3

## The main screen.
var main: Main
var saved_turn := -1   # last turn saved (-1: none): one save per turn


func _init(m: Main) -> void:
	main = m


func open_window() -> void:
	main.menu.close()
	main.saves_menu.open(_rows())
	main.sfx.play("open")


## Rows of the window: all the saves, with what prevents resuming them.
func _rows() -> Array:
	var out := []
	for d: Variant in list_all(true):
		if d.get("bad", false):
			out.append({"file": d.file, "title": "Fichier illisible · " + d.file,
				"sub": "modifié %s · %s" % [main.lobby_card.save_when(d.at), "sauvegarde d'une version précédente : les règles ont changé, elle ne peut plus être reprise ; on ne peut que la supprimer" if d.get("old", false) else "abîmé ou d'un format inconnu : on ne peut que le supprimer"],
				"over": false, "bad": true, "current": false, "solo_reason": "", "host_reason": "", "d": d})
			continue
		var over: bool = d.state.get("over", false)
		var current: bool = main.game != null and d.id == main.game_id
		var solo := ""
		var host := ""
		if current:
			solo = "C'est la partie en cours."
			host = solo
		elif main.game == null and main.net.is_online():
			host = "Quittez d'abord le salon en ligne."
			if main.net.role == "client":
				solo = host
		var sub := main.lobby_card.save_when(d.at) + (" · terminée" if over else " · en cours")
		if current:
			sub += " · la partie que vous jouez"
		out.append({"file": d.file, "title": main.lobby_card.save_title(d), "sub": sub, "over": over, "bad": false, "current": current,
			"solo_reason": solo, "host_reason": host, "d": d, "details": main.lobby_card.save_details(d)})
	return out


## Resume from the window: mid-game, leave it first (saved).
func load_from_menu(d: Dictionary, how: String) -> void:
	main.saves_menu.close()
	if main.game == null:
		resume(d, how)
		return
	main.pending_load = {"d": d, "how": how}
	main.ask_quit("load")


func resume(d: Dictionary, how: String) -> void:
	if main.title.shown():   # from the title screen: resuming goes through the setup screen
		main.setup.build()
	if how == "host":
		main.online.resume_host(d)
	else:
		main.online.resume_solo(d)


## Delete saves (save_dir file names), then refresh the lists.
func delete_files(files: Array) -> void:
	var n := 0
	var fail := 0
	for file: Variant in files:
		if not (file is String and file.is_valid_filename() and file.ends_with(".save")):
			continue
		var path := ProjectSettings.globalize_path(save_dir + file)
		for extra: Variant in [".bak", ".tmp"]:
			if FileAccess.file_exists(path + extra):
				DirAccess.remove_absolute(path + extra)
		if not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK:
			n += 1
			if main.resume_data.get("file", "") == file:
				main.resume_data = {}
		else:
			fail += 1
	if fail > 0:
		main.snack("%d sauvegarde%s n'a pas pu être effacée." % [fail, "s" if fail > 1 else ""] if fail == 1 else "%d sauvegardes n'ont pas pu être effacées." % fail, "error")
	elif n > 0:
		main.snack("%d sauvegarde%s supprimée%s." % [n, "s" if n > 1 else "", "s" if n > 1 else ""], "ok")
	if main.saves_menu.is_open():
		main.saves_menu.refresh(_rows())
	main.title.fill_saves()
	if main.game == null and not main.lobby_card.ui.is_empty():
		main.lobby_card.fill_saves()
		main.setup.check()


## Solo or host: at each new turn.
func autosave() -> void:
	if main.net.role == "client" or main.game == null or main.game.over or main.game.turn == saved_turn or main.game_id == "":
		return
	var targs := OS.get_cmdline_user_args()
	if "--shot" in targs or "--shot-sizes" in targs:   # screenshots: no save in the player's list
		return
	saved_turn = main.game.turn
	save_game()


## Save the game; online, each player gets a copy.
func save_game() -> String:
	if main.game_id == "":
		return "La partie d'apprentissage ne s'enregistre pas."
	DirAccess.make_dir_recursive_absolute(save_dir)
	var d := pack(main.game, main.game_id, main.house_control, main.seat_names, main.mj_name, main.net.role == "host" and main.net.in_game)
	var file := main.game_id + ".save"
	var f := FileAccess.open_compressed(save_dir + file + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return "Sauvegarde impossible (%s)." % error_string(FileAccess.get_open_error())
	f.store_var(d)
	f.close()
	if read_file(file + ".tmp").is_empty():
		DirAccess.remove_absolute(save_dir + file + ".tmp")
		return "Sauvegarde impossible (écriture incomplète)."
	swap_in(file)
	if main.net.role == "host" and main.net.in_game:
		main.net.send_save(file, FileAccess.get_file_as_bytes(save_dir + file))
	return ""


## What a save file holds (also tools/make_save_fixture.gd).
static func pack(g: Game, id: String, ctrl: Dictionary, names: Dictionary, mj: String, online: bool) -> Dictionary:
	var st: Dictionary = g.to_state()
	st.popups = []
	return {"v": SAVE_V, "rv": SAVE_READ_V, "id": id, "at": Time.get_datetime_string_from_system(false, true), "turn": g.turn,
		"state": st, "seed": g.rng.seed, "rng": g.rng.state, "ctrl": ctrl.duplicate(), "names": names.duplicate(), "mj": mj,
		"online": online, "version": Version.current(), "sum": summary(g)}.merged(Look.to_state())


## Summary kept in the save (the saves window shows it without reloading
## the game): per house, Prestige, Richesses, capitals and companies.
static func summary(g: Game) -> Dictionary:
	var out := {}
	for pid: String in g.order:
		var P: Dictionary = g.players[pid]
		out[pid] = {"pr": P.pr, "r": P.r, "caps": g.owned_capitals(pid).size(), "units": g.own_units(pid).size()}
	return out


## Client: only the save of the current game is accepted; a host cannot
## overwrite the other games of this player.
func on_save_received(file: String, data: PackedByteArray) -> void:
	if main.net.role != "client" or main.game_id == "" or file != main.game_id + ".save":
		return
	DirAccess.make_dir_recursive_absolute(save_dir)
	var f := FileAccess.open(save_dir + file + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(data)
	f.close()
	if read_file(file + ".tmp").is_empty():
		DirAccess.remove_absolute(save_dir + file + ".tmp")
		return
	swap_in(file)


## Atomic replace: file.tmp (checked) becomes file, the previous file is kept as file.bak.
static func swap_in(file: String) -> void:
	var path := save_dir + file
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".tmp", path)


## Local time offset (s): file dates are in UTC.
static func utc_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## A save, or its .bak when the save is missing or unreadable (cut short mid-write); {} if neither.
func read_file(file: String) -> Dictionary:
	var d := _read(file)
	if d.is_empty() and file.ends_with(".save"):
		d = _read(file + ".bak")
	return d


func _read(file: String) -> Dictionary:
	return read_path(save_dir + file)


## A save file of any readable format, brought up to SAVE_V; {} if unreadable.
static func read_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	if not (d is Dictionary and readable(d) and SaveMigrate.upgrade(d)):
		return {}
	return d if valid(d) else {}


## Format number written in a save file, 0 if the file is not a save.
static func raw_format(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return 0
	var d: Variant = f.get_var()
	return int(d.get("v", 0)) if d is Dictionary and d.get("v") is int else 0


## Format this game can open: an older one (migrated), or a newer one whose "rv" says it may.
static func readable(d: Dictionary) -> bool:
	var v: Variant = d.get("v", 0)
	var rv: Variant = d.get("rv", v)
	return v is int and rv is int and v >= READABLE_FROM and rv <= SAVE_V


## Everything resuming and the saves window read unchecked; otherwise "illisible".
static func valid(d: Variant) -> bool:
	if not (d is Dictionary and readable(d) and d.get("state") is Dictionary
			and d.get("id") is String and d.get("turn") is int and d.get("ctrl") is Dictionary and d.get("at") is String
			and d.get("seed") is int and d.get("rng") is int and d.get("sets") is Dictionary and d.get("genders") is Dictionary):
		return false
	for k: String in ["names", "sum"]:   # read typed by the saves window and the lobby
		if d.has(k) and not d[k] is Dictionary:
			return false
	var known := func(fac: Variant) -> Variant: return fac is String and GameData.FACTIONS.has(fac)
	if not (d.state.get("order") is Array and Array(d.state.order).all(known) and d.ctrl.keys().all(known)):
		return false
	return Game.state_ok(d.state)


## Unfinished games, most recent first. every: also the finished ones, and the
## unreadable files ({file, bad, at}) so that they can be deleted.
func list_all(every := false) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(save_dir):
		return out
	var files := Array(DirAccess.get_files_at(save_dir))
	for bak: Variant in files.filter(func(x: String) -> bool: return x.ends_with(".save.bak")):
		if not files.has(bak.trim_suffix(".bak")):   # cut short between the two renames
			files.append(bak.trim_suffix(".bak"))
	for file: Variant in files:
		if file.ends_with(".save"):
			var d := read_file(file)
			if d.is_empty():
				if every:
					var mt := FileAccess.get_modified_time(save_dir + file)
					out.append({"file": file, "bad": true, "old": raw_format(save_dir + file) in range(1, READABLE_FROM), "at": Time.get_datetime_string_from_unix_time(mt + utc_offset())})
			elif every or not d.state.get("over", false):
				d["file"] = file
				out.append(d)
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a.at) > str(b.at))
	return out
