class_name DevUiTests
extends RefCounted
## Windowed tests of the interface (they need a window, xvfb in CI): real clicks and keys,
## the camera, notices, bubbles, animations. Each prints its failures and exits 1 if any.

## The main screen being driven.
var main: Main
var _bad: Array[String] = []   # what the running test found wrong


func _init(m: Main) -> void:
	main = m


## Prints one check of a test.
func _check(name: String, ok: bool, detail := "") -> void:
	print("%s : %s%s" % [name, "ok" if ok else "ÉCHEC", " (%s)" % detail if detail != "" else ""])
	if not ok:
		_bad.append(name)


## Prints the outcome and quits.
func _end(test: String) -> void:
	print("%s : %s" % [test, "ok" if _bad.is_empty() else "%d échec(s) : %s" % [_bad.size(), ", ".join(_bad)]])
	main.get_tree().quit(1 if not _bad.is_empty() else 0)


# --- Camera ----------------------------------------------------------------------------------

const FOLLOW_SEED := 8   # game of --followtest: its round has marches, conquests and quiet orders
const FOLLOW_SLACK := 1500   # ms: one frame lost at each wait of a round


## Other houses' pace (godot -- --followtest, needs a window): the same computer round (same state, same
## dice) once per « Vitesse des autres maisons » value. Checks: the round ends the same way at every pace;
## its length matches the glides and pauses of its visible orders, counted beforehand without display; the
## camera follows each of them and ends centred on it; « Instantané » is near instant and leaves the camera.
## shot_follow_<pace>_<n>.png. Exit 1 on a failure.
func followtest() -> void:
	main.setup.pick_house = "ceste"
	main.resume_data = _follow_save()
	await main.start_game()
	main.dev.hush()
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
				g.close_orders()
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
	var ended := Game.new()   # what the end of one's own turn changes is not an action of others
	ended.load_state(main.game.to_state().duplicate(true))
	ended.rng.seed = main.game.rng.seed
	ended.rng.state = main.game.rng.state
	ended.humans = main.game.humans.duplicate()
	ended.end_turn()
	var was := _follow_look(ended)
	print("followtest : la fin du tour change %s" % [_follow_spots(_follow_look(main.game), was).keys().map(func(p: int) -> String: return ended.provinces[p].name)])
	var spots := {}
	var due := 0
	var clock := 0.0   # ms of game time: a loaded machine draws fewer frames, --fixed-fps keeps their length
	main.feedback.followed = false
	main.turns.end_turn()
	while main.turns.ai_running:
		main.dev.hush()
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
				main.dev.grab().save_png(OS.get_user_data_dir() + "/shot_follow_%s_%d.png" % [pace, out.follows])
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
	var d := at.distance_to(main.hud.free_rect().get_center())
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


## Map edges (godot -- --edgetest): the outermost provinces (west, east, north, south), at zoom 1
## and 2.5, sheet of the place open or not, glide to the centre of the free area (within 8 px).
func edgetest() -> void:
	await main.dev.play()
	var m: MapView = main.map
	var ps: Array = main.game.provinces
	var ends := {"ouest": ps.reduce(func(a: Dictionary, q: Dictionary) -> Dictionary: return q if q.pos.x < a.pos.x else a),
		"est": ps.reduce(func(a: Dictionary, q: Dictionary) -> Dictionary: return q if q.pos.x > a.pos.x else a),
		"nord": ps.reduce(func(a: Dictionary, q: Dictionary) -> Dictionary: return q if q.pos.y < a.pos.y else a),
		"sud": ps.reduce(func(a: Dictionary, q: Dictionary) -> Dictionary: return q if q.pos.y > a.pos.y else a)}
	for open: bool in [false, true]:
		for side: String in ends:
			for z: float in [1.0, 2.5]:
				if open:
					main.select_province(ends[side].id, false)
				else:
					main.orders.cancel()
				await main.dev.frames(2)
				m.reset_view()
				m.zoom = z
				m.focus(ends[side].id)
				await main.dev.settle(m, 60)
				var at: Vector2 = m.board.get_global_transform() * ends[side].pos
				var d := at.distance_to(main.hud.free_rect().get_center())
				_check("edgetest %s (%s) zoom %s, fiche %s" % [side, ends[side].name, z, "ouverte" if open else "fermée"], d <= 8.0, "%d px du centre" % d)
				if open:
					main.dev.snap("shot_edge_%s_%s" % [side, z])
	_end("edgetest")


## The map holds still (godot -- --stilltest): opening or closing the sheet of a place, the
## recruiting hand, the news, a screen or the whole Hud leaves its canvas, centre, zoom and board unchanged.
func stilltest() -> void:
	await main.dev.play()
	var m: MapView = main.map
	var cap := main.my_capital()
	m.zoom = 1.7
	m.focus(cap)
	await main.dev.settle(m, 90)
	var ways := {
		"fiche du lieu": [func() -> void: main.select_province(cap, false), main.orders.cancel],
		"recrues": [func() -> void:
			main.select_province(cap, false)
			main.hud.open_recruit(), func() -> void:
			main.hud.hand.stop_recruiting()
			main.orders.cancel()],
		"nouvelles": [main.notifs.open, main.notifs.close],
		"influence": [main.windows.open.bind("inf"), main.windows.close],
		"livre": [main.windows.open.bind("rules"), main.windows.close],
		"carte seule": [main.hud.show_all.bind(false), main.hud.show_all.bind(true)],
	}
	for k: String in ways:
		var looks := [_view(m)]
		for step: Callable in ways[k]:
			step.call()
			await main.dev.frames(30)
			looks.append(_view(m))
		_check("stilltest " + k, looks[0] == looks[1] and looks[0] == looks[2], "" if looks[0] == looks[1] and looks[0] == looks[2] else "%s" % [looks])
	_end("stilltest")


func _view(m: MapView) -> Array:
	return [m.get_global_rect(), m.center, m.zoom, m.board.position]


# --- Animations, notices ---------------------------------------------------------------------

## Animations (godot -- --animtest): a screen fades in under its veil and leaves a fading copy,
## the hover tint of a province eases in and out; shot_anim_*.png.
func animtest() -> void:
	await main.dev.play()
	var stage := main.windows.stage
	var ghosts := func() -> int:
		return stage.get_children().filter(func(c: Node) -> bool: return c is TextureRect).size()
	main.windows.open("inf")
	await main.dev.wait_s(0.06)
	_check("animtest : l'écran apparaît en fondu", main.windows.current().root.modulate.a < 1.0)
	await main.dev.wait_s(0.5)
	_check("animtest : l'écran finit opaque", is_equal_approx(main.windows.current().root.modulate.a, 1.0))
	main.dev.snap("shot_anim_open")
	main.windows.close()
	_check("animtest : une copie s'efface à la fermeture", ghosts.call() > 0)
	await main.dev.frames(1)
	main.dev.snap("shot_anim_closing")
	await main.dev.wait_s(0.6)
	_check("animtest : la copie est retirée", ghosts.call() == 0)
	await _page_turns()
	var blinks := await dim_blinks()
	_check("animtest : la carte ne clignote pas autour d'un héros", blinks.is_empty(), str(blinks))
	main.orders.cancel()
	var id: int = main.my_capital()
	var m := main.map
	var tint := func() -> float: return m._hov_k.get(id, 0.0)
	m.hover = id
	m._fade_hover(0.05)
	_check("animtest : la teinte du survol monte", tint.call() > 0.0 and tint.call() < 1.0, str(tint.call()))
	m._fade_hover(0.2)
	_check("animtest : la teinte du survol est pleine", tint.call() >= 1.0)
	m.hover = -1
	m._fade_hover(0.05)
	_check("animtest : la teinte du survol descend", tint.call() > 0.0 and tint.call() < 1.0, str(tint.call()))
	m._fade_hover(0.3)
	_check("animtest : la teinte du survol est retirée", not m._hov_k.has(id))
	await _dice_throws()
	await _fight_throws()
	await _house_choice()
	_end("animtest")


## New game: the banner and the heroes chosen move to their final size and place, even when the
## page is filled again meanwhile (lobby), and are there at once without animations.
func _house_choice() -> void:
	var st := main.setup
	st.open("house")
	var banner := func(f: String) -> HouseBanner:
		return st.page().root.find_children("*", "HouseBanner", true, false).filter(func(b: HouseBanner) -> bool: return b.house == f and not b.is_queued_for_deletion())[0]
	var hero := func(k: String) -> HeroPick:
		return st.page().root.find_children("*", "HeroPick", true, false).filter(func(b: HeroPick) -> bool: return b.profile == k and not b.is_queued_for_deletion())[0]
	var one: String = GameData.PLAYERS[0]
	var two: String = GameData.PLAYERS[1]
	st.choose_house(one)
	var small: float = banner.call(one).breadth
	await main.dev.wait_s(0.7)
	var wide: float = banner.call(one).breadth
	_check("animtest : la bannière choisie grandit", small < wide and banner.call(one)._slack == 0.0, "%.0f, %.0f" % [small, wide])
	st.choose_house(two)
	st.choose_house(one)
	st.choose_house(two)
	await main.dev.wait_s(0.15)
	st.check()
	_check("animtest : la page remplie à nouveau ne la relance pas", banner.call(two).breadth > small)
	await main.dev.wait_s(0.7)
	_check("animtest : une seule bannière reste grande", is_equal_approx(banner.call(two).breadth, wide) and is_equal_approx(banner.call(one).breadth, small))
	st.toggle_hero("str")
	_check("animtest : le héros choisi s'avance", hero.call("str")._on < 1.0)
	await main.dev.wait_s(0.7)
	_check("animtest : le héros choisi est en place", hero.call("str")._on == 1.0 and hero.call("str")._hop < 0.01)
	KitButton.animate = false
	st.toggle_hero("str")
	st.choose_house(one)
	_check("animtest : sans animations, choix immédiat", hero.call("str")._on == 0.0 and is_equal_approx(banner.call(one).breadth, wide))
	KitButton.animate = true


