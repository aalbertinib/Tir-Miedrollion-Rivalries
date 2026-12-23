class_name SettingsPage
extends BookPage
## Settings, two sections at a time (left and right page). Each one applies at once.

const SECTIONS := [["view", "eye", "Affichage", "Fenêtre, taille, texte, couleurs."], ["map", "map", "Carte", "Lentille et aspect de la carte."], ["sound", "sound", "Sons", "Bruits, musique, voix, animations."],
	["game", "game", "Partie", "Rythme, dés, avis."], ["help", "help", "Aide", "Bulles, noms, leçon."], ["version", "info", "Version", "Mises à jour et licences."], ["keys", "keys", "Touches", "Changer chaque raccourci."]]
const PAIRS := [["view", "map"], ["sound", "game"], ["help", "version"]]

var section := "view"
var _rows: SettingRows
var _shown := []          # what the page was built from: unchanged, it stays as it is
var _applied := ""        # interface size cut down to fit the window ("": as asked)


func _init(m: Main) -> void:
	super(m, "settings")
	_rows = SettingRows.new(m)


func build() -> void:
	super()
	_shown = []
	_rows.dragging = false


## Row of the sections, also on top of KeysPage.
func section_tiles(page: BookPage, now: String) -> void:
	page.tiles(page.left, SECTIONS, now, func(k: String) -> void:
		if k == "keys":
			main.windows.turn_to("keys")
			return
		section = k
		if main.windows.is_open("settings"):
			main.windows.refresh()
		else:
			main.windows.turn_to("settings"))


func fill() -> void:
	var from := [section, main.settings.duplicate(), main.updater.status() if is_instance_valid(main.updater) else "", main.game == null, main.net.role, _applied]
	if _rows.dragging or from == _shown:
		return
	_shown = from
	main.clear_children(left)
	main.clear_children(right)
	line(left, "Réglages", "ScreenLabel")
	section_tiles(self, section)
	var pair: Array = PAIRS.filter(func(p: Array) -> bool: return section in p)[0]
	call("_" + pair[0], scroll(left, 0))
	line(right, SECTIONS.filter(func(s: Array) -> bool: return s[0] == pair[1])[0][2], "HeadingLabel")
	call("_" + pair[1], scroll(right, 0))


## The interface size really applied (SettingsController.fit_scale).
func show_scale(wanted: int, applied: int) -> void:
	var t := "Réduit à %d %% pour tenir dans cette fenêtre." % applied if absi(wanted - applied) > 1 else ""
	if t != _applied:
		_applied = t
		if is_open():
			main.windows.refresh.call_deferred()


func _view(v: Node) -> void:
	_rows.check(v, "fullscreen", "Plein écran", "Fenêtre ou plein écran.")
	_rows.stepper(v, "scale", "Taille de tout", "Agrandit ou réduit tout : textes, tuiles, cartes.", _applied if _applied != "" else "De 50 à 300 %")
	_rows.option(v, "scale_mode", "Mise à l'échelle", "Suit la fenêtre : tout grandit avec elle. Pixels de l'écran : le texte le plus net.")
	_rows.option(v, "text", "Rendu du texte", "Net : le plus lisible. Doux : contours plus ronds. Écran LCD : pour les écrans classiques. Vectoriel : net à toutes les tailles.")
	_rows.check(v, "map_cb", "Teintes pour daltoniens", "Les provinces prennent des couleurs qui restent distinctes avec un daltonisme (palette Okabe-Ito).")
	_rows.check(v, "emblems", "Forme de chaque maison sur la carte", "Rond, carré, triangle… près de ses pions : les maisons se distinguent sans la couleur.")


func _map(v: Node) -> void:
	_rows.option(v, "map_mode", "Lentille", "Royaumes : les couleurs des maisons. Influence : vos paliers. Menaces : ce qu'un voisin peut prendre. Raccourci : %s" % Keybinds.first_label("map_mode"))
	_rows.map_look(v, [])
	var f := row(v, UITheme.SP_4)
	f.add_child(CommandTile.make("map", "Voir la carte", main.windows.open_over.bind("look"), "Toute la carte en grand, les mêmes curseurs à côté."))


