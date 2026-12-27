class_name DevShots
extends RefCounted
## Screenshot modes: images in the user data folder. --shot walks through every screen of the
## game (tour), --shot-sizes does it again at other window sizes and text sizes; each says
## what is laid out wrong (DevModes.misfits). « --only=a,b » keeps the steps whose name
## starts with one of these.

## The main screen being driven.
var main: Main
const GROUPS := 6          # companies without a hero in « camp_many », each in its place
var _units: Array = []     # those of the game before « camp_many »


func _init(m: Main) -> void:
	main = m


## Every screen of the game at 1600 × 900: shot_<step>.png; exit 1 when one is laid out wrong.
func shot() -> void:
	var bad := await _walk("shot_")
	print("shot : %d défaut(s) de mise en place, images dans %s" % [bad, OS.get_user_data_dir()])
	main.get_tree().quit(mini(bad, 1))


## The same tour in a small window, a large one, and with big text; exit 1 on a misfit.
## « --size=n » keeps the nth of them (from 0).
func shot_sizes() -> void:
	var bad := 0
	var sizes := [[Vector2i(1280, 720), 1.0], [Vector2i(1920, 1080), 1.5], [Vector2i(2560, 1080), 1.0], [Vector2i(1280, 960), 1.0]]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			sizes = [sizes[a.get_slice("=", 1).to_int()]]
	for size: Array in sizes:
		main.get_window().size = size[0]
		main.settings.scale = size[1]
		main.prefs.apply()
		await main.dev.frames(5)
		print("— fenêtre %s, texte ×%s : table de %s" % [size[0], size[1], main.get_viewport_rect().size.round()])
		bad += await _walk("size_%dx%d_%d_" % [size[0].x, size[0].y, int(size[1] * 100)])
		main.leave_game("main")
		await main.dev.frames(5)
	print("shot-sizes : %d défaut(s) de mise en place" % bad)
	main.get_tree().quit(mini(bad, 1))


## Plays the tour; how many misfits it met.
func _walk(prefix: String) -> int:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1).split(",")
	var bad := 0
	var game_steps := _game_steps()
	if GameScreen.is_phone(main.get_viewport_rect().size):   # right after the map alone
		for st: Array in _phone_steps():
			game_steps.insert(game_steps.find_custom(func(x: Array) -> bool: return x[0] == "enemy"), st)
	for part: Array in [_front_steps(), game_steps]:
		var steps: Array = part.filter(func(st: Array) -> bool:
			return only.is_empty() or Array(only).any(func(o: String) -> bool: return st[0].begins_with(o)))
		if steps.is_empty():
			continue
		if part[0][0] == "map" and main.game == null:
			await _staged_game()
		for st: Array in steps:
			await st[1].call()
			await main.dev.wait_s(0.45)   # fades over
			main.dev.snap(prefix + st[0])
			for m in main.dev.misfits():
				bad += 1
				print("%s : %s" % [st[0], m])
			main.tips.unpin()
			main.ask.clear()
			if main.game != null:
				main.windows.reset()
				main.dev.hush()
	return bad


# --- Before the game -------------------------------------------------------------------------

func _front_steps() -> Array:
	return [
		["title", func() -> void: main.title.open()],
		["title_update", func() -> void:
			main.updater.offer = {"v": "0.7.1", "why": ""}
			main.title.fill_notice()],
		["house", func() -> void:
			main.updater.offer = {}
			main.setup.open()
			main.setup.choose_house("ceste")
			main.setup.toggle_hero("str")
			main.setup.toggle_hero("cha")],
		["house_none", func() -> void: main.setup.open()],
		["rivals", func() -> void:
			main.setup.choose_house("ceste")
			main.setup.go("rivals")],
		["join", func() -> void:
			main.net_msg = "La connexion avec l'hôte est coupée."
			main.setup.go("join")],
		["table", _show_table], ["table_advice", func() -> void:   # the box refused: the longest advice
			main.net._upnp_state = "fail"
			main.net._refresh_status()],
		["table_seat", func() -> void: _table()._ask_chair("framee")], ["table_guest", func() -> void: _table()._ask_chair("contus")],
		["table_pcs", func() -> void: _table()._ask_computers()], ["table_lead", func() -> void: _table()._ask_lead()],
		["table_letter", func() -> void: _table()._ask_link()], ["table_chat", func() -> void: _table()._open_chat()],
		["table_house", func() -> void: main.setup.go("house")],   # online: houses held by others, the new banner
		["title_return", func() -> void:
			main.net.leave()
			main.title.open()
			main.reconnect.file = "user://shot_reconnect.cfg"
			main.reconnect.on_key_received("shot", "shot")
			main.title.offer_return(true)
			main.reconnect.forget()],
		["front_settings", func() -> void:
			main.net.leave()
			main.title.open()
			main.windows.open("settings")],
		["front_rules", func() -> void: main.windows.open("rules")],
		["front_licences", func() -> void: main.windows.open("licences")],
		["dice", _show_dice], ["dice_tie", _show_tie],
		["house_resume", func() -> void:
			main.setup.open()
			main.online.resume_solo({"turn": 7, "ctrl": {"contus": "player", "framee": "player"}, "state": {"order": ["contus", "framee"]}})],
	]


## The online table as its host sees it, two guests seated.
func _show_table() -> void:
	main.player_name = "Aldric"
	main.net.host(Net.PORT + 1000 + OS.get_process_id() % 5000, {})   # one per process: runs side by side
	await main.dev.frames(3)
	main.net.lobby[2] = {"name": "Bérénice", "house": "contus", "heroes": ["dip", "str"], "set": "", "genders": {}, "ready": true, "mj": false}
	main.net.lobby[3] = {"name": "Colin", "house": "", "heroes": [], "set": "", "genders": {}, "ready": false, "mj": false}
	main.net.chat.append({"who": "Bérénice", "text": "Bonsoir à tous !", "id": 2})
	main.setup.open("table")
	main.setup.check()


func _table() -> TablePage:
	return main.setup.pages.table


