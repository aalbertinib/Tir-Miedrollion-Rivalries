class_name SettingsPage
extends BookPage
## Settings, one section on the left page. Each one applies at once.

const SECTIONS := [["view", "eye", "Affichage", "Fenêtre, taille, texte, couleurs."], ["map", "map", "Carte", "Filtre et aspect de la carte."], ["sound", "sound", "Sons", "Effets, musique, voix, animations."],
	["game", "game", "Partie", "Rythme, dés, notifications."], ["help", "help", "Aide", "Infobulles, noms, leçon."], ["version", "info", "Version", "Mises à jour et licences."], ["keys", "keys", "Touches", "Changer chaque raccourci."]]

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
func section_tiles(on: BookPage, now: String) -> void:
	on.tiles(on.left, _sections(), now, _show_section)


static func _sections() -> Array:
	return SECTIONS.filter(func(x: Array) -> bool: return x[0] != "keys" or not Platform.mobile())   # no keyboard on a phone


func _show_section(k: String) -> void:
	if k == "keys":
		main.windows.turn_to("keys")
		return
	section = k
	if main.windows.is_open("settings"):
		main.windows.refresh()
	else:
		main.windows.turn_to("settings")


func fill() -> void:
	var from := [section, main.settings.duplicate(), main.updater.status() if is_instance_valid(main.updater) else "", main.game == null, main.net.role, _applied]
	if _rows.dragging or from == _shown:
		return
	_shown = from
	main.clear_children(left)
	main.clear_children(right)
	heading("Réglages")
	if phone():
		_fill_phone()
		return
	section_tiles(self, section)
	call("_" + section, scroll(left, 0))
	var now: Array = SECTIONS.filter(func(x: Array) -> bool: return x[0] == section)[0]
	line(right, now[2], "HeadingLabel")
	text(right, now[3], "MutedLabel")


## Phone: the sections in a column, the one chosen beside it on the whole width.
func _fill_phone() -> void:
	left.size_flags_horizontal = Control.SIZE_FILL
	left.custom_minimum_size.x = 210.0
	for s: Array in _sections():
		var t := PickRow.make(s[2], "", s[0] == section, func() -> void:
			main.sfx.play("select")
			_show_section(s[0]))
		t.icon = s[1]
		t.tall = 46.0
		t.say(s[2], s[3])
		left.add_child(t)
	call("_" + section, scroll(right, 0))


## The interface size really applied (SettingsController.fit_scale).
func show_scale(wanted: int, applied: int) -> void:
	var t := "Limitée à %d %% pour tenir %s." % [applied, "sur cet écran" if Platform.mobile() else "dans cette fenêtre"] if absi(wanted - applied) > 1 else ""
	if t != _applied:
		_applied = t
		if is_open():
			main.windows.refresh.call_deferred()


func _view(v: Node) -> void:
	var touch := Platform.mobile()   # no window there, and the screen sets the size
	if not touch:
		_rows.check(v, "fullscreen", "Plein écran", "Bascule entre plein écran et fenêtre.")
	_rows.stepper(v, "scale", "Taille de l'interface", "Agrandit ou réduit les textes, les boutons et les cartes.", _applied if _applied != "" else "De 50 à 300 %")
	if not touch:
		_rows.option(v, "scale_mode", "Mise à l'échelle", "Adaptée à la fenêtre : l'interface grandit avec elle. Taille réelle : le texte le plus net.")
	else:
		_rows.check(v, "sharp", "Image nette", "Dessinée à la définition de l'écran. Décochée : moins de points à dessiner, plus fluide et moins de batterie, mais textes et carte plus flous.")
	_rows.option(v, "text", "Rendu du texte", "Net : le plus lisible. Doux : contours plus ronds. Écran LCD : pour les écrans classiques. Vectoriel : net à toutes les tailles.")
	_rows.check(v, "map_cb", "Couleurs pour daltoniens", "Des couleurs faciles à distinguer en cas de daltonisme (palette Okabe-Ito).")
	_rows.check(v, "emblems", "Symboles des maisons sur la carte", "Rond, carré, triangle… : les maisons se reconnaissent sans la couleur.")


func _map(v: Node) -> void:
	_rows.option(v, "map_mode", "Filtre", "Royaumes : les couleurs des maisons. Influence : vos paliers. Menaces : les provinces qu'un voisin peut prendre. Raccourci : %s" % Keybinds.first_label("map_mode"))
	_rows.map_look(v, [])
	var f := foot_tiles(v)
	f.add_child(CommandTile.make("map", "Voir la carte", main.windows.open_over.bind("look"), "Règle l'aspect en voyant toute la carte."))


