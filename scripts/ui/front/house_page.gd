class_name HousePage
extends FrontPage
## « Choisissez votre maison »: the five banners, the dye, two heroes out of three.

var _shown := {}      # choices as last drawn
var _was := {}        # and before the last change: what moves starts from there
var _since := 0       # when it changed (ms)
var _gone := 0.0      # seconds since then, at this filling (0: just changed)


func build() -> void:
	super()
	_shown = _choices()
	_was = _shown


func _choices() -> Dictionary:
	var st := main.setup
	return {"house": st.pick_house, "heroes": st.pick_heroes.keys(), "looks": GameData.HERO_TYPES.keys().map(_look)}


## Colours and appearance of hero k.
func _look(k: String) -> Array:
	var st := main.setup
	return [st.set_of(st.pick_house) if st.pick_house != "" else "gray", "%s_%s" % [k, st.pick_gender[k]]]


func fill() -> void:
	wipe()
	var now := _choices()
	_gone = (Time.get_ticks_msec() - _since) / 1000.0
	if now != _shown:
		_gone = 0.0
		_was = _shown
		_shown = now
		_since = Time.get_ticks_msec()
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
	line(say, tr("Choisissez votre maison"), "HeadingLabel" if small else "TitleLabel")
	line(say, tr("Reprise de la partie sauvegardée, tour %d") % _resume_turn() if st.resuming() else tr("Puis vos deux héros"), "MutedLabel")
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
	sb.expand_margin_top = -(0.0 if st.resuming() else (130.0 if small else 190.0))   # the figures stand on its edge
	band.add_theme_stylebox_override("panel", sb)
	v.add_child(band)
	var h := row(band, UITheme.SP_5)
	if st.resuming():
		var l := text(h, tr("Les héros et les couleurs sont ceux de la sauvegarde."), "MutedLabel")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_END
	else:
		for k: String in ["dip", "str", "cha"]:
			_hero(h, k, 130.0 if small else 190.0)
	var seal := _seal()
	seal.house = st.pick_house
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(seal.sized(112.0 if small else 140.0))
	var side := row(h, UITheme.SP_3)   # within the band: their names clear of its edge
	side.size_flags_vertical = Control.SIZE_SHRINK_END
	if st.resuming():   # the line rises just above the buttons, text and labels all below it
		band.resized.connect(func() -> void: sb.expand_margin_top = -maxf(0.0, band.size.y - side.size.y - 26.0))
	side.add_child(CommandTile.make("prev", tr("Table") if main.net.is_online() else tr("Retour"), st.go_back, tr("Revient à l'écran précédent.\nRaccourci : Échap")))
	if main.net.is_online():
		side.add_child(CommandTile.make("player", tr("Nom"), st.ask_name, tr("Votre nom à la table.")))
	side.add_child(CommandTile.make("rules", tr("Règles"), main.rules_win.open.bind(tr("Maisons neutres"), ""), tr("Ouvre le livre des règles.")))


func _seal() -> WaxSeal:
	var online := main.net.is_online()
	var again := main.setup.resuming()
	return WaxSeal.make(tr("Reprendre") if again and not online else tr("Continuer"), _next, tr("Revient à la table.") if online else (tr("La partie reprend.") if again else tr("Ensuite : vos adversaires.")), main.setup.choice_reason())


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
		var b := _banner(f, w * (1.5 if on else 1.0), most * (1.0 if on else 0.7))
		b.crest_px = b.breadth * (0.42 if on else 0.5)
		b.top_pad = 14.0 if compact() else 26.0
		b.name_px = UITheme.FS_TITLE - 8 if on else UITheme.FS_H2
		if on and not compact():
			var home := lands(f)
			b.notes = ["Capitale : " + home[0], ", ".join(home.slice(1))]
		h.add_child(b)
		if _was.house != st.pick_house and f in [_was.house, st.pick_house]:
			b.unroll(w * (1.0 if on else 1.5), most * (0.7 if on else 1.0), w * (0.5 if on else 1.5 * 0.42), _gone)
	h.custom_minimum_size.y = most


## Banner of house f: a click takes that house.
func _banner(f: String, wide: float, high: float) -> HouseBanner:
	var st := main.setup
	var b := HouseBanner.make(f, wide, high)
	b.dye = Color(Look.SETS[st.set_of(f)])
	b.name_under = tr(GameData.FACTIONS[f].n)
	b.mine = f == st.pick_house
	if main.net.is_online():
		var who := main.net.peer_of(f) if not b.mine else main.net.my_id()
		b.holder = main.player_name if b.mine else (main.net.name_of(who) if who != 0 else "")
	var home := lands(f)
	b.say(b.name_under, "Capitale : %s. Provinces : %s." % [home[0], ", ".join(home.slice(1))])
	b.refuse(st.house_reason(f))
	b.pressed.connect(st.choose_house.bind(f))
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return b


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
	line(v, "Couleur : %s%s" % [Look.SET_NAMES[now].to_lower(), tr(", %s prend la vôtre") % tr(GameData.FACTIONS[gave[0]].n) if not gave.is_empty() else ""], "SmallLabel")
	_swatches(v, 64.0)


