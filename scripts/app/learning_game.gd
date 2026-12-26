class_name LearningGame
extends RefCounted
## Learning game and its guided tour: offering it, starting it, the tutorial steps
## (checked on the game state and on learn.seen), and turning it into a free game.

## The main screen.
var main: Main
var next_game := false  # the next _start_game makes a learning game
var seen := {}         # what the player did in the learning game ("recruit", "move_3", "inf"…), for the lesson
const CHAPTERS := [{"n": "Chasser les Routiers", "free": false}, {"n": "Renforcer", "free": false}, {"n": "Le royaume", "free": true}]


func _init(m: Main) -> void:
	main = m


## First solo game (« ne plus demander » aside): offers the learning game instead of this one.
func offer(force := false) -> void:
	if main.learning or main.tutorial.running() or main.net.is_online() or (not force and (not main.settings.tutorial_ask or main.settings.tutorial_done or not main.settings_io)):
		return
	var never := CheckBox.new()
	never.text = "Ne plus demander"
	never.tooltip_text = "Ne plus demander\nLa partie d'apprentissage reste sur l'écran titre."
	var keep := func() -> void:
		if never.button_pressed:
			main.prefs.set_value("tutorial_ask", false)
	main.ask.show("tutorial", "Apprendre en jouant ?", "Trois chapitres courts sur vos terres, avec la maison et les héros choisis : chasser des Routiers, renforcer votre armée, découvrir le royaume. La partie que vous venez de commencer sera abandonnée.",
		[Order.make("play", "Jouer", "Continue la partie commencée.", keep), Order.make("tutorial", "Apprendre", "Commence la partie d'apprentissage.", func() -> void:
			keep.call()
			_swap_for_lesson())], keep, never)


## The game that has just started gives way to a learning game, same house and heroes.
func _swap_for_lesson() -> void:
	if main.game == null or main.learning:
		return
	if main.game_id != "":   # its first save goes with it
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.save_dir + main.game_id + ".save"))
	var house := main.acting_house
	var hs := {}
	for h: Dictionary in main.game.heroes:
		if h.fac == house:
			hs[h.type] = true
	main.game_id = ""
	main.game = null
	main.setup.open()
	main.setup.pick_house = house
	main.setup.pick_heroes = hs
	start()


## Learning game, solo only: the house and heroes picked at setup, else the first house with Stratège and Champion.
func start() -> void:
	if main.net.is_online():
		main.snack("Quittez d'abord la partie en ligne.", "warn")
		return
	main.resume_data = {}
	if main.setup.pick_house == "":
		main.setup.pick_house = GameData.PLAYERS[0]
	if main.setup.pick_heroes.size() != 2:
		main.setup.pick_heroes = {"str": true, "cha": true}
	next_game = true
	main.start_game()


## The lesson, in a learning game only; it picks up at the first step not done.
func start_tutorial() -> void:
	if main.game == null or not main.learning:
		main.snack("La leçon se joue dans la partie d'apprentissage, depuis l'écran titre.", "info")
		return
	main.windows.close()
	main.hud.show_all(true)
	main.tutorial.set_steps(steps(), CHAPTERS)
	main.tutorial.start()


## Tutorial finished or left: offers the free game, the main menu or staying here.
func on_tutorial_end(completed: bool) -> void:
	if completed:
		main.settings.tutorial_done = true
		main.prefs.save_file()
	if main.game == null or not main.learning or main.game.over:
		return
	var answers: Array[Order] = [Order.make("home", "Écran titre", "Quitte la partie d'apprentissage, qui n'est pas enregistrée.", main.leave_game.bind("main"))]
	if not completed:
		answers.append(Order.make("tutorial", "Reprendre", "Revient à la première étape inachevée.", start_tutorial))
	answers.append(Order.make("map", "Partie libre", "Ouvre toute la carte : les autres maisons jouent et la partie s'enregistre.", make_free))
	main.ask.show("tutorial", "Leçon terminée" if completed else "Leçon quittée", "Continuez cette partie sur toute la carte ou revenez à l'écran titre.", answers)


