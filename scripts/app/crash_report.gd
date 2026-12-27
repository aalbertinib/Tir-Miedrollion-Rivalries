class_name CrashReport
extends RefCounted
## Crash reports. A marker file exists while the game runs (begin / finish). Found at the next
## launch, it only means the last run did not clean up; the report is made only if that run's log
## holds the engine's « Program crashed » backtrace. Alt+F4, window close, logout, Task Manager,
## a freeze closed by force, a second copy: no report, no prompt. The zip goes in
## « Rapports de plantage » next to the game (exported build; user://crash_reports/ when that
## folder is not writable, or from the editor). export_now() packs the current session the same way. Godot keeps each session's log (debug/file_logging, rotated at
## launch: the previous one becomes logs/godot<date>.log).

const MARK := "user://logs/running.cfg"
const DIR := "user://crash_reports/"
const NEAR_EXE := "Rapports de plantage"
const LOG := "user://logs/godot.log"
const CRASH_TEXT := "Program crashed"   # first line of Godot's crash handler backtrace in the log
const KEEP := 10   # zips kept
const ACTS := 40   # last orders kept in the marker

static var watch: ErrorWatch
static var tolerant := false   # tolerate() running
static var _acts: PackedStringArray = []
static var _started := ""


## Launch: returns the zip made for an engine crash of the previous run ("" if none), then sets the marker.
static func begin() -> String:
	var zip := ""
	if FileAccess.file_exists(MARK):
		var prev := _previous_log()
		if prev != "" and FileAccess.get_file_as_string(prev).contains(CRASH_TEXT):
			var cf := ConfigFile.new()
			cf.load(MARK)
			zip = _pack("crash", prev, cf)
	_started = Time.get_datetime_string_from_system(false, true)
	_acts.clear()
	_write_mark()
	listen()
	return zip


static func listen() -> void:
	if watch == null:
		watch = ErrorWatch.new()
		OS.add_logger(watch)


## Runs a call whose failure the game handles itself (damaged file, port in use, unknown address):
## what the engine logs about it opens no error window.
static func tolerate(work: Callable) -> Variant:
	tolerant = true
	var out: Variant = work.call()
	tolerant = false
	return out


## Text received or read, as JSON; null if it is not.
static func json(text: String) -> Variant:
	return tolerate(func() -> Variant: return JSON.parse_string(text))


## Clean exit (main._exit_tree).
static func finish() -> void:
	if _started == "":
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MARK))
	_started = ""


## A player order or a turn step, kept in the marker so a report shows what happened last.
static func note(text: String) -> void:
	if _started == "":
		return
	_acts.append("%s %s" % [Time.get_time_string_from_system(), text])
	if _acts.size() > ACTS:
		_acts = _acts.slice(_acts.size() - ACTS)
	_write_mark()


## Report of the running session (settings button, or after an error). Returns the zip path.
static func export_now() -> String:
	if _started != "":
		_write_mark()
	var cf := ConfigFile.new()
	cf.load(MARK)
	return _pack("rapport", LOG, cf)


## The report as text, for a phone: its files cannot be reached from another app.
static func as_text() -> String:
	if _started != "":
		_write_mark()
	var cf := ConfigFile.new()
	cf.load(MARK)
	var errs := watch.recent() if watch else PackedStringArray()
	return "%s\n\n%s" % [_summary("rapport", cf), "\n\n".join(errs)]


static func open_folder(zip: String) -> void:
	OS.shell_show_in_file_manager(zip if zip != "" else out_dir())


## Where zips go: next to the executable (.app bundle on macOS) if writable, else the user folder.
static func out_dir() -> String:
	if OS.has_feature("template") and not Platform.mobile():
		var root := Updater.install_root()
		if root != "":
			var d := root.path_join(NEAR_EXE)
			DirAccess.make_dir_recursive_absolute(d)
			if Updater.writable(d):
				return d
	DirAccess.make_dir_recursive_absolute(DIR)
	return ProjectSettings.globalize_path(DIR)


static func _write_mark() -> void:
	var cf := ConfigFile.new()
	cf.set_value("s", "version", Version.current())
	cf.set_value("s", "started", _started)
	cf.set_value("s", "acts", _acts)
	cf.set_value("s", "errors", watch.count() if watch else 0)
	DirAccess.make_dir_recursive_absolute(MARK.get_base_dir())
	cf.save(MARK)


## The log of the session before this one: newest rotated copy (names carry their date).
static func _previous_log() -> String:
	var dir := LOG.get_base_dir() + "/"
	var best := ""
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("godot") and f.ends_with(".log") and f != "godot.log" and f > best:
			best = f
	return dir + best if best != "" else ""


