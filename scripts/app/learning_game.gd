class_name LearningGame
extends RefCounted
## Learning game and its guided tour: offering it, starting it, the tutorial steps
## (checked on the game state and on learn.seen), and turning it into a free game.

## The main screen.
var main: Main
var next_game := false  # the next _start_game makes a learning game
var seen := {}         # what the player did in the learning game ("recruit", "move_3", "inf"…), for the lesson
const CHAPTERS := [{"n": "Bienvenue", "intro": true, "strict": true}, {"n": "Chasser les Routiers", "strict": true}, {"n": "Le royaume", "free": true}]


func _init(m: Main) -> void:
	main = m


## First solo game (« ne plus demander » aside): offers the learning game instead of this one.
func offer(force := false) -> void:
	if main.learning or main.tutorial.running() or main.net.is_online() or (not force and (not main.settings.tutorial_ask or main.settings.tutorial_done or not main.settings_io)):
		return
	var never := CheckBox.new()
	never.text = tr("Ne plus demander")
	never.tooltip_text = tr("Ne plus demander\nLa partie d'apprentissage reste sur l'écran titre.")
	var keep := func() -> void:
		if never.button_pressed:
			main.prefs.set_value("tutorial_ask", false)
	main.ask.show("tutorial", tr("Apprendre en jouant ?"), tr("Trois courts chapitres sur vos terres, avec la maison et les héros choisis : la table et les façons de gagner, la chasse aux Routiers, puis le royaume à votre rythme. La partie que vous venez de commencer sera abandonnée."),
		[Order.make("play", tr("Jouer"), tr("Continue la partie commencée."), keep), Order.make("tutorial", tr("Apprendre"), tr("Commence la partie d'apprentissage."), func() -> void:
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
		main.snack(tr("Quittez d'abord la partie en ligne."), "warn")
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
		main.snack(tr("La leçon se joue dans la partie d'apprentissage, depuis l'écran titre."), "info")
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
	var answers: Array[Order] = [Order.make("title", tr("Écran titre"), tr("Quitte la partie d'apprentissage, qui n'est pas enregistrée."), main.leave_game.bind("main"))]
	if not completed:
		answers.append(Order.make("tutorial", tr("Reprendre"), tr("Revient à la première étape inachevée."), start_tutorial))
	answers.append(Order.make("map", tr("Partie libre"), tr("Ouvre toute la carte : les autres maisons jouent et la partie s'enregistre."), make_free))
	main.ask.show("tutorial", tr("Leçon terminée") if completed else tr("Leçon quittée"), tr("Continuez cette partie sur toute la carte ou revenez à l'écran titre."), answers)


## The learning game becomes an ordinary solo game: whole map, the other houses play, saved.
func make_free() -> void:
	if main.game == null or not main.learning:
		return
	main.learning = false
	main.game.learn_camp = -1
	main.game.learn_pid = ""
	main.tutorial.stop(false, true)
	for pid: Variant in main.house_control:
		if main.house_control[pid] == "idle":
			main.house_control[pid] = "ai"
	main.game_id = main.new_game_id()
	main.save_store.saved_turn = -1
	main.map.scope = {}
	main.game.log_msg("La partie devient libre : les autres maisons entrent en jeu.", "", -1, "turn")
	main.snack(tr("Partie libre : toute la carte est ouverte et les autres maisons jouent."), "ok")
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
## (a free chapter: any screen but the one of the goal shown).
func tutorial_busy() -> bool:
	if main.ask.is_open() or main.dice_table.is_open() or main.fights.playing() or main.turns.ai_running or not main.my_turn():
		return true
	if not main.windows.is_open():
		return false
	var t := main.tutorial
	if t._focus >= 0 and t._focus < t.steps.size() and t.steps[t._focus].get("screen", "") == main.windows.open_key:
		return false
	return t.free_chapter() or main.windows.open_key not in ["armies", "battle"]


## Each step: the Hud visible (H may have hidden it), the place it is about on screen.
func on_tutorial_step(i: int) -> void:
	if main.game == null or i < 0 or i >= main.tutorial.steps.size():
		return
	main.hud.show_all(true)
	main.counsel_flow.check.call_deferred()   # the hints held back while the lesson guided
	var p: int = main.tutorial.steps[i].get("prov", -1)
	if p >= 0 and main.map and not main.windows.is_open():
		main.map.ensure_visible(p, main.hud.free_rect())


## An order played in the learning game, remembered for the lesson.
func note(method: String, args: Array) -> void:
	seen[method] = true
	if method == "hero_move" and not args.is_empty():
		seen["move_%d" % int(args[0])] = true


## Orders of a hero that spend its actions, besides a journey.
const LEAD_ACTS := ["duel", "do_quest"]


## After an order the lesson lets through: one that leaves no Action for the battle is undone.
func after(method: String) -> void:
	var t := main.tutorial
	if not main.learning or not t.running() or t.idx < 0 or t.idx >= t.steps.size() or not t.chapters[t.steps[t.idx].ch].get("strict", false):
		return
	var camp := main.learn_camp
	var routiers := camp >= 0 and main.game.units_in(camp).any(func(u: Dictionary) -> bool: return u.fac == "routiers")
	if method != "battle" and routiers and int(main.game.players[main.acting_house].acts) < 1 and main.undo.can_undo():
		main.undo.undo_last()
		t.nudge()
		main.snack(tr("Annulé : gardez une Action d'Autorité pour la bataille contre les Routiers."), "warn")


## Guided chapters: only what would break the lesson is refused, with a word, and the lesson
## shows the way again (the turn ending, the lead hero going elsewhere or spending his actions).
## The rest is played. « Quitter la leçon » frees the game.
func hold(method: String, args: Array) -> String:
	var t := main.tutorial
	if not main.learning or main.game == null or not t.running() or t.idx < 0 or t.idx >= t.steps.size():
		return ""
	if not t.chapters[t.steps[t.idx].ch].get("strict", false):
		return ""
	var lead := _lead()
	var why := ""
	if method == "end_turn":
		why = tr("Pas encore : chassez d'abord les Routiers, ou quittez la leçon pour jouer librement.")
	elif method == "hero_move" and args.size() >= 2 and int(args[0]) == int(lead.id) and int(args[1]) != main.learn_camp:
		why = tr("Pas encore : votre %s doit aller à %s, où campent les Routiers.") % [tr(GameData.HERO_TYPES[lead.type].n), main.game.provinces[main.learn_camp].name]
	elif method in LEAD_ACTS and not args.is_empty() and int(args[0]) == int(lead.id):
		why = tr("Pas encore : gardez les actions de votre %s pour le voyage.") % tr(GameData.HERO_TYPES[lead.type].n)
	if why == "":
		return ""
	t.nudge()
	return why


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
	var b := _in_screen(func(n: Control) -> bool: return n is CommandTile and (n as CommandTile).caption == tr("Retour"))
	return {"say": tr("Revenez à la carte."), "target": _on(b), "hand": "tap"}


func _whole(rects: Array) -> Rect2:
	var r := Rect2()
	for x: Rect2 in rects:
		if x.has_area():
			r = x if not r.has_area() else r.merge(x)
	return r


# --- The steps -------------------------------------------------------------------------------

## Three chapters: the table and how to win (read, step by step), the first fight (guided, only
## its orders), the realm (free goals, each with its guide on demand). Each step is done on the
## game's state, so an undo brings it back; « back » steps back where it can.
func steps() -> Array:
	var g := main.game
	var me := main.acting_house
	var cap: int = g.capital_of(me)
	var camp := main.learn_camp
	var lead_id: int = _lead().id
	var who: String = tr(GameData.HERO_TYPES[_lead().type].n)
	var cname: String = g.provinces[cap].name if cap >= 0 else tr("votre capitale")
	var kname: String = g.provinces[camp].name if camp >= 0 else tr("la province voisine")
	var phone := main.hud.phone
	var lead := func() -> Dictionary: return main.game.hero(lead_id)
	var pick_hero := func(say: String) -> Dictionary:
		return {"say": say, "target": _figure(lead_id), "also": [_on(main.hud.bench)], "hand": "tap"}
	var armies := func() -> bool: return main.windows.open_key == "armies"
	var battle := func() -> bool: return main.windows.open_key == "battle"
	var garrison := func(n: Control) -> bool:
		if not (n is UnitCard) or not n.has_meta("company"):
			return false
		var u: Dictionary = main.game.unit(int(n.get_meta("company")))
		return not u.is_empty() and u.fac == me and not u.has("hero") and int(u.prov) == int(lead.call().prov)
	var st := []
	var hud := main.hud
	var rank := func() -> Rect2: return _on(hud.pill) if phone else _on(hud.banners)
	var intro := [
		[tr("Le trône d'Almyr est vacant. Vous dirigez %s, et la partie dure 20 tours.") % g.the(me), func() -> Rect2: return _on(hud.purse) if phone else _on(hud.track),
			tr("Chaque tour, les maisons jouent l'une après l'autre ; les dés du premier tour fixent l'ordre.")],
		[tr("Deux façons de gagner : avoir le plus de Prestige à la fin du tour 20, ou tenir 7 des 12 capitales à la fin de votre tour."), rank,
			tr("Pour la victoire militaire, les capitales de vos maisons alliées comptent aussi. En cas d'égalité de Prestige, on compare les alliances, puis les capitales.")],
	]
	for e: Array in intro:
		var aim: Callable = e[1]
		st.append({"ch": 0, "manual": true, "why": e[2], "guide": func() -> Dictionary: return {"say": e[0], "target": aim.call() if aim.is_valid() else Rect2()}})
	st.append({"ch": 1, "prov": cap, "did": tr("votre %s est choisi.") % who,
		"why": tr("Vos héros agissent pour vous : ils voyagent, combattent et gagnent de l'Influence. Chacun joue une fois par tour : 2 actions d'affilée, sans coûter d'Action d'Autorité. Les cœurs indiquent ses points de vie."),
		"own": func() -> bool: return _chosen(lead_id) or armies.call(),
		"guide": pick_hero.bind(tr("Vos héros sont en bas de l'écran, et tout passe par eux. %s votre %s.") % [tr("Touchez") if phone else tr("Choisissez"), who])})
	var undo_ok := func() -> bool: return main.undo.can_undo()
	var undo := func() -> void:
		main.windows.close()
		main.undo.undo_last()
	st.append({"ch": 1, "prov": cap, "did": tr("votre %s commande une compagnie.") % who,
		"back_ok": func() -> bool: return true,
		"back": func() -> void:
			main.windows.close()
			main.select_province(cap, false),
		"why": tr("Vos compagnies commencent en garnison, pour défendre la capitale. Un héros peut en commander 3, le Stratège 4. Les lui confier ne coûte rien, et elles le suivent dans ses voyages."),
		"own": func() -> bool: return not main.game.attached_to(lead_id).is_empty(),
		"guide": func() -> Dictionary:
			if armies.call():
				var card := _in_screen(garrison)
				var mine := func(n: Control) -> bool: return n.get_meta("hero", -1) == lead_id
				var shown := main.windows.current()
				if phone and shown is CampScreen and (shown as CampScreen)._who != "h%d" % lead_id and not ((shown as CampScreen)._who == "" and _chosen(lead_id)):
					return {"say": tr("Touchez votre %s pour voir ses compagnies.") % who, "target": _on(_in_screen(mine)), "hand": "tap"}
				if phone:
					return {"say": tr("Touchez une compagnie : votre %s en prend le commandement.") % who, "target": _on(card), "also": [_on(_in_screen(mine))], "hand": "tap"}
				var band := _in_screen(func(n: Control) -> bool: return n is DyedBand and mine.call(n))
				var slot: Control = null
				if band:
					for c: Node in band.find_children("*", "DropSlot", true, false):
						slot = c as Control
						break
				var posted: Array = card.get_parent().get_children().filter(func(n: Node) -> bool: return garrison.call(n)) if card else []
				return {"say": tr("Glissez une compagnie de la garnison sur votre %s.") % who, "target": _on(band), "also": [_whole(posted.map(func(n: Control) -> Rect2: return _on(n)))], "from": _on(card), "to": _on(slot), "hand": "drag"}
			if main.windows.is_open():
				return _back()
			if _chosen(lead_id):
				return {"say": tr("Ouvrez son armée pour lui confier des compagnies."), "target": _token(tr("Armée")), "hand": "tap"}
			return pick_hero.call("Choisissez votre %s." % who)})
	st.append({"ch": 1, "prov": camp, "did": tr("votre %s est à %s avec son armée.") % [who, kname], "back_ok": undo_ok, "back": undo,
		"why": tr("« Voyager » éclaire les provinces que le héros peut atteindre, jusqu'à 3 de distance. Ses compagnies voyagent avec lui ; sans héros, elles restent sur place. Des troupes étrangères arrêtent le trajet."),
		"own": func() -> bool: return int(lead.call().get("prov", -1)) == camp,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			if main.mode == "hero_move" and main.mode_hero == lead_id:
				if phone and main.hud.ring.go and main.hud.ring.go.is_visible_in_tree():
					return {"say": tr("Touchez « Voyager » pour partir."), "target": _on(main.hud.ring.go), "hand": "tap"}
				return {"say": tr("%s %s, où campent les Routiers.") % [tr("Touchez") if phone else tr("Cliquez sur"), kname], "target": _prov(camp), "also": [_prov(cap)], "from": _spot(cap), "to": _spot(camp), "hand": "drag"}
			if _chosen(lead_id):
				return {"say": tr("Choisissez « Voyager »."), "target": _token(tr("Voyager")), "hand": "tap"}
			return pick_hero.call("Choisissez votre %s." % who)})
	st.append({"ch": 1, "prov": camp, "back_ok": undo_ok, "back": undo,
		"why": tr("« Attaquer » apparaît quand un ennemi est dans votre province ; le jeton donne vos chances. Le héros qui commande ajoute +2, le Stratège +3."),
		"own": battle,
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			var r := _token(tr("Attaquer"), "attack")
			if r.has_area():
				return {"say": tr("Attaquez : cela coûte 1 Action d'Autorité (une pièce)."), "target": r, "also": [] if phone else [_on(main.hud.corner.coins)], "hand": "tap"}
			return pick_hero.call(tr("Choisissez votre %s, à %s.") % [who, kname])})
	st.append({"ch": 1, "prov": camp, "did": tr("%s est libérée des Routiers.") % kname,
		"back_ok": func() -> bool: return main.windows.open_key == "battle",
		"back": func() -> void: main.windows.close(),
		"why": tr("Une bataille lancée ne s'annule pas. « Calcul » montre le détail des forces."),
		"own": func() -> bool: return camp < 0 or not main.game.units_in(camp).any(func(u: Dictionary) -> bool: return u.fac == "routiers"),
		"guide": func() -> Dictionary:
			var seal := _in_screen(func(n: Control) -> bool: return n is WaxSeal)
			return {"say": tr("%s le sceau pour lancer le dé. Cette fois, la victoire est assurée.") % (tr("Touchez") if phone else tr("Cliquez sur")), "target": _on(seal), "hand": "tap"}})
	var mate := _mate()
	var mate_id: int = mate.get("id", -1)
	var mate_n: String = tr(GameData.HERO_TYPES[mate.type].n) if not mate.is_empty() else tr("autre héros")
	var realm := {
		"recruit": tr("On recrute dans une capitale, pour 1 Action d'Autorité et des Richesses. La compagnie arrive au début de votre prochain tour."),
		"inf": tr("Sept maisons neutres peuvent se rallier à vous. Pour gagner de l'Influence auprès d'elles, envoyez dans leur capitale un Diplomate, ou un Champion sans armée. Palier 3 : elles vous offrent une compagnie. Palier 5 : elles s'allient à vous. Palier 10 : leurs provinces sont à vous."),
		"move": tr("« Voyager » éclaire les provinces à portée, jusqu'à 3 de distance. Chaque héros joue une fois par tour."),
		"end": tr("Les Actions d'Autorité non dépensées sont perdues à la fin du tour. Pendant la leçon, les autres maisons ne jouent pas."),
		"quest": tr("Une quête apparaît tous les 3 tours, et sa marque est sur la carte. Un héros qui commence son tour sur place l'accomplit avec ses 2 actions : +3 Prestige et un bonus."),
	}
	var back_map := func() -> Dictionary: return _back() if main.windows.is_open() else {}
	st.append({"ch": 2, "prov": cap, "goal": tr("Recrutez une compagnie à %s.") % cname, "did": tr("votre compagnie arrive au prochain tour."), "why": realm.recruit,
		"own": func() -> bool: return not main.game.players[me].pending.is_empty() or (main.game.turn > 1 and seen.has("recruit")),
		"guide": func() -> Dictionary:
			if main.windows.is_open():
				return _back()
			var hand := main.hud.hand
			if hand.recruiting:
				if phone and hand._hire and hand._hire.is_visible_in_tree() and hand._pick != "":
					return {"say": tr("Touchez « Recruter » pour confirmer."), "target": _on(hand._hire), "hand": "tap"}
				var cards: Array = hand.cards.map(func(c: UnitCard) -> Rect2: return _on(c))
				return {"say": tr("Choisissez une compagnie à recruter."), "target": _whole(cards), "to": cards[0] if not cards.is_empty() else Rect2(), "hand": "tap"}
			if main.hud.ring.place() == cap and main.sel_kind == "prov":
				return {"say": tr("Choisissez « Recruter » : 1 Action d'Autorité et des Richesses."), "target": _token(tr("Recruter")), "hand": "tap"}
			var home := _on(main.hud.corner.home)
			return {"say": ((tr("Choisissez %s, votre capitale : la tour en bas à gauche.") if main.hud.phone else tr("Choisissez %s, votre capitale : la tour près du sceau.")) if home.has_area() else tr("Choisissez %s, votre capitale.")) % cname, "target": home if home.has_area() else _prov(cap), "hand": "tap"}})
	st.append({"ch": 2, "goal": tr("Ouvrez Influence : les maisons neutres."), "did": tr("voici les maisons à rallier."), "why": realm.inf,
		"own": func() -> bool:
			if main.windows.open_key == "inf":
				seen["inf"] = true
			return seen.has("inf"),
		"guide": func() -> Dictionary:
			var b := back_map.call() as Dictionary
			return b if not b.is_empty() else {"say": tr("Ouvrez Influence : la couronne de laurier, en bas.") if phone else tr("Ouvrez Influence : la couronne de laurier, %s (touche %s).") % [tr("à gauche") if main.hud.screens.vertical else tr("en bas"), Keybinds.first_label("p_inf")], "target": _on(main.hud.screens.tile("inf")), "hand": "tap"}})
	st.append({"ch": 2, "goal": tr("Faites voyager votre %s.") % mate_n, "did": tr("votre %s a voyagé.") % mate_n, "why": realm.move,
		"own": func() -> bool: return mate_id < 0 or seen.has("move_%d" % mate_id),
		"guide": func() -> Dictionary:
			var b := back_map.call() as Dictionary
			if not b.is_empty():
				return b
			if main.mode == "hero_move" and main.mode_hero == mate_id:
				if phone and main.hud.ring.go and main.hud.ring.go.is_visible_in_tree():
					return {"say": tr("Touchez « Voyager » pour partir."), "target": _on(main.hud.ring.go), "hand": "tap"}
				return {"say": tr("%s une province éclairée.") % (tr("Touchez") if phone else tr("Cliquez sur")), "target": Rect2()}
			if _chosen(mate_id):
				return {"say": tr("Choisissez « Voyager »."), "target": _token(tr("Voyager")), "hand": "tap"}
			return {"say": tr("Choisissez votre %s.") % mate_n, "target": _figure(mate_id), "hand": "tap"}})
	st.append({"ch": 2, "goal": tr("Finissez le tour avec le sceau."), "did": tr("un nouveau tour commence."), "why": realm.end,
		"own": func() -> bool: return main.game.turn > 1,
		"guide": func() -> Dictionary:
			var b := back_map.call() as Dictionary
			return b if not b.is_empty() else {"say": tr("Le sceau termine votre tour. Pendant la leçon, les autres maisons attendent."), "target": _on(main.hud.corner.seal), "hand": "tap"}})
	st.append({"ch": 2, "goal": tr("Accomplissez la quête du tour 3."), "screen": "quest", "did": tr("quête accomplie : +3 Prestige."), "why": realm.quest,
		"own": func() -> bool: return seen.has("do_quest"),
		"guide": func() -> Dictionary: return _quest_guide(me, phone)})
	return st


## The player's open quest in the learning game; {} before turn 3.
func _quest(me: String) -> Dictionary:
	for q: Dictionary in main.game.quests:
		if q.kind == "prov" and not q.closed and q.get("for", "") == me and not q.done.has(me):
			return q
	return {}


## Last goal: wait for the quest, send a hero there, spend his 2 actions on it.
func _quest_guide(me: String, phone: bool) -> Dictionary:
	var g := main.game
	var seal := _on(main.hud.corner.seal)
	var q := _quest(me)
	if main.windows.open_key == "quest":
		var scr: GameScreen = main.windows.current()
		if str(scr.get("_gain")) == "":
			var last: Array[Control] = [null]   # the last reward: the bubble finds room beside it
			_in_screen(func(n: Control) -> bool:
				if n is PickRow or (n is Button and (n as Button).toggle_mode):
					last[0] = n
				return false)
			return {"say": tr("Choisissez une récompense pour le héros, celle-ci par exemple."), "target": _on(last[0]), "hand": "tap"}
		var go := _in_screen(func(n: Control) -> bool: return n is WaxSeal)
		return {"say": tr("%s le sceau : le héros part en quête.") % (tr("Touchez") if phone else tr("Cliquez sur")), "target": _on(go), "hand": "tap"}
	if main.windows.is_open():
		return _back()
	if q.is_empty():
		return {"say": tr("Finissez le tour avec le sceau : la quête apparaît au tour 3."), "target": seal, "hand": "tap"}
	var at: int = q.prov
	var place: String = g.provinces[at].name
	var mine: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me)
	for h: Dictionary in mine:
		if int(h.prov) == at and g.quest_reason(me, h.id) == "":
			if _chosen(h.id):
				return {"say": tr("Choisissez « Quête » : elle prend les 2 actions du héros."), "target": _token(tr("Quête"), "quest"), "hand": "tap"}
			return {"say": tr("Choisissez %s, à %s, où est la quête.") % [h.name, place], "target": _figure(h.id), "also": [_prov(at)], "hand": "tap"}
	var there := mine.any(func(h: Dictionary) -> bool: return int(h.prov) == at)
	for h: Dictionary in mine:
		if not there and g.hero_move_reason(me, h.id, at) == "":
			if main.mode == "hero_move" and main.mode_hero == h.id:
				if phone and main.hud.ring.go and main.hud.ring.go.is_visible_in_tree():
					return {"say": tr("Touchez « Voyager » pour partir."), "target": _on(main.hud.ring.go), "hand": "tap"}
				return {"say": tr("%s %s : la marque de la quête.") % [tr("Touchez") if phone else tr("Cliquez sur"), place], "target": _prov(at), "from": _spot(int(h.prov)), "to": _spot(at), "hand": "drag"}
			if _chosen(h.id):
				return {"say": tr("Choisissez « Voyager » vers %s.") % place, "target": _token(tr("Voyager")), "hand": "tap"}
			return {"say": tr("Envoyez %s à %s, où est la quête.") % [h.name, place], "target": _figure(h.id), "also": [_prov(at)], "hand": "tap"}
	return {"say": tr("Finissez le tour : au prochain, votre héros à %s accomplira la quête.") % place, "target": seal, "also": [_prov(at)], "hand": "tap"}


## « Leçon » in the settings and the pause: resumes it in a learning game, otherwise starts one.
func start_from_settings() -> void:
	main.windows.close()
	if main.game != null:
		start_tutorial()
	else:
		main.setup.open()
		start()