## The learning game becomes an ordinary solo game: whole map, the other houses play, saved.
func make_free() -> void:
	if main.game == null or not main.learning:
		return
	main.learning = false
	main.game.learn_camp = -1
	main.tutorial.stop(false, true)
	for pid: Variant in main.house_control:
		if main.house_control[pid] == "idle":
			main.house_control[pid] = "ai"
	main.game_id = main.new_game_id()
	main.save_store.saved_turn = -1
	main.map.scope = {}
	main.game.log_msg("La partie devient libre : les autres maisons entrent en jeu.", "", -1, "turn")
	main.snack("Partie libre : toute la carte est ouverte et les autres maisons jouent.", "ok")
	main.refresh()


## Provinces of the learning map: the player's region and its neighbours.
func scope() -> Dictionary:
	var sc := {}
	var cap: int = main.game.capital_of(main.acting_house)
	if cap < 0:
		return sc
	for p: Variant in main.game.regions[main.game.provinces[cap].region].provs:
		sc[p] = true
		for n: Variant in main.game.provinces[p].adj:
			sc[n] = true
	return sc


## The lesson steps aside: a sheet, the dice, another house playing, a screen it does not guide
## (a free chapter: any screen).
func tutorial_busy() -> bool:
	if main.ask.is_open() or main.dice_table.is_open() or main.fights.playing() or main.turns.ai_running or not main.my_turn():
		return true
	if not main.windows.is_open():
		return false
	return main.tutorial.free_chapter() or main.windows.open_key not in ["armies", "battle"]


## Each step: the Hud visible (H may have hidden it), the place it is about on screen.
func on_tutorial_step(i: int) -> void:
	if main.game == null or i < 0 or i >= main.tutorial.steps.size():
		return
	main.hud.show_all(true)
	var p: int = main.tutorial.steps[i].get("prov", -1)
	if p >= 0 and main.map and not main.windows.is_open():
		main.map.ensure_visible(p, main.hud.free_rect())


## An order played in the learning game, remembered for the lesson.
func note(method: String, args: Array) -> void:
	seen[method] = true
	if method == "hero_move" and not args.is_empty():
		seen["move_%d" % int(args[0])] = true


## First chapter: only the orders it teaches are played ("": allowed). The rest is refused with
## a word, and the lesson shows the way again. « Quitter la leçon » frees the game.
func hold(method: String, args: Array) -> String:
	var t := main.tutorial
	if not main.learning or main.game == null or not t.running() or t.idx < 0 or t.idx >= t.steps.size():
		return ""
	if t.steps[t.idx].get("hire", false) and method == "end_turn" and _can_hire():   # the recruit before the turn ends
		t.nudge()
		return "Pas encore : recrutez d'abord une compagnie à votre capitale."
	if t.steps[t.idx].ch != 0:
		return ""
	var lead := _lead()
	match method:
		"assign_company":
			if args.size() >= 2 and int(args[1]) == int(lead.id):
				return ""
		"hero_move":
			if args.size() >= 2 and int(args[0]) == int(lead.id) and int(args[1]) == main.learn_camp:
				return ""
		"battle":
			if not args.is_empty() and int(args[0]) == main.learn_camp:
				return ""
	t.nudge()
	return "Pas encore : suivez la leçon, ou quittez-la pour jouer librement."


## A company can still be raised in the capital this turn.
func _can_hire() -> bool:
	var g := main.game
	var me := main.acting_house
	var cap: int = g.capital_of(me)
	return cap >= 0 and g.players[me].pending.is_empty() and g.recruitable_types().any(func(t: String) -> bool: return g.recruit_reason(me, cap, t) == "")


## The hero the lesson leads with: the Stratège, else the first one.
func _lead() -> Dictionary:
	var mine: Array = main.game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house)
	for h: Dictionary in mine:
		if h.type == "str":
			return h
	return mine[0] if not mine.is_empty() else {"id": -1, "type": "str", "prov": -1}