func _sound(v: Node) -> void:
	_rows.slider(v, "sound_volume", "Bruits", "Bruitages et voix. %s les coupe d'un coup." % Keybinds.first_label("mute"))
	_rows.slider(v, "music_volume", "Musique", "Réglée à part. %s la coupe d'un coup." % Keybinds.first_label("mute_music"))
	_rows.check(v, "voices", "Voix entre les tours", "Au début du tour d'une maison, parfois une courte voix. En ligne, tout le monde entend la même.")
	_rows.check(v, "anim", "Animations", "Figurines qui marchent, éclats des batailles, cartes qui se posent.", "Décoché : tout est instantané.")
	_rows.check(v, "follow_sel", "Recentrer la carte sur le choix", "Choisir une province ou un héros rapproche la carte et la centre dessus.")
	_rows.check(v, "follow_others", "Suivre les autres maisons", "Pendant leur tour, la carte glisse vers chaque ordre visible.")


func _game(v: Node) -> void:
	var host := "Partie en ligne : seul l'hôte règle cela." if main.net.role == "client" else ""
	_rows.option(v, "ai_pause", "Vitesse des autres maisons", "Marches et pause après chaque ordre. Instantané : ni animation ni pause.", "", host)
	_rows.option(v, "dice", "Dés de l'ordre du tour", "En début de partie, chaque maison lance deux dés : le plus haut premier dé commence, le second départage.", "", host)
	_rows.option(v, "toast", "Durée des avis", "Temps avant qu'un avis se retire seul. Le survoler le garde.")
	_rows.check(v, "confirm_end", "Montrer ce qui reste avant de finir", "Le sceau montre d'abord les ordres encore possibles.")
	_rows.check(v, "first_steps", "Premiers pas, trois premiers tours", "Un rappel des gestes de base sur le feuillet de la province.")
	text(v, "Chaque réglage s'applique tout de suite. Rien à valider.", "SmallLabel")


func _help(v: Node) -> void:
	_rows.option(v, "tip_delay", "Délai des bulles", "Temps de survol avant qu'une bulle s'ouvre.")
	_rows.check(v, "names", "Nommer tous les éléments", "Écrit le nom de chaque élément à côté de lui.", "Alt le fait un instant.")
	_rows.check(v, "tutorial_ask", "Proposer la leçon à la première partie", "Tant que la leçon n'a pas été suivie jusqu'au bout.")
	var f := row(v, UITheme.SP_4)
	f.add_child(CommandTile.make("tutorial", "Leçon", main.learn.start_from_settings, "Une partie guidée pas à pas, sur votre seul domaine.",
		"La leçon se suit dans une partie d'apprentissage : écran titre." if main.game != null and not main.learning else ""))
	f.add_child(CommandTile.make("save", "Rapport", main.err_win.export_report, "Prépare un fichier à envoyer au développeur : journaux, dernière partie, configuration."))
	f.add_child(CommandTile.make("undo", "Origine", func() -> void:
		main.ask.confirm("undo", "Remettre les réglages d'origine ?", "Affichage, carte, sons, aide. Vos touches et vos parties ne changent pas.", "Origine", main.prefs.reset, "Garder"),
		"Remet chaque réglage comme au premier lancement.").red())


func _version(v: Node) -> void:
	var u := main.updater
	var on := is_instance_valid(u) and u.enabled()
	var h := _rows.line(v, "Version installée", "En ligne, tous les joueurs doivent avoir la même.", u.status() if on else "")
	line(h, Version.current(), "ValueLabel")
	_rows.check(v, "beta", "Recevoir les versions d'essai", "Le jeu propose aussi les versions de test, dès leur sortie. Elles peuvent contenir des erreurs.")
	var f := row(v, UITheme.SP_4)
	f.add_child(CommandTile.make("undo", "Vérifier", func() -> void: u.check_latest(), "Cherche une nouvelle version.", "" if on else "Seulement dans le jeu installé."))
	f.add_child(CommandTile.make("feather", "Licences", main.windows.turn_to.bind("licences"), "Qui a fait quoi, et sous quelle licence."))
	if on and u.failed:
		text(v, "Vérification impossible. Votre version marche toujours.", "SmallLabel", UITheme.INK_DANGER)