## The map round a chosen hero never blinks: over another hero of the same place, orders and plain
## refreshes, the veil never dips and the tint of a province never jumps. Returns {what was done: what blinked}. Phone: --touchtest.
func dim_blinks() -> Dictionary:
	var g := main.game
	var map := main.map
	var mine := main.hud.bench.mine()
	var a: Dictionary = mine[0]
	var b: Dictionary = mine[1]
	b.prov = a.prov
	for u: Dictionary in g.attached_to(b.id):
		u.prov = b.prov
	main.show_hero(a.id)
	await main.dev.wait_s(1.5)   # the camera and the cards rest
	var steps := {
		"autre héros": func() -> void: main.show_hero(b.id),
		"premier héros": func() -> void: main.show_hero(a.id),
		"rafraîchir": main.refresh,
		"Voyager": func() -> void:
			main.mode_hero = a.id
			main.mode = "hero_move"
			main.refresh(),
		"annuler": main.orders.cancel_mode,
		"recruter": func() -> void: 
			for t: String in GameData.UNITS:
				if g.recruit_reason(main.acting_house, a.prov, t) == "":
					main.act("recruit", [a.prov, t])
					break
			main.refresh(),
		"place": func() -> void: main.select_province(a.prov, false),
		"retour au héros": func() -> void: main.show_hero(a.id),
	}
	var out := {}
	for k: String in steps:
		var lit: int = MapData.PROV[g.provinces[a.prov].name].idx
		for i: int in MapData.PROV.size():
			if map.reach.has(i):
				lit = MapData.PROV[g.provinces[i].name].idx
		var was := map.pal_img.get_pixel(lit, 2).a
		var veils: Array[float] = [main.hud.veil.strength]
		var jump := 0.0
		(steps[k] as Callable).call()
		for i in 30:
			await main.dev.frames(1)
			veils.append(main.hud.veil.strength)
			var now := map.pal_img.get_pixel(lit, 2).a
			jump = maxf(jump, absf(now - was) / maxf(1.0, main.get_process_delta_time() * 60.0))
			was = now
		var off := maxf(minf(veils[0], veils[-1]) - veils.min(), veils.max() - maxf(veils[0], veils[-1]))
		print("éclat %s : voile %.2f, teinte %.3f par image" % [k, off, jump])
		if off > 0.01:
			out[k] = "le voile s'écarte de %.2f" % off
		elif jump > 0.1:
			out[k] = "la teinte saute de %.2f" % jump
		await main.dev.wait_s(0.4)
	return out


## Another page of the book is there at once: no fade, no blink, nothing laid over it.
func _page_turns() -> void:
	var w := main.windows
	w.open("stats")
	await main.dev.wait_s(0.5)
	var parts: int = (w.current() as BookPage).book.get_child_count()
	for key: String in ["rules", "info", "settings"]:
		w.turn_to(key)
		var page := w.current() as BookPage
		var pale := w.is_open(key) and page.book.get_child_count() == parts
		for i in 6:
			page.root.queue_redraw()   # an idle window draws nothing
			await RenderingServer.frame_post_draw
			var img := main.dev.grab()
			var at := Vector2i(page.book.get_global_rect().position * main.get_viewport().get_final_transform().get_scale()) + Vector2i(24, 24)
			pale = pale and page.root.modulate.a == 1.0 and img.get_pixelv(at).get_luminance() > 0.5
			await main.dev.frames(1)
		_check("animtest : la page %s s'affiche d'un coup" % key, pale)
	w.close()
	await main.dev.wait_s(0.5)


## A battle and a duel show the dice the rules rolled, then the screen catches up; not between
## computer houses, nor over an open screen, nor without animations. shot_anim_fight_*.png.
func _fight_throws() -> void:
	var g := main.game
	var me := main.acting_house
	var foe: String = g.order.filter(func(f: String) -> bool: return f != me)[0]
	var third: String = g.order.filter(func(f: String) -> bool: return f != me and f != foe)[0]
	var p := main.my_capital()
	var f := main.fights
	g.popups.clear()
	main.refresh()
	f.test = true
	for u: Dictionary in g.units:
		if u.fac == foe:
			u.prov = p
			break
	g.players[me].acts = 3
	var told := main.notifs.entries.size()
	var acts: int = g.players[me].acts
	main.orders.do_attack(p, [], foe)
	_check("animtest : une bataille lance le dé", f.playing() and g.players[me].acts == acts - 1)
	if not f.playing():
		return
	var roll: Dictionary = g.logs.filter(func(l: Dictionary) -> bool: return l.has("roll"))[0].roll
	_check("animtest : c'est le dé de la règle", ("Dé : %d," % roll.dice[0]) in g.logs.filter(func(l: Dictionary) -> bool: return l.has("roll"))[0].d)
	_check("animtest : le résultat attend les dés", main.notifs.entries.size() == told)
	f.scene.set_process(false)
	for i in 6:
		for k in 30:
			if f.scene._held < 0.0:
				f.scene._process(1.0 / 60.0)
		await main.dev.frames(2)
		main.dev.snap("shot_anim_fight_%d" % i)
	var th: DieThrow = f.scene._dice[0].throw
	_check("animtest : le dé montre sa valeur", th.done() and (th.turn * th.form.normals[roll.dice[0] - 1]).z > 0.999)
	f.scene.set_process(true)
	f.scene._age = 1.0
	_press_key(KEY_ESCAPE)
	await main.dev.frames(2)
	_check("animtest : une touche passe les dés, le résultat arrive", not f.playing() and main.notifs.entries.size() > told and not main.windows.is_open())
	var tell := func(a: String, b: String) -> void:
		g.log_msg("essai", a, p, "duel", "", {"dice": [5, 2], "a": a, "b": b, "na": "Aldric", "nb": "Bérénice", "fa": 3, "fb": 2, "out": "Écart 4 : Aldric l'emporte, Bérénice perd 1 PV.", "win": 1})
		main.refresh()
	tell.call(foe, third)
	_check("animtest : rien entre deux maisons de l'ordinateur", not f.playing())
	main.settings.anim = false
	tell.call(me, foe)
	_check("animtest : rien sans les animations", not f.playing())
	main.settings.anim = true
	main.windows.open("rules")
	tell.call(me, foe)
	_check("animtest : rien par-dessus un écran", not f.playing())
	main.windows.close()
	tell.call(foe, me)
	_check("animtest : un duel subi lance les dés", f.playing() and f.scene._dice.size() == 2)
	await main.dev.wait_s(0.5)
	main.dev.snap("shot_anim_duel_0")
	await main.dev.wait_s(1.6)
	main.dev.snap("shot_anim_duel_1")
	await main.dev.wait_s(2.5)
	_check("animtest : la scène se ferme seule", not f.playing())
	f.test = false


func _press_key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)


## Thrown dice stop flat on the face they were given, at their place, after hitting the table
## at least three times; a pair never takes the same path. shot_anim_dice_*.png: one throw.
func _dice_throws() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var forms: Array[DieForm] = [DieCube.new(), DieTen.new()]
	var wrong := 0
	var few := 0
	var longest := 0.0
	for n in 1200:
		var form: DieForm = forms[n % 2]
		var sides := form.normals.size()
		var th := DieThrow.make(form, n % sides + 1, 74.0, Vector2(20, 380), rng.randf_range(-1.0, 1.0), 0.0, rng, Basis.IDENTITY)
		var knocks := 0
		var t := 0.0
		while not th.done() and t < 5.0:
			knocks += int(th.step(1.0 / 60.0) == "knock")
			t += 1.0 / 60.0
		longest = maxf(longest, t)
		few += int(knocks < 3)
		if (th.turn * form.normals[n % sides]).z < 0.999 or th.pos != Vector2.ZERO or absf(th.height - form.rest * 74.0) > 0.1:
			wrong += 1
	_check("animtest : 1200 dés s'arrêtent à plat sur leur face", wrong == 0, str(wrong))
	_check("animtest : chaque dé rebondit", few == 0, str(few))
	_check("animtest : un lancer dure moins de 2,5 s", longest < 2.5, "%.2f s" % longest)
	var rolls := {}
	var faces := {}
	for p: String in GameData.PLAYERS:
		faces[p] = [[5, 6], [3, 4], [1, 2], [4, 4], [6, 1]][faces.size()]
		rolls[p] = Game._score(faces[p])
	var src := {"rounds": [{"group": GameData.PLAYERS, "rolls": rolls, "dice": faces}], "wait": true, "order": []}
	var table := main.dice_table
	table._rng.seed = 5
	table.open(GameData.PLAYERS, func() -> Dictionary: return src, "", false, main.game.fname)
	await main.dev.frames(2)
	var first: Die = table._dice[GameData.PLAYERS[0]]
	_check("animtest : les deux dés partent chacun sur leur chemin", first._throws.size() == 2 and first._throws[0]._legs != first._throws[1]._legs)
	for d: Die in table._dice.values():
		d.set_process(false)
	for i in 20:
		for d: Die in table._dice.values():
			for k in 9:
				d._process(1.0 / 60.0)
		await main.dev.frames(2)
		main.dev.snap("shot_anim_dice_%02d" % i)
	_check("animtest : tous les dés sont posés", table._left == 0, str(table._left))
	table.skip()
	await main.dev.frames(2)
	table.close(false)


