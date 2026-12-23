class_name SaveMigrate
extends RefCounted
## Brings a save of an older format up to SaveStore.SAVE_V, one step per version.
## Policy: .claude/rules/godot/saves.md.


## d upgraded in place to SAVE_V; false if a step is missing or the data does not fit it.
static func upgrade(d: Dictionary) -> bool:
	var v: int = d.get("v", 0)
	while v < SaveStore.SAVE_V:
		if not _step(v, d):
			return false
		v += 1
		d.v = v
	return true


## Step from format v to v + 1. Steps never overwrite a key already there:
## a save written by a newer game and re-saved by an older one goes through them again.
static func _step(v: int, d: Dictionary) -> bool:
	match v:
		1:
			return _v1_to_v2(d)
		2:
			return false   # 0.7.0 rules break: Curie split, Influence by heroes, companies tied to heroes
	return false


## 0.7.0: heroes carry items and a command bonus.
static func _v1_to_v2(d: Dictionary) -> bool:
	var st: Variant = d.get("state")
	if not st is Dictionary or not st.get("heroes", []) is Array:
		return false
	for h: Variant in st.get("heroes", []):
		if h is Dictionary:
			h.merge({"items": [], "ab": 0})
	return true
