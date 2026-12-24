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
	main.ask.show("tutorial", "Apprendre en jouant ?", "Onze étapes sur votre seul domaine, avec cette maison et ces héros, contre une bande de Routiers. Environ 5 minutes. La partie qui vient de commencer est alors abandonnée.",
		[Order.make("play", "Jouer", "Garde cette partie.", keep), Order.make("tutorial", "Apprendre", "Lance la partie d'apprentissage.", func() -> void:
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
		main.snack("Quittez d'abord la table en ligne pour lancer une partie d'apprentissage.", "warn")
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
		main.snack("La leçon se suit dans une partie d'apprentissage : lancez-la depuis l'écran titre.", "info")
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
	var answers: Array[Order] = [Order.make("home", "Menu", "Quitte la partie d'apprentissage, qui n'est pas enregistrée.", main.leave_game.bind("main"))]
	if not completed:
		answers.append(Order.make("tutorial", "Reprendre", "Revient à la première étape pas encore faite.", start_tutorial))
	answers.append(Order.make("map", "Partie libre", "Continue sur toute la carte : les autres maisons jouent, la partie s'enregistre.", make_free))
	main.ask.show("tutorial", "Leçon terminée" if completed else "Leçon quittée", "Continuez cette partie avec toute la carte, ou revenez au menu.", answers)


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
	main.game.log_msg("La partie d'apprentissage devient une partie libre : les autres maisons entrent en jeu.", "", -1, "turn")
	main.snack("Partie libre : toute la carte, les autres maisons jouent dès leur tour.", "ok")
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
	st.append({"t": "La table d'Almyr", "b": "Vous menez la maison %s. Le plus de Prestige au tour %d gagne ; %d capitales sur 12 gagnent tout de suite.\n\nIci, la carte se limite à votre domaine et les autres maisons attendent. Des Routiers campent à %s : chassez-les.\n\nChaque étape demande un geste. Faites-les dans l'ordre que vous voulez." % [main.game.fname(main.acting_house), GameData.MAX_TURN, GameData.CAPITAL_MAJORITY, kname]})
	st.append({"t": "Votre bourse", "b": "La pièce compte vos Richesses. À côté : ce qui rentre à chaque tour, puis vos capitales. Les bannières à droite classent les maisons par Prestige.\n\nTout s'explique au survol. Maintenez Alt : chaque élément donne son nom.",
		"target": at.call(main.hud.purse)})
	st.append({"t": "Choisir un lieu", "b": "Un clic choisit une province : la lettre dit à qui elle est et ce qu'elle rapporte, les cartes en dessous sont vos compagnies.\n\nGlissez pour déplacer la carte, la molette rapproche, %s montre tout, %s ou « Capitale » ramène à votre capitale, puis passe aux autres que vous tenez." % [Keybinds.first_label("view_all"), Keybinds.first_label("home")],
		"todo": "cliquez sur %s, votre capitale." % cname, "prov": cap,
		"target": prov_r.bind(cap), "wait": func() -> bool: return seen.has("prov_%d" % cap)})
	st.append({"t": "Recruter", "b": "Les pièces rondes autour du lieu sont vos ordres. En pointillé avec un cadenas, un ordre est impossible : le survol dit pourquoi.\n\nOn recrute dans une capitale : 1 Action et des Richesses. La compagnie arrive au début du prochain tour.",
		"todo": "à %s, choisissez Recruter puis une carte." % cname, "prov": cap,
		"target": func() -> Rect2: return cards.call() if main.hud.hand.recruiting else order.call(cap, "Recruter"), "wait": func() -> bool: return seen.has("recruit")})
	st.append({"t": "Marcher", "b": "Un clic lève une carte. Jusqu'à 3 cartes levées marchent ensemble pour une seule Action. « Marcher » éclaire les provinces à portée : cliquez la destination.\n\nEntrer chez l'ennemi arrête la marche. Échap renonce ; %s passe aux prochaines compagnies prêtes." % Keybinds.first_label("next_ready"),
		"todo": "envoyez des compagnies de %s à %s." % [cname, kname], "prov": camp,
		"target": func() -> Rect2:
			var a: Rect2 = prov_r.call(camp)
			var b: Rect2 = prov_r.call(cap)
			return a.merge(b) if a.has_area() and b.has_area() else a, "wait": func() -> bool: return seen.has("move_units")})
	st.append({"t": "Attaquer", "b": "Avec l'ennemi au même endroit, « Attaquer » apparaît et donne déjà vos chances. L'écran de bataille laisse choisir les compagnies et un héros qui commande sur place (+2, Stratège +3).\n\nLe sceau de cire lance le dé : un sceau ne se reprend jamais. Contre ces Routiers, la victoire vous est acquise.",
		"todo": "choisissez %s, puis Attaquer, puis le sceau." % kname, "prov": camp,
		"target": order.bind(camp, "Attaquer"), "wait": func() -> bool: return seen.has("battle") or not main.game.units.any(func(u: Dictionary) -> bool: return u.fac == "routiers")})
	st.append({"t": "Vos héros", "b": "Tout passe par eux. Choisissez-en un sur la carte ou dans la ligne du bas : il se dresse sur son lieu, ses ordres au-dessus, ses compagnies en dessous. Une carte en pointillé est une place libre.\n\nActiver un héros lui donne 2 actions. La première activation du tour est gratuite, une seconde coûte 1 Action. Cœurs : points de vie.",
		"todo": "cliquez sur un de vos héros, sur la carte ou en bas.",
		"target": at.call(main.hud.bench), "wait": func() -> bool: return main.sel_kind == "hero"})
	st.append({"t": "Mener des troupes", "b": "Un héros commande 2 compagnies, le Stratège 3. Le camp (%s) montre qui mène quoi et laisse changer. Sans compagnie, un héros n'apporte rien en bataille.\n\nLes recrues rejoignent d'elles-mêmes un héros qui a de la place. En garnison, une compagnie garde sa capitale sans héros. Quand un héros voyage, ses compagnies le suivent si elles le peuvent." % Keybinds.first_label("p_armies"),
		"target": cards})
	st.append({"t": "Les faveurs", "b": "Sept maisons ne jouent pas : gagnez leurs faveurs. Au palier 3, une compagnie offerte ; au palier 5, l'alliance ; au palier 10, leurs provinces sont à vous. Un Diplomate ou un Champion sans armée les gagne, dans leur capitale.",
		"todo": "ouvrez « Fenêtres », puis Influence.",
		"target": at.call(main.hud.corner.menu), "wait": func() -> bool: return main.windows.is_open("inf")})
	st.append({"t": "Finir le tour", "b": "Les pièces comptent vos Actions. Le sceau finit le tour ; s'il reste des ordres possibles, il les montre d'abord. %s reprend un ordre joué sans dé.\n\nLes autres maisons jouent, puis la compagnie recrutée arrive." % Keybinds.first_label("undo"),
		"todo": "finissez le tour.",
		"target": at.call(main.hud.corner.seal), "wait": func() -> bool: return main.game.turn > 1})
	st.append({"t": "À vous de jouer", "b": "Échap ouvre la pause : le livre des règles, les réglages, la sauvegarde.\n\nTerminez la leçon pour continuer cette partie avec toute la carte, ou revenir au menu.",
		"target": at.call(main.hud.corner.menu)})
	return st


## « Leçon » in the settings and the pause: resumes it in a learning game, otherwise starts one.
func start_from_settings() -> void:
	main.windows.close()
	if main.game != null:
		start_tutorial()
	else:
		main.setup.open()
		start()