## Notices and short messages (godot -- --toasttest): clear of the seal, the cards, the sheet
## of the place and each other at 3 sizes × 2 text sizes; hidden under a screen; closed by
## their cross, a click or a right click; a rule word opens the rule and keeps the notice.
func toasttest() -> void:
	await main.dev.play()
	main.settings.cmd_follow = "fade"   # cards kept inside the window, so clear of the notices; « stuck » lets them lie under
	var w := main.get_window()
	for f: float in [1.0, 1.5]:
		main.settings.scale = f
		main.prefs.apply()
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
			w.size = size
			await main.dev.frames(5)
			main.select_province(main.my_capital(), false)
			for i in 3:
				main.game.popup("Recrutement %d" % i, "Une compagnie arrive au prochain tour à votre capitale.", "info", main.my_capital())
			main.notifs.show_popups()
			main.snack("Message d'essai : il reste au-dessus des cartes, sans rien couvrir d'autre.", "info")
			await main.dev.wait_s(0.4)
			var hit: Array[String] = []
			var notes := {"avis": main.notifs.toasts.get_global_rect(), "message": main.snackbar.rect()}
			var taken := {"sceau": main.hud.corner.get_global_rect(), "fiche": main.hud.sheet.get_global_rect(), "héros": main.hud.bench.get_global_rect(), "bannières": Rect2(main.hud.banners.global_position, main.hud.banners.size)}
			for c in main.hud.hand.cards:
				taken["carte %d" % c.get_index()] = c.get_global_rect()
			for n: String in notes:
				for t: String in taken:
					if (notes[n] as Rect2).grow(-1).intersects(taken[t]):
						hit.append("%s sur %s" % [n, t])
				if not main.get_viewport_rect().encloses(notes[n]):
					hit.append(n + " hors de l'écran")
			if (notes["avis"] as Rect2).grow(-1).intersects(notes["message"]):
				hit.append("message sur les avis")
			_check("toasttest %s ×%s" % [size, f], hit.is_empty(), ", ".join(hit))
			main.dev.snap("shot_toasts_%dx%d_%d" % [size.x, size.y, int(f * 100)])
			main.dev.hush()
			main.snackbar.dismiss()
			await main.dev.frames(3)
	main.settings.scale = 1.0   # canvas = window: the pushed clicks land where the cards are
	main.prefs.apply()
	w.size = Vector2i(1600, 900)
	await main.dev.frames(5)
	await _toasts_close()
	await _toast_rule_word()
	main.windows.open("settings")
	await main.dev.frames(3)
	_check("toasttest : pas d'avis sur un écran", not main.notifs.toasts.is_visible_in_tree())
	main.windows.close()
	main.leave_game("again")   # outside a game
	await main.dev.frames(3)
	main.snack("Lien d'invitation copié : envoyez-le aux autres joueurs.", "copy")
	await main.dev.wait_s(0.4)
	_check("toasttest : message hors partie, à l'écran", main.get_viewport_rect().encloses(main.snackbar.rect()) and main.snackbar.rect().has_area())
	_end("toasttest")


func _toasts_close() -> void:
	for way: Array in [["clic", MOUSE_BUTTON_LEFT], ["clic droit", MOUSE_BUTTON_RIGHT]]:
		main.snack("Lien copié.", "copy")
		main.snack("Lien copié.", "copy")
		await main.dev.wait_s(0.3)
		_check("toasttest : même message, une seule carte", main.snackbar._live().size() == 1)
		await _click(main.snackbar._live()[0], way[1])
		await main.dev.wait_s(0.4)
		_check("toasttest : message fermé par %s" % way[0], main.snackbar._live().is_empty())
	for way: String in ["croix", "clic", "clic droit"]:
		main.game.popup("Essai", "Un avis.", "info", -1)
		main.notifs.show_popups()
		await main.dev.wait_s(0.5)
		var note: Control = main.notifs.toasts.get_child(-1)
		match way:
			"croix":
				await _click(note.find_children("*", "Button", true, false)[0])
			"clic":
				await _click(note)
			_:
				await _click(note, MOUSE_BUTTON_RIGHT)
		await main.dev.wait_s(0.4)
		_check("toasttest : avis fermé par %s" % way, main.notifs.toasts.get_child_count() == 0)


func _toast_rule_word() -> void:
	main.game.popup("Bataille à Exemple", "Le Stratège gagne la bataille (+2 Prestige). Une compagnie désorganisée recule.", "battle", -1)
	main.notifs.show_popups()
	await main.dev.wait_s(0.5)
	var note: Control = main.notifs.toasts.get_child(-1)
	var txt: RichTextLabel = note.find_children("*", "RichTextLabel", true, false)[0]
	main.dev.snap("shot_toasts_rules")
	var spots := await _links(txt)
	_check("toasttest : mots de règle dans un avis", not spots.is_empty())
	if spots.is_empty():
		return
	await _click(txt, MOUSE_BUTTON_LEFT, txt.global_position + spots.values()[0])
	await main.dev.frames(3)
	_check("toasttest : le mot ouvre sa règle et garde l'avis", main.windows.is_open("rules") and is_instance_valid(note) and not note.is_queued_for_deletion(), main.windows.open_key)
	main.windows.close()
	main.dev.hush()


## Where a rich text answers clicks: link -> a point of it. Found on a loose copy, so that
## nothing is opened.
func _links(rt: RichTextLabel) -> Dictionary:
	var probe := RichTextLabel.new()
	probe.bbcode_enabled = true
	probe.theme_type_variation = rt.theme_type_variation
	probe.fit_content = rt.fit_content
	probe.text = rt.text
	main.overlay_root.add_child(probe)
	probe.position = Vector2(40, 40)
	probe.size = rt.size
	await main.dev.frames(3)
	var out := {}
	var at: Array[Vector2] = [Vector2.ZERO]
	probe.meta_clicked.connect(func(m: Variant) -> void:
		if not out.has(str(m)):
			out[str(m)] = at[0])
	var y := 3.0
	while y < probe.size.y:
		var x := 2.0
		while x < probe.size.x:
			at[0] = Vector2(x, y)
			for pressed: bool in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = pressed
				ev.button_mask = 1 if pressed else 0
				ev.position = probe.global_position + at[0]
				ev.global_position = ev.position
				main.get_viewport().push_input(ev)
			x += 4.0
		y += 5.0
	probe.queue_free()
	await main.dev.frames(1)
	return out


# --- Bubbles and rules -----------------------------------------------------------------------

## Everything explains itself (godot -- --tiptest): on the map and on every screen, each
## command has a bubble with its name, a refused one says why, the bubble shows under the
## mouse and at the keyboard focus, inside the window; each underlined word of a text can be clicked.
func tiptest() -> void:
	await main.dev.play()
	main.tips.delay = 0.0
	var g := main.game
	var hero: int = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)[0].id
	var enemy: int = g.provinces.filter(func(p: Dictionary) -> bool: return p.owner != "" and p.owner != main.acting_house)[0].id
	var states := {
		"carte": main.orders.cancel,
		"capitale": func() -> void: main.select_province(main.my_capital(), false),
		"recrues": func() -> void:
			main.select_province(main.my_capital(), false)
			main.hud.open_recruit(),
		"héros": main.show_hero.bind(hero),
		"chez l'ennemi": main.select_province.bind(enemy, false),
		"reste à faire": main.todo_menu.open,
		"nouvelles": main.notifs.open,
	}
	for k: String in main.windows.screens:
		if not k in DevGameTests.ABOUT:
			states["écran " + k] = main.windows.open.bind(k)
	for name: String in states:
		main.windows.close()
		main.dev.hush()
		main.orders.cancel()
		states[name].call()
		await main.dev.wait_s(0.35)
		await _tips_of(name)
	await _disc_tip()
	_end("tiptest")


