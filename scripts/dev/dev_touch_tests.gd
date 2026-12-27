class_name DevTouchTests
extends RefCounted
## Touch screen (godot -- --mobile --touchtest, needs a window): fingers sent as the phone sends
## them. Two fingers spread on the map zoom it and choose nothing; a finger held on a tile shows
## its bubble and presses nothing; a tap presses it; the back gesture closes the screen on top,
## then opens the pause screen. Exit 1 on a failure.

## Windows of phones, a folding one open and a tablet, in pixels.
const PHONES := [Vector2i(2400, 1080), Vector2i(1600, 720), Vector2i(1280, 720), Vector2i(1920, 880), Vector2i(2316, 904), Vector2i(2208, 1768)]

var main: Main
var _bad: Array[String] = []


func _init(m: Main) -> void:
	main = m


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s : %s%s" % [name, "ok" if ok else "ÉCHEC", " (%s)" % detail if detail != "" else ""])
	if not ok:
		_bad.append(name)


func touchtest() -> void:
	await main.dev.play()
	_check("touchtest bulles au doigt", main.tips.touch)
	var blinks: Dictionary = await main.dev.ui_tests.dim_blinks()
	_check("touchtest la carte ne clignote pas autour d'un héros", blinks.is_empty(), str(blinks))
	main.orders.cancel()
	await _pinch()
	await _past_edges()
	await _hold_and_tap()
	await _back()
	await _menu_outside()
	await _quest_mark()
	await _thumbs()
	await _row()
	await _room()
	await _keyboard()
	await _closed_away()
	await _scroll_lists()
	main.err_win.export_report()
	_check("touchtest rapport copié", DisplayServer.clipboard_get().length() > 100)
	print("touchtest : %s" % ("ok" if _bad.is_empty() else "%d échec(s) : %s" % [_bad.size(), ", ".join(_bad)]))
	main.get_tree().quit(1 if not _bad.is_empty() else 0)