## The other hero, for the free chapter.
func _mate() -> Dictionary:
	var lead := _lead()
	for h: Dictionary in main.game.heroes:
		if h.fac == main.acting_house and h.id != lead.id:
			return h
	return {}


# --- Where things are on screen, for the lesson ----------------------------------------------

func _on(c: Control) -> Rect2:
	return c.get_global_rect() if c != null and is_instance_valid(c) and c.is_visible_in_tree() else Rect2()


func _prov(p: int) -> Rect2:
	return main.map.screen_rect(p) if p >= 0 and main.map else Rect2()


## The point of province p a click lands on, as a small rect.
func _spot(p: int) -> Rect2:
	return Rect2(main.map.to_screen(main.game.provinces[p].pos) - Vector2(6, 6), Vector2(12, 12)) if p >= 0 and main.map else Rect2()


## The hero's figure in the line of heroes.
func _figure(hid: int) -> Rect2:
	for f: HeroFigure in main.hud.bench.figures:
		if f.id == hid:
			return _on(f)
	return Rect2()


## An order of the ring around what is chosen, by the start of its name or its icon.
func _token(name: String, icon := "") -> Rect2:
	for t: CommandTile in main.hud.ring.tokens:
		if t.is_visible_in_tree() and (t.caption.begins_with(name) or (icon != "" and t.icon == icon)):
			return t.get_global_rect()
	return Rect2()


func _chosen(hid: int) -> bool:
	return main.sel_kind == "hero" and main.sel_hero == hid


## First control of the open screen that `pick` takes, depth first; null if none.
func _in_screen(pick: Callable) -> Control:
	var s := main.windows.current()
	if s == null or s.root == null:
		return null
	var stack: Array[Node] = [s.root]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Control and (n as Control).is_visible_in_tree() and pick.call(n):
			return n as Control
		stack.append_array(n.get_children())
	return null


## The screen's « Retour », for a step that waits on the map.
func _back() -> Dictionary:
	var b := _in_screen(func(n: Control) -> bool: return n is CommandTile and (n as CommandTile).caption == "Retour")
	return {"say": "Revenez à la carte.", "target": _on(b), "hand": "tap"}


func _whole(rects: Array) -> Rect2:
	var r := Rect2()
	for x: Rect2 in rects:
		if x.has_area():
			r = x if not r.has_area() else r.merge(x)
	return r


# --- The steps -------------------------------------------------------------------------------

