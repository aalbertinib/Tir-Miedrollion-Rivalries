class_name DevUiTests
extends RefCounted
## Windowed interface tests (need a window, xvfb in CI): --followtest, --edgetest,
## --toasttest, --routetest, --clicktest. Each prints its failures and exits 1 if any.

## The main screen being driven.
var main: Main


func _init(m: Main) -> void:
	main = m


const FOLLOW_SEED := 23   # game of --followtest: its round has marches, conquests and quiet orders
const FOLLOW_SLACK := 1500   # ms: one frame lost at each wait of a round


## Other houses' pace (godot -- --followtest, needs a window): the same computer round (same state, same
## dice) once per « Vitesse des autres maisons » value. Checks: the round ends the same way at every pace;
## its length matches the glides and pauses of its visible orders, counted beforehand without display; the
## camera follows each of them and ends centred on it; « Instantané » is near instant and leaves the camera.
## shot_follow_<pace>_<n>.png. Exit 1 on a failure.
func followtest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.resume_data = _follow_save()
	await main.start_game()
	main.popup_dlg.hide()
	var start: Dictionary = main.game.to_state()
	var dice := [main.game.rng.seed, main.game.rng.state]
	var plan := _follow_plan(start, dice)
	print("followtest : %d ordres visibles, %d maisons" % [plan.beats, plan.houses])
	var bad := []
	if plan.beats < 3:
		bad.append("manche de test trop calme")
	var ends := {}
	var follows := {}
	for pace: float in [1.4, 0.7, 0.3, 0.0]:
		main.game.load_state(start.duplicate(true))
		main.game.rng.seed = dice[0]
		main.game.rng.state = dice[1]
		main.feedback.seen = {}
		main.feedback.cue_top = null
		main.map.reset_view()
		main.settings.ai_pause = pace
		main.refresh()
		await main.dev.frames(3)
		var run := await _follow_round(pace, bad)
		ends[pace] = main.game.to_state()
		follows[pace] = run.follows
		var ideal := int(1000.0 * (plan.beats * (main.feedback.pace_glide() + pace) + plan.houses * pace)) if pace > 0.0 else 0
		var top := int(ideal * 1.1) + FOLLOW_SLACK if pace > 0.0 else 2000
		print("followtest : rythme %s, %d ms (attendu %d à %d), %d actions suivies" % [pace, run.ms, ideal, top, run.follows])
		if run.ms < ideal - 50 or run.ms > top:
			bad.append("rythme %s : %d ms hors de %d à %d" % [pace, run.ms, ideal, top])
		if pace > 0.0 and (run.follows < plan.beats or run.follows != follows[1.4]):
			bad.append("rythme %s : %d actions suivies, %d ordres visibles" % [pace, run.follows, plan.beats])
		if pace <= 0.0 and (run.follows > 0 or run.moved):
			bad.append("Instantané : la caméra a bougé")
		if ends[pace] != ends[1.4]:
			bad.append("rythme %s : la manche ne finit pas pareil" % pace)
	for b: String in bad:
		print("followtest : ", b)
	print("followtest : ", "OK" if bad.is_empty() else "ÉCHEC (%d)" % bad.size())
	main.get_tree().quit(0 if bad.is_empty() else 1)


## A seeded game played by the computer up to Ceste's turn 4, as a save to resume.
func _follow_save() -> Dictionary:
	var g := Game.new()
	g.setup({"ceste": ["str", "cha"]}, FOLLOW_SEED)
	AI.assign(g)
	while g.turn < 4 or g.cur_pid() != "ceste":
		AI.play_turn(g, g.cur_pid())
		g.end_turn()
	var ctrl := {}
	for pid: String in g.order:
		ctrl[pid] = "player" if pid == "ceste" else "ai"
	return SaveStore.pack(g, "followtest", ctrl, {}, "", false)


## What a round will show, played on a copy without display: orders that change the map, houses.
func _follow_plan(state: Dictionary, dice: Array) -> Dictionary:
	var g := Game.new()
	g.load_state(state.duplicate(true))
	g.rng.seed = dice[0]
	g.rng.state = dice[1]
	g.humans = main.game.humans.duplicate()
	g.end_turn()
	var out := {"beats": 0, "houses": 0}
	while not g.over and not g.is_human_turn():
		var pid: String = g.cur_pid()
		out.houses += 1
		for n in AI.MAX_STEPS + 1:
			var was := _follow_look(g)
			var more: bool = n < AI.MAX_STEPS and AI.step(g, pid)
			if not more:
				AI.finish(g, pid)
			if not _follow_spots(was, _follow_look(g)).is_empty():
				out.beats += 1
			if not more:
				break
		g.end_turn()
	return out


## Plays one round at this pace; every followed action must end centred in the free area.
func _follow_round(pace: float, bad: Array) -> Dictionary:
	var m: MapView = main.map
	var view := [m.center, m.zoom]
	var out := {"follows": 0, "ms": 0, "moved": false}
	var was := _follow_look(main.game)
	var spots := {}
	var due := 0
	var clock := 0.0   # ms of game time: a loaded machine draws fewer frames, --fixed-fps keeps their length
	main.feedback.followed = false
	main.turns.end_turn()
	while main.turns.ai_running:
		if is_instance_valid(main.popup_dlg) and main.popup_dlg.visible:
			main.popup_dlg.hide()
		var now := _follow_look(main.game)
		if main.feedback.followed:
			main.feedback.followed = false
			out.follows += 1
			spots = _follow_spots(was, now)
			due = clock + main.feedback.pace_glide() * 1000.0 + 100.0
		elif due > 0.0 and clock >= due:
			due = 0.0
			var why := _follow_miss(spots)
			if why != "":
				bad.append("rythme %s, action %d : %s" % [pace, out.follows, why])
			if out.follows <= 3:
				main.get_viewport().get_texture().get_image().save_png(OS.get_user_data_dir() + "/shot_follow_%s_%d.png" % [pace, out.follows])
		was = now
		await main.get_tree().process_frame
		clock += main.get_process_delta_time() * 1000.0
	out.ms = int(clock)
	out.moved = m.center != view[0] or m.zoom != view[1]
	return out


## Why the camera is not on these provinces ("" = it is).
func _follow_miss(spots: Dictionary) -> String:
	if spots.is_empty():
		return "suivie sans changement sur la carte"
	var m: MapView = main.map
	var box := Rect2(main.game.provinces[spots.keys()[0]].pos, Vector2.ZERO)
	for p: int in spots:
		box = box.expand(main.game.provinces[p].pos)
	var at: Vector2 = m.board.get_global_transform() * box.get_center()
	var d := at.distance_to(main.map_safe().get_center())
	if d > 12.0:
		return "caméra à %d px de l'action" % d
	var full: Vector2 = box.grow(45.0).size * m.board.scale.x
	if m.zoom < TurnFeedback.FOLLOW_ZOOM - 0.01 and full.x < m.size.x * 0.7 and full.y < m.size.y * 0.7:
		return "zoom %.2f, trop loin" % m.zoom
	return ""