## The dice while the player's own wait for them.
func _show_dice() -> void:
	main.windows.reset()
	var rolls := {}
	var faces := {}
	for p: String in GameData.PLAYERS:
		if p != "ceste":
			faces[p] = [[5, 6], [3, 4], [1, 2], [4, 4]][faces.size()]
			rolls[p] = Game._score(faces[p])
	var src := {"rounds": [{"group": GameData.PLAYERS, "rolls": rolls, "dice": faces}], "wait": true, "order": []}
	main.dice_table.open(GameData.PLAYERS, func() -> Dictionary: return src, "ceste", true, func(f: String) -> String: return GameData.FACTIONS[f].n)
	await main.dev.wait_s(3.2)


## The dice once everyone has rolled: two houses tied, rolled again, the order known.
func _show_tie() -> void:
	main.dice_table.close(false)
	var first := {"ceste": [6, 3], "pertuisane": [6, 3], "contus": [5, 1], "bravecoeur": [2, 2], "framee": [1, 3]}
	var again := {"ceste": [2, 5], "pertuisane": [6, 1]}
	var rounds := []
	for dice: Dictionary in [first, again]:
		var rolls := {}
		for f: String in dice:
			rolls[f] = Game._score(dice[f])
		rounds.append({"group": dice.keys(), "rolls": rolls, "dice": dice})
	var src := {"rounds": rounds, "wait": false, "order": ["pertuisane", "ceste", "contus", "bravecoeur", "framee"]}
	main.dice_table.open(GameData.PLAYERS, func() -> Dictionary: return src, "ceste", true, func(f: String) -> String: return GameData.FACTIONS[f].n)
	await main.dev.wait_s(9.0)


# --- In game ---------------------------------------------------------------------------------

## A game some turns old, a hero hurt and laden, an enemy company next door, a quest open.
func _staged_game() -> void:
	main.resume_data = {}   # house_resume leaves a made-up save
	main.dice_table.close(false)
	main.save_store.save_dir = "user://shot_saves/"
	await main.dev.play()
	for i in 5:
		AI.play_turn(main.game, main.acting_house)
		main.turns.end_turn(true)
		await main.dev.my_turn()
	var g := main.game
	var me := main.acting_house
	g.players[me].acts = GameData.ACTS
	g.players[me].r = 14
	var h := _hero()
	h.pv = 2
	h["items"] = ["potion", "banniere_a"]
	main.refresh()
	main.feedback.reset()
	main.snackbar.dismiss()


func _stats_view(k: String, mode := "val") -> Callable:
	return func() -> void:
		main.windows.open("stats")
		var page := main.windows.current() as AccountsPage
		page.view = k
		page.mode = mode
		main.windows.refresh()


func _hero() -> Dictionary:
	return main.game.heroes.filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house)[0]


## First house that is not the player's.
func _rival() -> String:
	return main.game.order.filter(func(f: String) -> bool: return f != main.acting_house)[0]


func _duel() -> void:
	var h := _hero()
	var foe: Dictionary = main.game.heroes.filter(func(x: Dictionary) -> bool: return x.fac == _rival())[0]
	foe.prov = h.prov
	main.windows.open("duel", h.id)


## Bubble of the first control under from that explains itself with a Brief (titled title).
func _tip(from: Node, title := "") -> void:
	for c: Control in [from] + from.find_children("*", "Control", true, false):
		var b := Brief.of(c)
		if b != null and (title == "" or b.title == title):
			main.tips.pin(c)
			return
	print("no bubble for ", title)


func _open(key: String, what: Variant = null) -> Callable:
	return func() -> void: main.windows.open(key, what)


## What only the phone's map has: sheets, « Plus », a journey aimed at, a march.
func _phone_steps() -> Array:
	var sheet := func() -> void: main.hud.open_sheet(true)
	return [
		["influence_ask", func() -> void:   # the longest words: the Curie's
			main.windows.open("inf")
			await main.dev.frames(3)
			main.get_tree().root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is FavourRow).back().pressed.emit()],
		["hero_sheet", func() -> void:
			main.orders.cancel()
			main.show_hero(_hero().id)
			sheet.call()],
		["place_orders", func() -> void:
			main.orders.cancel()
			main.go_capital()],
		["place_crowd", func() -> void:
			for t: String in ["dhuir", "arch", "levee", "dhuir", "arch", "levee", "garde"]:
				main.game._spawn(t, main.acting_house, main.sel_prov)
			main.refresh()],
		["place_sheet", func() -> void:
			main.go_capital()
			sheet.call()],
		["foe_sheet", func() -> void:
			_foe_here()
			main.show_hero(_hero().id)
			sheet.call()
			main.hud.sheet.foe_side = true
			main.refresh()],
		["hero_full", func() -> void:   # more orders than the arc holds
			var h := _hero()
			var g := main.game
			main.hud.bench.mine()[1].prov = h.prov
			g.ether_prov = h.prov
			g.players[main.acting_house].ether_used = false
			g.active_hero = h.id
			g.hap = 1
			main.hud.sheet_open = false
			main.show_hero(h.id)],
		["more", func() -> void:
			main.show_hero(_hero().id)
			main.hud.open_more(true)],
		["carried", func() -> void:
			main.orders.cancel()
			main.show_hero(_hero().id)
			await main.dev.wait_s(0.5)
			if not main.map.reach.is_empty():
				var to: int = main.map.reach.keys()[0]
				main.hud.stage.carry(main.map.get_global_transform() * main.map.to_screen(main.game.provinces[to].pos))
				main.map.show_way(to)],
		["journey", func() -> void:
			main.orders.cancel()
			for h: Dictionary in main.game.heroes:
				if h.fac == main.acting_house:
					main.show_hero(h.id)
					if not main.map.reach.is_empty():
						main.orders.on_province(main.map.reach.keys()[0])
						return],
		["set_map", _open_settings("map")], ["set_game", _open_settings("game")], ["set_version", _open_settings("version")],
		["rival_plays", func() -> void:
			main.windows.close()
			main.orders.cancel()
			main.game.cur = (main.game.order.find(main.acting_house) + 1) % main.game.order.size()
			main.turns.ai_running = true
			main.refresh()],
		["rival_done", func() -> void:
			main.game.cur = main.game.order.find(main.acting_house)
			main.turns.ai_running = false
			main.refresh()],
	]