func _sound(v: Node) -> void:
	_rows.volume(v, "sound_volume", "Effets sonores", "Effets et voix.", main.prefs.sounds_muted(), "Coupés", ["sound", "mute"], main.prefs.toggle_mute, "mute")
	_rows.volume(v, "music_volume", "Musique", "Musique de fond.", main.prefs.music_muted(), "Coupée", ["music", "music_off"], main.prefs.toggle_music, "mute_music")
	_rows.check(v, "voices", "Voix entre les tours", "Une courte réplique, de temps en temps, au début d'un tour. En ligne, tout le monde entend la même.")
	_rows.check(v, "anim", "Animations", "Marches, batailles et mouvements de l'interface.", "Désactivées : tout est instantané.")
	_rows.check(v, "follow_sel", "Centrer la carte sur la sélection", "Sélectionner une province ou un héros rapproche et centre la carte.")
	if not Platform.mobile():
		_rows.option(v, "cmd_follow", "Ordres et cartes du héros", "Quand la carte bouge ou change de zoom. Collés : ils restent sur le héros et sortent de l'écran avec lui. Cachés : ils disparaissent pendant le mouvement et reviennent autour du héros.")
	_rows.check(v, "follow_others", "Suivre les autres maisons", "Pendant leur tour, la carte se déplace vers chaque action visible.")


func _game(v: Node) -> void:
	var host := "Partie en ligne : seul l'hôte règle cela." if main.net.role == "client" else ""
	_rows.option(v, "ai_pause", "Vitesse des autres maisons", "Vitesse des marches et des pauses entre deux actions. Instantané : ni animation ni pause.", "", host)
	_rows.option(v, "dice", "Dés de l'ordre du tour", "En début de partie, chaque maison lance deux dés : le premier donne l'ordre, le second départage. Manuels : vous lancez les vôtres.", "", host)
	_rows.option(v, "toast", "Durée des notifications", "Temps d'affichage." + ("" if Platform.mobile() else " Survolez une notification pour la garder."))
	_rows.check(v, "confirm_end", "Rappel avant la fin du tour", "Affiche les ordres encore possibles avant de terminer le tour.")
	text(v, "Chaque réglage s'applique aussitôt.", "SmallLabel")


func _help(v: Node) -> void:
	if Platform.mobile():
		text(v, "Gardez le doigt sur un élément pour lire son infobulle.", "SmallLabel")
	else:
		_rows.option(v, "tip_delay", "Délai des infobulles", "Temps de survol avant qu'une infobulle s'ouvre.")
		_rows.check(v, "names", "Toujours afficher les noms", "Affiche le nom de chaque élément à côté de lui.", "Ou maintenez Alt pour les voir un instant.")
	_rows.check(v, "tutorial_ask", "Proposer la leçon à la première partie", "Jusqu'à ce que vous l'ayez terminée.")
	if not Platform.mobile():   # the place sheet's reminder is not shown on a phone
		_rows.check(v, "first_steps", "Rappels du premier tour", "Au premier tour, la fiche d'une province rappelle comment recruter et choisir un héros.")
	_rows.check(v, "hints", "Conseils au fil du jeu", "Un court conseil la première fois que vous rencontrez quelque chose de nouveau (Prestige, Actions, Richesses, quêtes…). Chaque conseil ne s'affiche qu'une fois.")
	var f := foot_tiles(v)
	if main.game == null or main.learning:
		f.add_child(CommandTile.make("tutorial", "Leçon", main.learn.start_from_settings, "Une partie guidée pas à pas, sur votre seul domaine."))
	f.add_child(CommandTile.make("save", "Rapport", main.err_win.export_report, "Copie un rapport à coller dans un message au développeur." if Platform.mobile() else "Crée un fichier à envoyer au développeur : journaux, dernière partie, configuration."))
	f.add_child(CommandTile.make("undo", "Par défaut", func() -> void:
		main.ask.confirm("undo", "Rétablir les réglages par défaut ?", "Affichage, carte, sons, aide. Vos touches et vos parties ne changent pas.", "Rétablir", main.prefs.reset, "Annuler"),
		"Rétablit tous les réglages, sauf les touches.").red())


func _version(v: Node) -> void:
	var u := main.updater
	var on := is_instance_valid(u) and u.enabled()
	var h := _rows.line(v, "Version installée", "En ligne, tous les joueurs doivent avoir la même.", u.status() if on else "")
	line(h, Version.current(), "ValueLabel")
	_rows.check(v, "beta", "Recevoir les versions d'essai", "Propose aussi les versions de test, qui peuvent contenir des erreurs.")
	var f := foot_tiles(v)
	f.add_child(CommandTile.make("undo", "Rechercher", func() -> void: u.check_latest(), "Cherche une nouvelle version.", "" if on else "Seulement dans la version installée du jeu."))
	f.add_child(CommandTile.make("feather", "Licences", main.windows.turn_to.bind("licences"), "Auteurs du jeu et licences."))
	if on and u.failed and not Updater.page_only():
		text(v, "Recherche impossible. Vous pouvez continuer à jouer.", "SmallLabel", UITheme.INK_DANGER)
