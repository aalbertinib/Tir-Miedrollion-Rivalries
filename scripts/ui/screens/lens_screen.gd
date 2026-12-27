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
	title(v, tr("Carte"), tr("Trois filtres. Raccourci pour passer de l'un à l'autre : %s.") % Keybinds.first_label("map_mode"))
	var lenses := row(v, UITheme.SP_5)
	for o: Array in SettingsController.OPT.map_mode:
		var col := column(lenses, UITheme.SP_3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pick := _choose.bind("map_mode", o[0])
		var card := LensCard.make(o[0], main.map)
		card.custom_minimum_size.y = 160.0 if compact() else 250.0
		card.say(tr(o[1]), tr(WORDS[o[0]][1]) + tr("\nClic : appliquer ce filtre."))
		card.pressed.connect(pick)
		col.add_child(card)
		var under := row(col, UITheme.SP_4)
		under.add_child(CommandTile.make(WORDS[o[0]][0], tr(o[1]), pick, tr(WORDS[o[0]][1])).toggled_on(main.settings.map_mode == o[0]))
		var l := text(under, WORDS[o[0]][1], "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var low := row(v, UITheme.SP_6 * 2)
	var look := column(low, UITheme.SP_3)
	line(look, tr("Vue"), "HeadingLabel")
	var tiles := row(look, UITheme.SP_4)
	for t: Array in [["target", tr("Recentrer"), "recenter", tr("Centre la carte sur votre sélection.")], ["home", tr("Capitale"), "home", tr("Centre la carte sur votre capitale, puis sur la suivante.")],
			["map", tr("Tout voir"), "view_all", tr("Affiche tout le royaume.")], ["plus", tr("Zoom avant"), "zoom_in", tr("Rapproche la carte. Aussi à la molette.")], ["minus", tr("Zoom arrière"), "zoom_out", tr("Éloigne la carte. Aussi à la molette.")]]:
		tiles.add_child(CommandTile.make(t[0], t[1], _view.bind(t[2]), t[3], "", t[2]))
	tiles.add_child(CommandTile.make("hide", tr("Carte seule"), _alone, tr("Masque l'interface. Un bouton permet de la réafficher."), "", "hide"))
	var pace := column(low, UITheme.SP_3)
	line(pace, tr("Vitesse des autres maisons"), "HeadingLabel")
	var choices := row(pace, UITheme.SP_2)
	_paces(choices)
	line(pace, tr("Échap pendant leur tour : accélérer."), "MutedLabel")
	spring(v)
	row(v).add_child(back())


func _choose(key: String, value: Variant) -> void:
	main.prefs.set_value(key, value)
	main.windows.refresh()


func _view(what: String) -> void:
	main.windows.close()
	main.map.key_action(what)


func _alone() -> void:
	main.windows.close()
	main.hud.show_all(false)


## The paces of the other houses, the one kept pressed.
func _paces(parent: Node, high := 0.0) -> void:
	for o: Array in SettingsController.OPT.ai_pause:
		var b := Widgets.btn(tr(o[1]), _choose.bind("ai_pause", o[0]), "", tr("%s\nVitesse des marches et des pauses pendant leur tour.") % tr(o[1]), "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(is_equal_approx(main.settings.ai_pause, o[0]))
		if high > 0.0:
			b.custom_minimum_size.y = high
		parent.add_child(b)


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The three lenses, a touch applies one; no zoom commands, two fingers do it.
func _fill_phone() -> void:
	var v := phone_page(tr("Carte"), LOW, UITheme.SP_4)
	var lenses := row(v, UITheme.SP_4)
	for o: Array in SettingsController.OPT.map_mode:
		var pick := _choose.bind("map_mode", o[0])
		var col := column(lenses, UITheme.SP_2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card := LensCard.make(o[0], main.map)
		card.custom_minimum_size = Vector2(240, clampf(root.size.y - 380.0, 70.0, 130.0))
		card.say(tr(o[1]), tr(WORDS[o[0]][1]))
		card.pressed.connect(pick)
		col.add_child(card)
		var t := PickRow.make(tr(o[1]), "", main.settings.map_mode == o[0], pick)
		t.icon = WORDS[o[0]][0]
		t.under = SHORT[o[0]]
		t.tall = 78.0
		col.add_child(t)
	var pace := row(v, UITheme.SP_3)
	line(pace, tr("Vitesse des autres maisons"), "StrongLabel")
	_paces(pace, 46.0)
	phone_tile("map", tr("Tout voir"), _view.bind("view_all"), tr("Affiche tout le royaume."))
	phone_tile("hide", tr("Carte seule"), _alone, tr("Masque l'interface. Un bouton permet de la réafficher."))