func _game_steps() -> Array:
	return [
		["map", func() -> void:
			main.orders.cancel()
			main.map.reset_view()],
		["capital", func() -> void: main.go_capital()],

		["recruit", func() -> void:
			main.go_capital()
			main.hud.open_recruit()],
		["foes_two", func() -> void:   # two camps to attack, the longest names: side by side with their odds
			var p: int = _hero().prov
			var rivals: Array = main.game.order.filter(func(f: String) -> bool: return f != main.acting_house)
			rivals.sort_custom(func(a: String, b: String) -> bool: return main.game.fname(a).length() > main.game.fname(b).length())
			for f: String in rivals.slice(0, 2):
				main.game._spawn("garde", f, p)
			main.select_province(p, false)
			main.show_hero(_hero().id)],
		["foes_here", func() -> void:   # opponent cards under the corner tiles
			_foe_here(true)
			main.show_hero(_hero().id)],
		["hero", func() -> void: main.show_hero(_hero().id)],
		["heroes_here", func() -> void:   # several heroes in one region
			for h: Dictionary in main.hud.bench.mine():
				h.prov = _hero().prov
			main.show_hero(_hero().id)],
		["heroes_here_sheet", func() -> void: main.hud.open_sheet(true)],
		["march", func() -> void:
			main.mode_hero = _hero().id
			main.mode = "hero_move"
			main.refresh()],
		["enemy", func() -> void:
			main.orders.cancel()
			main.select_province(main.game.capital_of(_rival()), true)],
		["neutral", func() -> void: main.select_province(main.game.capital_of("beuvron"), true)],
		["bubble", func() -> void:
			main.go_capital()
			await main.dev.frames(5)
			main.tips._by_key = true
			(main.hud.ring.more if main.hud.ring.tokens.is_empty() else main.hud.ring.tokens[0]).grab_focus()],
		["names", func() -> void:
			main.tips.unpin()
			main.tips.always = true],
		["todo", func() -> void:
			main.tips.always = false
			main.todo_menu.open()],
		["news", func() -> void:
			main.todo_menu.close()
			_some_news()
			main.notifs.open()],
		["notices", func() -> void:
			main.notifs.close()
			main.go_capital()
			main.game.popup("Bataille à Bassane", "Framée l'emporte sur Contus : victoire mineure.", "battle", main.sel_prov)
			main.game.popup("Traité", "Pertuisane accepte votre trêve de trois tours.", "good", -1)
			main.notifs.show_popups()
			main.snack("Partie sauvegardée.", "ok")],
		["event", func() -> void:
			main.game.popup("Hiver sans fin", "La neige ferme les cols : chaque maison perd 1 Richesse.", "event", -1)
			main.notifs.show_popups()],
		["recap", func() -> void: main.hud.sheet.show_recap()],
		["other_turn", func() -> void:
			main.game.cur = (main.game.order.find(main.acting_house) + 1) % main.game.order.size()
			main.go_capital()],
		["halt", func() -> void:
			main.game.cur = main.game.order.find(main.acting_house)
			main.waiting = {_rival(): "Bérénice"}
			main.refresh()],
		["battle", func() -> void:
			main.waiting = {}
			_foe_here()
			main.orders.attack(_rival())],
		["contested", func() -> void: _foe_here()],
		["battle_hero", func() -> void:
			_foe_here()
			for u: Dictionary in main.game.units_in(main.sel_prov):   # some follow the hero, the others cannot attack
				if u.fac == main.acting_house and main.game.attached_to(_hero().id).size() < main.game.hero_cmd(_hero()):
					u.erase("garrison")
					u.erase("stuck")
					u["hero"] = _hero().id
			main.orders.attack(_rival())
			var b := main.windows.current() as BattleScreen
			b._hero = _hero().id
			main.windows.refresh()],
		["battle_big", func() -> void:
			_foe_here()
			var p := main.sel_prov
			for h: Dictionary in main.game.heroes.filter(func(x: Dictionary) -> bool: return x.fac in [main.acting_house, _rival()]):
				h.prov = p
			for f: String in [main.acting_house, _rival()]:
				while main.game.units_in(p).filter(func(u: Dictionary) -> bool: return u.fac == f).size() < 9:
					main.game._spawn("dhuir", f, p)
			main.refresh()
			main.orders.attack(_rival())
			(main.windows.current() as BattleScreen)._hero = _hero().id
			main.windows.refresh()],
		["battle_calc", func() -> void:   # the reckoning on its sheet
			if main.game.units_in(_hero().prov).filter(func(u: Dictionary) -> bool: return u.fac == _rival()).is_empty():   # alone (--only)
				_foe_here()
			main.select_province(_hero().prov, false)
			main.orders.attack(_rival())
			await main.dev.frames(3)
			(main.windows.current() as BattleScreen).reckon()],
		["battle_tip", func() -> void:
			if main.game.units_in(_hero().prov).filter(func(u: Dictionary) -> bool: return u.fac == _rival()).is_empty():   # alone (--only)
				_foe_here()
			main.select_province(_hero().prov, false)
			main.orders.attack(_rival())
			await main.dev.frames(3)
			_tip(main.windows.current().root, "Calcul")],
		["duel", _duel],
		["duel_tip", func() -> void:
			_duel()
			await main.dev.frames(3)
			_tip(main.windows.current().root, "Le calcul")],
		["income_tip", func() -> void: _tip(main.hud.purse)],
		["house_tip", func() -> void: _tip(main.hud.banners)],
		["turn_tip", func() -> void: _tip(main.hud.track)],
		["quest", func() -> void:
			var h := _hero()
			main.game.quests.append({"ann": main.game.turn, "closed": false, "done": [], "kind": "prov", "prov": h.prov, "req": h.type})
			main.windows.open("quest", h.id)],
		["quest_picked", func() -> void:
			main.windows.open("quest", _hero().id)
			(main.windows.current() as QuestScreen)._gain = "ab"
			main.windows.refresh()],
		["quest_mark", func() -> void:   # medallions: beside the heroes of a place, alone
			main.orders.cancel()
			var q: Dictionary = main.game.quests.back()
			var bare: int = main.game.provinces.filter(func(p: Dictionary) -> bool: return not p.capital and p.id != q.prov and main.game.heroes_in(p.id).is_empty() and main.game.regions[p.region].provs.has(q.prov) or p.id == 0)[-1].id
			main.game.quests.append(q.merged({"prov": bare, "title": GameData.QUESTS.values()[0][0][0], "text": GameData.QUESTS.values()[0][0][1]}, true))
			main.map.focus(q.prov, MapView.SEL_ZOOM)
			main.refresh()],
		["quest_sheet", func() -> void: main.quest_sheet.open(main.game.quests.back().prov)],
		["quest_sheet_full", func() -> void:   # worst case: three long quests in one place, a hero there, every hero fits
			main.ask.clear()
			var g := main.game
			var long_ones: Array = []
			for k: String in GameData.QUESTS:
				for e: Array in GameData.QUESTS[k]:
					long_ones.append(e)
			long_ones.sort_custom(func(a: Array, b: Array) -> bool: return a[0].length() + a[1].length() > b[0].length() + b[1].length())
			var at: int = g.quests.back().prov
			g.quests = g.quests.filter(func(o: Dictionary) -> bool: return o.prov != at)
			for i in 3:
				g.quests.append({"ann": g.turn, "closed": false, "done": [], "kind": "prov", "prov": at, "req": "any", "title": long_ones[i][0], "text": long_ones[i][1]})
			for h: Dictionary in g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == main.acting_house):
				h.prov = at
			main.refresh()
			main.quest_sheet.open(at)],
		["quest_hero", func() -> void: main.show_hero(_hero().id)],
		["camp", _open("armies")], ["camp_free", func() -> void:
			var h: Dictionary = main.hud.bench.mine()[1]
			for u: Dictionary in main.game.attached_to(h.id):
				u.erase("hero")
			main.show_hero(h.id)
			main.windows.open("armies")],
		["camp_many", func() -> void:   # as many groups as a long game leaves
			var g := main.game
			_units = g.units
			g.units = g.units.duplicate(true)
			var mine := g.units.filter(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == main.acting_house)
			var kept: Dictionary = main.hud.bench.mine()[0]
			for i in range(GROUPS + g.hero_cmd(kept)):
				if i >= mine.size():
					mine.append(mine[0].duplicate())
					mine[i].id = 9000 + i
					g.units.append(mine[i])
				mine[i].erase("garrison")
				mine[i].erase("hero")
				mine[i].prov = kept.prov if i < g.hero_cmd(kept) else i
				if i < g.hero_cmd(kept):
					mine[i].hero = kept.id
			main.show_hero(kept.id)
			main.windows.open("armies")],
		["influence", func() -> void:
			if not _units.is_empty():
				main.game.units = _units
			main.windows.open("inf")], ["embassy", _open("embassy")],
		["exchange", func() -> void: main.windows.open("exch", _rival())],
		["lens", _open("lens")],
		["pause", _open("pause")],
		["ask", func() -> void: main.ask_quit("main")],
		["mj", func() -> void:
			main.is_mj = true
			main.windows.open("mj")],
		["report", func() -> void:   # after the steps on the map: a source gives one more order
			main.game.turn = 10
			main.game.fire_event(10)
			main.notifs.show_popups()],
		["chronicle", func() -> void:
			main.is_mj = false
			main.windows.open("journal")],
		["chronicle_battle", func() -> void:
			main.windows.open("journal")
			var fights := main.game.logs.filter(func(l: Dictionary) -> bool: return l.k == "battle" and l.has("roll"))
			if not fights.is_empty():
				(main.windows.current() as ChroniclePage).picked = fights[0]
				main.windows.refresh()],
		["realm", _open("info")], ["accounts", _open("stats")],
		["accounts_radar", _stats_view("radar", "rank")], ["accounts_table", _stats_view("table")], ["accounts_fights", _stats_view("fights")],
		["rules", _open("rules")],
		["rules_actions", func() -> void: main.windows.open_rule("Actions d'Autorité")],
		["rules_battle", func() -> void: main.windows.open_rule("Bataille")],
		["rules_term", func() -> void: main.windows.open_rule(main.hints.tip_section("palier"), main.hints.tip_name("palier"))],
		["rules_search", func() -> void:
			main.windows.open("rules")
			main.rules_win.search.text = "ravitaill"
			main.rules_win.fill()],
		["saves", func() -> void:
			main.save_store.save_game()
			main.windows.open("saves")],
		["set_screen", _open_settings("view")], ["set_sound", _open_settings("sound")], ["set_play", _open_settings("help")],
		["look", _open("look")], ["keys", _open("keys")], ["licences", _open("licences")],
		["error", func() -> void: main.err_win.lay()],
		["crash", func() -> void: main._crash_dialog("rapport.zip")],
		["ether", func() -> void: main.order_list._ask_ether(_hero().id)],
		["key_taken", func() -> void:
			main.windows.open("keys")
			main.ask.confirm("swap", "%s sert déjà" % "Entrée", "À « Fin du tour ». La donner à « Influence » ?", "Remplacer", func() -> void: pass)],
		["delete_one", _ask_delete.bind(1)], ["delete_two", _ask_delete.bind(2)], ["delete_many", _ask_delete.bind(12)],
		["zones", func() -> void: await _zones(0)],
		["zones_garrison", func() -> void: await _zones(1)],
		["zones_hero", func() -> void: await _zones(2)],
		["zones_hero_pick", func() -> void: await _zones(3)],
		["lesson_end", func() -> void:
			main.learning = true
			main.learn.on_tutorial_end(true)
			main.learning = false],
		["end", func() -> void:
			for i in 8:
				main.game.log_msg("Ceste prend Bassane : toute la région rejoint son domaine.", main.acting_house, main.sel_prov, "conquest")
			main.game._win(main.acting_house, "Le plus de Prestige à la fin du tour 20.")
			main.end_screen.reason = "Fin du tour 20. Ceste monte sur le trône d'Almyr.\n\n" + "\n".join(main.game.order.map(func(f: String) -> String: return main.game.fname(f) + " : 9 Prestige"))   # as Game._final_scoring
			main.windows.open("end")],
		["title_saves", func() -> void: main.leave_game("main")],
	]


