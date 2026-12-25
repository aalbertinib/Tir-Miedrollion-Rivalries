class_name HousePage
extends FrontPage
## « Choisissez votre maison »: the five banners, the dye, two heroes out of three.


func fill() -> void:
	wipe()
	var st := main.setup
	if phone():
		_fill_phone()
		return
	var small := compact()
	var v := page(56.0, 0.0, UITheme.SP_3)
	page_margin().add_theme_constant_override("margin_bottom", 0)
	_banners(rail(v), tall() * (0.40 if small else 0.44))
	var mid := row(v, UITheme.SP_5)
	var say := column(mid, 0)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line(say, "Choisissez votre maison", "HeadingLabel" if small else "TitleLabel")
	line(say, "Reprise de la partie sauvegardée, tour %d" % _resume_turn() if st.resuming() else "Puis vos deux héros", "MutedLabel")
	if st.pick_house != "" and not st.resuming():
		_dyes(mid)
	spring(v)
	var band := PanelContainer.new()
	var sb := UITheme.box(UITheme.CARD, 0, Vector4(56, 0, 56, 18), UITheme.OUTLINE, 0)
	sb.border_width_top = 2
	sb.expand_margin_left = 60.0
	sb.expand_margin_right = 60.0
	sb.content_margin_left = 0.0
	sb.content_margin_right = 0.0
	sb.expand_margin_top = -(130.0 if small else 190.0)   # the figures stand on its edge
	band.add_theme_stylebox_override("panel", sb)
	v.add_child(band)
	var h := row(band, UITheme.SP_5)
	if st.resuming():
		var l := text(h, "Les héros et les couleurs sont ceux de la sauvegarde.", "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.y = 200.0
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	else:
		for k: String in ["dip", "str", "cha"]:
			_hero(h, k, 130.0 if small else 190.0)
	var why := st.choice_reason()
	var seal := WaxSeal.make("Continuer" if not st.resuming() or main.net.is_online() else "Reprendre", _next, "", why)
	seal.house = st.pick_house
	seal.say(seal.caption, "Revient à la table." if main.net.is_online() else ("La partie reprend." if st.resuming() else "Ensuite : vos adversaires."))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(seal.sized(112.0 if small else 140.0))
	var side := row(h, UITheme.SP_3)   # within the band: their names clear of its edge
	side.size_flags_vertical = Control.SIZE_SHRINK_END
	side.add_child(CommandTile.make("prev", "Table" if main.net.is_online() else "Retour", st.go_back, "Revient à l'écran précédent.\nRaccourci : Échap"))
	if main.net.is_online():
		side.add_child(CommandTile.make("player", "Nom", st.ask_name, "Votre nom à la table."))
	side.add_child(CommandTile.make("rules", "Règles", main.rules_win.open.bind("Maisons neutres", ""), "Ouvre le livre des règles."))


func _resume_turn() -> int:
	return int(main.resume_data.turn if not main.resume_data.is_empty() else main.net.resume.get("turn", 0))


func _next() -> void:
	if main.net.is_online():
		main.setup.go("table")
	elif main.setup.resuming():
		main.start_game()
	else:
		main.setup.go("rivals")


func _banners(h: HBoxContainer, most: float) -> void:
	var st := main.setup
	var w := minf(200.0, (root.get_viewport_rect().size.x - 520.0) / 4.0)
	for f: String in GameData.PLAYERS:
		var on := f == st.pick_house
		var b := HouseBanner.make(f, w * (1.5 if on else 1.0), most * (1.0 if on else 0.7))
		b.crest_px = b.breadth * (0.42 if on else 0.5)
		b.top_pad = 14.0 if compact() else 26.0
		b.dye = Color(Look.SETS[st.set_of(f)])
		b.name_under = GameData.FACTIONS[f].n
		b.name_px = UITheme.FS_TITLE - 8 if on else UITheme.FS_H2
		b.mine = on
		var home := lands(f)
		if on and not compact():
			b.notes = ["Capitale : " + home[0], ", ".join(home.slice(1))]
		b.say(b.name_under, "Capitale : %s. Provinces : %s." % [home[0], ", ".join(home.slice(1))])
		b.refuse(st.house_reason(f))
		b.pressed.connect(st.choose_house.bind(f))
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(b)
	h.custom_minimum_size.y = most


## Provinces of a house at the start, its capital first.
static func lands(f: String) -> Array:
	var out := MapData.PROV.keys().filter(func(n: String) -> bool: return MapData.PROV[n].fac == f)
	out.sort_custom(func(a: String, _b: String) -> bool: return MapData.PROV[a].capital)
	return out


func _dyes(parent: Node) -> void:
	var st := main.setup
	var v := column(parent, 2)
	var now := st.set_of(st.pick_house)
	var gave := GameData.PLAYERS.filter(func(f: String) -> bool: return f != st.pick_house and Look.DEFAULT[f] == now)
	line(v, "Couleur : %s%s" % [Look.SET_NAMES[now].to_lower(), ", %s prend la vôtre" % GameData.FACTIONS[gave[0]].n if not gave.is_empty() else ""], "SmallLabel")
	_swatches(v, 64.0)


func _swatches(parent: Node, high: float) -> void:
	var st := main.setup
	var now := st.set_of(st.pick_house)
	var h := row(parent, 3)
	var taken: Array = main.net.taken("set") if main.net.is_online() else []
	for s: String in Look.SETS:
		var d := DyeSwatch.make(s, s == now, func() -> void:
			st.pick_set = s
			st.check(), "Déjà prise par un autre joueur." if s in taken and s != st.pick_set else "")
		d.tall = high
		h.add_child(d)


func _hero(parent: Node, k: String, px: float) -> void:
	var st := main.setup
	var on := st.pick_heroes.has(k)
	var h := row(parent, UITheme.SP_1)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := HeroPick.make(k, on, Look.set_tex(st.set_of(st.pick_house) if st.pick_house != "" else "gray", "%s_%s" % [k, st.pick_gender[k]]), px)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(st.toggle_hero.bind(k))
	h.add_child(b)
	var g := column(b, UITheme.SP_1)   # beside the figure they change
	g.position = Vector2(px + 14.0, px - 134.0)
	for s: Array in [["m", "man", "Homme"], ["f", "woman", "Femme"]]:
		g.add_child(CommandTile.make(s[1], s[2], st.choose_gender.bind(k, s[0]), "Apparence de la figurine.").sized(34.0).toggled_on(st.pick_gender[k] == s[0]))


# --- Phone -----------------------------------------------------------------------------------

func _fill_phone() -> void:
	var st := main.setup
	var v := phone_page("Reprendre au tour %d" % _resume_turn() if st.resuming() else "Votre maison et deux héros", LOW_SEAL, UITheme.SP_3 if tight() else UITheme.SP_4, st.go_back)
	var hang := row(v, UITheme.SP_4)
	hang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for f: String in GameData.PLAYERS:
		var on := f == st.pick_house
		var b := HouseBanner.make(f, 150.0, (150.0 if on else 130.0) - (24.0 if tight() else 0.0))
		b.crest_px = 30.0 if tight() else 50.0
		b.top_pad = 3.0 if tight() else 4.0
		b.dye = Color(Look.SETS[st.set_of(f)])
		b.name_under = GameData.FACTIONS[f].n
		b.name_px = 19 if tight() else UITheme.FS_H2   # clear of the notch
		b.mine = on
		var home := lands(f)
		b.say(b.name_under, "Capitale : %s. Provinces : %s." % [home[0], ", ".join(home.slice(1))])
		b.refuse(st.house_reason(f))
		b.pressed.connect(st.choose_house.bind(f))
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hang.add_child(b)
	if st.resuming():
		text(v, "Les héros et les couleurs sont ceux de la sauvegarde.", "MutedLabel")
	else:
		var h := row(v, UITheme.SP_3)
		for k: String in ["dip", "str", "cha"]:
			_phone_hero(h, k)
	phone_tile("rules", "Règles", main.rules_win.open.bind("Maisons neutres", ""), "Ouvre le livre des règles.")
	if main.net.is_online():
		phone_tile("player", "Nom", st.ask_name, "Votre nom à la table.")
	if st.pick_house != "" and not st.resuming():
		_swatches(_foot, 46.0)
	var seal := WaxSeal.make("Continuer" if not st.resuming() or main.net.is_online() else "Reprendre", _next, "Revient à la table." if main.net.is_online() else ("La partie reprend." if st.resuming() else "Ensuite : vos adversaires."), st.choice_reason())
	phone_seal(seal)
	seal.house = st.pick_house


func _phone_hero(parent: Node, k: String) -> void:
	var st := main.setup
	var man: bool = st.pick_gender[k] == "m"
	var b := HeroPick.make(k, st.pick_heroes.has(k), Look.set_tex(st.set_of(st.pick_house) if st.pick_house != "" else "gray", "%s_%s" % [k, st.pick_gender[k]]), 112.0 if tight() else 136.0)
	b.card = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(st.toggle_hero.bind(k))
	parent.add_child(b)
	var swap := CommandTile.make("man" if man else "woman", "", st.choose_gender.bind(k, "f" if man else "m"), "").sized(40.0)
	swap.bare = true
	swap.touch = 6.0
	swap.say("Homme" if man else "Femme", "Touchez pour changer l'apparence de la figurine.")
	b.add_child(swap)
	swap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 6)   # on the portrait it changes
