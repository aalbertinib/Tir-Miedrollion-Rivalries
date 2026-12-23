extends SceneTree
## Measures main.refresh() (whole, per part of the Hud, with each heavy screen open) and drawing, game in progress.
## godot --headless --path . --script res://tools/bench_ui.gd   (or without --headless)

const N := 30


func _init() -> void:
	_run.call_deferred()


func _ms(work: Callable) -> float:
	var t0 := Time.get_ticks_usec()
	for i in N:
		work.call()
	return (Time.get_ticks_usec() - t0) / 1000.0 / N


func _run() -> void:
	var m: Main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	m.settings_io = false
	await m.dev.play()
	for i in 12:
		AI.play_turn(m.game, m.acting_house)
		m.turns.end_turn(true)
		await m.dev.my_turn()
	m.go_capital()
	await process_frame
	print("refresh, carte : %.2f ms" % _ms(m.refresh))
	for part: String in ["purse", "herald", "track", "banners", "sheet", "ring", "foes", "hand", "bench", "corner"]:
		print("  hud.%s : %.2f ms" % [part, _ms((m.hud.get(part) as Object).fill)])
	for key: String in ["armies", "inf", "embassy", "journal", "info", "stats", "rules"]:
		m.windows.open(key)
		await process_frame
		print("refresh, écran %s : %.2f ms" % [key, _ms(m.refresh)])
	m.windows.close()
	for redraw: bool in [false, true]:
		var t0 := Time.get_ticks_usec()
		for i in N:
			if redraw:
				m.map.queue_redraw()
			await process_frame
		print("image%s : %.2f ms" % [", carte redessinée" if redraw else " au repos", (Time.get_ticks_usec() - t0) / 1000.0 / N])
	var f0 := Engine.get_frames_drawn()
	await create_timer(2.0).timeout
	print("images dessinées/s sans rien faire : %d" % ((Engine.get_frames_drawn() - f0) / 2))
	print("noeuds : %d" % get_node_count())
	quit()
