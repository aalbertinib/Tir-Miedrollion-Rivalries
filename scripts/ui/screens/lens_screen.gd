class_name LensScreen
extends GameScreen
## Ways to read the map: three lenses, where to look, and the pace of the other houses.

const WORDS := {
	"": ["map", "Qui tient quoi : la teinture et l'emblème de chaque maison."],
	"inf": ["influence", "Vos paliers auprès des maisons neutres. En rouge, une rivale vous devance."],
	"threat": ["warn", "Vos provinces qu'un voisin peut prendre, de l'ambre au rouge."]}


func fill() -> void:
	wipe()
	var v := page(56.0, 24.0, UITheme.SP_4)
	title(v, "Lire la carte", "La même carte, trois lentilles. La touche %s passe de l'une à l'autre." % Keybinds.first_label("map_mode"))
	var lenses := row(v, UITheme.SP_5)
	for o: Array in SettingsController.OPT.map_mode:
		var col := column(lenses, UITheme.SP_3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pick := func() -> void:
			main.prefs.set_value("map_mode", o[0])
			main.windows.refresh()
		var card := LensCard.make(o[0], main.map)
		card.custom_minimum_size.y = 160.0 if compact() else 250.0
		card.say(o[1], WORDS[o[0]][1] + "\nClic : lire la carte ainsi.")
		card.pressed.connect(pick)
		col.add_child(card)
		var under := row(col, UITheme.SP_4)
		under.add_child(CommandTile.make(WORDS[o[0]][0], o[1], pick, WORDS[o[0]][1]).toggled_on(main.settings.map_mode == o[0]))
		var l := text(under, WORDS[o[0]][1], "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var low := row(v, UITheme.SP_6 * 2)
	var look := column(low, UITheme.SP_3)
	line(look, "Voir plus ou moins", "HeadingLabel")
	var tiles := row(look, UITheme.SP_4)
	for t: Array in [["target", "Recentrer", "recenter", "Le lieu choisi au milieu de l'écran."], ["home", "Capitale", "home", "Votre capitale au milieu de l'écran ; encore : la suivante."],
			["map", "Tout voir", "view_all", "Le royaume entier."], ["plus", "Plus près", "zoom_in", "Rapproche. La molette fait de même."], ["minus", "Plus loin", "zoom_out", "Éloigne. La molette fait de même."]]:
		tiles.add_child(CommandTile.make(t[0], t[1], func() -> void:
			main.windows.close()
			main.map.key_action(t[2]), t[3], "", t[2]))
	tiles.add_child(CommandTile.make("hide", "Carte seule", func() -> void:
		main.windows.close()
		main.hud.show_all(false), "Cache tout ce qui est posé sur la carte. Une pastille reste, pour revenir.", "", "hide"))
	var pace := column(low, UITheme.SP_3)
	line(pace, "Tour des autres maisons", "HeadingLabel")
	var choices := row(pace, UITheme.SP_2)
	for o: Array in SettingsController.OPT.ai_pause:
		var b := Widgets.btn(o[1], func() -> void:
			main.prefs.set_value("ai_pause", o[0])
			main.windows.refresh(), "", "%s\nLa carte suit chaque ordre visible des autres maisons." % o[1], "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(is_equal_approx(main.settings.ai_pause, o[0]))
		choices.add_child(b)
	line(pace, "Échap pendant leur tour : sans attendre.", "MutedLabel")
	spring(v)
	row(v).add_child(back())
