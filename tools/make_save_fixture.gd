extends SceneTree
## Writes a save of the current format for the savetest fixtures (tests/saves/):
## godot --headless --path . -s tools/make_save_fixture.gd -- tests/saves/v<SAVE_V>_<version>.save
## Seeded AI game played to turn 8 (a quest, an event, battles), first house human.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -s tools/make_save_fixture.gd -- <out.save>")
		quit(1)
		return
	var g := Game.new()
	g.setup({}, 23)
	AI.assign(g)
	while not g.over and g.turn < 8:
		AI.play_turn(g, g.cur_pid())
		g.end_turn()
	var ctrl := {}
	for pid: String in g.order:
		ctrl[pid] = "ai"
	ctrl[g.order[0]] = "player"
	var d := SaveStore.pack(g, "fixture", ctrl, {}, "", false)
	d.at = "2026-01-01T00:00:00"
	var f := FileAccess.open_compressed(args[0], FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		push_error("cannot write " + args[0])
		quit(1)
		return
	f.store_var(d)
	f.close()
	print("fixture %s: format %d, version %s, turn %d" % [args[0], SaveStore.SAVE_V, Version.current(), g.turn])
	quit()
