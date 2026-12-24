class_name PauseScreen
extends GameScreen
## Escape during a game: every screen as a tile, saving, the lesson, leaving. The seal
## goes back to the game.


func fill() -> void:
	wipe()
	var g := main.game
	var v := page(80.0, 40.0, UITheme.SP_5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var under := "Tour %d sur %d, maison %s." % [g.turn, GameData.MAX_TURN, g.fname(main.acting_house)]
	if main.net.is_online():
		under += " En ligne : la partie continue."
	elif main.learning:
		under += " La partie d'apprentissage ne s'enregistre pas."
	elif main.save_store.saved_turn == g.turn:
		under += " Partie enregistrée."
	var head := column(v, 0)
	title_centred(head, "Pause", under)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 64)
	grid.add_theme_constant_override("v_separation", UITheme.SP_5)
	v.add_child(grid)
	for s: Array in [["influence", "Influence", "inf", "Vos paliers auprès des maisons neutres et de la Curie.", "p_inf"], ["flag_down", "Armées", "armies", "Vos héros et les compagnies qu'ils commandent.", "p_armies"],
			["letter", "Diplomatie", "embassy", "Trêves, alliances, échanges et ventes.", "p_embassy"], ["crown", "Royaume", "info", "Classement, quêtes et événements.", "p_info"],
			["journal", "Chronique", "journal", "Tout ce qui s'est passé, tour par tour.", "p_journal"], ["chart", "Statistiques", "stats", "Courbes, combats, territoire.", "p_stats"],
			["rules", "Règles", "rules", "Toutes les règles, avec recherche.", "p_rules"], ["map", "Carte", "lens", "Filtres, vues et vitesse des autres maisons.", ""],
			["keys", "Touches", "keys", "Raccourcis clavier et souris.", "p_keys"], ["settings", "Réglages", "settings", "Affichage, sons, aide, version.", "p_settings"]]:
		var t := CommandTile.make(s[0], s[1], main.windows.open.bind(s[2]), s[3], "", s[4])
		grid.add_child(t.sized(64.0 if compact() else 78.0))
	var low := row(v, UITheme.SP_6, BoxContainer.ALIGNMENT_CENTER)
	for t in _keep():
		low.add_child(t)
	var seal := WaxSeal.make("Reprendre", main.windows.close, "Revient à la carte.\nRaccourci : Échap")
	seal.house = main.acting_house
	low.add_child(seal.sized(120.0 if compact() else 150.0))
	for t in _leave():
		low.add_child(t)


## Left of the seal: the game itself.
func _keep() -> Array[CommandTile]:
	var out: Array[CommandTile] = []
	var why := "La partie d'apprentissage ne s'enregistre pas." if main.learning else ("L'hôte enregistre la partie ; vous en recevez une copie à chaque tour." if main.net.role == "client" else ("La partie est finie." if main.game.over else ""))
	out.append(CommandTile.make("save", "Enregistrer", _save, "La partie s'enregistre aussi automatiquement à chaque tour.", why))
	out.append(CommandTile.make("folder", "Sauvegardes", main.save_store.open_window, "Reprendre ou supprimer une partie."))
	if main.is_mj:
		out.append(CommandTile.make("crown", "Maître du jeu", main.windows.open.bind("mj"), "Les outils du maître du jeu.", "", "p_mj"))
	else:
		out.append(CommandTile.make("tutorial", "Leçon", main.learn.start_from_settings, "Reprend la leçon où elle en était.",
			"" if main.learning else "La leçon se joue dans une partie d'apprentissage, depuis l'écran titre."))
	return out


## Right of the seal: sounds, and the ways out.
func _leave() -> Array[CommandTile]:
	var off := main.prefs.sounds_muted()
	return [CommandTile.make("mute" if off else "sound", "Sons", func() -> void:
			main.prefs.toggle_mute()
			main.windows.refresh(), "Rétablit les sons." if off else "Coupe les sons. La musique a sa propre touche.", "", "mute"),
		CommandTile.make("home", "Écran titre", main.ask_quit.bind("main"), "Quitte la partie et revient à l'écran titre."),
		CommandTile.make("quit", "Quitter", main.ask_quit.bind("quit"), "Enregistre la partie et ferme le jeu.").red()]


func _save() -> void:
	var err := main.save_store.save_game()
	main.snack(err if err != "" else "Partie enregistrée, tour %d." % main.game.turn, "error" if err != "" else "ok")
	main.windows.refresh()