## Asks to delete n saves, the longest titles among them.
func _ask_delete(n: int) -> void:
	var store := main.save_store
	DirAccess.make_dir_recursive_absolute(store.save_dir)
	for f in DirAccess.get_files_at(store.save_dir):
		DirAccess.remove_absolute(store.save_dir + f)
	var was := [main.game_id, main.house_control, main.seat_names]
	for i in n:
		main.game_id = "shot_%02d" % i if i > 0 else was[0]
		if i % 3 == 1:
			main.house_control = {"contus": "player", "bravecoeur": "player", "framee": "player", "pertuisane": "player"}
			main.seat_names = {"contus": "Innireg", "bravecoeur": "Doudou", "framee": "Bérénice", "pertuisane": "Aldric"}
		store.save_game()
		main.game_id = was[0]
		main.house_control = was[1]
		main.seat_names = was[2]
	main.windows.open("saves")
	main.saves_win.tick_all()
	main.saves_win.ask_delete()


func _open_settings(at: String) -> Callable:
	return func() -> void:
		main.settings_win.section = at
		main.windows.open("settings")


func _some_news() -> void:
	main.notifs.fresh += 6
	for i in 6:
		main.notifs.entries.push_front({"t": 3 + floori(i / 3.0), "title": ["Bataille", "Influence", "Quête accomplie"][i % 3], "kind": ["battle", "good", "event"][i % 3], "prov": main.my_capital() if i % 2 == 0 else -1,
			"text": ["Ceste attaque Contus à Bassane : victoire mineure (+2 Prestige).", "Ceste gagne un palier chez Dhuir.", "Yselda rapporte une bannière."][i % 3]})