func _swatches(parent: Node, high: float) -> void:
	var st := main.setup
	var now := st.set_of(st.pick_house)
	var h := row(parent, 3)
	var taken: Array = main.net.taken("set") if main.net.is_online() else []
	for s: String in Look.SETS:
		var d := DyeSwatch.make(s, s == now, func() -> void:
			st.pick_set = s
			st.check(), tr("Déjà prise par un autre joueur.") if s in taken and s != st.pick_set else "")
		d.tall = high
		h.add_child(d)


## Hero of kind k, in the colours chosen; a click takes or leaves them.
func _pick(parent: Node, k: String, px: float) -> HeroPick:
	var st := main.setup
	var b := HeroPick.make(k, st.pick_heroes.has(k), Look.set_tex(_look(k)[0], _look(k)[1]), px)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(st.toggle_hero.bind(k))
	parent.add_child(b)
	if _was.heroes.has(k) != b.chosen:
		b.step_up(_gone)
	var i := GameData.HERO_TYPES.keys().find(k)
	var old: Array = _was.looks[i]
	if old != _look(k):
		b.change_from(Look.set_tex(old[0], old[1]), 0.05 * i, _gone)
	return b


func _hero(parent: Node, k: String, px: float) -> void:
	var st := main.setup
	var h := row(parent, UITheme.SP_1)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := _pick(h, k, px)
	var g := column(b, UITheme.SP_1)   # beside the figure they change
	g.position = Vector2(px + 14.0, px - 134.0)
	for s: Array in [["m", "man", tr("Homme")], ["f", "woman", tr("Femme")]]:
		g.add_child(CommandTile.make(s[1], s[2], st.choose_gender.bind(k, s[0]), tr("Apparence de la figurine.")).sized(34.0).toggled_on(st.pick_gender[k] == s[0]))


# --- Phone -----------------------------------------------------------------------------------

func _fill_phone() -> void:
	var st := main.setup
	var v := phone_page(tr("Reprendre au tour %d") % _resume_turn() if st.resuming() else tr("Votre maison et deux héros"), LOW_SEAL, UITheme.SP_3 if tight() else UITheme.SP_4, st.go_back)
	var hang := row(v, UITheme.SP_4)
	hang.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for f: String in GameData.PLAYERS:
		var b := _banner(f, 150.0, (150.0 if f == st.pick_house else 130.0) - (24.0 if tight() else 0.0) + (26.0 if main.net.is_online() else 0.0))   # room for the holder's name
		b.crest_px = 30.0 if tight() else 50.0
		b.top_pad = 3.0 if tight() else 4.0
		b.name_px = 19 if tight() else UITheme.FS_H2   # clear of the notch
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hang.add_child(b)
		if _was.house != st.pick_house and f in [_was.house, st.pick_house]:
			b.unroll(b.breadth, b.length + (-20.0 if b.mine else 20.0), b.crest_px, _gone)
	if st.resuming():
		text(v, tr("Les héros et les couleurs sont ceux de la sauvegarde."), "MutedLabel")
	else:
		var h := row(v, UITheme.SP_3)
		for k: String in ["dip", "str", "cha"]:
			_phone_hero(h, k)
	phone_tile("rules", tr("Règles"), main.rules_win.open.bind(tr("Maisons neutres"), ""), tr("Ouvre le livre des règles."))
	if main.net.is_online():
		phone_tile("player", tr("Nom"), st.ask_name, tr("Votre nom à la table."))
	if st.pick_house != "" and not st.resuming():
		_swatches(_foot, 46.0)
	var seal := _seal()
	phone_seal(seal)
	seal.house = st.pick_house


func _phone_hero(parent: Node, k: String) -> void:
	var st := main.setup
	var man: bool = st.pick_gender[k] == "m"
	var b := _pick(parent, k, 112.0 if tight() else 136.0)
	b.card = true
	var swap := CommandTile.make("man" if man else "woman", "", st.choose_gender.bind(k, "f" if man else "m"), "").sized(40.0)
	swap.bare = true
	swap.touch = 6.0
	swap.say(tr("Homme") if man else tr("Femme"), tr("Touchez pour changer l'apparence de la figurine."))
	b.add_child(swap)
	swap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)   # clear of the figure and the words
