class_name TurnFlow
extends RefCounted
## Turn sequencing: the end-of-turn button and Enter, ending the player's turn, and
## the computer's houses playing one after the other (run_ai) with their pauses.

## The main screen.
var main: Main

var enter_at := -10000   # ms of the last Enter press that had no effect (see enter_end_turn)
var ai_running := false
var ai_fast := false      # Escape during the computer's turn: no more pauses
var ai_game: Game         # the game the running loop plays (run_ai)


func _init(m: Main) -> void:
	main = m


## The seal: shows what is still possible first (once), else ends the turn.
func on_turn_button() -> void:
	if main.game.over:
		main.windows.open("end")
		return
	var held := main.learn.hold("end_turn", [])
	if held != "":
		main.sfx.play("error")
		main.snack(held, "warn")
		return
	main.counsel_flow.on_end_turn()
	if main.end_ask and not main.ask.is_open("todo") and not left_to_play().is_empty() and not main.todo_menu.items().is_empty():
		main.todo_menu.open()
		return
	main.todo_menu.close()
	end_turn()


## What is left to play this turn (empty: nothing).
func left_to_play() -> Array:
	var P: Dictionary = main.game.players[main.acting_house]
	var left := []
	if P.acts > 0:
		left.append(Game.nb(P.acts, tr("Action")) + tr(" d'Autorité"))
	var heroes := main.game.heroes_left(main.acting_house)
	if heroes > 0:
		left.append(Game.nb(heroes, tr("héros")))
	return left


## Enter: end of turn. Without a confirmation window and if something is left to play, a
## second press within 2 s is asked for (avoids ending the turn by mistake).
func enter_end_turn() -> void:
	if main.end_ask or left_to_play().is_empty() or Time.get_ticks_msec() - enter_at < 2000:
		enter_at = -10000
		on_turn_button()
		return
	enter_at = Time.get_ticks_msec()
	main.snack(tr("Entrée à nouveau pour terminer le tour"))


## Ends the player's turn (sent to the host online), then lets the computer play.
func end_turn(fast := false) -> void:
	if main.game == null or not main.my_turn():
		return
	main.orders.cancel_mode()
	main.sel_units.clear()
	main.recap.mark()
	main.hud.sheet.recap = false
	main.hud.hand.recruiting = false
	say_waiting()
	if main.net.role == "client":
		main.act("end_turn")
		main.refresh()
		return
	main.game.end_turn()
	ai_fast = fast
	await run_ai()
	main.refresh()


## Online, at the end of one's turn: the other players who still have to play before
## the round ends (and the turn counter advances).
func say_waiting() -> void:
	if main.game == null or main.game.over or not main.net.is_online():
		return
	var after := []
	for i in range(main.game.cur + 1, main.game.order.size()):
		var pid: String = main.game.order[i]
		if pid != main.player_house and main.house_control.get(pid, "ai") in ["player", "mj"]:
			after.append(pid)
	if after.is_empty():
		return
	main.snack(tr_n("Tour terminé. Encore %d joueur avant le tour %d : %s.", tr("Tour terminé. Encore %d joueurs avant le tour %d : %s."), after.size()) % [after.size(), main.game.turn + 1, ", ".join(after.map(main.player_label))], "info")


## The computer's houses play one after the other, with a short pause:
## « Maison X joue » banner, touched provinces tinted in its colour.
func run_ai() -> void:
	var guard := 0
	var g0 := main.game
	if g0 == null or (ai_running and ai_game == g0):
		return   # no game, or a loop already plays this one: two would step the same houses
	ai_running = true
	ai_game = g0
	while main.game == g0 and not main.game.over and not main.game.is_human_turn():
		guard += 1
		if guard > 50:   # no human house: a frame between series, then the computer goes on
			guard = 0
			await main.get_tree().process_frame
			continue
		while main.is_inside_tree() and (main.online.halted() or (not ai_fast and main.ask.is_open("event"))):
			await main.get_tree().process_frame  # paused, or a window (order draw, event) waits for an answer
		if main.game != g0 or main.game.over or main.game.is_human_turn():
			break
		var pid: String = main.game.cur_pid()
		main.refresh()
		var before := snapshot()
		if main.house_control.get(pid, "ai") == "idle":
			main.game.log_msg("%s passe son tour (maison inactive)." % main.game.fname(pid), pid, -1, "turn")
		elif not ai_fast and main.settings.anim and main.settings.follow_others and main.settings.ai_pause > 0.0:
			var g := main.game
			main.map.flash = {}
			var n := 0
			while n < AI.MAX_STEPS and main.game == g and AI.step(main.game, pid):
				n += 1
				await ai_beat()
			if main.game != g or not main.is_inside_tree():
				break
			main.game.close_orders()
			await ai_beat()
			if main.game != g or not main.is_inside_tree():
				break
		else:
			AI.play_turn(main.game, pid)
		if main.game != g0:
			break
		var changed := touched(before)
		main.game.end_turn()
		if ai_fast or not main.is_inside_tree() or main.house_control.get(pid, "ai") == "idle":
			continue
		main.map.flash = {}
		for p: Variant in changed:
			main.map.flash[p] = Look.col(pid)
		main.refresh()
		await main.fights.over()
		if main.game != g0:
			break
		if main.settings.ai_pause > 0.0:
			await main.get_tree().create_timer(main.settings.ai_pause).timeout
		else:
			await main.get_tree().process_frame
		while main.ask.is_open("event"):   # an event waits to be read
			await main.get_tree().process_frame
	if main.game != g0 and main.game != null:
		return   # another game started meanwhile: its own loop owns ai_running
	ai_running = false
	ai_fast = false
	if main.map:
		main.map.flash = {}


## One computer order shown: the camera goes to it, then a pause to read it (Échap: no pause).
func ai_beat() -> void:
	main.feedback.followed = false
	main.refresh()
	await main.fights.over()
	if main.feedback.followed and not ai_fast:
		await main.get_tree().create_timer(main.feedback.pace_glide() + main.settings.ai_pause).timeout
	while main.is_inside_tree() and (main.online.halted() or (not ai_fast and main.ask.is_open("event"))):
		await main.get_tree().process_frame


## Owners and positions of companies and heroes, to see what changed.
func snapshot() -> Dictionary:
	var s := {"own": [], "u": {}, "h": {}}
	for p: Dictionary in main.game.provinces:
		s.own.append(p.owner)
	for u: Dictionary in main.game.units:
		s.u[u.id] = u.prov
	for h: Dictionary in main.game.heroes:
		s.h[h.id] = h.prov
	return s


## Provinces whose owner, companies or heroes changed since snapshot s.
func touched(s: Dictionary) -> Dictionary:
	var out := {}
	for p: Dictionary in main.game.provinces:
		if s.own[p.id] != p.owner:
			out[p.id] = true
	var now := {}
	for u: Dictionary in main.game.units:
		now[u.id] = true
		if s.u.get(u.id, -1) != u.prov:
			out[u.prov] = true
			if s.u.has(u.id):
				out[s.u[u.id]] = true
	for id: Variant in s.u:
		if not now.has(id):
			out[s.u[id]] = true  # company destroyed
	for h: Dictionary in main.game.heroes:
		if s.h.get(h.id, -1) != h.prov:
			out[h.prov] = true
	return out