## Influence: a rival's counter on a track says whose it is.
func _disc_tip() -> void:
	var g := main.game
	var rival: String = g.order.filter(func(x: String) -> bool: return x != main.acting_house)[0]
	main.windows.close()
	main.windows.open("inf")
	var tracks := await _tracks(func(_t: FavourTrack) -> bool: return true)   # a loaded machine builds the screen later
	_check("tiptest influence : pistes à l'écran", not tracks.is_empty())
	if tracks.is_empty():
		return
	var house: String = (tracks[0] as FavourTrack).house   # a neutral house still in this game
	g.players[rival].inf[house] = 2
	main.windows.close()
	main.windows.open("inf")
	var found := await _tracks(func(t: FavourTrack) -> bool: return t.house == house and t.get_child_count() > 0)
	_check("tiptest influence : disque de la rivale sur la piste", not found.is_empty(), house)
	if found.is_empty():
		return
	await main.dev.wait_s(0.35)
	var disc: Control = (found.back() as FavourTrack).get_child(0)
	_move_to(disc.get_global_rect().get_center())
	await main.dev.frames(6)
	var said: String = main.tips._tip_of(main.tips._source()) if main.tips.shown() else ""
	_check("tiptest influence : le disque d'une rivale dit qui elle est", said.begins_with("%s : palier 2" % g.fname(rival)), said)


func _tracks(ok: Callable) -> Array:
	for i in 120:
		await main.dev.frames(1)
		var out := main.get_tree().root.find_children("*", "FavourTrack", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and ok.call(n))
		if not out.is_empty():
			return out
	return []


func _tips_of(name: String) -> void:
	var mute: Array[String] = []
	var why: Array[String] = []
	var live: Array[Control] = []
	for c: BaseButton in main.get_tree().root.find_children("*", "BaseButton", true, false):
		if not c.is_visible_in_tree() or c.size.x < 2.0 or main.dev._covered(c):
			continue
		var up: Node = c
		while up is Control and (up as Control).tooltip_text == "":
			up = up.get_parent()
		if not up is Control:
			mute.append(DevModes.words_of(c) if DevModes.words_of(c) != "" else str(c.get_path()).right(60))
		elif c.disabled and c is KitButton and (c as KitButton).reason == "":
			why.append(DevModes.words_of(c))
		if main.get_viewport_rect().encloses(c.get_global_rect()) and _in_view(c):
			live.append(c)
	var off: Array[String] = []
	for i in range(0, live.size(), maxi(1, live.size() / 6)):
		var c := live[i]
		if not is_instance_valid(c):
			continue
		var b: Vellum = null
		for again in 4:   # the screen may still settle under the mouse
			_move_to(c.get_global_rect().get_center() + Vector2(again, 0))
			await main.dev.frames(4)
			b = main.tips.shown()
			if b or not is_instance_valid(c):
				break
		if b == null or not main.get_viewport_rect().encloses(b.get_global_rect()):
			off.append("%s [%s sous %s]" % [DevModes.words_of(c), b.get_global_rect() if b else "rien", main.get_viewport().gui_get_hovered_control()])
	_move_to(Vector2(2, 450))
	await _key(KEY_TAB)
	await main.dev.frames(3)
	var fo := main.get_viewport().gui_get_focus_owner()
	var dead: Array[String] = []
	for rt: RichTextLabel in main.get_tree().root.find_children("*", "RichTextLabel", true, false):
		if not is_instance_valid(rt) or not rt.is_visible_in_tree() or main.dev._covered(rt) or not rt.text.contains("[hint") or rt.size.y > 700.0:
			continue
		var bare := RegEx.create_from_string("\\[url=[^\\]]*\\]\\[hint=\"[^\"]*\"\\].*?\\[/hint\\]\\[/url\\]").sub(rt.text, "", true)
		if bare.contains("[hint"):
			dead.append("sans lien : " + rt.get_parsed_text().left(40))
	_check("tiptest %s : %d commandes nommées" % [name, live.size()], mute.is_empty(), ", ".join(mute))
	_check("tiptest %s : les refus disent pourquoi" % name, why.is_empty(), ", ".join(why))
	_check("tiptest %s : bulle sous la souris" % name, off.is_empty(), ", ".join(off))
	_check("tiptest %s : bulle au clavier" % name, fo == null or main.tips.shown() != null, DevModes.words_of(fo) if fo else "")
	_check("tiptest %s : mots soulignés cliquables" % name, dead.is_empty(), ", ".join(dead))


## False when a list has scrolled the middle of c out of sight.
func _in_view(c: Control) -> bool:
	var up := c.get_parent()
	while up is Control:
		if up is ScrollContainer and not (up as Control).get_global_rect().has_point(c.get_global_rect().get_center()):
			return false
		up = up.get_parent()
	return true


## Rule links focus their passage: every rule term (stat, unit, term of the aid) opens the rules
## on a highlighted line that cites it, in the term's section. Exit 1 on a failure.
func focustest() -> void:
	await main.dev.play()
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
		var ok := got != "" and (got.contains(want) or words.any(func(w: Variant) -> bool: return got.contains(w)) or got.contains(RulesPage.FOCUS_LINES.get(main.hints.tip_name(key), "~none~")))
		if not ok:
			bad.append(key)
			print("focustest : « %s » (section %s) : passage « %s »" % [key, sec, got.left(70)])
	for q: String in ["res", "icones", "png", "55", "0a", "(", "[b"]:   # nothing marked inside the path of a picture
		main.rules_win.search.text = q
		main.rules_win.go(-1)
		await main.dev.frames(1)
		if main.rules_win.view.text.contains("__icones/[") or main.rules_win.view.text.contains("[/bgcolor]://"):
			bad.append("recherche " + q)
	print("focustest : %d termes, %d sans passage ciblé" % [n, bad.size()])
	main.get_tree().quit(1 if not bad.is_empty() else 0)


# --- March arrows ----------------------------------------------------------------------------

## March arrows (godot -- --routetest, window): every march of 1 and 2 provinces, its line stays on
## the land of its own provinces off the mountains (provinces.png, relief.png), never crosses
## itself nor turns back; shot_routes*.png. Exit 1 on a failure.
func routetest() -> void:
	await main.dev.play()
	var g: Game = main.game
	var m: MapView = main.map
	m.route([0, g.provinces[0].adj[0]])
	var w := MapView.COLS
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
		main.dev.grab().save_png(dir + "/" + view[2])
	m.marks.draw.disconnect(draw_shown)
	await _barante_check(dir, bad)
	main.get_tree().quit(1 if bad else 0)


## From Barante (walled by mountains): an army reaches only through its 4 neighbours, a hero alone too;
## enemy troops in Mansle stop an army there, not a hero alone. shot_barante_*.png.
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
	var cases := [["armée", "Beliet"], ["armée", "Monrollet"], ["armée", "Calande"], ["héros", "Capèle"], ["héros", "Bruc"], ["armée Mansle tenue", "Beliet"], ["héros Mansle tenue", "Beliet"]]
	for cs: Variant in cases:
		var held: bool = cs[0].ends_with("tenue")
		if held and g.units_in(by["Mansle"]).is_empty():
			g._spawn(GameData.UNITS.keys()[0], foe, by["Mansle"])
		main.orders.cancel_mode()
		for x: Dictionary in g.attached_to(h.id):
			x.erase("hero")
		if cs[0].begins_with("armée"):
			u["hero"] = h.id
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
		main.dev.grab().save_png(dir + "/shot_barante_%s_%s.png" % [cs[0].replace(" ", "_"), cs[1]])
	main.orders.cancel_mode()


# --- Real clicks and keys --------------------------------------------------------------------

## What is chosen, clicked again after the map went elsewhere, comes back to the middle: hero of
## the line, large figure, place, tag of companies. Ends with the place `cap` chosen.
func _second_clicks(cap: int) -> void:
	var hud := main.hud
	var p := main.hud.place_chosen()
	await _away(3.2)
	await _click(hud.bench.figures[0])
	await _centred("second clic sur le héros de la ligne", p)
	await _away(1.3, 40.0)
	await _click(hud.stage.figure)
	await _centred("clic sur la grande figurine", p)
	main.select_province(cap, false)
	await main.dev.settle(main.map, 90)
	await _away(1.3, 40.0)
	await _click(main.map, MOUSE_BUTTON_LEFT, _on_map(cap) + Vector2(0, 40))
	await _centred("second clic sur le lieu", cap)
	var u: Dictionary = main.game.units_in(cap).filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house)[0]
	var led: int = u.get("hero", -1)
	u["hero"] = -1   # a tag appears
	main.refresh()
	await main.dev.frames(3)
	for zoom: float in [1.3, 1.5, 2.2, 2.6, 3.0]:   # the first where no order or card lies over the tag
		await _away(zoom, 40.0)
		var at := main.map.global_position + main.map.to_screen((main.map.tokens._tags[cap][0] as Rect2).get_center())
		if not hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.is_visible_in_tree() and t.get_global_rect().has_point(at)) and not hud.hand.cards.any(func(c: UnitCard) -> bool: return c.get_global_rect().has_point(at)):
			await _click(main.map, MOUSE_BUTTON_LEFT, at)
			await _centred("second clic sur l'étiquette des compagnies", cap)
			break
	u["hero"] = led
	main.refresh()


