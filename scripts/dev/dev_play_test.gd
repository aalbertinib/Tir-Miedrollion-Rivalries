class_name DevPlayTest
extends RefCounted
## A whole game played by fingers (godot --fixed-fps 20 -- --mobile --playtest, needs a window):
## each turn every hero is chosen, given their best order or dragged to a lit province, a company is
## recruited, a screen of the menu is read, the turn ends by the seal. A picture of each new thing:
## play_<turn>_<n>_<what>.png. Fails on an engine error, on a turn that does not come back, or when a
## touch finds nothing. « --turns=N » stops earlier.

const MENU := ["armies", "inf", "embassy", "lens", "journal", "info", "stats", "rules"]
const BEST := ["attack", "quest", "influence", "ether", "duel"]

var main: Main
var _n := 0
var _bad: Array[String] = []
var _watch := CrashReport.ErrorWatch.new()


func _init(m: Main) -> void:
	main = m


func playtest() -> void:
	OS.add_logger(_watch)
	var last := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--turns="):
			last = a.get_slice("=", 1).to_int()
	await main.dev.play()
	while not main.game.over and main.game.turn <= last and _bad.is_empty():
		await _turn()
	if main.game.over:
		await main.dev.wait_s(3.0)
		await _see("fin")
	print("playtest : tour %d, %d images, %s" % [main.game.turn, _n, "ok" if _bad.is_empty() else "ÉCHEC : " + ", ".join(_bad)])
	OS.remove_logger(_watch)
	main.get_tree().quit(0 if _bad.is_empty() else 1)


func _see(what: String) -> void:
	_n += 1
	main.dev.snap("play_%02d_%03d_%s" % [main.game.turn, _n, what])
	var odd := main.dev.misfits()
	for s in odd:
		print("tour %d, %s : %s" % [main.game.turn, what, s])
	if _watch.count() > 0:
		_bad.append("erreur à « %s » : %s" % [what, _watch.recent()[-1]])


func _turn() -> void:
	var t := main.game.turn
	await _read("debut")
	for i in main.hud.bench.figures.size():
		if main.game.over or not main.my_turn():
			break
		main.orders.cancel()
		await main.dev.wait_s(0.3)
		await _tap(main.hud.bench.figures[i])
		await main.dev.wait_s(0.6)
		await _see("heros%d" % i)
		for step in 2:
			if not await _order(i):
				break
	if main.game.over:
		return
	await _recruit()
	if t % 2 == 0:
		await _menu(MENU[(t / 2 - 1) % MENU.size()])
	await _end(t)


## Best order of the hero chosen, by its token; else a journey, dragged. False: nothing to do.
func _order(i: int) -> bool:
	for icon: String in BEST:
		for tok in main.hud.ring.tokens:
			if tok.icon == icon and not tok.disabled and tok.is_visible_in_tree():
				await _tap(tok)
				await _read("%s%d" % [icon, i])
				return main.sel_kind == "hero"
	var h := main.game.hero(main.sel_hero)
	var free := Rect2(Vector2(90, 20), main.hud.layer.size - Vector2(200, 60))
	var goals: Array = main.map.reach.keys().filter(func(p: int) -> bool:
		var at := _at(p)
		return free.has_point(at) and main.map._pick(main.map.get_global_transform().affine_inverse() * at) == p)
	if h.is_empty() or goals.is_empty() or main.map.staged < 0:
		return false
	goals.sort_custom(func(a: int, b: int) -> bool: return _worth(a) > _worth(b))
	await main.dev.wait_s(0.6)   # the camera has stopped
	await _pull(main.hud.stage.figure.get_global_rect().get_center(), _at(goals[0]))
	if main.orders.aim != goals[0]:
		_bad.append("héros tiré vers %s sans effet (visé %d, mode « %s », choisi %s %d)" % [main.game.provinces[goals[0]].name, main.orders.aim, main.mode, main.sel_kind, main.sel_hero])
		await _see("tire")
		return false
	await _see("vise%d" % i)
	await _tap(main.hud.ring.go)
	await _read("arrive%d" % i)
	return true


func _worth(p: int) -> int:
	var g := main.game
	return (4 if not g.battle_targets(main.acting_house, p).is_empty() or not g.hostile_in(p, main.acting_house).is_empty() else 0) + (2 if g.provinces[p].owner != main.acting_house else 0) + int(g.provinces[p].inc)


func _at(p: int) -> Vector2:
	return main.map.get_global_transform() * main.map.to_screen(main.game.provinces[p].pos)


