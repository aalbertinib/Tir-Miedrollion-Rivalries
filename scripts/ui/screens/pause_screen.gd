class_name PauseScreen
extends GameScreen
## Escape during a game: every screen as a tile, saving, the lesson, leaving. The seal
## goes back to the game.


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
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
		if s[2] == "keys" and Platform.mobile():
			continue   # no keyboard on a phone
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
	out.append(main.save_store.save_tile("La partie d'apprentissage ne s'enregistre pas." if main.learning else ("La partie est finie." if main.game.over else "")))
	out.append(CommandTile.make("folder", "Sauvegardes", main.save_store.open_window, "Reprendre ou supprimer une partie."))
	if main.is_mj:
		out.append(CommandTile.make("crown", "Maître du jeu", main.windows.open.bind("mj"), "Les outils du maître du jeu.", "", "p_mj"))
	else:
		out.append(CommandTile.make("tutorial", "Leçon", main.learn.start_from_settings, "Reprend la leçon où elle en était.",
			"" if main.learning else "La leçon se joue dans une partie d'apprentissage, depuis l'écran titre."))
	return out


## Right of the seal: sounds, and the ways out.
func _leave() -> Array[CommandTile]:
	return [_sounds(),
		CommandTile.make("home", "Écran titre", main.ask_quit.bind("main"), "Quitte la partie et revient à l'écran titre."),
		CommandTile.make("quit", "Quitter", main.ask_quit.bind("quit"), "Enregistre la partie et ferme le jeu.").red()]


func _sounds() -> CommandTile:
	var off := main.prefs.sounds_muted()
	return CommandTile.make("mute" if off else "sound", "Sons", func() -> void:
		main.prefs.toggle_mute()
		main.windows.refresh(), "Rétablit les sons." if off else "Coupe les sons. La musique a sa propre touche.", "", "mute")


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func shade() -> float:
	return 0.55 if phone() else veil


## A panel at the right, the map stays in sight; a touch beside it closes it.
func _fill_phone() -> void:
	var g := main.game
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", UITheme.box(UITheme.BG, 0, Vector4(20, 10, 16, 8 + maxf(0.0, main.get_viewport_rect().size.y - root.get_global_rect().end.y)), UITheme.BORDER, 1))
	root.add_child(side)
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	var out := main.get_viewport_rect().size - root.get_global_rect().end   # under the gesture bar too
	side.offset_left = -470.0
	side.offset_top = 0.0
	side.offset_right = out.x
	side.offset_bottom = out.y
	var rest := Control.new()
	root.add_child(rest)
	rest.set_anchors_preset(Control.PRESET_FULL_RECT)
	rest.offset_right = -470.0
	rest.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			main.windows.close())
	var fit := FitBox.new()
	side.add_child(fit)
	var v := column(fit, UITheme.SP_3)
	var head := row(v)
	line(head, "Menu", "HeadingLabel")
	line(head, "Tour %d sur %d, %s" % [g.turn, GameData.MAX_TURN, g.fname(main.acting_house)], "MutedLabel")
	spring(head)
	var x := CommandTile.make("close", "", main.windows.close).sized(46.0)
	x.bare = true
	x.touch = 6.0
	x.say("Fermer", "Revient à la carte.")
	head.add_child(x)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UITheme.SP_2)
	grid.add_theme_constant_override("v_separation", UITheme.SP_3)
	v.add_child(grid)
	var news := CommandTile.make("bell", "Nouvelles", func() -> void:
		main.windows.close()
		main.notifs.toggle(), "Tout ce qui vous concerne depuis le début de la partie.")
	news.count = main.hud.corner.news.count
	var tiles: Array[CommandTile] = []
	for t: Array in [["flag_down", "Armées", "armies"], ["letter", "Diplomatie", "embassy"], ["influence", "Influence", "inf"], [],
			["crown", "Royaume", "info"], ["map", "Carte", "lens"], ["rules", "Règles", "rules"], ["settings", "Réglages", "settings"]]:
		tiles.append(news if t.is_empty() else CommandTile.make(t[0], t[1], main.windows.open.bind(t[2])))
	tiles.append_array(_keep())
	tiles.append(_sounds())
	for t in tiles:
		t.sized(54.0)
		t.custom_minimum_size.x = 102.0
		grid.add_child(t)
	spring(v)
	var low := row(v, UITheme.SP_3)
	for t: Array in [["home", "Écran titre", "main"], ["quit", "Quitter le jeu", "quit"]]:
		var b := Widgets.btn(t[1], main.ask_quit.bind(t[2]), "", t[1], "ChipButton")
		b.icon = Icons.tex(t[0], 20, Color.WHITE)
		b.custom_minimum_size.y = 46.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		low.add_child(b)