## Window pixel of a canvas point (Input takes window coordinates).
func _win(p: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * p


func _finger(i: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = _win(p)
	t.pressed = down
	Input.parse_input_event(t)


func _slide(i: int, p: Vector2, by: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	d.position = _win(p)
	d.relative = by
	Input.parse_input_event(d)


## A button in a list lets the finger pass up to the list; a slider or a button outside keeps it.
func _scroll_lists() -> void:
	var list := ShortList.make(0.5)
	var inside := Button.new()
	var tile := CommandTile.new()
	var slider := HSlider.new()
	for c: Control in [inside, tile, slider]:
		list.col.add_child(c)
	var outside := Button.new()
	main.add_child(list)
	main.add_child(outside)
	await main.dev.frames(2)
	_check("touchtest bouton de liste laisse passer le doigt", inside.mouse_filter == Control.MOUSE_FILTER_PASS and tile.mouse_filter == Control.MOUSE_FILTER_PASS)
	_check("touchtest curseur garde son glissement", slider.mouse_filter == Control.MOUSE_FILTER_STOP)
	_check("touchtest bouton hors liste inchangé", outside.mouse_filter == Control.MOUSE_FILTER_STOP)
	_check("touchtest zone morte du défilement", list.scroll_deadzone > 0)
	list.queue_free()
	outside.queue_free()


func _pinch() -> void:
	var m: MapView = main.map
	main.orders.cancel()
	m.reset_view()
	await main.dev.frames(5)
	var c := m.get_global_rect().get_center()
	var z0 := m.zoom
	var sel := [main.sel_kind, main.sel_prov]
	_finger(0, c - Vector2(60, 0), true)
	await main.dev.frames(2)
	_finger(1, c + Vector2(60, 0), true)
	await main.dev.frames(2)
	for k in 10:
		_slide(0, c - Vector2(60 + 10 * (k + 1), 0), Vector2(-10, 0))
		_slide(1, c + Vector2(60 + 10 * (k + 1), 0), Vector2(10, 0))
		await main.dev.frames(1)
	_finger(1, c + Vector2(160, 0), false)
	await main.dev.frames(2)
	_finger(0, c - Vector2(160, 0), false)
	await main.dev.frames(5)
	_check("touchtest pincer zoome", m.zoom > z0 * 1.8, "zoom %.2f -> %.2f" % [z0, m.zoom])
	_check("touchtest pincer ne choisit rien", [main.sel_kind, main.sel_prov] == sel, "%s -> %s" % [sel, [main.sel_kind, main.sel_prov]])


func _sound_tile() -> CommandTile:
	for n: Node in main.windows.stage.find_children("*", "CommandTile", true, false):
		if (n as CommandTile).caption == "Sons":
			return n
	return null


func _hold_and_tap() -> void:
	main.windows.open("pause")
	await main.dev.frames(20)
	var t := _sound_tile()
	_check("touchtest tuile Sons", t != null)
	if t == null:
		return
	var muted := main.prefs.sounds_muted()
	var at := t.get_global_rect().get_center()
	_finger(0, at, true)
	await main.dev.wait_s(TipLayer.HOLD + 0.3)
	_check("touchtest appui long : bulle", main.tips.showing())
	_finger(0, at, false)
	await main.dev.frames(5)
	_check("touchtest appui long : rien pressé", main.prefs.sounds_muted() == muted)
	_check("touchtest bulle reste après", main.tips.showing())
	t = _sound_tile()
	at = t.get_global_rect().get_center()
	_finger(0, at, true)
	await main.dev.frames(3)
	_finger(0, at, false)
	await main.dev.frames(5)
	_check("touchtest toucher : pressé", main.prefs.sounds_muted() != muted)
	_check("touchtest toucher : bulle partie", not main.tips.showing())
	if main.prefs.sounds_muted() != muted:
		main.prefs.toggle_mute()
	main.windows.close()
	await main.dev.frames(10)


## The phone menu closes on a tap beside it, and the map under that tap chooses nothing.
func _menu_outside() -> void:
	if not main.hud.phone:
		return
	var sel := [main.sel_kind, main.sel_prov, main.sel_hero]
	main.windows.open("pause")
	await main.dev.frames(10)
	var v := main.get_viewport_rect().size
	await _tap_at(Vector2(v.x * 0.15, v.y * 0.5))
	_check("touchtest menu : un toucher à côté le ferme", main.windows.current() == null)
	_check("touchtest menu : ce toucher ne choisit rien", [main.sel_kind, main.sel_prov, main.sel_hero] == sel, "%s -> %s" % [sel, [main.sel_kind, main.sel_prov, main.sel_hero]])


func _back() -> void:
	main.windows.open("rules")
	await main.dev.frames(10)
	if main.hud.phone:
		await _tap(main.windows.current().root.find_children("*", "CommandTile", true, false).filter(func(t: CommandTile) -> bool: return t.caption == "Réglages")[0])
		_check("touchtest livre : chapitre touché", main.windows.is_open("settings"))
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.frames(10)
	_check("touchtest retour ferme le livre", main.windows.current() == null)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await main.dev.frames(10)
	_check("touchtest retour ouvre la pause", main.windows.is_open("pause"))
	main.windows.close()


## A finger on the medallion of a quest opens it, beside it chooses the place, the map seen from afar.
func _quest_mark() -> void:
	var g := main.game
	var map := main.map
	var kept: Array = g.quests
	main.orders.cancel()
	map.reset_view()
	await main.dev.settle(map, 90)
	var free := main.hud.free_rect()
	var p: Dictionary = g.provinces.filter(func(x: Dictionary) -> bool: return not x.capital and g.heroes_in(x.id).is_empty() and g.units_in(x.id).is_empty() and free.grow(-60.0).has_point(map.to_screen(x.pos)))[0]
	g.quests = [{"ann": g.turn, "closed": false, "done": [], "kind": "prov", "prov": p.id, "req": "any", "title": "Essai", "text": ""}]
	main.refresh()
	var at := map.global_position + map.to_screen(map.medal_at(p.id, MapView.QUEST_R))
	await _tap_at(at)
	_check("touchtest quête touchée : elle s'ouvre", main.ask.is_open("quest"))
	main.ask.clear()
	await main.dev.frames(3)
	await _tap_at(at - Vector2(MapView.MEDAL + 3.0, 0) * map.view_scale())
	_check("touchtest à côté de l'icône : le lieu est choisi", not main.ask.is_open() and main.sel_prov == p.id, str(main.sel_prov))
	g.quests = kept
	main.orders.cancel()
	await main.dev.frames(3)


func _tap(c: Control) -> void:
	await _tap_at(c.get_global_rect().get_center())


func _tap_at(p: Vector2) -> void:
	_finger(0, p, true)
	await main.dev.frames(3)
	_finger(0, p, false)
	await main.dev.wait_s(0.6)


## A finger that slides from a to b, then lifts.
func _pull(a: Vector2, b: Vector2) -> void:
	_finger(0, a, true)
	await main.dev.frames(2)
	for i in 8:
		_slide(0, a.lerp(b, (i + 1) / 8.0), (b - a) / 8.0)
		await main.dev.frames(1)
	_finger(0, b, false)
	await main.dev.wait_s(0.5)


## The finger brings each map edge near the middle of the screen (PAN_EDGE_MOBILE_OFFSET); it
## stays there once let go.
func _past_edges() -> void:
	var m: MapView = main.map
	var c := m.get_global_rect().get_center()
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		main.orders.cancel()
		m.reset_view()
		await main.dev.frames(5)
		for i in 9:
			await _pull(c - way * 180.0, c + way * 180.0)
		main.refresh()
		await main.dev.frames(5)
		var box := Rect2(m.to_screen(Vector2.ZERO), MapData.SIZE * m.view_scale())
		var free := m.size / 2.0 + m.view_offset + way * m.size / 2.0 * MapView.PAN_EDGE_MOBILE_OFFSET
		var gap := 0.0
		match way:
			Vector2.RIGHT: gap = absf(box.position.x - free.x)
			Vector2.LEFT: gap = absf(box.end.x - free.x)
			Vector2.DOWN: gap = absf(box.position.y - free.y)
			Vector2.UP: gap = absf(box.end.y - free.y)
		_check("touchtest bord de la carte au milieu %s" % way, gap < 30.0, "%d px de la limite" % gap)
		main.dev.snap("shot_touch_edge_%d_%d" % [way.x, way.y])
	m.reset_view()
	await main.dev.frames(5)


## Slides: the name under the hero (next hero, sheet), the sheet, the book.
func _slides() -> void:
	var hud := main.hud
	main.show_hero(hud.bench.mine()[0].id)
	await main.dev.wait_s(0.6)
	var first := main.sel_hero
	var at := hud.peek.get_global_rect().get_center()
	await _pull(at + Vector2(40, 0), at - Vector2(60, 0))
	_check("touchtest glisser le nom : héros suivant", main.sel_kind == "hero" and main.sel_hero != first and not hud.sheet_open)
	at = hud.peek.get_global_rect().get_center()
	await _pull(at, at - Vector2(0, 90))
	_check("touchtest glisser vers le haut : fiche", hud.sheet.visible)
	at = hud.sheet.get_global_rect().get_center()
	await _pull(at + Vector2(50, 0), at - Vector2(70, 0))
	_check("touchtest glisser la fiche : fermée", not hud.sheet.visible)
	await _region_mates()
	await _recentre()
	main.windows.open("rules")
	await main.dev.wait_s(0.5)
	at = main.get_viewport_rect().size / 2.0
	await _pull(at + Vector2(80, 0), at - Vector2(80, 0))
	_check("touchtest glisser le livre : chapitre suivant", main.windows.is_open("saves"))
	main.windows.close()
	await main.dev.wait_s(0.3)
	await _stats_slides()
	await _saves_asked()


## Statistics: a slide on the chips, the turn slider or a chart does not turn the page.
func _stats_slides() -> void:
	main.windows.open("stats")
	await main.dev.wait_s(0.5)
	var kinds := {"ScrollContainer": "les étiquettes", "HSlider": "le curseur de tours", "Control": "un graphique"}
	for k: String in kinds:
		var found := main.get_tree().root.find_children("*", k, true, false).filter(func(n: Node) -> bool:
			return (n as Control).is_visible_in_tree() and (k != "Control" or n is StatChart))
		_check("touchtest stats : %s trouvé" % kinds[k], not found.is_empty())
		if found.is_empty():
			continue
		var at := (found[0] as Control).get_global_rect().get_center()
		await _pull(at + Vector2(80, 0), at - Vector2(80, 0))
		_check("touchtest stats : glisser sur %s ne tourne pas la page" % kinds[k], main.windows.is_open("stats"))
	main.windows.close()
	await main.dev.wait_s(0.3)


## Nine saves to delete: the list of the sheet follows the finger, the sheet stays on the screen.
func _saves_asked() -> void:
	var was := main.game_id
	for i in 9:
		main.game_id = "touch_%d" % i
		main.save_store.save_game()
	main.game_id = was
	main.windows.open("saves")
	main.saves_win.tick_all()
	main.saves_win.ask_delete()
	await main.dev.wait_s(0.5)
	var sheet := main.ask.top()
	var sc: ScrollContainer = sheet.find_children("*", "ScrollContainer", true, false)[0]
	var at := sc.get_global_rect().get_center()
	Input.emulate_touch_from_mouse = true   # a list follows the finger only where the system has a touch screen
	await _pull(at + Vector2(0, 60), at - Vector2(0, 60))
	Input.emulate_touch_from_mouse = false
	_check("touchtest parties à supprimer : la liste suit le doigt", sc.scroll_vertical > 0 and main.ask.top() == sheet)
	_check("touchtest parties à supprimer : feuille entière à l'écran", UITheme.fit_issue(sheet, main.get_viewport_rect()) == "", UITheme.fit_issue(sheet, main.get_viewport_rect()))
	main.ask.clear()
	for i in 9:
		DirAccess.remove_absolute(main.save_store.save_dir + "touch_%d.save" % i)
	main.windows.close()
	await main.dev.wait_s(0.3)


## Several heroes in one region: arrows and slides go round those only; an open sheet stands alone.
func _region_mates() -> void:
	var hud := main.hud
	var mine := hud.bench.mine()
	var was: Array = mine.map(func(h: Dictionary) -> int: return h.prov)
	main.show_hero(mine[0].id)
	for h: Dictionary in mine:
		h.prov = mine[0].prov
	main.refresh()
	await main.dev.wait_s(0.6)
	_check("touchtest héros ensemble : flèches et compte", hud.turns.visible and hud.turns.count() == "1/%d" % mine.size())
	await _tap(hud.turns.after)
	_check("touchtest flèche : héros suivant de la province", main.sel_hero == mine[1].id)
	await _tap(hud.turns.before)
	_check("touchtest flèche : héros précédent", main.sel_hero == mine[0].id)
	hud.open_sheet(true)
	await main.dev.wait_s(0.4)
	_check("touchtest fiche ouverte : ni nom ni flèches", hud.sheet.visible and not hud.peek.visible and not hud.turns.visible)
	await _tap(hud.shut)
	_check("touchtest croix : fiche du héros fermée", not hud.sheet.visible and hud.peek.visible and main.sel_hero == mine[0].id)
	for i in mine.size():
		mine[i].prov = was[i]
	main.refresh()
	if was.count(was[0]) == 1:
		_check("touchtest héros seul : pas de flèches", not hud.turns.visible)


## The chosen hero or place touched again comes to the middle; a hero never hides the whole of their place.
func _recentre() -> void:
	var hud := main.hud
	var map := main.map
	var h: Dictionary = hud.bench.mine()[0]
	var was: int = h.prov
	var off_middle: Array[String] = []
	var hidden: Array[String] = []
	var crossed: Array[String] = []
	for p: Dictionary in main.game.provinces:
		h.prov = p.id
		main.show_hero(h.id)
		main.show_hero(h.id)   # again
		if map._tween and map._tween.is_valid():
			map._tween.custom_step(5.0)
		await main.dev.frames(2)
		var by := map.to_screen(p.pos).distance_to(hud.free_rect().get_center())
		if by > 6.0:
			off_middle.append("%s %.0f px" % [p.name, by])
		crossed.append_array(_on_row(p.name))
		var figure := hud.stage.figure.get_global_rect()
		var free := 0
		for x in range(-130, 131, 10):
			for y in range(-130, 131, 10):
				var at := map.to_screen(p.pos) + Vector2(x, y)
				if map._pick(at) == p.id and not figure.has_point(at) and not hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.visible and t.get_global_rect().has_point(at)):
					free += 1
		if free < 20:   # 10 px squares
			hidden.append("%s %d" % [p.name, free])
	_check("touchtest héros retouché : au milieu, partout", off_middle.is_empty(), ", ".join(off_middle))
	_check("touchtest son lieu reste touchable autour de lui", hidden.is_empty(), ", ".join(hidden))
	_check("touchtest rien sur la rangée d'écrans, partout", crossed.is_empty(), ", ".join(crossed))
	h.prov = was
	main.show_hero(h.id)
	await main.dev.wait_s(0.6)
	map._zoom_at(map.size / 2.0, 2.6)
	await main.dev.frames(3)
	await _tap(hud.stage.figure)
	_check("touchtest second toucher : zoom d'un choix", main.sel_kind == "hero" and map.zoom < 2.5 and map.to_screen(main.game.provinces[was].pos).distance_to(hud.free_rect().get_center()) < 6.0, "zoom %.2f" % map.zoom)


## A round under the thumb: a hero sent by a lit province then « Voyager », the sheet from the
## line at the bottom, « Plus », recruiting in two taps.
func _thumbs() -> void:
	if not main.hud.phone:
		return
	var hud := main.hud
	main.orders.cancel()
	await main.dev.frames(5)
	await _tap(hud.bench.figures[0])
	_check("touchtest héros choisi", main.sel_kind == "hero")
	await main.dev.wait_s(0.6)
	var h := main.game.hero(main.sel_hero)
	var from: int = h.get("prov", -1)
	var to := -1
	var free := hud.free_rect().grow(-20.0)
	for p: int in main.map.reach:
		if hud.ring.tokens.any(func(t: CommandTile) -> bool: return t.get_global_rect().grow(8.0).has_point(main.map.screen_rect(p).get_center())):
			continue   # under an order
		if free.has_point(main.map.screen_rect(p).get_center()) and main.map._pick(main.map.screen_rect(p).get_center() - main.map.global_position) == p:
			to = p
			break
	_check("touchtest province éclairée en vue", to >= 0)
	var travel: Array = hud.ring.tokens.filter(func(t: CommandTile) -> bool: return t.caption == "Voyager")
	_check("touchtest Voyager en vue près du héros", not travel.is_empty() and travel[0].is_visible_in_tree() and not travel[0].disabled)
	if not travel.is_empty():
		await _tap(travel[0])
		_check("touchtest Voyager : choix de la province", main.mode == "hero_move")
		await _refused(h, to)
		main.orders.cancel()
		main.show_hero(h.id)
		await main.dev.wait_s(0.6)
	var shut: Array = hud.ring.tokens.filter(func(t: CommandTile) -> bool: return t.disabled)
	if not shut.is_empty():
		await _tap(shut[0])
		await main.dev.frames(3)
		_check("touchtest ordre impossible touché : dit pourquoi", main.tips.showing())
		main.tips._hide()
	if to >= 0:
		await _tap_at(main.map.screen_rect(to).get_center())
		_check("touchtest province visée, rien de joué", main.orders.aim == to and h.prov == from)
		main.orders.cancel()
		main.show_hero(h.id)
		await main.dev.wait_s(0.6)
		await _pull(hud.stage.figure.get_global_rect().get_center(), main.map.screen_rect(to).get_center())
		_check("touchtest héros tiré : province visée, rien de joué", main.orders.aim == to and h.prov == from)
		await _tap(hud.ring.go)
		_check("touchtest Voyager part", h.prov == to)
	await _slides()
	main.go_capital()
	await main.dev.wait_s(0.6)
	await _tap(hud.peek)
	_check("touchtest fiche ouverte", hud.sheet.visible)
	await _tap(hud.shut)
	_check("touchtest fiche fermée", not hud.sheet.visible)
	for key: String in ScreenBar.PHONE_SCREENS:
		await _tap(hud.screens.tile(key))
		_check("touchtest « %s » en un toucher" % key, main.windows.is_open(key), main.windows.open_key)
		main.windows.close()
		await main.dev.wait_s(0.4)
	if hud.corner.news.is_visible_in_tree():
		await _tap(hud.corner.news)
		_check("touchtest Nouvelles en un toucher", main.notifs.is_open())
		main.notifs.close()
		await main.dev.wait_s(0.4)
	if hud.ring.more.visible:
		await _tap(hud.ring.more)
		_check("touchtest Plus ouvert", hud.more.visible)
		await _tap(hud.ring.more)
		_check("touchtest Plus fermé", not hud.more.visible)
	hud.open_recruit()
	await main.dev.wait_s(0.6)
	var acts: int = main.game.players[main.acting_house].acts
	var card: Array = hud.hand.cards.filter(func(c: UnitCard) -> bool: return not c.disabled)
	if card.is_empty():
		return
	await _tap(card[0])
	_check("touchtest recrue choisie, rien de payé", main.game.players[main.acting_house].acts == acts)
	await _tap(hud.hand._hire)
	_check("touchtest recrue engagée", main.game.players[main.acting_house].acts == acts - 1)


## A province out of reach touched while aiming: the hero stays chosen, the journey and its aim too.
func _refused(h: Dictionary, to: int) -> void:
	var g := main.game
	var far := -1
	for p: Dictionary in g.provinces:
		if p.id != h.prov and not main.map.reach.has(p.id) and (far < 0 or p.pos.distance_to(g.provinces[h.prov].pos) < g.provinces[far].pos.distance_to(g.provinces[h.prov].pos)):
			far = p.id
	main.map.focus(far)   # the nearest one, brought under the finger
	await main.dev.wait_s(0.6)
	_check("touchtest province hors de portée en vue", far >= 0 and main.map._pick(main.map.screen_rect(far).get_center() - main.map.global_position) == far)
	if far < 0:
		return
	await _tap_at(main.map.screen_rect(far).get_center())
	_check("touchtest hors de portée : déplacement gardé", main.mode == "hero_move" and main.sel_kind == "hero" and main.sel_hero == h.id and main.sel_prov == h.prov)
	main.orders.on_province(to)
	main.orders.on_province(far)
	_check("touchtest hors de portée : province visée gardée", main.orders.aim == to and main.mode == "hero_move")
	main.orders.on_province(h.prov)
	_check("touchtest province du héros : déplacement gardé", main.mode == "hero_move" and main.sel_kind == "hero")
	main.orders.cancel()
	main.orders.on_province(far)
	_check("touchtest après Annuler : province choisie", main.sel_kind == "prov" and main.sel_prov == far)
	main.show_hero(h.id)
	await main.dev.frames(3)
	main.mode_hero = h.id
	main.mode = "hero_move"
	main.refresh()


## What lies on the row of screens, or the cards hidden for want of room.
func _on_row(where: String) -> Array[String]:
	var hud := main.hud
	var out: Array[String] = []
	if not hud.screens.visible:
		return out
	if hud.commands_alpha() < 0.99 and not hud.sheet.visible:
		out.append("%s : ordres cachés (%s hors de %s)" % [where, hud.spot().round(), hud.room_for(hud.place_chosen())])
	var home := hud.corner.home
	if home.visible and (absf(home.global_position.y - hud.screens.tile("armies").global_position.y) > 0.6 or absf(home.position.y - hud.bench.position.y if hud.in_row else home.position.x - hud.bench.position.x) > 0.6):
		out.append("%s : capitale hors de la ligne" % where)
	for c: Control in hud.hand.cards + hud.hand.slots + hud.ring.tokens + hud.bench.get_children() + [home, hud.ring.more, hud.peek, hud.sheet, hud.shut, hud.corner.seal, hud.corner.coins, hud.corner.undo, hud.more]:
		if c.is_visible_in_tree() and c.get_global_rect().intersects(hud.screens.get_global_rect()):
			out.append("%s : %s" % [where, c.name if c.tooltip_text == "" else c.tooltip_text.get_slice("\n", 0)])
	if home.visible and not hud.in_row and hud.bench.figures.size() > 0:
		var figs := hud.bench.figures
		var gaps: Array[float] = [home.global_position.y - figs[-1].get_global_rect().end.y]
		for i in range(1, figs.size()):
			gaps.append(figs[i].global_position.y - figs[i - 1].get_global_rect().end.y)
		if gaps.max() - gaps.min() > 0.6:
			out.append("%s : héros mal espacés %s" % [where, gaps])
	var left: Array[Control] = [home]
	left.assign([home] + hud.bench.figures)
	for f in left:
		var r := f.get_global_rect()
		if f.is_visible_in_tree() and not main.get_viewport_rect().grow(1.0).encloses(r):
			out.append("%s : %s hors de l'écran" % [where, f.tooltip_text.get_slice("\n", 0)])
		for c: Control in hud.hand.cards + hud.hand.slots + hud.ring.tokens + [hud.ring.more, hud.peek, hud.sheet, hud.shut, hud.purse]:
			if f.is_visible_in_tree() and c.is_visible_in_tree() and c.get_global_rect().intersects(r):
				out.append("%s : %s sur %s" % [where, c.name if c.tooltip_text == "" else c.tooltip_text.get_slice("\n", 0), f.tooltip_text.get_slice("\n", 0)])
	return out


## The row of screens stays clear on every phone: a full hero, a crowded place, « Plus », a march aimed.
func _row() -> void:
	var g := main.game
	var was := main.get_window().size
	var units := g.units.duplicate(true)
	var h: Dictionary = main.hud.bench.mine()[0]
	var cap := g.capital_of(main.acting_house)
	for t: String in ["dhuir", "arch", "levee", "garde", "dhuir", "arch", "levee", "garde"]:
		g._spawn(t, main.acting_house, cap)
	var third := h.duplicate(true)   # as many heroes as a house can have, a long name among them
	third.id = 9000
	third.name = "Bohémond de Montalivet"
	g.heroes.append(third)
	var bad: Array[String] = []
	var states := {
		"héros": func() -> void: main.show_hero(h.id),
		"lieu": func() -> void: main.go_capital(),
		"plus": func() -> void:
			main.show_hero(h.id)
			main.hud.open_more(true),
		"fiche": func() -> void:
			main.show_hero(h.id)
			main.hud.open_sheet(true),
		"marche": func() -> void:
			main.show_hero(h.id)
			main.mode_hero = h.id
			main.mode = "hero_move"
			main.refresh()}
	for dpi: float in [400.0, 520.0]:
		Platform._dpi = dpi
		for px: Vector2i in PHONES:
			main.get_window().size = px
			await main.dev.frames(6)
			if not main.hud.phone:
				continue
			for k: String in states:
				main.orders.cancel()
				states[k].call()
				await main.dev.wait_s(0.8)
				bad.append_array(_on_row("%s à %d dpi, %s" % [px, dpi, k]))
	main.orders.cancel()
	g.heroes.erase(third)
	g.units = units
	Platform._dpi = -1.0
	main.get_window().size = was
	await main.dev.frames(6)
	main.refresh()
	_check("touchtest rangée d'écrans dégagée sur chaque téléphone", bad.is_empty(), "\n  ".join(bad))


## On every phone, whatever is open, some map stays free for what is touched (Hud.free_rect),
## and touching a province logs no error.
func _room() -> void:
	var was := main.get_window().size
	var tight: Array[String] = []
	var watch := CrashReport.ErrorWatch.new()
	OS.add_logger(watch)
	var g := main.game
	Platform._dpi = 520.0   # the largest interface, so the least room
	for px: Vector2i in PHONES:
		main.get_window().size = px
		await main.dev.frames(4)
		var states := {
			"carte": func() -> void: main.orders.cancel(),
			"fiche": func() -> void:
				main.go_capital()
				main.hud.open_sheet(true),
			"héros": func() -> void:
				main.show_hero(g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)[0].id)
				if main.hud.phone:
					main.hud.open_sheet(true),
			"recrues": func() -> void:
				main.go_capital()
				main.hud.open_recruit()}
		for k: String in states:
			states[k].call()
			await main.dev.frames(2)
			var r := main.hud.free_rect()
			if r.size.x < 120.0 or r.size.y < 60.0:
				tight.append("%s, %s : %s" % [px, k, r])
			main.map.zoom = MapView.SEL_ZOOM   # close enough: only the place under a panel moves the camera
			main.select_province((main.sel_prov + 7) % g.provinces.size(), false)
			await main.dev.frames(2)
	Platform._dpi = -1.0
	main.get_window().size = was
	await main.dev.frames(4)
	_check("touchtest place libre sur la carte", tight.is_empty(), "\n  ".join(tight))
	var odd: Array[String] = []   # corners that cross
	for to: Vector2 in [Vector2(50, 50), Vector2(300, 20), Vector2(-40, -40)]:
		var r := main.hud._between(Vector2(200, 64), to)
		if r.size.x < 1.0 or r.size.y < 1.0:
			odd.append(str(r))
	_check("touchtest place libre jamais négative", odd.is_empty(), ", ".join(odd))
	_check("touchtest aucune erreur du moteur", watch.count() == 0, "\n".join(watch.recent()).left(900))
	OS.remove_logger(watch)


## A field low on the screen comes above the keyboard, stays under the finger, and all goes
## back down with the keyboard.
func _keyboard() -> void:
	var ed := LineEdit.new()
	main.overlay_root.add_child(ed)
	ed.size = Vector2(300, 44)
	var v := main.get_viewport_rect().size
	ed.position = Vector2(300, v.y - 60.0)
	KeyboardLift.fake = main.get_window().size.y / 2
	ed.grab_focus()
	await main.dev.frames(3)
	var low: float = (main.get_viewport().get_final_transform() * ed.get_global_rect()).end.y
	_check("touchtest champ au-dessus du clavier", low <= main.get_window().size.y / 2.0 and low > 0.0, str(low))
	ed.release_focus()
	await main.dev.frames(1)
	ed.grab_focus()
	await main.dev.frames(3)
	await _tap(ed)
	_check("touchtest champ touché là où on le voit", ed.has_focus())
	KeyboardLift.fake = -1
	await main.dev.frames(3)
	_check("touchtest écran revenu en place", main.get_tree().root.global_canvas_transform.origin.y == 0.0)
	ed.queue_free()


## The system closes the app while it is away: saved while the computer plays, resumed, that
## game reaches the player's turn again.
func _closed_away() -> void:
	main.windows.close()
	for wait: int in [1, 6, 20]:
		main.turns.end_turn(false)
		await main.dev.frames(wait)
		var turn: int = main.game.turn
		var away: bool = main.turns.ai_running
		main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		main.leave_game("main")
		await main.dev.frames(10)
		main.save_store.resume(main.save_store.list_all()[0], "solo")
		await main.dev.frames(3)
		var ok: bool = main.game != null and main.game.turn >= turn
		ok = await main.dev.my_turn(60.0) and ok and main.my_turn()
		_check("touchtest partie reprise après fermeture", ok and away, "tour %s, ordinateur en jeu %s" % [turn, away])