## Whatever opened is pictured and answered, until the map is back.
func _read(what: String) -> void:
	for k in 12:
		await main.dev.wait_s(0.8)
		if main.fights.playing():
			await _see(what + "_des")
			for j in 40:
				if not main.fights.playing():
					break
				await _tap_at(main.get_viewport_rect().size / 2.0)
			continue
		if main.dice_table.is_open():
			main.dice_table.close(true)
			continue
		if main.ask.is_open():
			await _see(what + "_question")
			var tiles := _tiles(main.overlay_root).filter(func(t: CommandTile) -> bool: return not t.disabled)
			if tiles.is_empty():
				_bad.append("question sans réponse")
				return
			await _tap(tiles[-1])
			continue
		if main.windows.is_open():
			await _see(what + "_ecran")
			await _screen()
			continue
		if main.hud.sheet.recap:
			await _see("recap")
			var play: Array = main.hud.sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Jouer")
			if play.is_empty():   # tablet: the sheet gives way to the next choice
				main.hud.sheet.recap = false
				main.refresh()
			else:
				await _tap(play[0])
			continue
		return
	_bad.append("« %s » ne se referme pas" % what)


## A screen: everything offered is taken, then the seal, else the way back.
func _screen() -> void:
	var root: Control = main.windows.current().root
	for c: UnitCard in root.find_children("*", "UnitCard", true, false):
		if is_instance_valid(c) and c.is_visible_in_tree() and not c.disabled and not c.chosen and not c.mirrored:
			await _tap(c)
			break
	root = main.windows.current().root if main.windows.is_open() else null
	var seals: Array = root.find_children("*", "WaxSeal", true, false).filter(func(s: WaxSeal) -> bool: return s.is_visible_in_tree() and not s.disabled) if root else []
	if not seals.is_empty():
		await _tap(seals[0])
	elif root:
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.frames(5)


func _tiles(n: Node) -> Array:
	return n.find_children("*", "CommandTile", true, false).filter(func(t: CommandTile) -> bool: return t.is_visible_in_tree())


func _recruit() -> void:
	main.orders.cancel()
	await main.dev.wait_s(0.3)
	if main.hud.corner.home.disabled:
		return
	await _tap(main.hud.corner.home)
	await main.dev.wait_s(0.6)
	await _see("capitale")
	var tok: Array = main.hud.ring.tokens.filter(func(t: CommandTile) -> bool: return t.icon == "recruit" and not t.disabled)
	if tok.is_empty():
		return
	await _tap(tok[0])
	await main.dev.wait_s(0.5)
	var can: Array = main.hud.hand.cards.filter(func(c: UnitCard) -> bool: return not c.disabled)
	if can.is_empty():
		await _tap(main.hud.hand._leave)
		return
	await _tap(can[-1])
	if main.hud.hand._hire:   # else the first touch hires (tablet)
		await _see("recruter")
		await _tap(main.hud.hand._hire)
	await _read("recrute")


func _menu(key: String) -> void:
	await _tap(main.hud.corner.menu)
	await main.dev.wait_s(0.5)
	await _see("menu")
	main.windows.open(key)
	await main.dev.wait_s(0.6)
	await _see(key)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.wait_s(0.5)
	if main.windows.is_open():
		main.windows.close()


func _end(t: int) -> void:
	main.orders.cancel()
	await main.dev.wait_s(0.3)
	await _tap(main.hud.corner.seal)
	await main.dev.wait_s(0.4)
	if main.ask.is_open("todo"):
		await _see("reste")
		await _tap(_tiles(main.overlay_root)[-1])
	await main.dev.wait_s(0.5)
	if main.turns.ai_running:
		await _see("autres")
		main.turns.ai_fast = true
	for i in 400:
		if main.game.over or main.my_turn() and not main.turns.ai_running:
			break
		await main.dev.wait_s(0.25)
		if main.ask.is_open() or main.windows.is_open():
			await _read("evenement")
	if not main.game.over and main.game.turn == t:
		_bad.append("tour %d sans fin" % t)


func _tap(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		_bad.append("rien à toucher (%s)" % [c if is_instance_valid(c) else "parti"])
		await _see("rien")
		return
	await _tap_at(c.get_global_rect().get_center())


func _tap_at(p: Vector2) -> void:
	main.dev.touch_tests._finger(0, p, true)
	await main.dev.frames(2)
	main.dev.touch_tests._finger(0, p, false)
	await main.dev.wait_s(0.3)


func _pull(a: Vector2, b: Vector2) -> void:
	await main.dev.touch_tests._pull(a, b)
