class_name LearningGame
extends RefCounted
## Learning game and its guided tour: offering it, starting it, the tutorial steps
## (checked on the game state and on learn.seen), and turning it into a free game.

## The main screen.
var main: Main
var next_game := false  # the next _start_game makes a learning game
var seen := {}         # what the player did in the learning game ("recruit", "prov_12"…), for the tutorial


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
	main.ask.show("tutorial", "Apprendre en jouant ?", "Onze étapes guidées sur vos terres, avec la maison et les héros choisis, face à une bande de Routiers. Environ 5 minutes. La partie que vous venez de commencer sera abandonnée.",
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


## The guided tour, in a learning game only; resumes at the first step not done.
func start_tutorial() -> void:
	if main.game == null or not main.learning:
		main.snack("La leçon se joue dans la partie d'apprentissage, depuis l'écran titre.", "info")
		return
	main.windows.close()
	main.hud.show_all(true)
	main.tutorial.set_steps(steps())
	main.tutorial.start(main.tutorial.first_open())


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


## A screen, a sheet or the dice table over the game: the lesson steps aside.
func tutorial_busy() -> bool:
	return main.windows.is_open() or main.ask.is_open() or main.dice_table.is_open() or main.fights.playing()


## Each step: the Hud visible (H may have hidden it), the province it is about on screen.
func on_tutorial_step(i: int) -> void:
	if main.game == null or i < 0 or i >= main.tutorial.steps.size():
		return
	var s: Dictionary = main.tutorial.steps[i]
	main.hud.show_all(true)
	if s.has("prov") and s.prov >= 0 and main.map:
		main.map.ensure_visible(s.prov, main.hud.free_rect())


## The steps: text, element shown, gesture expected. A gesture is checked on the game's state
## or on orders really played (seen), so it counts whenever and in whatever order it is made.
func steps() -> Array:
	var cap: int = main.game.capital_of(main.acting_house)
	var camp := main.learn_camp
	var cname: String = main.game.provinces[cap].name if cap >= 0 else "votre capitale"
	var kname: String = main.game.provinces[camp].name if camp >= 0 else "la province voisine"
	var prov_r := func(p: Variant) -> Variant: return main.map.screen_rect(p) if p >= 0 and main.map else Rect2()
	var order := func(p: int, name: String) -> Rect2:   # the place, then its counter once chosen
		if main.hud.ring.place() == p:
			for t in main.hud.ring.tokens:
				if t.visible and t.caption.begins_with(name):
					return t.get_global_rect()
		return prov_r.call(p)
	var cards := func() -> Rect2:
		var r := Rect2()
		for c in main.hud.hand.cards:
			r = c.get_global_rect() if not r.has_area() else r.merge(c.get_global_rect())
		return r if r.has_area() else main.rect_of(main.hud.bench)
	var at := func(c: Control) -> Callable: return func() -> Rect2: return main.rect_of(c)
	var st := []
	st.append({"t": "La table d'Almyr", "b": "Vous dirigez la maison %s. Pour gagner, ayez le plus de Prestige à la fin du tour %d, ou tenez %d capitales sur 12.\n\nPour cette leçon, la carte se limite à vos terres et les autres maisons ne jouent pas. Des Routiers campent à %s : chassez-les.\n\nChaque étape demande une action. Suivez l'ordre que vous voulez." % [main.game.fname(main.acting_house), GameData.MAX_TURN, GameData.CAPITAL_MAJORITY, kname]})
	st.append({"t": "Vos ressources", "b": "La pièce indique vos Richesses. À côté : votre revenu par tour, puis vos capitales. Les bannières à droite classent les maisons par Prestige.\n\nSurvolez un élément pour savoir à quoi il sert. Maintenez Alt pour afficher tous les noms.",
		"target": at.call(main.hud.purse)})
	st.append({"t": "Choisir une province", "b": "Cliquez sur une province : sa fiche indique son propriétaire et son revenu. Les cartes sous la province sont vos compagnies présentes.\n\nGlissez pour déplacer la carte, zoomez à la molette. %s montre tout le royaume. %s ou « Capitale » revient à votre capitale, puis passe aux autres que vous tenez." % [Keybinds.first_label("view_all"), Keybinds.first_label("home")],
		"todo": "cliquez sur %s, votre capitale." % cname, "prov": cap,
		"target": prov_r.bind(cap), "wait": func() -> bool: return seen.has("prov_%d" % cap)})
	st.append({"t": "Recruter", "b": "Les jetons autour de la province sont vos ordres. Un cadenas signale un ordre impossible : survolez-le pour savoir pourquoi.\n\nRecruter se fait dans une capitale et coûte 1 Action et des Richesses. La compagnie arrive au début de votre prochain tour.",
		"todo": "à %s, choisissez Recruter puis une carte." % cname, "prov": cap,
		"target": func() -> Rect2: return cards.call() if main.hud.hand.recruiting else order.call(cap, "Recruter"), "wait": func() -> bool: return seen.has("recruit")})
	st.append({"t": "Commander une armée", "b": "Vos compagnies commencent en garnison : elles restent dans la capitale et la défendent. Pour les emmener, confiez-les à un héros. Il commande 3 compagnies, le Stratège 4.\n\nDans l'écran Armées (%s), glissez une compagnie de la garnison vers un héros de la capitale. C'est gratuit, dans les deux sens. Une recrue rejoint seule un héros sur place s'il a de la place." % Keybinds.first_label("p_armies"),
		"todo": "dans Armées, confiez une compagnie à un héros.", "prov": cap,
		"target": cards, "wait": func() -> bool: return main.game.units.any(func(u: Dictionary) -> bool: return u.fac == main.acting_house and u.has("hero"))})
	st.append({"t": "Vos héros", "b": "Tout passe par vos héros. Cliquez sur l'un d'eux, sur la carte ou dans la ligne du bas : ses ordres sont au-dessus de lui, ses compagnies en dessous. Une carte en pointillé est une place libre.\n\nChaque héros joue 1 fois par tour : 2 actions à la suite, sans dépenser vos Actions d'Autorité. Les cœurs sont ses points de vie.",
		"todo": "cliquez sur un de vos héros, sur la carte ou en bas.",
		"target": at.call(main.hud.bench), "wait": func() -> bool: return main.sel_kind == "hero"})
	st.append({"t": "Voyager", "b": "« Voyager » éclaire les provinces à portée du héros : 3 au plus, puis 2 s'il repart. Cliquez sur la destination. Toutes ses compagnies partent avec lui ; seules, elles ne bougent pas.\n\nRencontrer des troupes étrangères arrête la marche. Échap annule ; %s choisit le prochain héros prêt à partir avec ses compagnies." % Keybinds.first_label("next_ready"),
		"todo": "envoyez un héros et une compagnie de %s à %s." % [cname, kname], "prov": camp,
		"target": func() -> Rect2:
			var a: Rect2 = prov_r.call(camp)
			var b: Rect2 = prov_r.call(cap)
			return a.merge(b) if a.has_area() and b.has_area() else a, "wait": func() -> bool: return seen.has("battle") or (camp >= 0 and main.game.units_in(camp).any(func(u: Dictionary) -> bool: return u.fac == main.acting_house))})
	st.append({"t": "Attaquer", "b": "Quand un ennemi est dans la même province, « Attaquer » apparaît avec vos chances de victoire. Choisissez ensuite vos compagnies et le héros qui les commande (+2, Stratège +3).\n\nLe sceau de cire lance le dé : une action scellée ne s'annule pas. Contre ces Routiers, la victoire est assurée.",
		"todo": "choisissez %s, puis Attaquer, puis le sceau." % kname, "prov": camp,
		"target": order.bind(camp, "Attaquer"), "wait": func() -> bool: return seen.has("battle") or not main.game.units.any(func(u: Dictionary) -> bool: return u.fac == "routiers")})
	st.append({"t": "L'Influence", "b": "Sept maisons neutres peuvent se rallier à vous. Palier 3 : une compagnie offerte. Palier 5 : une alliance. Palier 10 : leurs provinces vous reviennent. Envoyez dans leur capitale un Diplomate, ou un Champion sans armée.",
		"todo": "ouvrez « Menu », puis Influence.",
		"target": at.call(main.hud.corner.menu), "wait": func() -> bool: return main.windows.is_open("inf")})
	st.append({"t": "Finir le tour", "b": "Les pièces indiquent vos Actions restantes, 2 par tour. Le sceau termine le tour ; s'il vous reste des ordres possibles, il les rappelle d'abord. %s annule un ordre joué sans dé.\n\nLes autres maisons jouent, puis votre recrue arrive." % Keybinds.first_label("undo"),
		"todo": "terminez le tour.",
		"target": at.call(main.hud.corner.seal), "wait": func() -> bool: return main.game.turn > 1})
	st.append({"t": "À vous de jouer", "b": "Échap ouvre le menu : règles, réglages, sauvegarde.\n\nTerminez la leçon pour continuer cette partie sur toute la carte ou revenir à l'écran titre.",
		"target": at.call(main.hud.corner.menu)})
	return _for_fingers(st, cap, camp, cname, kname) if main.hud.phone else st


## The same steps in the words of a phone: fingers, and where things lie there.
func _for_fingers(st: Array, cap: int, camp: int, cname: String, kname: String) -> Array:
	var ring := main.hud.ring
	var on := func(c: Control) -> Rect2: return c.get_global_rect() if c != null and c.is_visible_in_tree() else Rect2()
	var token := func(p: int, name: String) -> Rect2:   # the place, then its order in the arc
		if ring.place() == p:
			for t in ring.tokens:
				if t.visible and t.caption.begins_with(name):
					return t.get_global_rect()
		return main.map.screen_rect(p) if p >= 0 and main.map else Rect2()
	var words := [
		["Vous dirigez la maison %s. Pour gagner, ayez le plus de Prestige à la fin du tour %d, ou tenez %d capitales sur 12.\n\nIci les autres maisons ne jouent pas. Des Routiers campent à %s : chassez-les." % [main.game.fname(main.acting_house), GameData.MAX_TURN, GameData.CAPITAL_MAJORITY, kname]],
		["En haut à gauche : le tour, vos Richesses et votre revenu. En haut à droite : votre Prestige et votre rang.\n\nGardez le doigt sur un bouton pour savoir à quoi il sert."],
		["Touchez une province : ses ordres et vos compagnies apparaissent autour. Touchez la ligne à son nom, ou glissez-la vers le haut, pour ouvrir la fiche.\n\nGlissez pour déplacer la carte, écartez deux doigts pour zoomer. La maison à gauche ramène à votre capitale.", "touchez %s, votre capitale." % cname],
		["Les jetons autour de la province sont vos ordres. « Plus » montre les autres.\n\nRecruter coûte 1 Action et des Richesses. La compagnie arrive au début de votre prochain tour.", "touchez Recruter, une carte, puis Recruter."],
		["Vos compagnies commencent en garnison : elles restent dans la capitale et la défendent. Pour les emmener, confiez-les à un héros. Il commande 3 compagnies, le Stratège 4.\n\nDans Armées, touchez un héros, puis une compagnie sur place. C'est gratuit, dans les deux sens.", "dans Armées, confiez une compagnie à un héros."],
		["Vos héros sont à gauche. Chacun joue 1 fois par tour : 2 actions à la suite, sans dépenser vos Actions d'Autorité.", "touchez un de vos héros."],
		["« Voyager » éclaire les provinces à portée : touchez la destination, puis « Voyager » pour confirmer. Ou tirez le grand portrait du héros jusqu'à elle.\n\nToutes ses compagnies partent avec lui ; seules, elles ne bougent pas.", "envoyez un héros et une compagnie de %s à %s." % [cname, kname]],
		["Le jeton rouge donne vos chances de victoire. Choisissez ensuite vos compagnies et le héros qui les commande.\n\nLe sceau lance le dé et ne s'annule pas. Ici, la victoire est assurée.", "à %s, touchez le jeton d'attaque, puis le sceau." % kname],
		["Sept maisons neutres peuvent se rallier à vous. Palier 3 : une compagnie. Palier 5 : une alliance. Palier 10 : leurs provinces. Envoyez dans leur capitale un Diplomate, ou un Champion sans armée.", "ouvrez le menu en haut à droite, puis Influence."],
		["Les pièces indiquent vos Actions restantes, 2 par tour. Le sceau termine le tour ; s'il reste des ordres possibles, il les rappelle d'abord.\n\nLes autres maisons jouent, puis votre recrue arrive.", "terminez le tour."],
		["Le menu en haut à droite mène aux règles, aux réglages et aux sauvegardes.\n\nTerminez la leçon pour continuer cette partie sur toute la carte ou revenir à l'écran titre."]]
	for i in words.size():
		st[i].b = words[i][0]
		if words[i].size() > 1:
			st[i].todo = words[i][1]
	var hire: Callable = st[3].target
	st[3].target = func() -> Rect2: return hire.call() if main.hud.hand.recruiting else token.call(cap, "Recruter")
	var march: Callable = st[6].target
	st[6].target = func() -> Rect2:
		return ring.go.get_global_rect() if ring.go.is_visible_in_tree() else march.call()
	st[7].target = func() -> Rect2:
		if ring.place() == camp:
			for t in ring.tokens:
				if t.visible and t.icon == "attack":
					return t.get_global_rect()
		return main.map.screen_rect(camp) if camp >= 0 and main.map else Rect2()
	st[4].target = on.bind(main.hud.bench)
	st[5].target = on.bind(main.hud.bench)
	return st


## « Leçon » in the settings and the pause: resumes it in a learning game, otherwise starts one.
func start_from_settings() -> void:
	main.windows.close()
	if main.game != null:
		start_tutorial()
	else:
		main.setup.open()
		start()