## Two rival companies in the capital, one more of yours at least.
## all: every rival house there too, the most enemy camps round one hero.
func _foe_here(all := false) -> void:
	var p: int = _hero().prov
	for f: String in main.game.order if all else [_rival()]:
		if f != main.acting_house:
			main.game._spawn("garde", f, p)
	main.game._spawn("arch", _rival(), p)
	for t: String in ["dhuir", "levee"]:
		main.game._spawn(t, main.acting_house, p)
	main.game._spawn("rout", "routiers", p)
	main.select_province(p, false)


# --- Others ----------------------------------------------------------------------------------

## Your own settings, read only (godot -- --shot-mine): the map as you see it, to reproduce a
## layout bug. The file is not written.
func shot_mine() -> void:
	main.settings_io = true
	main.prefs.load_file()
	main.settings_io = false
	main.prefs.apply()
	await main.dev.play()
	await main.dev.wait_s(0.6)
	print("table de %s, facteur %.2f" % [main.get_viewport_rect().size, main.get_window().content_scale_factor])
	main.dev.snap("shot_mine")
	main.get_tree().quit()


## March Barante → Calande: no jump over the mountain, the arrow and the figurine cross
## Rambures, or Haguerue when Rambures is held. shot_march*.png.
func shot_march() -> void:
	await main.dev.play()
	var g: Game = main.game
	var by := {}
	for p: Dictionary in g.provinces:
		by[p.name] = p.id
	var bar: int = by["Barante"]
	var cal: int = by["Calande"]
	var me: String = main.acting_house
	var foe: String = g.players.keys().filter(func(k: Variant) -> bool: return k != me)[0]
	for nm: Variant in ["Barante", "Haguerue", "Rambures", "Calande"]:
		g.units = g.units.filter(func(u: Dictionary) -> bool: return u.prov != by[nm])
	var u: Dictionary = g._spawn(GameData.UNITS.keys()[0], me, bar)
	var h: Dictionary = g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == me)[0]
	h.prov = bar
	u["hero"] = h.id
	main.orders.cancel_mode()
	main.show_hero(h.id)
	main.mode = "hero_move"
	main.mode_hero = h.id
	main.refresh()
	main.map.center = (g.provinces[bar].pos + g.provinces[cal].pos) / 2.0
	main.map._zoom_at(main.map.size / 2.0, 1.6)
	var names := func(path: Array) -> Variant: return path.map(func(p: Variant) -> Variant: return g.provinces[p].name)
	for k in 2:
		main.map._compute_paths()
		main.map.hover = cal
		main.orders.on_map_hover(cal)
		main.map.queue_redraw()
		await main.dev.frames(3)
		print("marche %s : voisins %s ; chemin %s ; flèche %s ; bandeau « %s »" % ["libre" if k == 0 else "Rambures tenue",
			names.call(g.provinces[bar].adj), names.call(main.map.best_path(bar, cal, me, 2)), names.call(main.map._path_to(bar, cal)), main.map.banner_label.text])
		main.dev.snap("shot_march" if k == 0 else "shot_march_blocked")
		if k == 0:
			main.shortcuts.run_action("next_path")
			await main.dev.frames(3)
			print("autre chemin : flèche %s ; bandeau « %s »" % [names.call(main.map._path_to(bar, cal)), main.map.banner_label.text])
			main.dev.snap("shot_march_alt")
		g._spawn(GameData.UNITS.keys()[0], foe, by["Rambures"])
	g._spawn(GameData.UNITS.keys()[0], foe, by["Haguerue"])
	print("marche Rambures et Haguerue tenues : Calande atteignable %s, Haguerue %s, Rambures %s" % [g.hero_reach(h).has(cal), g.hero_reach(h).has(by["Haguerue"]), g.hero_reach(h).has(by["Rambures"])])
	main.refresh()
	main.map.hover = cal
	main.orders.on_map_hover(cal)
	await main.dev.frames(3)
	print("barrée : bandeau « %s » ; refus « %s »" % [main.map.banner_label.text, g.hero_move_reason(me, h.id, cal)])
	main.dev.snap("shot_march_barred")
	main.map.hover = by["Bruc"]
	main.orders.on_map_hover(by["Bruc"])
	await main.dev.frames(3)
	print("trop loin : bandeau « %s »" % main.map.banner_label.text)
	main.dev.snap("shot_march_far")
	await _shot_journey(by, u, foe)
	await _shot_limits(by, u, foe)
	g.units = g.units.filter(func(x: Dictionary) -> bool: return x.fac != foe or (x.prov != by["Haguerue"] and x.prov != by["Rambures"]))
	main.orders.cancel_mode()
	main.map.travel(bar, cal, Look.unit_tex(me, u.type), Look.col(me), false, me)
	await main.get_tree().create_timer(0.45).timeout
	main.dev.snap("shot_march_travel")
	main.get_tree().quit()


