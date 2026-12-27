class_name PauseScreen
extends GameScreen
## Escape during a game: every screen as a tile, saving, the lesson (learning game), leaving. The seal
## goes back to the game.

## Screen -> icon, name, sentence, shortcut.
const SCREENS := {"inf": ["influence", "Influence", "Vos paliers auprès des maisons neutres et de la Curie.", "p_inf"], "armies": ["flag_down", "Armées", "Vos héros et les compagnies qu'ils commandent.", "p_armies"],
	"embassy": ["letter", "Diplomatie", "Trêves, alliances, échanges et ventes.", "p_embassy"], "info": ["crown", "Royaume", "Classement, quêtes et événements.", "p_info"],
	"journal": ["journal", "Chronique", "Tout ce qui s'est passé, tour par tour.", "p_journal"], "stats": ["chart", "Statistiques", "Courbes, combats, territoire.", "p_stats"],
	"rules": ["rules", "Règles", "Toutes les règles, avec recherche.", "p_rules"], "lens": ["map", "Carte", "Filtres, vues et vitesse des autres maisons.", ""],
	"keys": ["keys", "Touches", "Raccourcis clavier et souris.", "p_keys"], "settings": ["settings", "Réglages", "Affichage, sons, aide, version.", "p_settings"]}

## Phone: title -> its row of four. The other screens are chapters of the book; "news", "save",
## "saves", "help" (statistics, lesson or game master) and "sounds" are not screens.
const PHONE_GROUPS := {"Votre maison": ["armies", "embassy", "inf", "news"], "Royaume et règles": ["info", "lens", "rules", "help"],
	"Partie et réglages": ["save", "saves", "settings", "sounds"]}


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
		under += tr(" En ligne : la partie continue.")
	elif main.learning:
		under += tr(" La partie d'apprentissage ne s'enregistre pas.")
	elif main.save_store.saved_turn == g.turn:
		under += tr(" Partie enregistrée.")
	var head := column(v, 0)
	title_centred(head, tr("Pause"), under)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 64)
	grid.add_theme_constant_override("v_separation", UITheme.SP_5)
	v.add_child(grid)
	for key: String in SCREENS:
		if key == "keys" and Platform.mobile():
			continue   # no keyboard on a phone
		var s: Array = SCREENS[key]
		var t := CommandTile.make(s[0], s[1], main.windows.open.bind(key), s[2], "", s[3])
		grid.add_child(t.sized(64.0 if compact() else 78.0))
	var low := row(v, UITheme.SP_6)
	var left := row(low, UITheme.SP_6, BoxContainer.ALIGNMENT_END)
	for t in _keep():
		left.add_child(t)
	var seal := WaxSeal.make(tr("Reprendre"), main.windows.close, tr("Revient à la carte.\nRaccourci : Échap"))
	seal.house = main.acting_house
	low.add_child(seal.sized(120.0 if compact() else 150.0))
	var right := row(low, UITheme.SP_6)
	for t in _leave():
		right.add_child(t)
	for side: Control in [left, right]:   # the same width: the seal in the middle
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Left of the seal: the game itself.
func _keep() -> Array[CommandTile]:
	var out: Array[CommandTile] = []
	out.append(main.save_store.save_tile(tr("La partie d'apprentissage ne s'enregistre pas.") if main.learning else (tr("La partie est finie.") if main.game.over else "")))
	out.append(CommandTile.make("folder", tr("Sauvegardes"), main.save_store.open_window, tr("Reprendre ou supprimer une partie.")))
	if main.is_mj:
		out.append(CommandTile.make("crown", tr("Maître du jeu"), main.windows.open.bind("mj"), tr("Les outils du maître du jeu."), "", "p_mj"))
	elif main.learning:
		out.append(CommandTile.make("tutorial", tr("Leçon"), main.learn.start_from_settings, tr("Reprend la leçon où elle en était.")))
	return out


## Right of the seal: sounds, and the ways out.
func _leave() -> Array[CommandTile]:
	return [_sounds(),
		CommandTile.make("home", tr("Écran titre"), main.ask_quit.bind("main"), tr("Quitte la partie et revient à l'écran titre.")),
		CommandTile.make("quit", tr("Quitter"), main.ask_quit.bind("quit"), tr("Enregistre la partie et ferme le jeu.")).red()]


func _sounds() -> CommandTile:
	var off := main.prefs.sounds_muted()
	return CommandTile.make("mute" if off else "sound", tr("Sons"), func() -> void:
		main.prefs.toggle_mute()
		main.windows.refresh(), tr("Rétablit les sons.") if off else tr("Coupe les sons. La musique se coupe dans les réglages."), "", "mute")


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
	rest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rest.offset_right = -470.0
	rest.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			main.windows.close())
	var fit := FitBox.new()
	side.add_child(fit)
	var v := column(fit, UITheme.SP_2 if tight() else UITheme.SP_4)
	var head := row(v)
	line(head, tr("Menu"), "HeadingLabel")
	line(head, "Tour %d sur %d, %s" % [g.turn, GameData.MAX_TURN, g.fname(main.acting_house)], "MutedLabel")
	spring(head)
	head.add_child(bare_tile("close", tr("Fermer"), main.windows.close, tr("Revient à la carte.")))
	var keep := _keep()
	var extra := {"news": _news(), "save": keep[0], "saves": keep[1], "help": keep[2] if keep.size() > 2 else _screen("stats"), "sounds": _sounds()}
	var small := tight()
	for words: String in PHONE_GROUPS:
		var group := column(v, UITheme.SP_1 if small else UITheme.SP_2)
		var top := row(group, UITheme.SP_2)
		line(top, words, "SectionLabel")
		var bar := HSeparator.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(bar)
		var tiles := row(group, UITheme.SP_2)
		for key: String in PHONE_GROUPS[words]:
			var t: CommandTile = extra[key] if extra.has(key) else _screen(key)
			t.sized(46.0 if small else 54.0)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.custom_minimum_size.x = 102.0
			tiles.add_child(t)
	spring(v)
	var low := row(v, UITheme.SP_3)
	for t: Array in [["home", tr("Écran titre"), "main"], ["quit", tr("Quitter le jeu"), "quit"]]:
		var b := Widgets.btn(t[1], main.ask_quit.bind(t[2]), "", t[1], "ChipButton")
		b.icon = Icons.tex(t[0], 20, Color.WHITE)
		b.custom_minimum_size.y = 46.0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		low.add_child(b)


func _screen(key: String) -> CommandTile:
	return CommandTile.make(SCREENS[key][0], SCREENS[key][1], main.windows.open.bind(key))


func _news() -> CommandTile:
	var t := CommandTile.make("bell", tr("Nouvelles"), func() -> void:
		main.windows.close()
		main.notifs.toggle(), tr("Tout ce qui vous concerne depuis le début de la partie."))
	t.count = main.hud.corner.news.count
	return t