static func _pack(kind: String, log_path: String, mark: ConfigFile) -> String:
	var dir := out_dir()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var zip := dir.path_join("%s_%s.zip" % [kind, stamp])
	var log_text := FileAccess.get_file_as_string(log_path) if log_path != "" else ""
	var z := ZIPPacker.new()
	if z.open(zip) != OK:
		return ""
	_add(z, "rapport.txt", _summary(kind, mark).to_utf8_buffer())
	if log_text != "":
		_add(z, log_path.get_file(), log_text.to_utf8_buffer())
	if watch and watch.count() > 0:
		_add(z, "erreurs.txt", "\n\n".join(watch.recent()).to_utf8_buffer())
	if kind == "rapport":
		var prev := _previous_log()
		if prev != "":
			_add(z, "precedent_" + prev.get_file(), FileAccess.get_file_as_bytes(prev))
	var save := _latest_save()
	if save != "":
		_add(z, save.get_file(), FileAccess.get_file_as_bytes(save))
	z.close()
	_trim(dir)
	return zip


static func _add(z: ZIPPacker, name: String, data: PackedByteArray) -> void:
	z.start_file(name)
	z.write_file(data)
	z.close_file()


static func _summary(kind: String, mark: ConfigFile) -> String:
	var gpu := RenderingServer.get_video_adapter_name()
	var drv := OS.get_video_adapter_driver_info()
	var lines := PackedStringArray([
		"Tir-Miedrollion : Rivalries — %s" % (Lang.t("plantage de la session précédente") if kind == "crash" else Lang.t("rapport demandé")),
		Lang.t("Créé : %s") % Time.get_datetime_string_from_system(false, true),
		Lang.t("Version du jeu (session) : %s") % mark.get_value("s", "version", "?"),
		Lang.t("Version du jeu (maintenant) : %s") % Version.current(),
		Lang.t("Session commencée : %s") % mark.get_value("s", "started", "?"),
		"Godot : %s" % Engine.get_version_info().string,
		Lang.t("Système : %s %s") % [OS.get_name(), OS.get_version_alias()],
		Lang.t("Carte graphique : %s %s") % [gpu, " ".join(drv)],
		"Langue : %s" % OS.get_locale(),
		Lang.t("Erreurs relevées : %s") % mark.get_value("s", "errors", "?"),
	])
	lines.append("")
	lines.append(Lang.t("Derniers ordres :"))
	lines.append_array(mark.get_value("s", "acts", PackedStringArray()))
	return "\n".join(lines) + "\n"


static func _latest_save() -> String:
	var dir := SaveStore.save_dir
	var best := ""
	var best_t := 0
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".save"):
			var t := FileAccess.get_modified_time(dir + f)
			if t > best_t:
				best_t = t
				best = dir + f
	return best


static func _trim(dir: String) -> void:
	var zips := Array(DirAccess.get_files_at(dir)).filter(func(f: Variant) -> bool: return f.ends_with(".zip"))
	zips.sort_custom(func(a: Variant, b: Variant) -> bool: return a.substr(a.find("_")) > b.substr(b.find("_")))
	for f: Variant in zips.slice(KEEP):
		DirAccess.remove_absolute(dir.path_join(f))


## Script and engine errors (any thread): count and the last few, with their call stacks.
## main's ErrorWindow polls fresh().
class ErrorWatch extends Logger:
	const KEEP_ERRORS := 12
	var _m := Mutex.new()
	var _n := 0
	var _seen := 0
	var _recent: PackedStringArray = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING or (CrashReport.tolerant and OS.get_thread_caller_id() == OS.get_main_thread_id()):
			return
		var t := "[%s] %s\n   at: %s (%s:%d)" % [Time.get_time_string_from_system(), rationale if rationale != "" else code, function, file, line]
		for b in script_backtraces:
			if not b.is_empty():
				t += "\n" + b.format(3, 2)
		_m.lock()
		_n += 1
		_recent.append(t)
		if _recent.size() > KEEP_ERRORS:
			_recent.remove_at(0)
		_m.unlock()

	func recent() -> PackedStringArray:
		_m.lock()
		var r := _recent.duplicate()
		_m.unlock()
		return r

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func count() -> int:
		_m.lock()
		var n := _n
		_m.unlock()
		return n

	## True once per new batch of errors since the last call.
	func fresh() -> bool:
		var n := count()
		var out := n > _seen
		_seen = n
		return out