## Positions of companies and heroes, owners of provinces.
func _follow_look(g: Game) -> Dictionary:
	var s := {}
	for u: Dictionary in g.units:
		s["u%s" % u.id] = u.prov
	for h: Dictionary in g.heroes:
		s["h%s" % h.id] = h.prov
	for p: Dictionary in g.provinces:
		s["p%s" % p.id] = p.owner
	return s


## Provinces that differ between two looks.
func _follow_spots(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for k: String in a.merged(b):
		if a.get(k) == b.get(k):
			continue
		if k.begins_with("p"):
			out[int(k.substr(1))] = true
			continue
		if k.begins_with("h") and not (a.has(k) and b.has(k)):
			continue
		for s: Dictionary in [a, b]:
			if s.has(k):
				out[s[k]] = true
	return out


## Map edges (godot -- --edgetest): the outermost provinces (west, east, north, south), at zoom 1 and 2.5,
## in every panel layout, must glide to the centre of the free area (within 8 px); user://shot_edge_*.png. Exit 1 on a failure.
func edgetest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	var m: MapView = main.map
	var ps: Array = main.game.provinces
	var ends := {"ouest": ps.reduce(func(a: Variant, q: Variant) -> Variant: return q if q.pos.x < a.pos.x else a),
		"est": ps.reduce(func(a: Variant, q: Variant) -> Variant: return q if q.pos.x > a.pos.x else a),
		"nord": ps.reduce(func(a: Variant, q: Variant) -> Variant: return q if q.pos.y < a.pos.y else a),
		"sud": ps.reduce(func(a: Variant, q: Variant) -> Variant: return q if q.pos.y > a.pos.y else a)}
	var fails := 0
	for lay: Variant in ["pinned", "tabs", "rail", "float"]:
		main.prefs.set_value("layout", lay)
		await main.dev.frames(5)
		for side: Variant in ends:
			for z: Variant in [1.0, 2.5]:
				m.reset_view()
				m.zoom = z
				m.focus(ends[side].id)
				await main.dev.settle(m, 60)
				var at: Vector2 = m.board.get_global_transform() * ends[side].pos
				var d := at.distance_to(main.map_safe().get_center())
				if d > 8.0:
					fails += 1
				print("edgetest : %s %s (%s) zoom %s : %d px du centre" % [lay, side, ends[side].name, z, d])
				if lay == "pinned":
					main.get_viewport().get_texture().get_image().save_png(OS.get_user_data_dir() + "/shot_edge_%s_%s.png" % [side, z])
	print("edgetest : ", "OK" if fails == 0 else "ÉCHEC (%d)" % fails)
	main.get_tree().quit(0 if fails == 0 else 1)


## Animations: a closed window leaves a fading copy, bar menus and the veil fade in, province hover tint
## eases in and out; shot_anim_*.png; exit 1 on a failure. Needs a window.
func animtest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.turns.ai_fast = true
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	var dir := OS.get_user_data_dir()
	var bad := []
	var win: Control = main.windows.center_windows["inf"]
	var host: Node = win.get_parent()
	var ghosts := func() -> int:
		return host.get_children().filter(func(c: Variant) -> bool: return c is TextureRect).size()
	main.windows.set_panel("inf", true)
	await main.get_tree().create_timer(0.1).timeout
	if main.windows.scrim.modulate.a >= 1.0:
		bad.append("voile : pas de fondu à l'ouverture")
	await main.get_tree().create_timer(0.4).timeout
	main.get_viewport().get_texture().get_image().save_png(dir + "/shot_anim_open.png")
	main.windows.set_panel("inf", false)
	var live: int = ghosts.call()
	await main.dev.frames(1)
	main.get_viewport().get_texture().get_image().save_png(dir + "/shot_anim_closing.png")
	if live == 0:
		bad.append("fenêtre : pas de copie qui s'efface à la fermeture")
	await main.get_tree().create_timer(0.5).timeout
	if ghosts.call() != 0:
		bad.append("fenêtre : copie jamais retirée")
	if main.windows.scrim.visible:
		bad.append("voile encore visible après fermeture")
	var cb: CommandBar = main.command_bar
	cb.above(main.windows.win_pop, main.windows.win_btn)
	if main.windows.win_pop.get_child(0).modulate.a >= 1.0:
		bad.append("menu de la barre : pas de fondu")
	await main.get_tree().create_timer(0.4).timeout
	if main.windows.win_pop.get_child(0).modulate.a < 1.0:
		bad.append("menu de la barre : fondu jamais fini")
	main.windows.win_pop.hide()
	var id: int = main.my_capital()
	main.map.hover = id
	main.map._fade_hover(0.05)
	var k: float = main.map._hov_k.get(id, -1.0)
	if k <= 0.0 or k >= 1.0:
		bad.append("survol : teinte pas en cours d'apparition (%s)" % k)
	main.map._fade_hover(0.2)
	if main.map._hov_k.get(id, 0.0) < 1.0:
		bad.append("survol : teinte jamais pleine")
	main.map.hover = -1
	main.map._fade_hover(0.05)
	k = main.map._hov_k.get(id, -1.0)
	if k <= 0.0 or k >= 1.0:
		bad.append("survol : teinte pas en cours de disparition (%s)" % k)
	main.map._fade_hover(0.3)
	if main.map._hov_k.has(id):
		bad.append("survol : teinte jamais retirée")
	for b: Variant in bad:
		print("animtest : ", b)
	print("animtest : ", "ok" if bad.is_empty() else "%d échec(s)" % bad.size())
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## Panels overlay the map (godot -- --stilltest): opening or closing Sélection, Héros or Journal, in every
## layout, leaves the map canvas, camera centre, zoom and board position unchanged. Exit 1 on a failure. Needs a window.
func stilltest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	var m: MapView = main.map
	var fails := 0
	for lay: Variant in ["pinned", "tabs", "rail", "float"]:
		main.prefs.set_value("layout", lay)
		for k: Variant in ["ctx", "heroes", "journal"]:
			main.windows.set_panel(k, false)
		await main.dev.frames(5)
		m.reset_view()
		m.zoom = 1.7
		m.focus(main.my_capital())
		await main.dev.frames(40)
		for k: Variant in ["ctx", "heroes", "journal"]:
			var before := [m.get_global_rect(), m.center, m.zoom, m.board.position]
			main.windows.set_panel(k, true)
			await main.dev.frames(30)
			var opened := [m.get_global_rect(), m.center, m.zoom, m.board.position]
			main.windows.set_panel(k, false)
			await main.dev.frames(30)
			var closed := [m.get_global_rect(), m.center, m.zoom, m.board.position]
			var ok: bool = before == opened and before == closed
			if not ok:
				fails += 1
			print("stilltest : %s %s : %s" % [lay, k, "ok" if ok else "ÉCHEC avant %s ouvert %s fermé %s" % [before, opened, closed]])
	print("stilltest : ", "OK" if fails == 0 else "ÉCHEC (%d)" % fails)
	main.get_tree().quit(0 if fails == 0 else 1)


## Notifications and short messages keep clear of every open bar menu (Recruter, orders, heroes ring,
## Fenêtres, bell list) at several sizes and scales; shot_toasts_*.png; exit 1 on a failure. Needs a window.
func toasttest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	var dir := OS.get_user_data_dir()
	var w := main.get_window()
	var cb: CommandBar = main.command_bar
	var bad := []
	var menus := {
		"recruter": func() -> void:
			main.select_province(main.my_capital(), false)
			await main.dev.frames(2)
			var rb := cb.order_buttons().filter(func(c: Variant) -> Variant: return c is Button and (c.text + c.tooltip_text).begins_with("Recruter"))
			if not rb.is_empty():
				cb._recruit_menu(rb[0]),
		"fenetres": func() -> void: cb.above(main.windows.win_pop, main.windows.win_btn),
		"cloche": func() -> void: main.notifs.fill(),
		"heros": func() -> void: cb._open_ring(),
	}
	for f: Variant in [1.0, 1.5]:
		main.settings.scale = f
		main.prefs.apply()
		for sz: Variant in [Vector2i(1000, 600), Vector2i(1280, 720), Vector2i(1920, 1080)]:
			w.size = sz
			await main.dev.frames(5)
			for k: Variant in menus:
				main.snackbar.dismiss()
				for t in main.notifs.toasts.get_children():
					t.free()
				await menus[k].call()
				await main.dev.frames(3)
				for i in 2:
					main.game.popup("Recrutement", "Une compagnie arrive au prochain tour à votre capitale.", "info", main.my_capital())
				main.notifs.show_popups()
				main.snack("Message d'essai : il reste hors du menu ouvert.", "info")
				await main.get_tree().create_timer(0.4).timeout
				var open: Array = main.notifs.open_menu_rects()
				var notes := [main.notifs.toasts.get_global_rect() if main.notifs.toasts.visible else Rect2(), main.snackbar.rect()]
				var hit := []
				if open.is_empty():
					hit.append("menu fermé")
				for a: Variant in open:
					for n in notes.size():
						if notes[n].intersects(a.grow(-1)):
							hit.append(["notifications", "message court"][n])
				if notes[0].intersects(notes[1].grow(-1)):
					hit.append("message court sur les notifications")
				var tag := "%s_%d_%dx%d" % [k, int(f * 100), sz.x, sz.y]
				print("toasttest %s : %s" % [tag, "ok" if hit.is_empty() else "ÉCHEC " + ", ".join(hit)])
				if not hit.is_empty():
					bad.append(tag)
				main.get_viewport().get_texture().get_image().save_png(dir + "/shot_toasts_%s.png" % tag)
				for p: Variant in [cb.popup, cb.ring, main.windows.win_pop]:
					if is_instance_valid(p) and p.visible:
						p.hide()
				main.notifs.close()
				await main.dev.frames(3)
				var toast_rect: Rect2 = main.notifs.toasts.get_global_rect()
				if absf(toast_rect.end.y - (main.get_viewport_rect().size.y - main.windows.dock_height() - 8.0)) > 1.0:
					bad.append(tag + " retour")
					print("toasttest %s : notifications pas revenues au-dessus de la barre (%s)" % [tag, toast_rect])
	# short messages: closed by their cross, a right click, a left click; the same text twice keeps one card
	main.settings.scale = 1.0   # canvas = window: the pushed clicks land where the cards are
	main.prefs.apply()
	w.size = Vector2i(1600, 900)
	await main.dev.frames(5)
	var cards := func() -> Array: return main.snackbar._box.get_children().filter(func(c: Variant) -> bool: return not c.is_queued_for_deletion())
	main.snackbar.dismiss()
	await main.dev.frames(2)
	var ways := {"croix": func(c: Variant) -> Variant: return [c.get_child(0).get_child(2), MOUSE_BUTTON_LEFT], "clic droit": func(c: Variant) -> Variant: return [c, MOUSE_BUTTON_RIGHT], "clic": func(c: Variant) -> Variant: return [c, MOUSE_BUTTON_LEFT]}
	for way: Variant in ways:
		main.snack("Lien copié.", "copy")
		main.snack("Lien copié.", "copy")
		await main.get_tree().create_timer(0.3).timeout
		var live: Array = cards.call()
		if live.size() != 1:
			bad.append("doublon %d cartes" % live.size())
		var tr: Rect2 = main.notifs.toasts.get_global_rect()
		var sr: Rect2 = main.snackbar.rect()
		if main.notifs.toasts.get_child_count() > 0 and (absf(sr.end.x - tr.end.x) > 1.0 or sr.end.y > tr.position.y):
			bad.append("message pas au-dessus des notifications (%s / %s)" % [sr, tr])
		var target: Array = ways[way].call(live[0])
		await _click(target[0], target[1])
		await main.get_tree().create_timer(0.4).timeout
		print("toasttest fermer par %s : %s" % [way, "ok" if cards.call().is_empty() else "ÉCHEC"])
		if not cards.call().is_empty():
			bad.append("fermer par " + way)
	# rule words in a notification: a click on one opens the rule and keeps the card, a right click dismisses it
	main.windows.close_center()
	for t in main.notifs.toasts.get_children():
		t.free()
	main.game.popup("Bataille à Exemple", "Le Stratège gagne la bataille (+2 Prestige). Une compagnie désorganisée recule.", "battle", -1)
	main.notifs.show_popups()
	await main.get_tree().create_timer(0.5).timeout
	var card: PanelContainer = main.notifs.toasts.get_child(main.notifs.toasts.get_child_count() - 1)
	var rt: RichTextLabel = card.get_child(0).get_child(0)
	var r := rt.get_global_rect()
	main.get_viewport().get_texture().get_image().save_png(dir + "/shot_toasts_rules.png")
	# a loose copy of the text (no card around it) tells where a link sits
	var probe: RichTextLabel = rt.duplicate()
	probe.mouse_filter = Control.MOUSE_FILTER_PASS
	main.overlay_root.add_child(probe)
	probe.position = Vector2(40, 40)
	probe.size = rt.size
	await main.dev.frames(3)
	var hit := [false]
	probe.meta_clicked.connect(func(_m: Variant) -> void: hit[0] = true)
	var spot := Vector2.INF
	var y := 4.0
	while y < probe.size.y and spot == Vector2.INF:
		var x := 2.0
		while x < probe.size.x and spot == Vector2.INF:
			for pressed: Variant in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = pressed
				ev.button_mask = 1 if pressed else 0
				ev.position = probe.get_global_rect().position + Vector2(x, y)
				ev.global_position = ev.position
				main.get_viewport().push_input(ev)
			if hit[0]:
				spot = r.position + Vector2(x, y)
			x += 8.0
		y += 8.0
	probe.queue_free()
	var linked := rt.text.contains("[url=regle:")
	print("toasttest mots de règle : %s" % ("ok" if linked and spot != Vector2.INF else "ÉCHEC (liens %s, survol %s)" % [linked, spot]))
	if not linked or spot == Vector2.INF:
		bad.append("mots de règle")
	else:
		await _click(rt, MOUSE_BUTTON_LEFT, spot)
		await main.dev.frames(3)
		var kept := is_instance_valid(card) and not card.is_queued_for_deletion()
		print("toasttest clic sur un mot : règle %s, carte %s" % ["ouverte" if main.windows.open_key == "rules" else "FERMÉE", "gardée" if kept else "FERMÉE"])
		if main.windows.open_key != "rules" or not kept:
			bad.append("clic sur un mot de règle")
		main.windows.close_center()
		await _click(card, MOUSE_BUTTON_RIGHT)
		await main.get_tree().create_timer(0.4).timeout
		var gone := not is_instance_valid(card) or card.is_queued_for_deletion()
		print("toasttest clic droit sur la carte : %s" % ("ok" if gone else "ÉCHEC"))
		if not gone:
			bad.append("clic droit carte")
	# a centre window open (keybinds, settings…): its messages stay outside it
	main.windows.set_panel("settings", true)
	await main.dev.frames(3)
	main.snack("Rapport prêt : rapport_20261212.zip", "ok")
	await main.get_tree().create_timer(0.4).timeout
	var win: Rect2 = main.windows.center_windows.settings.get_global_rect()
	var in_win: bool = main.snackbar.rect().intersects(win.grow(-1))
	print("toasttest fenêtre Réglages : %s" % ("ÉCHEC message sur la fenêtre (%s / %s)" % [main.snackbar.rect(), win] if in_win else "ok"))
	if in_win:
		bad.append("message sur la fenêtre")
	main.get_viewport().get_texture().get_image().save_png(dir + "/shot_toasts_window.png")
	main.windows.set_panel("settings", false)
	main.setup.build()   # outside a game: bottom right
	await main.dev.frames(3)
	main.snack("Lien d'invitation copié : envoyez-le aux autres joueurs.", "copy")
	await main.get_tree().create_timer(0.4).timeout
	main.get_viewport().get_texture().get_image().save_png(dir + "/shot_toasts_setup.png")
	print("toasttest : %s" % ("ok" if bad.is_empty() else "ÉCHEC " + ", ".join(bad)))
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## Rule links focus their passage: every rule term (stat, unit, term of the aid) opens the rules
## on a highlighted line that cites it, in the term's section. Exit 1 on a failure.
func focustest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	await main.dev.frames(4)
	var keys: Array = RuleHints.HINTS.keys() + GameData.UNITS.keys() + main.hints.term_index().keys()
	var bad := []
	var n := 0
	for key: Variant in keys:
		var sec: String = main.hints.tip_section(key)
		if sec == "":
			continue
		n += 1
		main.rules_win.open(sec, main.hints.tip_name(key))
		await main.dev.frames(1)
		var want: String = main.hints.tip_name(key).to_lower()
		var got: String = main.rules_win.focus_line.to_lower()
		var words: Array = Array(want.replace("'", " ").replace("(", " ").replace(")", " ").split(" ", false)).filter(func(w: Variant) -> bool: return w.length() >= 4)
		var ok := got != "" and (got.contains(want) or words.any(func(w: Variant) -> bool: return got.contains(w)) or got.contains(RulesWindow.FOCUS_LINES.get(main.hints.tip_name(key), "~none~")))
		if not ok:
			bad.append(key)
			print("focustest : « %s » (section %s) : passage « %s »" % [key, sec, got.left(70)])
	print("focustest : %d termes, %d sans passage ciblé" % [n, bad.size()])
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## Dotted means clickable: in several game states, every [hint] span of a rich text sits in a link
## that a real click reaches, and every control that draws dots opens a rule when clicked.
## Needs a window; exit 1 on a failure.
func dottest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	await main.dev.frames(4)
	var dir := OS.get_user_data_dir()
	var bad := []
	var seen := {}
	var hid: int = main.game.heroes.filter(func(h: Dictionary) -> bool: return main.game.ctrl(h.fac) == main.acting_house)[0].id
	var enemy: int = -1
	for p: Dictionary in main.game.provinces:
		if p.owner != main.acting_house and p.owner != "":
			enemy = p.id
			break
	main.game.hero(hid)["items"] = ["potion"]
	for au: Variant in main.game.attached_to(hid):
		au.erase("hero")
	var states := {
		"capitale": func() -> void: main.select_province(main.my_capital(), false),
		"héros": func() -> void: main.show_hero(hid),
		"province ennemie": func() -> void: main.select_province(enemy, false),
		"cloche": func() -> void:
			main.game.popup("Bataille à Exemple", "Le Stratège gagne la bataille (+2 Prestige). Une compagnie désorganisée recule.", "battle", -1)
			main.notifs.show_popups()
			main.notifs.fill(),
		"règles": func() -> void: main.rules_win.open("Héros"),
		"partie": func() -> void: main.windows.set_panel("info", true),
		"influence": func() -> void: main.windows.set_panel("inf", true),
	}
	for st: Variant in states:
		main.notifs.close()
		main.windows.close_center()
		await states[st].call()
		await main.get_tree().create_timer(0.5).timeout
		main.get_viewport().get_texture().get_image().save_png(dir + "/shot_dots_%s.png" % st.replace(" ", "_").replace("é", "e"))
		for node in main.get_tree().root.find_children("*", "Label", true, false):
			if not is_instance_valid(node):
				continue
			var lb: Label = node
			if lb.is_visible_in_tree() and lb.autowrap_mode != TextServer.AUTOWRAP_OFF and lb.text.length() >= 4 and lb.size.x < 40.0:
				bad.append("%s : texte écrasé en lettres verticales « %s »" % [st, lb.text.substr(0, 40)])
				print("dottest %s : ÉCHEC texte écrasé (%d px) « %s »" % [st, int(lb.size.x), lb.text.substr(0, 40)])
		var n_links := 0
		for node in main.get_tree().root.find_children("*", "RichTextLabel", true, false):
			if not is_instance_valid(node):
				continue
			var rt: RichTextLabel = node
			if rt.is_visible_in_tree() and rt.meta_underlined and rt.text.contains("[url=tip:"):
				bad.append("%s : texte sans clic souligné dans « %s »" % [st, rt.get_parsed_text().substr(0, 50)])
				print("dottest %s : ÉCHEC souligné sans clic dans « %s »" % [st, rt.get_parsed_text().substr(0, 50)])
			if not rt.is_visible_in_tree() or not rt.text.contains("[hint"):
				continue
			# a [hint] outside a [url] is dotted text that does nothing
			var out := rt.text
			var strip := RegEx.create_from_string("\\[url=[^\\]]*\\]\\[hint=\"[^\"]*\"\\].*?\\[/hint\\]\\[/url\\]")
			out = strip.sub(out, "", true)
			if out.contains("[hint"):
				bad.append("%s : [hint] sans lien dans « %s »" % [st, rt.get_parsed_text().substr(0, 50)])
				print("dottest %s : ÉCHEC hint sans lien : %s" % [st, rt.text.substr(0, 160).replace("\n", " | ")])
				continue
			# each link must answer a real click somewhere on its label
			var wanted := {}
			var urls := RegEx.create_from_string("\\[url=([^\\]]*)\\]").search_all(rt.text)
			for m in urls:
				wanted[m.get_string(1)] = false
			var probe: RichTextLabel = rt.duplicate()
			probe.mouse_filter = Control.MOUSE_FILTER_PASS
			main.overlay_root.add_child(probe)
			probe.position = Vector2(640, 420)   # over the map, away from the controls the test clicks
			probe.size = rt.size
			await main.dev.frames(2)
			if not is_instance_valid(rt):
				probe.queue_free()
				continue
			probe.meta_clicked.connect(func(m: Variant) -> void: wanted[str(m)] = true)
			var y := 2.0
			while y < probe.size.y:
				var x := 2.0
				while x < probe.size.x:
					for pressed: Variant in [true, false]:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = pressed
						ev.button_mask = 1 if pressed else 0
						ev.position = probe.get_global_rect().position + Vector2(x, y)
						ev.global_position = ev.position
						main.get_viewport().push_input(ev)
					x += 3.0
				y += 4.0
			probe.queue_free()
			await main.dev.frames(1)
			for u: Variant in wanted:
				n_links += 1
				if not wanted[u]:
					bad.append("%s : lien %s sans clic possible dans « %s »" % [st, u, rt.get_parsed_text().substr(0, 50)])
					print("dottest %s : ÉCHEC lien %s inatteignable dans « %s »" % [st, u, rt.get_parsed_text().substr(0, 60)])
		# controls that draw dots: a click on each label opens a rule
		var n_ctl := 0
		for node in main.get_tree().root.find_children("*", "Control", true, false):
			if not is_instance_valid(node) or not node.has_meta("dotted") or not node.is_visible_in_tree():
				continue
			var labels: Array = [node] if node is Label else node.find_children("*", "Label", true, false)
			for l: Variant in labels:
				if not is_instance_valid(l) or l.text == "" or not l.is_visible_in_tree() or l.mouse_filter == Control.MOUSE_FILTER_STOP:
					continue
				var mv := InputEventMouseMotion.new()
				mv.position = l.get_global_rect().get_center()
				mv.global_position = mv.position
				main.get_viewport().push_input(mv)
				var hov := main.get_viewport().gui_get_hovered_control()
				if hov == null or not (hov == l or l.is_ancestor_of(hov) or hov.is_ancestor_of(l)):
					print("dottest %s : « %s » masqué par %s, non cliquable ici" % [st, l.text, hov])
					continue
				n_ctl += 1
				await _click(l)
				if main.windows.open_key != "rules":
					bad.append("%s : « %s » pointillé, clic sans effet" % [st, l.text])
					print("dottest %s : ÉCHEC « %s » pointillé, clic sans effet" % [st, l.text])
				main.windows.close_center()
		print("dottest %s : %d liens, %d contrôles pointillés" % [st, n_links, n_ctl])
	print("dottest : %s" % ("ok" if bad.is_empty() else "%d échec(s)" % bad.size()))
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## March arrows (godot -- --routetest, window): every march of 1 and 2 provinces, its line stays on
## the land of its own provinces off the mountains (provinces.png, relief.png), never crosses
## itself nor turns back; shot_routes*.png. Exit 1 on a failure.
func routetest() -> void:
	main.windows.layout_io = false
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	await main.dev.frames(3)
	var g: Game = main.game
	var m: MapView = main.map
	m.route([0, g.provinces[0].adj[0]])
	var w := int(MapData.SIZE.x) / MapView.GRID
	var paths := []
	for p: Dictionary in g.provinces:
		for n: Variant in p.adj:
			if n > p.id:
				paths.append([p.id, n])
			for n2: Variant in g.provinces[n].adj:
				if n2 > p.id and n2 != p.id and not p.adj.has(n2):
					paths.append([p.id, n, n2])
	var bad := []
	var shown := []
	var t0 := Time.get_ticks_msec()
	for path: Variant in paths:
		m.route(path)
	print("routetest : %d tracés en %d ms" % [paths.size(), Time.get_ticks_msec() - t0])
	for path: Variant in paths:
		var ok := {}
		for q: Variant in path:
			ok[MapData.PROV[g.provinces[q].name].idx] = true
		var line: PackedVector2Array = m.route(path).line
		var off := 0
		for i in line.size() - 1:
			var seg := line[i + 1] - line[i]
			for k in int(seg.length() / 2.0) + 1:
				var pt := line[i] + seg * minf(1.0, k * 2.0 / maxf(seg.length(), 0.01))
				var deep := pt.distance_to(line[0]) > 6.0 and pt.distance_to(line[line.size() - 1]) > 6.0
				for d: Variant in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:   # more than a pixel into a wrong cell
					var c := int(pt.y + d.y) / MapView.GRID * w + int(pt.x + d.x) / MapView.GRID
					deep = deep and (not ok.has(m._cells[c]) or m._relief[c])
				if deep:
					off += 1
		var cross := 0
		for i in line.size() - 1:
			for j in range(i + 2, line.size() - 1):
				if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[j], line[j + 1]) != null:
					cross += 1
		var back := 0
		for i in range(1, line.size() - 1):
			if (line[i] - line[i - 1]).normalized().dot((line[i + 1] - line[i]).normalized()) < -0.2:
				var r: Dictionary = m.route(path)
				var turns: Array = r.stops + path.slice(1, -1).map(func(q: Variant) -> Variant: return g.provinces[q].pos)
				if not turns.any(func(st: Variant) -> bool: return st.distance_to(line[i]) < 24.0):   # turning inside a province crossed is fine
					back += 1
		if m.get("climbs") != null and m.climbs.has(str(path)):
			print("route col : %s (aucun passage hors montagne, %d pts sur la montagne)" % [" > ".join(path.map(func(q: Variant) -> Variant: return g.provinces[q].name)), off])
			off = 0
		if off or cross or back:
			bad.append("%s : %d pts hors terre/montagne, %d croisements, %d demi-tours" % [" > ".join(path.map(func(q: Variant) -> Variant: return g.provinces[q].name)), off, cross, back])
	for b: Variant in bad:
		print("route ÉCHEC ", b)
	print("routetest : %d marches, %d en échec" % [paths.size(), bad.size()])
	main.orders.cancel_mode()
	var by := {}
	for p: Dictionary in g.provinces:
		by[p.name] = p.id
	for names: Variant in ["Barante Haguerue", "Kaldwyn Barante Mansle", "Veauce Rambures Barante", "Bruc Capèle", "Beliet Capèle", "Monrollet Kaldwyn Veauce",
			"Aulps Argis Layre", "Montbrun Aulps", "Attres-bois Montalivet Pombarat", "Bassane Attres-bois Montalivet", "Coutras Castelblanc",
			"Pombarat Montalivet Bricogne", "Clive Beliet Langon", "Kaldwyn Veauce Demetras", "Bandiat Vertcastel Hilaire", "Caunelat Mansle Beliet"]:
		shown.append(Array(names.split(" ")).map(func(nm: Variant) -> Variant: return by[nm]))
	var draw_shown := func() -> void:
		for path: Variant in shown:
			var r := m.route(path)
			m._draw_arrow(r.line, r.stops)
	m.marks.draw.connect(draw_shown)
	var dir := OS.get_user_data_dir()
	for view: Variant in [[Vector2(1000, 707), 1.0, "shot_routes.png"], [Vector2(560, 380), 2.6, "shot_routes_barante.png"], [Vector2(620, 1180), 2.2, "shot_routes_south.png"], [Vector2(1500, 800), 1.8, "shot_routes_east.png"]]:
		m._stop_tween()
		m.zoom = view[1]
		m.center = view[0]
		m.relayout()
		m.marks.queue_redraw()
		await main.dev.frames(4)
		main.get_viewport().get_texture().get_image().save_png(dir + "/" + view[2])
	m.marks.draw.disconnect(draw_shown)
	await _barante_check(dir, bad)
	main.get_tree().quit(1 if bad else 0)


