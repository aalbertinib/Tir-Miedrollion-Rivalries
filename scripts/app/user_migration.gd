class_name UserMigration
extends RefCounted
## Before 0.6.0 the game was "Caringie": its user folder is copied once into the current one.

const OLD_DIR := "Godot/app_userdata/Caringie"
const MARK := "user://.migrated_from_caringie"
const SKIP := ["logs/running.cfg"]


## Copies what is missing, never overwrites; the old folder is left in place.
static func run() -> void:
	if FileAccess.file_exists(MARK):
		return
	var old := OS.get_data_dir().path_join(OLD_DIR)
	var dest := ProjectSettings.globalize_path("user://").trim_suffix("/")
	if old == dest or not DirAccess.dir_exists_absolute(old):
		return
	_copy(old, dest, "")
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f != null:
		f.store_string(old)


static func _copy(src: String, dst: String, rel: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	for d in DirAccess.get_directories_at(src):
		_copy(src.path_join(d), dst.path_join(d), rel + d + "/")
	for fn in DirAccess.get_files_at(src):
		var target := dst.path_join(fn)
		if (rel + fn) in SKIP or FileAccess.file_exists(target):
			continue
		DirAccess.copy_absolute(src.path_join(fn), target)
