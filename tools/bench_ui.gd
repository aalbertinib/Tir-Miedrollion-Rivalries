extends SceneTree
## Measures the cost of main.refresh() (whole and per panel, Journal closed then open) and of drawing the map, game in progress.
## godot --headless --path . --script res://tools/bench_ui.gd   (or without --headless)
func _init() -> void:
	_run.call_deferred()


func _ms(t0: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0


func _run() -> void:
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	m.windows.layout_io = false
	m.settings_io = false
	m.setup.pick_house = "ceste"
	m.setup.pick_heroes = {"str": true, "cha": true}
	m.turns.ai_fast = true
	await m.start_game()
	if m.dice_table.is_open():
		m.dice_table.close(true)
	for i in 12:
		AI.play_turn(m.game, m.acting_house)
		m.turns.ai_fast = true
		await m.turns.end_turn(true)
	m.popup_dlg.hide()
	m.game.popups.clear()
	await process_frame
	var n := 30
	for journal in [false, true]:
		m.windows.set_panel("journal", journal)
		await process_frame
		var t0 := Time.get_ticks_usec()
		for i in n:
			m.refresh()
		print("refresh, Journal %s : %.2f ms" % ["ouvert" if journal else "fermé", _ms(t0) / n])
	for f in ["top_bar.fill", "hero_bar.fill", "command_bar.fill", "panel_layout.fill_rail", "players_table.fill", "sel_card.fill", "journal_panel.fill"]:
		var parts: PackedStringArray = f.split(".")
		var o = m.get(parts[0])
		var t0 := Time.get_ticks_usec()
		for i in n:
			o.call(parts[1])
		print("  %s : %.2f ms" % [f, _ms(t0) / n])
	var frame := func(redraw: bool) -> float:
		var t := Time.get_ticks_usec()
		for i in n:
			if redraw:
				m.map.queue_redraw()
			await process_frame
		return _ms(t) / n
	var idle: float = await frame.call(false)
	var busy: float = await frame.call(true)
	print("image : %.2f ms au repos, %.2f ms avec map.queue_redraw()" % [idle, busy])
	var fps := func() -> int:
		var f0 := Engine.get_frames_drawn()
		await create_timer(2.0).timeout
		return (Engine.get_frames_drawn() - f0) / 2
	print("images dessinées/s : province choisie %d (sélection %d)" % [await fps.call(), m.map.selected])
	m.sel_prov = -1
	m.map.selected = -1
	m.map.reach = {}
	m.map._hi = {}
	m.feedback.turn_glow(false)
	print("images dessinées/s : rien de choisi %d" % await fps.call())
	print("noeuds : %d" % root.get_tree().get_node_count())
	quit()