## The medallion of a quest opens it, not the place under it; an order being given keeps the
## click; the quest of another house answers nothing. Ends with the place `cap` chosen.
func _quest_marks(cap: int) -> void:
	var g := main.game
	var map := main.map
	var kept: Array = g.quests
	var hero: Dictionary = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)[0]
	var was: int = hero.prov
	var far: int = g.provinces.filter(func(p: Dictionary) -> bool: return not p.capital and g.heroes_in(p.id).is_empty() and g.units_in(p.id).is_empty())[0].id
	var q := {"ann": g.turn, "closed": false, "done": [], "kind": "prov", "prov": far, "req": "any", "title": "Essai", "text": ""}
	g.quests = [q]
	main.select_province(cap, false)
	map.focus(far, MapView.SEL_ZOOM)
	await main.dev.settle(map, 90)
	var at := func() -> Vector2: return map.global_position + map.to_screen(map.medal_at(far, MapView.QUEST_R))
	await _move_to(at.call())
	await main.dev.frames(2)
	_check("souris sur une quête : le dit", map.hover_quest == far and map.tooltip_text.begins_with("Quête"), map.tooltip_text)
	await _click(map, MOUSE_BUTTON_LEFT, at.call())
	_check("clic sur une quête : elle s'ouvre", main.ask.is_open("quest") and main.sel_prov == cap)
	await _click(_tile("Fermer"))
	_check("quête refermée", not main.ask.is_open())
	await _click(map, MOUSE_BUTTON_LEFT, at.call() - Vector2(MapView.MEDAL + 3.0, 0) * map.view_scale())
	_check("clic juste à côté de l'icône : le lieu est choisi", not main.ask.is_open() and main.sel_prov == far, str(main.sel_prov))
	main.select_province(cap, false)
	map.focus(far, MapView.SEL_ZOOM)
	await main.dev.settle(map, 90)
	hero.prov = far
	main.refresh()
	await main.dev.frames(3)
	await _click(map, MOUSE_BUTTON_LEFT, at.call())
	await _click(_tile("Quête"))
	_check("héros sur place : la quête mène à son départ", main.windows.is_open("quest"))
	main.windows.close()
	hero.prov = was
	main.mode = "hero_move"
	main.mode_hero = hero.id
	main.refresh()
	await _click(map, MOUSE_BUTTON_LEFT, at.call())
	_check("voyage en cours : le clic reste au voyage", not main.ask.is_open("quest"))
	main.ask.clear()
	main.orders.cancel_mode()
	hero.prov = was
	q["for"] = _other_house()
	main.select_province(cap, false)
	map.focus(far, MapView.SEL_ZOOM)
	await main.dev.settle(map, 90)
	await _click(map, MOUSE_BUTTON_LEFT, at.call())
	_check("quête secrète d'une autre maison : rien ne la montre", not main.ask.is_open() and map.hover_quest < 0)
	g.quests = kept
	main.select_province(cap, true)
	await main.dev.settle(map, 90)


func _other_house() -> String:
	return main.game.order.filter(func(f: String) -> bool: return f != main.acting_house)[0]


## The camera leaves for another zoom, `by` px aside.
func _away(zoom: float, by := 300.0) -> void:
	main.map._stop_tween()
	main.map._zoom_at(main.map.size / 2.0, zoom)
	main.map.center += Vector2(by, by * 0.3) / main.map.view_scale()
	main.map.relayout()
	await main.dev.frames(3)


func _centred(what: String, p: int) -> void:
	await main.dev.settle(main.map, 90)
	var off := main.map.to_screen(main.game.provinces[p].pos).distance_to(main.hud.free_rect().get_center())
	_check(what + " : au milieu", off < 6.0 and absf(main.map.zoom - MapView.SEL_ZOOM) < 0.02 and main.hud.place_chosen() == p, "%.0f px, zoom %.2f" % [off, main.map.zoom])


## Real mouse clicks (godot -- --clicktest): a place of the map, its orders, the cards, a march
## and its undo, heroes, seal, tiles, every screen of the pause, right clicks, the online letter.
func clicktest() -> void:
	await main.dev.play()
	var g := main.game
	var hud := main.hud
	var cap := main.my_capital()
	main.map.focus(cap)
	await main.dev.settle(main.map, 90)
	await _click(main.map, MOUSE_BUTTON_LEFT, _on_map(cap) + Vector2(0, 62))
	_check("clic sur la carte : lieu choisi", main.sel_prov == cap and hud.sheet.is_visible_in_tree(), str(main.sel_prov))
	await _press_order("Recruter")
	_check("Recruter montre les recrues", hud.hand.recruiting)
	var card: UnitCard = hud.hand.cards.filter(func(c: UnitCard) -> bool: return not c.disabled)[0]
	var riches: int = g.players[main.acting_house].r
	await _click(card)
	_check("clic sur une recrue : elle est levée", g.players[main.acting_house].r < riches, "%d → %d" % [riches, g.players[main.acting_house].r])
	await _click(hud.corner.undo)
	_check("Annuler rend les Richesses", g.players[main.acting_house].r == riches)
	hud.hand.stop_recruiting()
	main.select_province(cap, false)
	main.sel_units.clear()
	main.refresh()
	await main.dev.frames(3)
	var free: Array = hud.hand.cards.filter(func(c: UnitCard) -> bool: return not c.disabled)
	await _click(free[0])
	_check("clic sur une carte : elle se lève", main.sel_units.size() == 1)
	await _click(hud.hand.cards.filter(func(c: UnitCard) -> bool: return c.chosen)[0])
	_check("second clic : elle se repose", main.sel_units.is_empty())
	await _press_order("Toutes")
	_check("Tout sélectionner : toutes les cartes du lieu", hud.hand.cards.size() > 1 and main.sel_units.size() == hud.hand.cards.size(), "%d sur %d" % [main.sel_units.size(), hud.hand.cards.size()])
	main.shortcuts.run_action("select_all")
	_check("Ctrl+A ensuite : plus aucune", main.sel_units.is_empty())
	await _march_there_and_back(cap)
	await _click(hud.bench.figures[0])
	_check("clic sur un héros : choisi", main.sel_kind == "hero")
	_check("héros choisi : ses compagnies et ses places libres", hud.hand.cards.size() + hud.hand.slots.size() == g.hero_cmd(g.hero(main.sel_hero)), "%d + %d" % [hud.hand.cards.size(), hud.hand.slots.size()])
	await _click(hud.stage.figure)
	_check("clic sur la grande figurine : héros gardé", main.sel_kind == "hero")
	await _second_clicks(cap)
	await _quest_marks(cap)
	await _click(main.map, MOUSE_BUTTON_LEFT, _on_map(cap) + Vector2(-MapTokens.STEP / 2.0, -14.0) * main.map.view_scale())
	_check("clic sur une figurine de la carte : héros choisi", main.sel_kind == "hero")
	var second: int = g.provinces.filter(func(p: Dictionary) -> bool: return p.capital and p.owner != main.acting_house)[0].id
	var kept: String = g.provinces[second].owner
	g._hand_over(second, main.acting_house)
	main.refresh()
	var mates := hud.bench.mine().filter(func(h: Dictionary) -> bool: return h.prov == cap)
	if mates.size() > 1:   # several in the capital
		main.show_hero(mates[0].id)
		await main.dev.wait_s(0.5)
		await _click(hud.turns.after)
		_check("clicktest flèche : héros suivant de la province", main.sel_hero == mates[1].id)
		await _click(hud.turns.before)
		_check("clicktest flèche : héros précédent", main.sel_hero == mates[0].id)
	await _click(hud.corner.home)
	_check("Capitale : la vôtre d'abord", main.sel_prov == cap and main.sel_kind == "prov")
	await _click(hud.corner.home)
	_check("Capitale encore : la suivante", main.sel_prov == second)
	await _click(hud.corner.home)
	_check("Capitale encore : retour à la première", main.sel_prov == cap)
	g._hand_over(second, kept)
	main.refresh()
	await main.dev.settle(main.map, 90)
	await _click(hud.corner.coins)
	_check("clic sur les Actions : reste à faire", main.ask.is_open("todo"))
	await _click(_tile("Rester"))
	_check("Rester referme la liste", not main.ask.is_open())
	main.settings.confirm_end = true
	await _click(hud.corner.seal)
	_check("sceau : reste à faire d'abord", main.ask.is_open("todo") and main.my_turn())
	await _click(main.map, MOUSE_BUTTON_RIGHT, Vector2(800, 300))
	_check("clic droit : liste fermée", not main.ask.is_open())
	await _click(hud.corner.news)
	_check("Nouvelles ouvertes", main.notifs.is_open())
	await _click(_tile("Fermer"))
	_check("Nouvelles fermées", not main.notifs.is_open())
	for key: String in ScreenBar.SCREENS:
		await _click(hud.screens.tile(key))
		_check("en bas à gauche : « %s » en un clic" % key, main.windows.is_open(key), main.windows.open_key)
		await _click(main.map, MOUSE_BUTTON_RIGHT, Vector2(800, 6))
		_check("« %s » refermé" % key, not main.windows.is_open(), main.windows.open_key)
	await _pause_tiles()
	await _mute_buttons()
	main.select_province(cap, false)
	await main.dev.frames(3)
	await _click(main.map, MOUSE_BUTTON_RIGHT, Vector2(800, 330))
	_check("clic droit sur la carte : plus rien de choisi", main.sel_prov == -1, str(main.sel_prov))
	await _capital_plate()
	main.leave_game("again")
	await main.dev.frames(3)
	main.player_name = "Testeur"
	main.setup.open("join")
	main.setup.port = str(Net.PORT + 41)
	await main.dev.wait_s(0.3)
	await _click(_tile("Ouvrir"))
	await main.dev.wait_s(0.5)
	_check("jouer en ligne : « Ouvrir » mène à la table", main.setup.step == "table", main.setup.step + " " + main.net_msg)
	var copy := _tile("Copier")
	_check("table en ligne : « Copier » présent", copy != null)
	if copy:
		await _click(copy)
		_check("table en ligne : « Copier » répond", main.snackbar.rect().has_area())
	main.net.leave()
	_end("clicktest")