## From Barante (walled by mountains): a company reaches only through its 4 neighbours, a hero too;
## enemy troops in Mansle stop a company there, not a hero. shot_barante_*.png.
func _barante_check(dir: String, bad: Array) -> void:
	var g: Game = main.game
	var m: MapView = main.map
	var by := {}
	for p: Dictionary in g.provinces:
		by[p.name] = p.id
	var nm := func(ps: Variant) -> Variant: return ", ".join(Array(ps).map(func(q: Variant) -> Variant: return g.provinces[q].name))
	var me: String = main.acting_house
	var foe: String = g.players.keys().filter(func(k: Variant) -> bool: return k != me)[0]
	var bar: int = by["Barante"]
	print("Barante voisins : ", nm.call(g.provinces[bar].adj))
	g.units = g.units.filter(func(x: Dictionary) -> bool: return not [bar, by["Mansle"], by["Kaldwyn"], by["Haguerue"], by["Rambures"], by["Beliet"], by["Monrollet"]].has(x.prov))
	var u: Dictionary = g._spawn(GameData.UNITS.keys()[0], me, bar)
	g.players[me].acts = maxi(g.players[me].acts, 1)
	var h: Dictionary = g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == me)[0]
	h.prov = bar
	m._stop_tween()
	m.zoom = 2.0
	m.center = g.provinces[bar].pos + Vector2(-40, -20)
	m.relayout()
	var cases := [["compagnie", "Beliet"], ["compagnie", "Monrollet"], ["compagnie", "Calande"], ["héros", "Capèle"], ["héros", "Bruc"], ["compagnie Mansle tenue", "Beliet"], ["héros Mansle tenue", "Beliet"]]
	for cs: Variant in cases:
		var held: bool = cs[0].ends_with("tenue")
		if held and g.units_in(by["Mansle"]).is_empty():
			g._spawn(GameData.UNITS.keys()[0], foe, by["Mansle"])
		main.orders.cancel_mode()
		if cs[0].begins_with("compagnie"):
			main.select_province(bar, false)
			main.sel_units.clear()
			main.sel_units[u.id] = true
			main.orders.begin_move()
		else:
			main.mode = "hero_move"
			main.mode_hero = h.id
			main.refresh()
		var t: int = by[cs[1]]
		m._compute_paths()
		m.hover = t
		m.queue_redraw()
		m.marks.queue_redraw()
		await main.dev.frames(3)
		var path: Array = m._path_to(bar, t)
		var ok: bool = m.reach.has(t) == (not held or cs[0].begins_with("héros"))
		if path.size() >= 2 and not g.provinces[bar].adj.has(path[1]):
			ok = false
		print("Barante > %s (%s) : atteignable %s, chemin %s, portée %s%s" % [cs[1], cs[0], m.reach.has(t), nm.call(path), nm.call(m.reach.keys()), "" if ok else "  ÉCHEC"])
		if not ok:
			bad.append("Barante > " + cs[1])
		main.get_viewport().get_texture().get_image().save_png(dir + "/shot_barante_%s_%s.png" % [cs[0].replace(" ", "_"), cs[1]])
	main.orders.cancel_mode()