## Marks over every house colour: provinces round Barante dealt out to all houses, a hero and
## their company, enemies on two sides. shot_marks_*.png: hero only chosen, aimed, barred.
func _shot_journey(by: Dictionary, u: Dictionary, foe: String) -> void:
	var g := main.game
	var me := main.acting_house
	var h: Dictionary = g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == me)[0]
	var was := {}
	for p: Dictionary in g.provinces:
		was[p.id] = p.owner
		p.owner = g.order[p.id % g.order.size()]
	main.orders.cancel_mode()
	h.prov = u.prov
	for x: Dictionary in g.attached_to(h.id):
		x.prov = u.prov
	u["hero"] = h.id
	g._spawn(GameData.UNITS.keys()[0], foe, by["Kaldwyn"])
	main.map.hover = -1
	main.show_hero(h.id)
	await main.dev.frames(50)
	main.dev.snap("shot_marks_hero_chosen")
	main.mode = "hero_move"
	main.mode_hero = h.id
	main.refresh()
	await main.dev.frames(20)
	main.dev.snap("shot_marks_hero_aimed")
	main.map.hover = by["Calande"]
	main.orders.on_map_hover(by["Calande"])
	main.map.queue_redraw()
	await main.dev.frames(20)
	main.dev.snap("shot_marks_barred")
	main.orders.cancel_mode()
	for p: Dictionary in g.provinces:
		p.owner = was[p.id]
	# start at the edge of the board, on the coast, inland: one outline round start and zone
	for nm: String in ["Castelblanc", "Bruc", "Calande"]:
		h.prov = by[nm]
		for x: Dictionary in g.attached_to(h.id):
			x.prov = h.prov
		main.mode = "hero_move"
		main.mode_hero = h.id
		await _snap_zone(h.prov, "shot_zone_hero_%s" % nm.to_lower())
	main.orders.cancel_mode()
	h.prov = by["Barante"]
	for x: Dictionary in g.attached_to(h.id):
		x.prov = h.prov


func _snap_zone(p: int, name: String) -> void:
	main.map.hover = -1
	main.map.zoom = 1.8
	main.map.center = main.game.provinces[p].pos
	main.map.relayout()
	main.refresh()
	await main.dev.frames(30)
	main.dev.snap(name)


## Signs of a march aimed: a truce, a stop, too far.
func _shot_limits(by: Dictionary, u: Dictionary, foe: String) -> void:
	var g := main.game
	var me := main.acting_house
	var h: Dictionary = g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == me)[0]
	main.orders.cancel_mode()
	h.prov = u.prov
	for x: Dictionary in g.attached_to(h.id):
		x.prov = u.prov
	u["hero"] = h.id
	g.provinces[by["Bruc"]].owner = foe
	g.truces[Game._pair(me, foe)] = {"until": 99, "kind": "truce"}
	main.mode = "hero_move"
	main.mode_hero = h.id
	main.refresh()
	for nm: String in ["Calande", "Bruc", "Capèle"]:
		main.map.hover = by[nm]
		main.orders.on_map_hover(by[nm])
		main.map.queue_redraw()
		await main.dev.frames(20)
		print("héros vers %s : bandeau « %s »" % [nm, main.map.banner_label.text])
		main.dev.snap("shot_march_hero_%s" % nm.to_lower())
	main.map._zoom_at(main.map.size / 2.0, 1.0)
	await main.dev.frames(20)
	main.dev.snap("shot_march_hero_far_view")
	g.truces.clear()


## Map look: every preset of MapView.LOOK_PRESETS, whole map and close up on Calande, nothing
## else on the map. shot_look_<preset>_<view>.png.
func shot_look() -> void:
	await main.dev.play()
	main.hud.show_all(false)
	var m := main.map
	var cal: int = main.game.provinces.filter(func(q: Dictionary) -> bool: return q.name == "Calande")[0].id
	for k: String in MapView.LOOK_PRESETS:
		MapView.set_look(m.board_mat, MapView.LOOK_PRESETS[k][2])
		for view: String in ["all", "near"]:
			m.reset_view()
			if view == "near":
				m.focus(cal, 2.6)
			await main.dev.frames(40)
			main.dev.snap("shot_look_%s_%s" % [k, view])
	main.get_tree().quit()


## Learning game played through, at several window and text sizes: at each step the bubble
## fits, its target is on screen and not under it; exit 1 on a miss. shot_tuto_<width>_<n>.png.
func shot_tuto() -> void:
	var issues := 0
	var sizes := [[Vector2i(1600, 900), 1.0], [Vector2i(1280, 720), 1.0], [Vector2i(2560, 1080), 1.0], [Vector2i(1920, 1080), 1.5]]
	if Platform.mobile():   # a phone has one size
		sizes = [[main.get_window().size, main.settings.scale]]
	for size: Array in sizes:
		main.get_window().size = size[0]
		main.settings.scale = size[1]
		main.prefs.apply()
		issues += await _tuto_walk(size[0].x)
	print("shot-tuto : %d problème(s)" % issues)
	main.get_tree().quit(mini(issues, 1))