## Every capital has its plate; the one of the smallest, wider than its province, answers for it.
func _capital_plate() -> void:
	var g := main.game
	var caps := g.provinces.filter(func(p: Dictionary) -> bool: return p.capital)
	_check("plaques : une par capitale", caps.all(func(p: Dictionary) -> bool: return main.map.tokens.plate_rect(p.id).has_area()))
	var small: int = caps.filter(func(p: Dictionary) -> bool: return p.name == "Demetras")[0].id
	main.map.focus(small, 1.5)
	await main.dev.settle(main.map, 90)
	var at := main.map.name_rect(small)
	var tip := at.position + Vector2(8.0, at.size.y / 2.0)
	_check("plaque : dépasse de sa province", main.map._pick(tip) != small)
	await _click(main.map, MOUSE_BUTTON_LEFT, main.map.global_position + tip)
	_check("clic sur une plaque : sa capitale choisie", main.sel_prov == small, str(main.sel_prov))
	main.orders.cancel()


func _march_there_and_back(cap: int) -> void:
	var g := main.game
	main.act("assign_company", [g.own_units(main.acting_house)[0].id, main.hud.bench.mine()[0].id])
	var ours: Array = g.units_in(cap).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house and u.has("hero"))
	_check("voyage : une compagnie sous un héros", not ours.is_empty())
	if ours.is_empty():
		return
	var id: int = ours[0].id
	main.show_hero(ours[0].hero)
	await main.dev.frames(3)
	await _press_order("Voyager")
	_check("Voyager éclaire la carte", main.mode == "hero_move")
	var near: Array = main.map.reach.keys().filter(func(p: int) -> bool: return g.provinces[cap].adj.has(p) and main.hud.free_rect().grow(-30).has_point(_on_map(p)))
	_check("marche : une province voisine à portée", not near.is_empty())
	if near.is_empty():
		main.orders.cancel()
		return
	await _click(main.map, MOUSE_BUTTON_LEFT, _on_map(near[0]))
	await main.dev.wait_s(0.3)
	_check("clic sur la destination : la compagnie y est", g.unit(id).prov == near[0], g.provinces[g.unit(id).prov].name)
	await _click(main.hud.corner.undo)
	_check("Annuler : la compagnie revient", main.game.unit(id).prov == cap)


## Settings, « Sons »: each button mutes its own sound and gives back the volume chosen.
func _mute_buttons() -> void:
	main.settings.sound_volume = 0.4
	main.settings.music_volume = 0.3
	main.prefs.apply()
	main.settings_win.section = "sound"
	main.windows.open("settings")
	await main.dev.wait_s(0.5)
	for c: Array in [["mute", [0.0, 0.3]], ["mute", [0.4, 0.3]], ["mute_music", [0.4, 0.0]], ["mute_music", [0.4, 0.3]]]:
		var t: Array = main.windows.current().root.find_children("*", "CommandTile", true, false).filter(func(x: CommandTile) -> bool: return x.get_meta("key", "") == c[0] and not x.is_queued_for_deletion())
		_check("réglages : un bouton « %s »" % c[0], t.size() == 1)
		if t.size() != 1:
			break
		await _click(t[0])
		await main.dev.frames(5)
		var got := [main.sfx.sound_volume, main.sfx.music_volume]
		_check("réglages : « %s » ne change que son volume" % c[0], is_equal_approx(got[0], c[1][0]) and is_equal_approx(got[1], c[1][1]), str(got))
	main.windows.close()
	await main.dev.wait_s(0.3)


## Each tile of the pause opens its screen, a right click brings the map back.
func _pause_tiles() -> void:
	await _click(main.hud.corner.menu)
	_check("Fenêtres ouvre la pause", main.windows.is_open("pause"))
	var names := main.windows.stage.find_children("*", "CommandTile", true, false).map(func(t: CommandTile) -> String: return t.caption)
	_check("pause : Statistiques une fois, pas de Leçon hors apprentissage", names.count("Statistiques") == 1 and not names.has("Leçon"))
	names = names.filter(func(n: String) -> bool: return not n in ["Enregistrer", "Sons", "Écran titre", "Quitter"])
	for n: String in names:
		main.windows.open("pause")
		await main.dev.wait_s(0.2)
		await _click(_tile(n))
		var got := main.windows.open_key
		_check("pause : « %s » ouvre son écran" % n, got != "" and got != "pause", got)
		await main.dev.wait_s(0.2)
		await _click(main.map, MOUSE_BUTTON_RIGHT, Vector2(800, 6))
		_check("« %s » fermé au clic droit" % n, not main.windows.is_open(), main.windows.open_key)


## The tile bearing this name on what is on top, null if none.
func _tile(caption: String) -> CommandTile:
	for t: CommandTile in main.get_tree().root.find_children("*", "CommandTile", true, false):
		if t.caption == caption and t.is_visible_in_tree() and not t.is_queued_for_deletion() and not main.dev._covered(t):
			return t
	return null


func _press_order(name: String) -> void:
	await main.dev.frames(2)
	for t in main.hud.ring.tokens:
		if t.caption.begins_with(name) and t.visible:
			await _click(t, MOUSE_BUTTON_LEFT, t.global_position + Vector2(t.size.x / 2.0, t.side / 2.0))
			return
	_check("ordre « %s » présent" % name, false)


func _on_map(p: int) -> Vector2:
	return main.map.to_screen(main.game.provinces[p].pos) + main.map.global_position


## Outside your turn, by real keys and clicks (godot -- --turnlocktest): Entrée, N, B, Ctrl+Z,
## a click on the map and screens left open play nothing; back on your turn they do.
func turnlocktest() -> void:
	await main.dev.play()
	var g := main.game
	var me := main.acting_house
	var fp := func() -> String: return var_to_str([g.cur, g.units, g.heroes, g.players, g.truces, g.provinces.map(func(p: Dictionary) -> String: return p.owner)])
	var other: String = g.order.filter(func(o: String) -> bool: return o != me)[0]
	main.windows.open("exch", other)
	main.exchange_win._give["r"] = 1
	main.refresh()
	await main.dev.frames(3)
	var seals := func() -> Array: return main.windows.stage.find_children("*", "WaxSeal", true, false).filter(func(s: WaxSeal) -> bool: return not s.is_queued_for_deletion())
	_check("échange : prêt à sceller", main.windows.is_open("exch") and not seals.call()[0].disabled, seals.call()[0].reason)
	g.cur = g.order.find(other)
	main.refresh()
	await main.dev.frames(3)
	var before: String = fp.call()
	_check("pas votre tour", not main.my_turn())
	_check("échange resté ouvert : sceau froid", main.windows.is_open("exch") and seals.call()[0].disabled)
	await _click(seals.call()[0])
	_check("échange resté ouvert : rien joué", fp.call() == before)
	main.windows.close()
	_check("sceau de fin de tour froid", main.hud.corner.seal.disabled)
	for k: Key in [KEY_ENTER, KEY_N, KEY_A, KEY_Z]:
		await _key(k, k == KEY_Z)
		main.windows.close()
		main.dev.hush()
	_check("Entrée, N, A, Ctrl+Z : rien joué", fp.call() == before)
	await _key(KEY_B)
	_check("B ouvre le camp", main.windows.is_open("armies"), main.windows.open_key)
	var cards := main.windows.stage.find_children("*", "UnitCard", true, false)
	await _click(cards[0])
	_check("camp : une carte ne se déplace pas", not main.ask.is_open() and fp.call() == before)
	main.windows.close()
	main.dev.hush()
	await main.dev.frames(2)
	var cap := main.my_capital()
	main.map.focus(cap)
	await main.dev.settle(main.map, 90)
	await _click(main.map, MOUSE_BUTTON_LEFT, _on_map(cap))
	_check("clic sur la carte : aucun ordre", fp.call() == before and main.mode == "")
	_check("hors tour : ordres fermés", main.hud.ring.tokens.all(func(t: CommandTile) -> bool: return not t.visible or t.disabled))
	g.cur = g.order.find(me)
	main.refresh()
	await main.dev.frames(3)
	await _key(KEY_B)
	await _click(main.windows.stage.find_children("*", "UnitCard", true, false)[0])
	_check("votre tour : une carte du camp demande sa place", main.ask.is_open())
	main.dev.hush()
	main.windows.close()
	await _key(KEY_ENTER)   # 1st: what is left to do, 2nd: ends the turn
	await _key(KEY_ENTER)
	await main.dev.frames(4)
	_check("votre tour : Entrée finit le tour", g.cur_pid() != me or g.turn > 1)
	_end("turnlocktest")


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