## Real mouse clicks on the bottom bar (godot -- --clicktest): each pop-up, toggle and
## menu opened, closed and reopened by clicks pushed into the viewport; exit 1 on a failure.
func clicktest() -> void:
	main.windows.layout_io = false
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	main.setup.pick_house = "ceste"
	print("clicktest : début")
	await main.start_game()
	print("clicktest : partie lancée")
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	await main.dev.frames(4)
	var bad := []
	var check := func(name: String, ok: bool, detail := "") -> void:
		print("clic %s : %s%s" % [name, "ok" if ok else "ÉCHEC", (" (%s)" % detail) if detail != "" else ""])
		if not ok:
			bad.append(name)
	var cb: CommandBar = main.command_bar
	var ring_open := func() -> bool: return is_instance_valid(cb.ring) and cb.ring.visible
	var bar_top: float = main.windows.dock_pc.get_global_rect().position.y
	# hero ring: open, close by the hub, reopen, then a medallion opens its Fiche
	await _click(cb.hub)
	check.call("roue ouverte", ring_open.call())
	if ring_open.call():
		var rr := Rect2(cb.ring.position, cb.ring.size)
		check.call("roue posée sur la barre", absf(rr.end.y - bar_top) <= 1.0, "bas %d, barre %d" % [rr.end.y, bar_top])
	await _click(cb.hub)
	check.call("roue refermée par le moyeu", not ring_open.call())
	await _click(cb.hub)
	check.call("roue rouverte", ring_open.call())
	await _click(cb.hub, MOUSE_BUTTON_RIGHT, cb.hub.get_global_rect().get_center() + Vector2(0, -90))
	check.call("roue fermée au clic droit", not ring_open.call())
	await _click(cb.hub)
	var medals: Array = cb.ring.get_child(0).get_children().filter(func(c: Variant) -> bool: return c is Button) if ring_open.call() else []
	if not medals.is_empty():
		await _click(medals[-1])
		check.call("médaillon ouvre la fiche", main.sel_card.kind == "hero" and not ring_open.call(), "%s" % main.sel_card.kind)
	# windows list: open, a toggle in it, close, reopen
	var win_open := func() -> bool: return main.windows.win_pop.visible
	await _click(main.windows.win_btn)
	check.call("Fenêtres ouvert", win_open.call())
	if win_open.call():
		check.call("Fenêtres posé sur la barre", absf(main.windows.win_pop.position.y + main.windows.win_pop.size.y - bar_top) <= 1.0, "bas %d, barre %d" % [main.windows.win_pop.position.y + main.windows.win_pop.size.y, bar_top])
	await _click(main.windows.win_btn)
	check.call("Fenêtres refermé par son bouton", not win_open.call())
	await _click(main.windows.win_btn)
	check.call("Fenêtres rouvert", win_open.call())
	var jb: Button = main.windows.dock_btns["journal"]
	var j0: bool = main.journal_panel.panel.visible
	await _click(jb)
	check.call("Journal basculé", main.journal_panel.panel.visible != j0 and not win_open.call(), "visible %s → %s, liste ouverte %s" % [j0, main.journal_panel.panel.visible, win_open.call()])
	await _click(main.windows.win_btn)
	await _click(jb)
	check.call("Journal rebasculé", main.journal_panel.panel.visible == j0)
	# a folded column: Journal in the list unfolds it (it stays open)
	main.panel_layout.folded = {"left": true}
	main.panel_layout.apply()
	await main.dev.frames(2)
	await _click(main.windows.win_btn)
	await _click(jb)
	check.call("Journal déplie sa colonne", main.journal_panel.panel.visible and not main.panel_layout.folded.get("left", false), "visible %s, replié %s" % [main.journal_panel.panel.visible, main.panel_layout.folded])
	# edge tab of a folded column, then the panel's ‹
	main.panel_layout.folded = {"left": true}
	main.panel_layout.apply()
	await main.dev.frames(2)
	await _click(main.panel_layout._edge["left"])
	check.call("onglet de bord déplie", not main.panel_layout.folded.get("left", false))
	await _click(main.journal_panel.panel._fold)
	check.call("‹ replie la colonne", main.panel_layout.folded.get("left", false))
	await _click(main.panel_layout._edge["left"])
	# Actions (todo menu): a click on the word and on the pips each open it
	var todo_open := func() -> bool: return main.todo_menu.menu != null and is_instance_valid(main.todo_menu.menu)
	var acts: RichTextLabel = cb.acts
	for at: Variant in [Vector2(12, acts.size.y / 2.0), Vector2(acts.size.x - 30, acts.size.y / 2.0)]:
		await _click(acts, MOUSE_BUTTON_LEFT, acts.get_global_rect().position + at)
		check.call("Actions ouvre le menu (x=%d)" % at.x, todo_open.call())
		if todo_open.call():
			var card: Control = main.todo_menu.menu.get_child(0)
			check.call("menu Actions au-dessus de la barre", card.get_global_rect().end.y <= bar_top + 0.5, "bas %d, barre %d" % [card.get_global_rect().end.y, bar_top])
		await _click(acts, MOUSE_BUTTON_LEFT, acts.get_global_rect().position + at)
		check.call("Actions referme le menu (x=%d)" % at.x, not todo_open.call())
	# capital: Recruter opens its menu on the bar's line; a second click closes it
	main.select_province(main.my_capital(), false)
	await main.dev.frames(3)
	var rb: Array = cb.order_buttons().filter(func(c: Variant) -> Variant: return c is Button and c.text.begins_with("Recruter"))
	if rb.is_empty() or rb[0].disabled:
		print("clic recruter : pas de bouton actif, sauté")
	else:
		await _click(rb[0])
		var po := func() -> bool: return is_instance_valid(cb.popup) and cb.popup.visible
		check.call("Recruter ouvert", po.call())
		if po.call():
			check.call("Recruter posé sur la barre", absf(cb.popup.position.y + cb.popup.size.y - bar_top) <= 1.0, "bas %d, barre %d" % [cb.popup.position.y + cb.popup.size.y, bar_top])
		rb = cb.order_buttons().filter(func(c: Variant) -> Variant: return c is Button and c.text.begins_with("Recruter"))
		await _click(rb[0])
		check.call("Recruter refermé par son bouton", not po.call())
		await _click(rb[0])
		check.call("Recruter rouvert", po.call())
		await _click(rb[0], MOUSE_BUTTON_RIGHT, rb[0].get_global_rect().get_center() + Vector2(0, -120))
		check.call("Recruter fermé au clic droit", not po.call())
	# company chips: tick, untick
	var chips: Array = []
	for c in cb.sel_zone.get_children():
		if c is HBoxContainer:
			chips += c.get_children().filter(func(b: Variant) -> Variant: return b is Button and b.toggle_mode)
	if not chips.is_empty():
		main.sel_units.clear()
		main.refresh()
		await main.dev.frames(2)
		chips = []
		for c in cb.sel_zone.get_children():
			if c is HBoxContainer:
				chips += c.get_children().filter(func(b: Variant) -> Variant: return b is Button and b.toggle_mode)
		var n0: int = main.sel_units.size()
		await _click(chips[0])
		check.call("pastille cochée", main.sel_units.size() == n0 + 1, "%d → %d" % [n0, main.sel_units.size()])
		chips = []
		for c in cb.sel_zone.get_children():
			if c is HBoxContainer:
				chips += c.get_children().filter(func(b: Variant) -> Variant: return b is Button and b.toggle_mode)
		await _click(chips[0])
		check.call("pastille décochée", main.sel_units.size() == n0, "%d" % main.sel_units.size())
	# bell: open, close by the bell
	var bell: Button = main.windows.dock_btns["notifs"]
	await _click(bell)
	check.call("cloche ouverte", main.notifs.is_open())
	if main.notifs.is_open():
		var card: Control = main.notifs.list_menu.get_child(0)
		check.call("cloche au-dessus de la barre", card.get_global_rect().end.y <= bar_top + 0.5, "bas %d, barre %d" % [card.get_global_rect().end.y, bar_top])
	await _click(bell)
	check.call("cloche refermée", not main.notifs.is_open())
	await _click(bell)
	check.call("cloche rouverte", main.notifs.is_open())
	await _click(main.map, MOUSE_BUTTON_RIGHT)
	check.call("cloche fermée au clic droit", not main.notifs.is_open())
	# right click closes the topmost menu or window, on it or on the map
	for k: Variant in ["inf", "info", "stats", "rules", "settings"]:
		main.windows.set_panel(k, true)
		await main.dev.frames(3)
		await _click(main.windows.center_windows[k], MOUSE_BUTTON_RIGHT)
		check.call("fenêtre %s fermée au clic droit" % k, main.windows.open_key == "", main.windows.open_key)
	main.windows.set_panel("inf", true)
	await main.dev.frames(3)
	await _click(main.map, MOUSE_BUTTON_RIGHT)
	check.call("Influence fermée au clic droit sur la carte", main.windows.open_key == "", main.windows.open_key)
	main.shortcuts.open_menu()
	await main.dev.frames(3)
	await _click(main.map, MOUSE_BUTTON_RIGHT)
	check.call("menu fermé au clic droit", not main.menu.is_open())
	main.select_province(main.my_capital(), false)
	await main.dev.frames(3)
	await _click(main.map, MOUSE_BUTTON_RIGHT)
	check.call("clic droit carte sans fenêtre : désélection", main.sel_prov == -1, "%d" % main.sel_prov)
	# every dotted label of the top bar chips opens a rule when clicked
	main.windows.close_center()
	await main.dev.frames(3)
	for key: Variant in ["r", "pr", "cap"]:
		for l: Variant in main.top_bar.stat_vals[key]:
			if l.text == "" or not l.is_visible_in_tree():
				continue
			await _click(l)
			check.call("pastille %s « %s » ouvre la règle" % [key, l.text], main.windows.open_key == "rules", main.windows.open_key)
			main.windows.close_center()
			await main.dev.frames(3)
	# lobby: « Copier le lien » reaches its own button (a lambda capturing it before assignment crashed)
	main.net.leave()
	main.setup.build()
	await main.dev.frames(3)
	main.online.host()
	await main.dev.frames(6)
	var cps: Array[Node] = main.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return (n as Button).text == "  Copier le lien")
	check.call("salon : bouton « Copier le lien » trouvé", not cps.is_empty())
	if not cps.is_empty():
		var cpb: Button = cps[0]
		if cpb.is_visible_in_tree():
			await _click(cpb)
		else:
			cpb.pressed.emit()
			await main.dev.frames(2)
		check.call("salon : « Copier le lien » copie", is_instance_valid(cpb) and cpb.text == "  Lien copié ✓", cpb.text if is_instance_valid(cpb) else "libéré")
	main.net.leave()
	print("clicktest : %s" % ("ok" if bad.is_empty() else "%d échec(s) : %s" % [bad.size(), ", ".join(bad)]))
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## A real click (motion, press, release) at the centre of c, or at `at`.
func _click(c: Control, button := MOUSE_BUTTON_LEFT, at := Vector2.INF) -> void:
	var pos := c.get_global_rect().get_center() if at == Vector2.INF else at
	if at == Vector2.INF and c.get_window() != main.get_window():
		pos += Vector2(c.get_window().position)   # inside a pop-up: its own coordinates
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	main.get_viewport().push_input(mv)
	await main.dev.frames(1)
	for pressed: Variant in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.button_mask = (1 << (button - 1)) if pressed else 0
		ev.position = pos
		ev.global_position = pos
		main.get_viewport().push_input(ev)
		await main.dev.frames(2)
	await main.dev.frames(2)