## One learning game, every step reached by its gesture; returns the misses.
func _tuto_walk(w: int) -> int:
	main.setup.pick_house = "ceste"
	main.setup.pick_heroes = {"str": true, "cha": true}
	main.setup.open()
	main.learn.start()
	while main.game == null or not main.tutorial.running():
		main.dev.hush()
		await main.get_tree().process_frame
	await main.dev.wait_s(1.0)   # the map's glide onto the domain
	var T := main.tutorial
	var g := main.game
	var me := main.acting_house
	var cap: int = g.capital_of(me)
	var camp := main.learn_camp
	var lead: int = main.learn._lead().id
	var bad := [0]
	var shot := func(n: int, target := true) -> void:
		await main.dev.wait_s(0.8)
		var view := main.get_viewport_rect()
		var why := UITheme.fit_issue(T._card, view) if T._card.visible else " bulle cachée"
		if target and not T._hole.has_area():
			why += " élément introuvable"
		elif target and not view.intersects(T._hole):
			why += " élément hors de l'écran"
		if T._hole.has_area() and T._card.get_global_rect().intersection(T._hole).get_area() > 0.15 * T._hole.get_area():
			why += " bulle sur l'élément"
		for r: Rect2 in T._lit.slice(1):
			if T._card.get_global_rect().intersection(r.grow(-6.0)).get_area() > 0.3 * r.get_area():   # the element, not its glow; a phone's row is wider than drawn
				why += " bulle sur un élément lié"
		var note: Control = main.counsel._card
		if note.visible and T._hole.has_area() and note.get_global_rect().intersection(T._hole).get_area() > 0.15 * T._hole.get_area():
			why += " conseil sur l'élément"
		if note.visible and T._card.visible and note.get_global_rect().intersects(T._card.get_global_rect()):
			why += " conseil sur la bulle"
		if why != "":
			bad[0] += 1
			print("tuto %d étape %d (%d) « %s » :%s" % [w, n, T.idx + 1, T.guide.get("say", ""), why])
		T._idle = T.HAND_AFTER + T.HAND_LOOP * 0.5   # the hand mid-gesture
		T._hand_a = 1.0
		await main.dev.frames(2)
		main.dev.snap("shot_tuto_%d_%d" % [w, n])
	for k in 2:   # the opening pages
		await shot.call(k + 1, k != 1)
		if k == 0:   # the bubble carried by the mouse stays put, the next page puts it back
			var was: Vector2 = T._card.position
			var grab: Vector2 = T._card.global_position + Vector2(6, 6)
			var vp := main.get_viewport()
			var ev := func(e: InputEvent) -> void:
				vp.push_input(e, true)
				await main.dev.frames(2)
			var finger := Platform.mobile()   # by finger on a phone, else by mouse
			var down: InputEvent
			if finger:
				var t := InputEventScreenTouch.new()
				t.pressed = true
				t.position = grab
				down = t
			else:
				var m := InputEventMouseButton.new()
				m.button_index = MOUSE_BUTTON_LEFT
				m.pressed = true
				m.position = grab
				down = m
			await ev.call(down)
			for i in 4:
				var at := grab + Vector2(-40, 30) * (i + 1)
				var mv: InputEvent
				if finger:
					var d := InputEventScreenDrag.new()
					d.position = at
					d.relative = Vector2(-40, 30)
					mv = d
				else:
					var m := InputEventMouseMotion.new()
					m.position = at
					m.button_mask = MOUSE_BUTTON_MASK_LEFT
					mv = m
				await ev.call(mv)
			var up := down.duplicate() as InputEvent
			up.set("pressed", false)
			up.set("position", grab + Vector2(-160, 120))
			await ev.call(up)
			await main.dev.wait_s(0.4)
			if not T._held or T._card.position.distance_to(was) < 60.0:
				bad[0] += 1
				print("tuto %d : bulle non déplacée (%s → %s)" % [w, was, T._card.position])
			T._next.pressed.emit()
			await main.dev.frames(3)
			if T._held:
				bad[0] += 1
				print("tuto %d : la page suivante reste où la précédente a été posée" % w)
			continue
		T._next.pressed.emit()
	await shot.call(9)
	main.show_hero(lead)
	await shot.call(10)
	main.windows.open("armies")
	await shot.call(11)
	for u: Dictionary in g.own_units(me):
		if u.get("garrison", false) and int(u.prov) == cap and g.attached_to(lead).is_empty():
			main.act("assign_company", [u.id, lead])
	main.windows.close()
	main.show_hero(lead)
	await shot.call(12)
	main.mode = "hero_move"
	main.mode_hero = lead
	main.refresh()
	await shot.call(13)
	main.orders.cancel()
	main.act("hero_move", [lead, camp])
	main.refresh()
	await main.dev.wait_s(1.0)
	main.show_hero(lead)
	await shot.call(14)
	main.orders.attack("routiers")
	await shot.call(15)
	main.orders.do_attack(camp, [], "routiers", lead)
	main.windows.close()
	for k in 900:
		if not main.fights.playing() and not main.ask.is_open():
			break
		main.dev.hush()
		await main.get_tree().process_frame
	main.select_province(cap, true)
	await shot.call(16, false)
	var goal := func(what: String) -> int:
		for i in T.steps.size():
			if str(T.steps[i].get("goal", "")).begins_with(what):
				return i
		return -1
	T.show_goal(goal.call("Recrutez"))
	await shot.call(17)
	for t: Variant in GameData.RECRUITABLE:
		if g.players[me].pending.is_empty() and g.recruit_reason(me, cap, t) == "":
			main.act("recruit", [cap, t])
	main.refresh()
	await shot.call(18, false)
	T.show_goal(goal.call("Faites voyager"))
	await shot.call(19)
	T.show_goal(goal.call("Finissez"))
	await shot.call(20)
	T.show_goal(goal.call("Accomplissez"))
	await shot.call(21)
	for k in 2:   # to turn 3, where the quest comes
		var t0: int = g.turn
		await main.turns.end_turn(true)
		for f in 3000:
			if main.my_turn() and g.turn != t0:
				break
			main.dev.hush()
			await main.get_tree().process_frame
	var q: Dictionary = main.learn._quest(me)
	var doer := -1
	for h: Dictionary in g.heroes:
		if h.fac == me and not q.is_empty() and g.quest_reason(me, h.id) == "":
			doer = h.id
	if doer < 0:
		bad[0] += 1
		print("tuto %d : quête du tour 3 %s, aucun héros pour la remplir" % [w, q])
		return bad[0]
	main.show_hero(doer)
	main.refresh()
	if T._focus != goal.call("Accomplissez"):
		T.show_goal(goal.call("Accomplissez"))
	await shot.call(22)
	main.windows.open("quest", doer)
	await shot.call(23)
	return bad[0]