## A real click (motion, press, release) at the centre of c, or at `at`.
## « Armées », a card really dragged (a finger on a phone): the rows that can't take it are greyed
## with their reason and refuse it, the others take it wherever it lands.
func dragtest() -> void:
	await main.dev.play()
	var g := main.game
	var cap := main.my_capital()
	var mine: Array = main.hud.bench.mine()
	var a: Dictionary = mine[0]
	var b: Dictionary = mine[1]
	a.prov = cap
	b.prov = g.provinces[cap].adj[0]
	for u: Dictionary in g.units_in(cap):
		if u.fac == main.acting_house:
			u.erase("hero")
			u["garrison"] = true
	var uid: int = g.units_in(cap).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house)[0].id
	await _camp_open("g%d" % cap)
	var acts: int = g.players[main.acting_house].acts
	var seen := {}
	await _carry(uid, b.name, func() -> void: seen.merge(_marks()), "camp_drag")
	_check("camp : pendant le glissement, héros ailleurs grisé, héros sur place éclairé", seen.get(b.name, "?") == "Autre province" and seen.get(a.name, "?") == "" and seen.get("Garnison", "?") == "Déjà ici", str(seen))
	_check("camp : lâchée sur une ligne grisée, rien ne bouge", g.unit(uid).get("garrison", false) and not g.unit(uid).has("hero"))
	_check("camp : plus rien de grisé ensuite", _marks().is_empty())
	await _camp_open("g%d" % cap)
	await _carry(uid, a.name)
	_check("camp : lâchée sur le héros présent, il la prend", g.unit(uid).get("hero", -1) == a.id and g.players[main.acting_house].acts == acts)
	await _camp_open("h%d" % a.id)
	await _carry(uid, "Garnison")
	_check("camp : lâchée sur la garnison, elle y retourne", g.unit(uid).get("garrison", false) and not g.unit(uid).has("hero"))
	while g.attached_to(a.id).size() < g.hero_cmd(a):
		var u: Dictionary = g._spawn("levee", main.acting_house, cap)
		u["hero"] = a.id
	await _camp_open("g%d" % cap)
	seen.clear()
	await _carry(uid, a.name, func() -> void: seen.merge(_marks()), "camp_full")
	_check("camp : héros complet grisé", seen.get(a.name, "?") == "Complet" and not g.unit(uid).has("hero"), str(seen))
	_end("dragtest")


## Companies on the map: a bar names each group (under a hero, no hero, garrison), the chosen
## ones offer the places they can go to, a click sends them there and their card glides and flashes.
func zonetest() -> void:
	await main.dev.play()
	var g := main.game
	var cap := main.my_capital()
	var h: Dictionary = main.hud.bench.mine()[0]
	h.prov = cap
	var here: Array = g.units_in(cap).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house)
	while here.size() < 4:
		here.append(g._spawn("levee", main.acting_house, cap))
	for u: Dictionary in here:
		u.erase("hero")
		u.erase("garrison")
	here[0]["garrison"] = true
	here[3]["hero"] = h.id
	var uid: int = here[1].id
	main.sel_units.clear()
	main.select_province(cap, true)
	await main.dev.wait_s(0.5)
	var hand: CompanyHand = main.hud.hand
	var names := hand._groups.map(func(gr: Dictionary) -> String: return gr.name)
	_check("zones : une barre par groupe, sous le héros, sans héros, garnison", names.size() == 3 and names[1] == "Sans héros" and names[2] == "Garnison", str(names))
	_check("zones : rien de choisi, aucune destination", hand.slots.is_empty())
	main.sel_units[uid] = true
	main.refresh()
	await main.dev.wait_s(0.5)
	var words := hand.slots.map(func(sl: CardSlot) -> String: return sl.words.replace("\n", " "))
	_check("zones : choisie, elle propose chaque héros présent et la garnison", words.size() == g.heroes_in(cap).size() + 1 and "Garnison" in words and words.any(func(w: String) -> bool: return w.begins_with("Sous ")), str(words))
	main.dev.snap("zones_pick")
	var acts: int = g.players[main.acting_house].acts
	var to_garrison: CardSlot = hand.slots.filter(func(sl: CardSlot) -> bool: return sl.words == "Garnison")[0]
	to_garrison.pressed.emit()   # the click itself takes longer than the glide
	await main.dev.wait_s(0.1)
	main.dev.snap("zones_mid")
	var card: UnitCard = hand.cards.filter(func(c: UnitCard) -> bool: return c.get_meta("unit") == uid)[0]
	_check("zones : en garnison, gratuit avec un héros sur place", g.unit(uid).get("garrison", false) and g.players[main.acting_house].acts == acts)
	_check("zones : sa carte glisse et brille", card.flash > 0.05 and hand._slide.has(uid) and hand._pulse.get("garrison", 0.0) > 0.0, "%s %s" % [card.flash, hand._slide.has(uid)])
	_check("zones : elle n'est plus choisie, plus de destination", main.sel_units.is_empty() and hand.slots.is_empty())
	await main.dev.wait_s(1.2)
	_check("zones : tout s'est posé", card.flash == 0.0 and hand._slide.is_empty() and hand._pulse.get("garrison", 0.0) == 0.0)
	main.dev.snap("zones_after")
	main.sel_units[uid] = true
	main.refresh()
	await main.dev.wait_s(0.4)
	var lead: CardSlot = hand.slots.filter(func(sl: CardSlot) -> bool: return sl.words.begins_with("Sous"))[0]
	await _click(lead)
	_check("zones : sous le héros en un clic, sans Action", g.unit(uid).get("hero", -1) == h.id and not g.unit(uid).get("garrison", false) and g.players[main.acting_house].acts == acts)
	main.show_hero(h.id)
	main.sel_units.clear()
	main.sel_units[uid] = true
	main.refresh()
	await main.dev.wait_s(0.5)
	words = hand.slots.map(func(sl: CardSlot) -> String: return sl.words.replace("\n", " "))
	_check("zones : héros choisi, sa compagnie choisie : sans héros et garnison, pas de place libre", "Sans héros" in words and "Garnison" in words and not words.has("Libre"), str(words))
	var free: CardSlot = hand.slots.filter(func(sl: CardSlot) -> bool: return sl.words == "Sans héros")[0]
	free.pressed.emit()
	await main.dev.wait_s(0.3)
	_check("zones : depuis le héros, elle redevient sans héros", g.unit(uid).get("hero", -1) < 0 and not g.unit(uid).get("garrison", false))
	main.select_province(-1, false)
	await main.dev.wait_s(0.3)
	_check("zones : rien de choisi, plus de barre ni de carte", hand._groups.is_empty() and hand.cards.is_empty())
	var other := -1
	for p: int in range(g.provinces.size()):
		if g.units_in(p).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house).is_empty() and g.heroes_in(p).filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house).is_empty():
			other = p
			break
	var closers := {
		"Échap": func() -> void: main.shortcuts.escape(),
		"clic droit": func() -> void: main.orders.cancel(),
		"autre région": func() -> void: main.select_province(other, true),
		"un écran": func() -> void: main.windows.open("armies"),
	}
	for name: String in closers:
		main.select_province(cap, true)
		main.sel_units.clear()
		main.sel_units[uid] = true
		main.refresh()
		await main.dev.wait_s(0.3)
		var had := not hand._groups.is_empty()
		closers[name].call()
		await main.dev.wait_s(0.4)
		var gone: bool = hand._groups.is_empty() or not hand.is_visible_in_tree() or not hand._layer.is_visible_in_tree()
		_check("zones : %s, plus de barre sur la carte" % name, had and gone, "avant %s, groupes %d" % [had, hand._groups.size()])
		while main.windows.current() != null:
			main.windows.close()
	_end("zonetest")