## Outside your turn, by real keys and clicks (godot -- --turnlocktest): Entrée, N, A, B,
## Ctrl+Z, a click on the map and on windows left open play nothing; back on your turn they do.
func turnlocktest() -> void:
	main.windows.layout_io = false
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.turns.ai_fast = true
	main.setup.pick_house = "ceste"
	await main.start_game()
	if main.dice_table.is_open():
		main.dice_table.close(true)
	main.popup_dlg.hide()
	main.game.popups.clear()
	main.settings.first_steps = false
	await main.dev.frames(4)
	var bad := []
	var check := func(name: String, ok: bool, detail := "") -> void:
		print("tour verrouillé %s : %s%s" % [name, "ok" if ok else "ÉCHEC", (" (%s)" % detail) if detail != "" else ""])
		if not ok:
			bad.append(name)
	var g: Game = main.game
	var me: String = main.acting_house
	var fp := func() -> String: return var_to_str([g.cur, g.units, g.heroes, g.players, g.truces, g.provinces.map(func(p: Dictionary) -> String: return p.owner)])
	var other := ""
	for o: String in g.order:
		if o != me:
			other = o
			break
	main.exchange_win.open(other)
	main.exchange_win._give["r"] = 1
	main.refresh()
	await main.dev.frames(3)
	check.call("échange : fenêtre centrale", main.windows.open_key == "exch" and not main.exchange_win._send_btn.disabled, main.exchange_win._status.text)
	g.cur = g.order.find(other)
	main.refresh()
	await main.dev.frames(3)
	var before: String = fp.call()
	check.call("pas votre tour", not main.my_turn())
	check.call("échange laissé ouvert : Proposer grisé", main.exchange_win._send_btn.disabled)
	await _click(main.exchange_win._send_btn)
	check.call("échange laissé ouvert : rien joué", fp.call() == before)
	main.windows.close_center()
	for k: Variant in [KEY_ENTER, KEY_N, KEY_A, KEY_Z]:
		await _key(k, k == KEY_Z)
		main.windows.close_center()
	check.call("Entrée, N, A, Ctrl+Z : rien joué", fp.call() == before)
	main.windows.close_center()
	await main.dev.frames(2)
	await _key(KEY_B)
	check.call("B ouvre les Armées", main.windows.open_key == "armies", main.windows.open_key)
	var live := 0
	for b: Variant in main.armies_win.box.find_children("*", "Button", true, false):
		if b is Button and not b.disabled and b.text.to_lower().contains("détacher"):
			live += 1
	check.call("Armées : boutons grisés", live == 0, "%d actifs" % live)
	for b: Variant in main.armies_win.box.find_children("*", "Button", true, false):
		if b is Button and b.text.to_lower().contains("détacher") and b.is_visible_in_tree():
			await _click(b)
			break
	check.call("Armées : clic sans effet", fp.call() == before)
	main.windows.close_center()
	await main.dev.frames(2)
	var cap: int = main.my_capital()
	var at: Vector2 = main.map.to_screen(g.provinces[cap].pos) + main.map.global_position
	await _click(main.map, MOUSE_BUTTON_LEFT, at)
	check.call("clic carte : rien joué, aucun ordre", fp.call() == before and main.mode == "")
	g.cur = g.order.find(me)
	main.refresh()
	await main.dev.frames(3)
	await _key(KEY_B)
	var on := 0
	for b: Variant in main.armies_win.box.find_children("*", "Button", true, false):
		if b is Button and not b.disabled and b.text.to_lower().contains("détacher"):
			on += 1
	check.call("votre tour : Armées actives", on > 0, "%d actifs" % on)
	main.windows.close_center()
	await _key(KEY_ENTER)   # 1st: the list of what is left, 2nd: ends the turn
	await _key(KEY_ENTER)
	await main.dev.frames(4)
	check.call("votre tour : Entrée finit le tour", g.cur_pid() != me or g.turn > 1)
	print("turnlocktest : %s" % ("ok" if bad.is_empty() else "%d échec(s) : %s" % [bad.size(), ", ".join(bad)]))
	main.get_tree().quit(1 if not bad.is_empty() else 0)


## A real key press and release (keycode and physical key).
func _key(k: Key, ctrl := false) -> void:
	for pressed: Variant in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await main.dev.frames(2)
	await main.dev.frames(2)
