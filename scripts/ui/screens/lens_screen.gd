class_name LensScreen
extends GameScreen
## Ways to read the map: three lenses, where to look, and the pace of the other houses.

const WORDS := {
	"": ["map", "Les couleurs de chaque maison : qui possède quoi."],
	"inf": ["influence", "Vos paliers auprès des maisons neutres. En rouge, une maison rivale vous devance."],
	"threat": ["warn", "Vos provinces menacées par un voisin, de l'ambre au rouge."]}

## The same on a phone, on two short lines.
const SHORT := {"": "Qui possède quoi.", "inf": "Vos paliers. En rouge, un rival vous devance.", "threat": "Vos provinces menacées, de l'ambre au rouge."}


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var v := page(56.0, 24.0, UITheme.SP_4)
	title(v, "Carte", "Trois filtres. Raccourci pour passer de l'un à l'autre : %s." % Keybinds.first_label("map_mode"))
	var lenses := row(v, UITheme.SP_5)
	for o: Array in SettingsController.OPT.map_mode:
		var col := column(lenses, UITheme.SP_3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pick := func() -> void:
			main.prefs.set_value("map_mode", o[0])
			main.windows.refresh()
		var card := LensCard.make(o[0], main.map)
		card.custom_minimum_size.y = 160.0 if compact() else 250.0
		card.say(o[1], WORDS[o[0]][1] + "\nClic : appliquer ce filtre.")
		card.pressed.connect(pick)
		col.add_child(card)
		var under := row(col, UITheme.SP_4)
		under.add_child(CommandTile.make(WORDS[o[0]][0], o[1], pick, WORDS[o[0]][1]).toggled_on(main.settings.map_mode == o[0]))
		var l := text(under, WORDS[o[0]][1], "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var low := row(v, UITheme.SP_6 * 2)
	var look := column(low, UITheme.SP_3)
	line(look, "Vue", "HeadingLabel")
	var tiles := row(look, UITheme.SP_4)
	for t: Array in [["target", "Recentrer", "recenter", "Centre la carte sur votre sélection."], ["home", "Capitale", "home", "Centre la carte sur votre capitale, puis sur la suivante."],
			["map", "Tout voir", "view_all", "Affiche tout le royaume."], ["plus", "Zoom avant", "zoom_in", "Rapproche la carte. Aussi à la molette."], ["minus", "Zoom arrière", "zoom_out", "Éloigne la carte. Aussi à la molette."]]:
		tiles.add_child(CommandTile.make(t[0], t[1], func() -> void:
			main.windows.close()
			main.map.key_action(t[2]), t[3], "", t[2]))
	tiles.add_child(CommandTile.make("hide", "Carte seule", func() -> void:
		main.windows.close()
		main.hud.show_all(false), "Masque l'interface. Un bouton permet de la réafficher.", "", "hide"))
	var pace := column(low, UITheme.SP_3)
	line(pace, "Vitesse des autres maisons", "HeadingLabel")
	var choices := row(pace, UITheme.SP_2)
	for o: Array in SettingsController.OPT.ai_pause:
		var b := Widgets.btn(o[1], func() -> void:
			main.prefs.set_value("ai_pause", o[0])
			main.windows.refresh(), "", "%s\nVitesse des marches et des pauses pendant leur tour." % o[1], "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(is_equal_approx(main.settings.ai_pause, o[0]))
		choices.add_child(b)
	line(pace, "Échap pendant leur tour : accélérer.", "MutedLabel")
	spring(v)
	row(v).add_child(back())


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The three lenses, a touch applies one; no zoom commands, two fingers do it.
func _fill_phone() -> void:
	var v := phone_page("Carte", LOW, UITheme.SP_4)
	var lenses := row(v, UITheme.SP_4)
	for o: Array in SettingsController.OPT.map_mode:
		var pick := func() -> void:
			main.prefs.set_value("map_mode", o[0])
			main.windows.refresh()
		var col := column(lenses, UITheme.SP_2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card := LensCard.make(o[0], main.map)
		card.custom_minimum_size = Vector2(240, clampf(root.size.y - 380.0, 70.0, 130.0))
		card.say(o[1], WORDS[o[0]][1])
		card.pressed.connect(pick)
		col.add_child(card)
		var t := PickRow.make(o[1], "", main.settings.map_mode == o[0], pick)
		t.icon = WORDS[o[0]][0]
		t.under = SHORT[o[0]]
		t.tall = 78.0
		col.add_child(t)
	var pace := row(v, UITheme.SP_3)
	line(pace, "Vitesse des autres maisons", "StrongLabel")
	for o: Array in SettingsController.OPT.ai_pause:
		var b := Widgets.btn(o[1], func() -> void:
			main.prefs.set_value("ai_pause", o[0])
			main.windows.refresh(), "", "%s\nVitesse des marches et des pauses pendant leur tour." % o[1], "ChipButton")
		b.toggle_mode = true
		b.custom_minimum_size.y = 46.0
		b.set_pressed_no_signal(is_equal_approx(main.settings.ai_pause, o[0]))
		pace.add_child(b)
	phone_tile("map", "Tout voir", func() -> void:
		main.windows.close()
		main.map.key_action("view_all"), "Affiche tout le royaume.")
	phone_tile("hide", "Carte seule", func() -> void:
		main.windows.close()
		main.hud.show_all(false), "Masque l'interface. Un bouton permet de la réafficher.")