## Film of the moves on the map (run with --write-movie): a visible pointer clicks a company, then
## the place it goes to; captions say what is shown.
func zonefilm() -> void:
	await main.dev.play()
	var g := main.game
	var cap := main.my_capital()
	var h: Dictionary = main.hud.bench.mine()[0]
	h.prov = cap
	g.units = g.units.filter(func(u: Dictionary) -> bool: return u.prov != cap or u.fac == main.acting_house)
	g.heroes = g.heroes.filter(func(x: Dictionary) -> bool: return x.prov != cap or x.fac == main.acting_house)
	var here: Array = g.units_in(cap).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house)
	while here.size() < 4:
		here.append(g._spawn("levee", main.acting_house, cap))
	here = here.slice(0, 4)
	for u: Dictionary in here:
		u.erase("hero")
		u.erase("garrison")
	here[0]["garrison"] = true
	here[3]["hero"] = h.id
	var uid: int = here[1].id
	var layer := CanvasLayer.new()
	layer.layer = 200
	main.add_child(layer)
	var cap_label := Label.new()
	cap_label.add_theme_font_size_override("font_size", 30)
	cap_label.add_theme_color_override("font_outline_color", Color.BLACK)
	cap_label.add_theme_constant_override("outline_size", 10)
	cap_label.position = Vector2(40, 100)
	layer.add_child(cap_label)
	var ptr := Pointer.new()
	ptr.position = Vector2(900, 120)
	layer.add_child(ptr)
	main.select_province(cap, true)
	main.sel_units.clear()
	main.refresh()
	await main.dev.wait_s(1.5)
	var hand: CompanyHand = main.hud.hand
	var step := func(text: String, target: Callable) -> void:
		cap_label.text = text
		var c: Control = target.call()
		var tw := ptr.create_tween()
		tw.tween_property(ptr, "position", c.get_global_rect().get_center(), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		await main.dev.wait_s(0.25)
		ptr.press(true)
		await _click(c)
		ptr.press(false)
		await main.dev.wait_s(1.3)
	var card := func() -> Control:
		return hand.cards.filter(func(c: UnitCard) -> bool: return c.get_meta("unit") == uid)[0]
	var slot := func(prefix: String) -> Callable:
		return func() -> Control:
			return hand.slots.filter(func(sl: CardSlot) -> bool: return sl.words.replace("\n", " ").begins_with(prefix))[0]
	await step.call("1. On choisit une compagnie « Sans héros »", card)
	await main.dev.wait_s(0.8)
	await step.call("2. Les places possibles apparaissent : on tape « Sous Stratège »", slot.call("Sous Stratège"))
	await step.call("3. On rechoisit la compagnie, maintenant sous le héros", card)
	await step.call("4. « Garnison » : gratuit, le héros est sur place", slot.call("Garnison"))
	await step.call("5. Elle est en garnison : on la choisit", card)
	await step.call("6. Et on la rend au héros", slot.call("Sous Stratège"))
	await step.call("7. Sous le héros : on la choisit encore", card)
	await step.call("8. « Sans héros » : elle reste sur place", slot.call("Sans héros"))
	cap_label.text = "9. Héros choisi : mêmes places pour ses compagnies"
	main.show_hero(h.id)
	main.sel_units.clear()
	main.refresh()
	await main.dev.wait_s(1.5)
	var back: Callable = func() -> Control:
		return hand.cards[0]
	await step.call("10. On choisit une de ses compagnies", back)
	await step.call("11. « Garnison » ou « Sans héros » : un clic", slot.call("Garnison"))
	cap_label.text = "Fin"
	await main.dev.wait_s(1.0)
	main.get_tree().quit(0)


## A visible mouse pointer for films.
class Pointer extends Control:
	var down := false


	func press(on: bool) -> void:
		down = on
		queue_redraw()


	func _draw() -> void:
		if down:
			draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.85, 0.3, 0.45))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(8, 23), Vector2(14, 36), Vector2(19, 34), Vector2(13, 22), Vector2(23, 22)]), Color.WHITE)
		draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(8, 23), Vector2(14, 36), Vector2(19, 34), Vector2(13, 22), Vector2(23, 22), Vector2(0, 0)]), Color.BLACK, 2.0)


## phone: `who`, the group shown.
func _camp_open(who: String) -> void:
	main.windows.close()
	main.refresh()
	await main.dev.wait_s(0.4)
	main.windows.open("armies")
	(main.windows.current() as CampScreen)._who = who
	main.windows.refresh()
	await main.dev.wait_s(0.5)


## Row name -> why it is greyed ("": lit), for the marks shown.
func _marks() -> Dictionary:
	var out := {}
	for m: DropMark in main.windows.stage.find_children("*", "DropMark", true, false):
		if m.is_visible_in_tree():
			out[_row_name(m.get_parent())] = m.reason
	return out


func _row_name(r: Node) -> String:
	var said := (r as PickRow).words if r is PickRow else (r.find_children("*", "Label", true, false)[0] as Label).text
	for h: Dictionary in main.hud.bench.mine():
		if said.begins_with(HeroFigure.short_name(main.game, h)) or said == h.name:
			return h.name
	return "Garnison" if said.begins_with("Garnison") else said


## Card of company uid dragged to the row named, `midway` called there before it is dropped.
func _carry(uid: int, to: String, midway := Callable(), shot := "") -> void:
	var from: Control = null
	for c: UnitCard in main.windows.stage.find_children("*", "UnitCard", true, false):
		if c.has_meta("grab") and c.get_meta("company", -1) == uid:
			from = c
	var row: Control = null
	for m: DropMark in main.windows.stage.find_children("*", "DropMark", true, false):
		if _row_name(m.get_parent()) == to:
			row = m.get_parent()
	if from == null or row == null:
		_check("camp : carte et ligne « %s » trouvées" % to, false)
		return
	var p := from.get_global_rect().get_center()
	var box := row.get_global_rect()
	var q := box.position + Vector2(minf(70.0, box.size.x / 2.0), box.size.y / 2.0)   # on the hero's picture
	var finger := main.windows.current().phone()
	var touch := main.dev.touch_tests
	for k in 11:
		var at := p.lerp(q, k / 10.0)
		if finger:
			if k == 0:
				touch._finger(0, at, true)
			else:
				touch._slide(0, at, (q - p) / 10.0)
		elif k == 0:
			_mouse(at, true)
		else:
			var mv := InputEventMouseMotion.new()
			mv.position = at
			mv.global_position = at
			mv.relative = (q - p) / 10.0
			mv.button_mask = MOUSE_BUTTON_MASK_LEFT
			main.get_viewport().push_input(mv)
		await main.dev.frames(2)
	if midway.is_valid():
		midway.call()
	if shot != "":
		main.dev.snap("shot_" + shot)
	if finger:
		touch._finger(0, q, false)
	else:
		_mouse(q, false)
	await main.dev.frames(4)


func _mouse(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	ev.position = at
	ev.global_position = at
	main.get_viewport().push_input(ev)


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


func _move_to(at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	mv.relative = Vector2(3, 3)
	main.get_viewport().push_input(mv)


## Quest charter by real clicks (godot -- --questtest): nothing to confirm before a pick; then each reward can be
## picked and the button below the rewards confirms it (the seal does too).
func questtest() -> void:
	await main.dev.play()
	var g := main.game
	for r: Array in QuestScreen.REWARDS:
		var tag: String = r[2]
		var h: Dictionary = g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house)[0]
		h["did"] = []
		h["ab"] = 0
		g.quests.append({"ann": g.turn, "closed": false, "done": [], "kind": "prov", "prov": h.prov, "req": h.type})
		main.windows.open("quest", h.id)
		await main.dev.frames(4)
		var scr := main.windows.current()
		_check("%s : sceau froid avant le choix" % tag, _find(scr, "WaxSeal").disabled)
		var pick := _find(scr, r[2])
		_check("%s : récompense présente" % tag, pick != null)
		if pick:
			await _press(pick)
			scr = main.windows.current()
		var go := _find(scr, "WaxSeal")
		_check("%s : sceau actif" % tag, go != null and not go.disabled and go.is_visible_in_tree())
		_check("%s : sceau dans la feuille des choix" % tag, go != null and _find(scr, r[2]) != null and _sheet(go) == _sheet(_find(scr, r[2])))
		if go:
			await _press(go)
		var q: Dictionary = g.quests.back()
		_check("%s : quête accomplie" % tag, q.done.has(main.acting_house) and not main.windows.is_open(), str(q.done))
		main.undo.undo_last()
		await main.dev.frames(2)
		g.quests.pop_back()
	_end("questtest")


func _sheet(c: Control) -> Node:
	var n: Node = c
	while n and not n is Vellum:
		n = n.get_parent()
	return n


## A tap on a phone, a click elsewhere.
func _press(c: Control) -> void:
	if main.windows.current().phone():
		await main.dev.touch_tests._tap(c)
	else:
		await _click(c)


## First control of the screen that is a WaxSeal / a PickRow or Button whose words begin with `key`.
func _find(scr: GameScreen, key: String) -> Control:
	for n: Node in scr.root.find_children("*", "Control", true, false):
		if key == "WaxSeal" and n is WaxSeal:
			return n
		if n is Button and (n as Button).text.begins_with(key):
			return n
		if n is PickRow and (n as PickRow).words.begins_with(key):
			return n
	return null