## Design system catalogue: texts, commands in every state, cards and materials, on slate and
## on vellum (shot_catalog.png); prints the contrast of each text role on its ground, exit 1
## under 4.5:1 (3:1 for what is unavailable).
func shot_catalog() -> void:
	var low := 0
	for kind: String in UITheme.ROLES:
		var c: Dictionary = UITheme.ROLES[kind]
		for role: String in ["text", "muted", "faint", "gold", "danger", "ok", "ether", "R", "Prestige", "palier", "off"]:
			var k := UITheme.contrast(c[role], c.ground)
			var least := 3.0 if role == "off" else 4.5
			print("contraste %s/%s : %.1f:1%s" % [kind, role, k, "" if k >= least else "  TROP FAIBLE"])
			low += int(k < least)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ground := ColorRect.new()
	ground.color = UITheme.BG
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ground)
	main.overlay_root.add_child(root)
	var slate := VBoxContainer.new()
	slate.position = Vector2(40, 24)
	root.add_child(slate)
	_catalog_part(slate)
	var sheet := Vellum.make(740.0)
	sheet.position = Vector2(820, 16)
	root.add_child(sheet)
	_catalog_part(sheet.col)
	var letter := Vellum.make(300.0, 22.0, true)
	letter.position = Vector2(820, 640)
	root.add_child(letter)
	letter.col.add_child(Widgets.label("Carcans", "TitleLabel"))
	letter.col.add_child(Widgets.label("Framée tient la place : 1 Garde, 1 Archers.", "BodyLabel"))
	var foot := HBoxContainer.new()
	foot.position = Vector2(1140, 640)
	foot.add_theme_constant_override("separation", 22)
	root.add_child(foot)
	var seal := WaxSeal.make("Fin du tour", func() -> void: pass)
	seal.house = "bravecoeur"
	foot.add_child(seal)
	var cold := WaxSeal.make("Fin du tour", func() -> void: pass, "", "Il reste une question.")
	cold.house = "bravecoeur"
	foot.add_child(cold)
	for f: String in ["pertuisane", "ceste"]:
		var b := HouseBanner.make(f)
		b.value = "14"
		b.mine = f == "ceste"
		foot.add_child(b)
	await main.dev.wait_s(1.5)
	main.dev.snap("shot_catalog")
	print("catalogue : shot_catalog.png, %d contraste(s) trop faible(s)" % low)
	main.get_tree().quit(mini(low, 1))


## The same bricks, wherever they lie: they take the colours of the ground.
func _catalog_part(v: Container) -> void:
	v.add_theme_constant_override("separation", 10)
	var nop := func() -> void: pass
	var texts := HFlowContainer.new()
	texts.custom_minimum_size.x = 690.0
	texts.add_theme_constant_override("h_separation", 18)
	v.add_child(texts)
	for k: String in ["TitleLabel", "HeadingLabel", "NameLabel", "ValueLabel", "StrongLabel", "BodyLabel", "MutedLabel", "SectionLabel", "SmallLabel", "LoreLabel"]:
		texts.add_child(Widgets.nowrap(Widgets.label(k.trim_suffix("Label"), k)))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 14)
	v.add_child(tiles)
	tiles.add_child(CommandTile.make("settings", "Réglages", nop))
	tiles.add_child(CommandTile.make("map", "Choisi", nop).toggled_on(true))
	tiles.add_child(CommandTile.make("save", "Impossible", nop, "", "Partie en ligne."))
	tiles.add_child(CommandTile.make("save", "Attente", nop, "", "Pas votre tour : Contus joue."))
	tiles.add_child(CommandTile.make("trash", "Supprimer", nop).red())
	tiles.add_child(CommandTile.token("move", "Voyager", nop))
	tiles.add_child(CommandTile.token("attack", "Attaquer", nop, "", "Aucune compagnie."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for k: String in ["", "ChipButton", "StrongButton", "DangerButton", "RowButton"]:
		row.add_child(Widgets.btn(k.trim_suffix("Button") if k != "" else "Bouton", nop, "", "", k))
	row.add_child(Widgets.btn("Inactif", nop, "Raison du refus"))
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 14)
	v.add_child(fields)
	var le := LineEdit.new()
	le.text = "Lancelin"
	le.custom_minimum_size.x = 180.0
	fields.add_child(le)
	var ob := OptionButton.new()
	ob.add_item("Prudent")
	fields.add_child(ob)
	for on: bool in [true, false]:
		var cb := CheckBox.new()
		cb.text = "Voix"
		cb.button_pressed = on
		fields.add_child(cb)
	var sl := HSlider.new()
	sl.custom_minimum_size = Vector2(140, 44)
	sl.value = 60
	fields.add_child(sl)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	v.add_child(cards)
	for i in 4:
		var c := UnitCard.make("bravecoeur", ["garde", "dhuir", "arch", "levee"][i], 5 - i)
		c.chosen = i == 1
		c.dim = i == 2
		c.state_icon = ["", "", "hourglass", "garrison"][i]
		cards.add_child(c)
	var signs := VBoxContainer.new()
	cards.add_child(signs)
	signs.add_child(Mark.hearts(2, 3))
	signs.add_child(Mark.of_house("contus"))
	signs.add_child(Mark.coin("12", 54.0))
	signs.add_child(KeyCap.make("Entrée"))


## The capital with a company in each zone (under the hero, no hero, garrison); k: 0 a free one
## chosen, 1 the garrison one chosen, 2 the hero chosen.
func _zones(k: int) -> void:
	var g := main.game
	main.orders.cancel()
	var cap := main.my_capital()
	var h := _hero()
	h.prov = cap
	g.units = g.units.filter(func(u: Dictionary) -> bool: return u.prov != cap or u.fac == main.acting_house)   # no foe at the gates, whatever the game did
	g.heroes = g.heroes.filter(func(x: Dictionary) -> bool: return x.prov != cap or x.fac == main.acting_house)
	var here := g.units_in(cap).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house)
	while here.size() < 4:
		here.append(g._spawn("levee", main.acting_house, cap))
	g.units = g.units.filter(func(u: Dictionary) -> bool: return not (u.prov == cap and u.fac == main.acting_house) or here.slice(0, 4).has(u))
	here = here.slice(0, 4)
	for u: Dictionary in here:
		u.erase("hero")
		u.erase("garrison")
	here[0]["garrison"] = true
	here[3]["hero"] = h.id
	main.sel_units.clear()
	if k >= 2:   # three companies: a hero of four fans out past the corner buttons in a small window
		here[2]["hero"] = h.id
		for u: Dictionary in g.attached_to(h.id).slice(3):
			u.erase("hero")
		if k == 3:
			for x: Dictionary in main.hud.bench.mine():
				if x.id != h.id:
					x.prov = cap
		main.show_hero(h.id)
		if k == 3:
			await main.dev.frames(6)
			main.sel_units[g.attached_to(h.id)[0].id] = true
			main.refresh()
			if main.hud.phone:
				main.hud.open_more(true)
	else:
		main.sel_units[here[1 if k == 0 else 0].id] = true
		main.select_province(cap, true)
	await main.dev.frames(4)
	main.hud.hand.settle()
