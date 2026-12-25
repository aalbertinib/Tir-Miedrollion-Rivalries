class_name RivalsPage
extends FrontPage
## Solo: how each computer house plays, its level, who throws the dice; then the game opens.


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var st := main.setup
	var small := compact()
	var v := page(56.0, 0.0, UITheme.SP_4)
	var hang := rail(v)
	hang.alignment = BoxContainer.ALIGNMENT_BEGIN
	hang.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var h := tall() * (0.36 if small else 0.52)
	for f: String in GameData.PLAYERS.filter(func(p: String) -> bool: return p != st.pick_house):
		var c := column(hang, UITheme.SP_2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(_banner(f, h, GameData.FACTIONS[f].n))
		var ob := SetupScreen.ai_style_button(str(st.ai_styles.get(f, "")), func(k: String) -> void: st.ai_styles[f] = k)
		ob.icon = Icons.tex("bot", 20, Color.WHITE)
		field(c, "Style de jeu", ob)
	var me := column(hang)
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mine := _banner(st.pick_house, h * 1.1, "Vous")
	mine.notes = [GameData.FACTIONS[st.pick_house].n]
	mine.mine = true
	mine.pressed.connect(st.go.bind("house"))
	mine.say("Vous", "Clic : changer de maison.")
	me.add_child(mine)
	spring(v)
	var foot_row := row(v, UITheme.SP_6)
	var left := row(foot_row, UITheme.SP_4)
	left.size_flags_vertical = Control.SIZE_SHRINK_END
	left.add_child(CommandTile.make("prev", "Retour", st.go_back, "Revient au choix de votre maison.\nRaccourci : Échap"))
	left.add_child(CommandTile.make("bot", "Même style", _same, "Donne le même style de jeu à toutes les maisons."))
	spring(foot_row)
	var lvl := column(foot_row, UITheme.SP_1)
	lvl.size_flags_vertical = Control.SIZE_SHRINK_END
	line(lvl, "Niveau de l'ordinateur", "SmallLabel")
	SetupScreen.ai_level_tiles(row(lvl, UITheme.SP_4), str(st.ai_styles.get(AI.LEVEL_KEY, AI.LEVEL_DEFAULT)), func(k: String) -> void:
		st.ai_styles[AI.LEVEL_KEY] = k
		fill())
	var dice := column(foot_row, UITheme.SP_1)
	dice.size_flags_vertical = Control.SIZE_SHRINK_END
	line(dice, "Dés de l'ordre du tour", "SmallLabel")
	var dr := row(dice, UITheme.SP_4)
	for s: Array in [["manual", "game", "Manuels", "Vous lancez vos deux dés vous-même."], ["auto", "next", "Automatiques", "Les dés sont lancés pour vous."]]:
		dr.add_child(CommandTile.make(s[1], s[2], func() -> void:
			main.prefs.set_value("dice", s[0])
			fill(), s[3]).toggled_on(main.settings.dice == s[0]))
	spring(foot_row)
	var seal := WaxSeal.make("Commencer", main.start_game, "Deux façons de gagner : le plus de Prestige après 20 tours, ou %d capitales." % GameData.CAPITAL_MAJORITY, st.choice_reason())
	seal.house = st.pick_house
	foot_row.add_child(seal.sized(120.0 if small else 150.0))


func _banner(f: String, h: float, name: String) -> HouseBanner:
	var b := HouseBanner.make(f, minf(230.0, (root.get_viewport_rect().size.x - 260.0) / 5.0), h)
	b.crest_px = b.breadth * 0.45
	b.top_pad = 28.0
	b.name_under = name
	b.name_px = UITheme.FS_H1
	b.dye = Color(Look.SETS[main.setup.set_of(f)])
	b.say(name, "Jouée par l'ordinateur.")
	return b


func _same() -> void:
	var rows: Array[Order] = []
	for k: String in [""] + AI.PROFILES.keys():
		rows.append(Order.make("bot", SetupScreen.ai_style_name(k), "", func() -> void:
			for f: String in GameData.PLAYERS:
				main.setup.ai_styles[f] = k
			fill()))
	main.ask.choose("Même style pour toutes", "S'applique à toutes les maisons de l'ordinateur.", rows)


# --- Phone -----------------------------------------------------------------------------------

## Four rivals side by side with their style, then level and dice.
func _fill_phone() -> void:
	var st := main.setup
	var v := phone_page("Vos adversaires", LOW_SEAL, UITheme.SP_4, st.go_back)
	var hang := row(v, UITheme.SP_4)
	hang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for f: String in GameData.PLAYERS.filter(func(p: String) -> bool: return p != st.pick_house):
		var c := column(hang, UITheme.SP_3)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := _banner(f, 108.0 if tight() else 140.0, GameData.FACTIONS[f].n)
		b.crest_px = 30.0 if tight() else 50.0
		b.top_pad = 3.0 if tight() else 4.0
		b.name_px = 19 if tight() else UITheme.FS_H2   # clear of the notch
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(b)
		var cur := str(st.ai_styles.get(f, ""))
		var pick := Widgets.btn(SetupScreen.ai_style_name(cur), _style_of.bind(f), "", "Style de jeu\nAléatoire : tiré au sort au début de la partie.", "ChipButton")
		pick.icon = Icons.tex("bot", 20, Color.WHITE)
		pick.custom_minimum_size.y = 46.0
		c.add_child(pick)
	var ask := row(v, UITheme.SP_6)
	_line_of(ask, "Niveau", AI.LEVELS.keys().filter(func(k: String) -> bool: return not AI.LEVELS[k].get("hidden", false)).map(func(k: String) -> Array: return [k, AI.LEVELS[k].n]),
		str(st.ai_styles.get(AI.LEVEL_KEY, AI.LEVEL_DEFAULT)), func(k: String) -> void:
			st.ai_styles[AI.LEVEL_KEY] = k
			fill())
	_line_of(ask, "Dés du premier tour", [["manual", "Je les lance"], ["auto", "Automatiques"]], str(main.settings.dice), func(k: String) -> void:
		main.prefs.set_value("dice", k)
		fill())
	phone_tile("bot", "Même style pour toutes", _same, "Donne le même style de jeu à toutes les maisons.")
	var seal := WaxSeal.make("Commencer", main.start_game, "Deux façons de gagner : le plus de Prestige après 20 tours, ou %d capitales." % GameData.CAPITAL_MAJORITY, st.choice_reason())
	phone_seal(seal)
	seal.house = st.pick_house


## A name, then its choices as chips; the one kept is pressed.
func _line_of(parent: Node, words: String, choices: Array, cur: String, on_pick: Callable) -> void:
	var h := row(parent, UITheme.SP_2)
	line(h, words, "StrongLabel")
	for c: Array in choices:
		var b := Widgets.btn(str(c[1]), on_pick.bind(c[0]), "", str(c[1]), "ChipButton")
		b.toggle_mode = true
		b.button_pressed = c[0] == cur
		b.custom_minimum_size = Vector2(100, 46)
		h.add_child(b)


func _style_of(f: String) -> void:
	var rows: Array[Order] = []
	for k: String in [""] + AI.PROFILES.keys():
		rows.append(Order.make("bot", SetupScreen.ai_style_name(k), "", func() -> void:
			main.setup.ai_styles[f] = k
			fill()))
	main.ask.choose("Style de jeu, %s" % GameData.FACTIONS[f].n, "Aléatoire : tiré au sort au début de la partie.", rows)