## Three chapters: the first fight (guided, only its orders), reinforcing (guided), the realm
## (free goals). Each step is done on the game's state, so an undo brings it back.
func steps() -> Array:
	var g := main.game
	var me := main.acting_house
	var cap: int = g.capital_of(me)
	var camp := main.learn_camp
	var lead_id: int = _lead().id
	var who: String = GameData.HERO_TYPES[_lead().type].n
	var cname: String = g.provinces[cap].name if cap >= 0 else "votre capitale"
	var kname: String = g.provinces[camp].name if camp >= 0 else "la province voisine"
	var phone := main.hud.phone
	var lead := func() -> Dictionary: return main.game.hero(lead_id)
	var pick_hero := func(say: String) -> Dictionary:
		return {"say": say, "target": _figure(lead_id), "hand": "tap"}
	var armies := func() -> bool: return main.windows.open_key == "armies"
	var battle := func() -> bool: return main.windows.open_key == "battle"
	var garrison := func(n: Control) -> bool:
		if not (n is UnitCard) or not n.has_meta("company"):
			return false
		var u: Dictionary = main.game.unit(int(n.get_meta("company")))
		return not u.is_empty() and u.fac == me and not u.has("hero") and int(u.prov) == int(lead.call().prov)
	var st := []
	st.append({"ch": 0, "prov": cap, "did": "votre %s est choisi." % who,
		"why": "Vos héros font tout : ils voyagent, combattent, gagnent de l'Influence. Chacun joue 1 fois par tour : 2 actions à la suite, sans dépenser vos Actions d'Autorité. Les cœurs sont ses points de vie.",
		"own": func() -> bool: return _chosen(lead_id) or armies.call(),
		"guide": pick_hero.bind("Tout passe par vos héros. %s votre %s." % ["Touchez" if phone else "Choisissez", who])})
	st.append({"ch": 0, "prov": cap, "did": "votre %s commande une compagnie." % who,
		"why": "Vos compagnies commencent en garnison : elles défendent la capitale. Un héros en commande 3, le Stratège 4. Les lui confier est gratuit, et elles partent avec lui.",
		"own": func() -> bool: return not main.game.attached_to(lead_id).is_empty(),
		"guide": func() -> Dictionary:
			if armies.call():
				var card := _in_screen(garrison)
				var mine := func(n: Control) -> bool: return n.get_meta("hero", -1) == lead_id
				var shown := main.windows.current()
				if phone and shown is CampScreen and (shown as CampScreen)._who != "h%d" % lead_id and not ((shown as CampScreen)._who == "" and _chosen(lead_id)):
					return {"say": "Touchez votre %s pour voir ses compagnies." % who, "target": _on(_in_screen(mine)), "hand": "tap"}
				if phone:
					return {"say": "Touchez une compagnie : votre %s la prend." % who, "target": _on(card), "also": [_on(_in_screen(mine))], "hand": "tap"}
				var band := _in_screen(func(n: Control) -> bool: return n is DyedBand and mine.call(n))
				var slot: Control = null
				if band:
					for c: Node in band.find_children("*", "DropSlot", true, false):
						slot = c as Control
						break
				var posted: Array = card.get_parent().get_children().filter(func(n: Node) -> bool: return garrison.call(n)) if card else []
				return {"say": "Glissez une compagnie de la garnison sur votre %s." % who, "target": _on(band), "also": [_whole(posted.map(func(n: Control) -> Rect2: return _on(n)))], "from": _on(card), "to": _on(slot), "hand": "drag"}
			if main.windows.is_open():
				return _back()
			if _chosen(lead_id):
				return {"say": "Ouvrez son Armée : il y prend des compagnies.", "target": _token("Armée"), "hand": "tap"}
			return pick_hero.call("Choisissez votre %s." % who)})
	st.append({"ch": 0, "prov": camp, "did": "votre %s est à %s avec son armée." % [who, kname],
		"why": "« Voyager » éclaire les provinces à portée : 3 au plus. Les compagnies du héros partent avec lui ; seules, elles ne bougent pas. Des troupes étrangères arrêtent la marche.",
		"own": func() -> bool: return int(lead.call().get("prov", -1)) == camp,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			if main.mode == "hero_move" and main.mode_hero == lead_id:
				if phone and main.hud.ring.go and main.hud.ring.go.is_visible_in_tree():
					return {"say": "Touchez « Voyager » pour partir.", "target": _on(main.hud.ring.go), "hand": "tap"}
				return {"say": "%s %s, où campent les Routiers." % ["Touchez" if phone else "Cliquez sur", kname], "target": _prov(camp), "also": [_prov(cap)], "from": _spot(cap), "to": _spot(camp), "hand": "drag"}
			if _chosen(lead_id):
				return {"say": "Choisissez « Voyager ».", "target": _token("Voyager"), "hand": "tap"}
			return pick_hero.call("Choisissez votre %s." % who)})
	st.append({"ch": 0, "prov": camp,
		"why": "« Attaquer » apparaît quand un ennemi est dans la même province, avec vos chances de victoire. Le héros qui commande ajoute +2, le Stratège +3.",
		"own": battle,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			var r := _token("Attaquer", "attack")
			if r.has_area():
				return {"say": "Attaquez : le jeton montre vos chances.", "target": r, "hand": "tap"}
			return pick_hero.call("Choisissez votre %s, à %s." % [who, kname])})
	st.append({"ch": 0, "prov": camp, "did": "%s est libérée des Routiers." % kname,
		"why": "Une bataille lancée ne s'annule pas. « Calcul » montre le détail des forces.",
		"own": func() -> bool: return camp < 0 or not main.game.units_in(camp).any(func(u: Dictionary) -> bool: return u.fac == "routiers"),
		"guide": func() -> Dictionary:
			var seal := _in_screen(func(n: Control) -> bool: return n is WaxSeal)
			return {"say": "%s le sceau : il lance le dé. Ici, la victoire est sûre." % ("Touchez" if phone else "Cliquez sur"), "target": _on(seal), "hand": "tap"}})
	st.append({"ch": 1, "prov": cap, "did": "votre recrue arrive au prochain tour.", "hire": true,
		"why": "Recruter se fait dans une capitale : 1 Action et des Richesses. La compagnie arrive au début de votre prochain tour.",
		"own": func() -> bool: return not main.game.players[me].pending.is_empty() or main.game.turn > 1,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			var hand := main.hud.hand
			if hand.recruiting:
				if phone and hand._hire and hand._hire.is_visible_in_tree() and hand._pick != "":
					return {"say": "Touchez « Recruter » pour confirmer.", "target": _on(hand._hire), "hand": "tap"}
				var cards: Array = hand.cards.map(func(c: UnitCard) -> Rect2: return _on(c))
				return {"say": "Choisissez une compagnie à recruter.", "target": _whole(cards), "to": cards[0] if not cards.is_empty() else Rect2(), "hand": "tap"}
			if main.hud.ring.place() == cap and main.sel_kind == "prov":
				return {"say": "Recrutez : c'est votre seconde Action.", "target": _token("Recruter"), "hand": "tap"}
			var home := _on(main.hud.corner.home)
			return {"say": "Revenez à %s, votre capitale." % cname, "target": home if home.has_area() else _prov(cap), "hand": "tap"}})
	st.append({"ch": 1, "did": "un nouveau tour commence.",
		"why": "Les pièces montrent vos Actions : 2 par tour. %s annule un ordre joué sans dé. Pendant la leçon, les autres maisons ne jouent pas." % Keybinds.first_label("undo"),
		"own": func() -> bool: return main.game.turn > 1,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			return {"say": "Finissez le tour avec le sceau.", "target": _on(main.hud.corner.seal), "hand": "tap"}})
	st.append({"ch": 1, "prov": cap, "manual": true,
		"why": "Une recrue rejoint seule un héros sur place s'il a de la place, sinon elle attend dans la province.",
		"guide": func() -> Dictionary: return {"say": "Votre recrue est arrivée à %s." % cname if seen.has("recruit") else "Nouveau tour : vos Actions sont revenues.", "target": _prov(cap)}})
	var mate := _mate()
	var mate_id: int = mate.get("id", -1)
	var mate_n: String = GameData.HERO_TYPES[mate.type].n if not mate.is_empty() else "autre héros"
	var realm := "Jouez librement : ces trois objectifs ferment la leçon. Sept maisons neutres peuvent se rallier à vous : envoyez dans leur capitale un Diplomate, ou un Champion sans armée. Palier 3 : une compagnie offerte. Palier 5 : une alliance. Palier 10 : leurs provinces. Une quête apparaît tous les 3 tours : sa marque est sur la carte."
	st.append({"ch": 2, "goal": "Ouvrez Influence : les maisons neutres.", "why": realm,
		"own": func() -> bool:
			if main.windows.open_key == "inf":
				seen["inf"] = true
			return seen.has("inf")})
	st.append({"ch": 2, "goal": "Faites voyager votre %s." % mate_n, "why": realm,
		"own": func() -> bool: return mate_id < 0 or seen.has("move_%d" % mate_id)})
	st.append({"ch": 2, "goal": "Allez jusqu'au tour 3 : une quête apparaît.", "why": realm,
		"own": func() -> bool: return main.game.turn >= 3})
	return st


## « Leçon » in the settings and the pause: resumes it in a learning game, otherwise starts one.
func start_from_settings() -> void:
	main.windows.close()
	if main.game != null:
		start_tutorial()
	else:
		main.setup.open()
		start()
