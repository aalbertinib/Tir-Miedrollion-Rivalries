class_name TablePage
extends FrontPage
## The online table: a chair per house, the invitation letter in the middle, the wax seal
## that opens the game once everyone is ready. A click on a chair says who will play it.

## Where the chairs stand (share of the free area) and what lies before them on the table.
const CHAIRS := [[Vector2(0.5, 0.0), Vector2(0.5, 0.17)], [Vector2(1.0, 0.27), Vector2(0.84, 0.38)], [Vector2(1.0, 0.72), Vector2(0.77, 0.72)],
	[Vector2(0.0, 0.72), Vector2(0.23, 0.72)], [Vector2(0.0, 0.27), Vector2(0.16, 0.38)]]

const LINK_TIP := "Autre adresse ou serveur relais, si le lien ne fonctionne pas chez vos amis."

var _table: OvalTable
var _seats: Dictionary[String, TableSeat] = {}
var _letter: Vellum
var _seal: WaxSeal
var _mid: VBoxContainer
var _left: HBoxContainer
var _right: HBoxContainer
var _chat: RichTextLabel      # in the discussion sheet, while it is open
var _read := 0                # chat lines already seen


func build() -> void:
	_read = main.net.chat.size()
	if phone():
		return   # laid out by fill()
	_table = OvalTable.new()
	root.add_child(_table)
	_seats = {}
	for f: String in GameData.PLAYERS:
		var s := TableSeat.new()
		s.house = f
		s.pressed.connect(_ask_chair.bind(f))
		root.add_child(s)
		_seats[f] = s
	_mid = VBoxContainer.new()
	_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid.add_theme_constant_override("separation", UITheme.SP_3)
	root.add_child(_mid)
	_letter = Vellum.make(370.0, 24.0, true)
	_letter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mid.add_child(_letter)
	_seal = WaxSeal.make("", main.start_game).sized(100.0 if compact() else 124.0)
	root.add_child(_seal)
	_left = HBoxContainer.new()
	_right = HBoxContainer.new()
	for h: HBoxContainer in [_left, _right]:
		h.add_theme_constant_override("separation", UITheme.SP_4)
		h.position = Vector2(28, 22)
		root.add_child(h)
	root.resized.connect(_place)


func closed() -> void:
	_chat = null


## Chairs around the oval, letter in the middle, seal at its near edge.
func _place() -> void:
	if not is_open() or root.size.x < 10.0 or phone():
		return
	var vp := root.size
	var small := compact()
	var top := 30.0 if small else 44.0
	var area := Rect2(24.0, top, vp.x - 48.0, vp.y - top - (118.0 if small else 130.0))
	var lift := 96.0
	var t := Rect2(area.position + Vector2(area.size.x * 0.17, lift), Vector2(area.size.x * 0.66, area.size.y - lift))
	_table.position = t.position
	_table.size = t.size
	var i := 0
	for f: String in _order():
		var s := _seats[f]
		s.size = s.get_combined_minimum_size()
		var a: Vector2 = CHAIRS[i][0]
		var seen := s.size
		s.position = (area.position + Vector2((area.size.x - seen.x) * a.x, (area.size.y - seen.y) * a.y) + (Vector2(60, -10) if i == 0 else Vector2.ZERO)).round()
		i += 1
	_mid.reset_size()
	_mid.position = (t.get_center() - _mid.size / 2.0 + Vector2(0, 14)).round()
	_seal.size = _seal.get_combined_minimum_size()
	_seal.position = Vector2(vp.x / 2.0 - _seal.size.x / 2.0, vp.y - _seal.size.y - 10.0).round()
	_right.reset_size()
	_right.position.x = vp.x - _right.size.x - 28.0


## Houses clockwise, mine at the head of the table.
func _order() -> Array:
	var l: Array = GameData.PLAYERS.duplicate()
	var k := maxi(0, l.find(main.setup.pick_house))
	return l.slice(k) + l.slice(0, k)


func fill() -> void:
	if phone():
		_fill_phone()
		return
	var net := main.net
	_table.places = []
	var order := _order()
	for i in order.size():
		_fill_seat(order[i], CHAIRS[i][1])
	_table.queue_redraw()
	_fill_letter()
	_fill_seal()
	main.clear_children(_left)
	main.clear_children(_right)
	_left.add_child(CommandTile.make("exit", tr("Quitter"), main.setup.go_back, tr("Quitte la table.\nRaccourci : Échap")).red())
	_choices(_left, _right)
	fill_chat()
	_place.call_deferred()


## Tiles: your own choices in mine, those of the whole table in all.
func _choices(mine: Node, all: Node) -> void:
	var net := main.net
	mine.add_child(CommandTile.make("banner", tr("Maison"), main.setup.go.bind("house"), tr("Change votre maison, sa couleur et vos héros.")))
	mine.add_child(CommandTile.make("player", tr("Nom"), main.setup.ask_name, tr("Votre nom à la table.")))
	var styles := net.resume.is_empty()   # a resumed game keeps its saved manners
	all.add_child(CommandTile.make("bot", tr("Ordinateurs"), _ask_computers, tr("Style de jeu et niveau des maisons sans joueur."),
		tr("Une partie reprise garde ses réglages.") if not styles else (tr("Réservé à l'hôte ou au maître du jeu.") if not net.i_lead() else "")))
	all.add_child(CommandTile.make("crown", tr("Maître du jeu"), _ask_lead, tr("Il voit tout, peut mettre la partie en pause et jouer les maisons libres."),
		tr("%s est déjà maître du jeu.") % net.name_of(net.mj_peer()) if net.mj_peer() not in [0, net.my_id()] else "").toggled_on(main.setup.pick_mj))
	var talk := CommandTile.make("chat", tr("Discussion"), _open_chat, tr("Parler à toute la table."))
	var fresh := net.chat.size() - _read
	talk.count = str(fresh) if fresh > 0 and _chat == null else ""
	all.add_child(talk)
	all.add_child(CommandTile.make("settings", tr("Réglages"), main.windows.open.bind("settings"), "Affichage, sons, aide.", "", "p_settings"))


# --- Phone -----------------------------------------------------------------------------------

## The five houses side by side, the invitation under them, the choices at the top right.
func _fill_phone() -> void:
	var net := main.net
	wipe()
	var v := phone_page(tr("Votre table") if net.role == "host" else tr("Table de %s") % net.name_of(1), 140.0, UITheme.SP_4, main.setup.go_back)
	var top := row(root, UITheme.SP_4)
	_choices(top, top)
	for t: CommandTile in top.get_children():
		t.sized(46.0)
	top.reset_size()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	var gap := Control.new()   # under the names of the tiles
	gap.custom_minimum_size.y = 14.0
	v.add_child(gap)
	var seats := row(v, UITheme.SP_3)
	seats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_seats = {}
	for f: String in _order():
		var s := TableSeat.new()
		s.house = f
		s.card = true
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		s.pressed.connect(_ask_chair.bind(f))
		_seats[f] = s
		seats.add_child(s)
		_fill_seat(f, Vector2.ZERO)
	if net.role == "host":
		phone_tile("copy", tr("Copier le lien"), _copy, tr("Copie le lien d'invitation, à envoyer à vos amis."), _no_link())
		phone_tile("link", tr("Options"), _ask_link, LINK_TIP)
	var say := net.status
	if say == "":
		say = tr("Envoyez le lien à vos amis : il ouvre le jeu et rejoint cette table.") if net.role == "host" else tr("Choisissez une maison et deux héros, puis « Je suis prêt ».")
	if "\n•" in say:   # the long advice: the rest is in « Options »
		say = say.get_slice("\n", 0) + tr("\nSur le même Wi-Fi, le lien fonctionne tel quel. Sinon, voyez « Options ».")
	if not net.resume.is_empty():
		say = tr("Partie reprise au tour %d. %s") % [net.resume.turn, say]
	var words := text(root, say, "SmallLabel")
	words.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	words.offset_left = clear_x()
	words.offset_right = root.size.x - 260.0
	words.offset_top = -112.0
	words.offset_bottom = -62.0
	words.grow_vertical = Control.GROW_DIRECTION_BEGIN   # long advice: over the buttons, not under them
	words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_seal = WaxSeal.make("", main.start_game)
	_fill_seal()
	phone_seal(_seal)
	_seal.house = main.setup.pick_house
	fill_chat()


func _fill_seat(f: String, spot: Vector2) -> void:
	var net := main.net
	var s := _seats[f]
	var holder := net.peer_of(f)
	var figures: Array[Texture2D] = []
	var ready := false
	s.mine = holder != 0 and holder == net.my_id()
	s.dye = Color(Look.SETS[main.setup.set_of(f)])
	s.holder = ""
	s.pale = false
	s.tone = UITheme.MUTED
	if holder != 0:
		var p: Dictionary = net.lobby[holder]
		s.holder = net.name_of(holder)
		s.who = s.holder + (" (vous)" if s.mine else "")
		for k: String in p.get("heroes", []):
			figures.append(Look.set_tex(main.setup.set_of(f), "%s_%s" % [k, p.get("genders", {}).get(k, "m")]))
		var done: bool = not net.resume.is_empty() or p.get("heroes", []).size() == 2
		ready = done and (holder == 1 or p.get("ready", false))
		if holder == 1:
			s.state = tr("Hôte de la table") if done else tr("Hôte, fait ses choix")
			s.state_icon = "crown"
			s.tone = UITheme.GOLD
		else:
			s.state = tr("Prêt") if ready else (tr("Pas encore prêt") if done else tr("Fait ses choix"))
			s.state_icon = "check" if ready else "hourglass"
			s.tone = UITheme.SUCCESS if ready else UITheme.MUTED
		if p.get("mj", false):
			s.who += tr(", maître du jeu")
	elif not main.online.resume_houses().is_empty() and f not in main.online.resume_houses():
		s.who = tr("Hors sauvegarde")
		s.state = tr("Absente de la sauvegarde")
		s.state_icon = "lock"
		s.pale = true
	else:
		var plays := net.seat(f)
		var locked := net.is_locked(f)
		s.who = {"ai": tr("Ordinateur"), "mj": tr("Maître du jeu"), "idle": tr("Vide")}[plays] if locked else tr("Place libre")
		s.state = {"ai": "Sinon, ordinateur" if not locked else SetupScreen.ai_style_name(net.ai_style(f)), "mj": tr("Sinon, maître du jeu") if not locked else tr("Réservée"), "idle": tr("Passera ses tours")}[plays]
		s.state_icon = {"ai": "bot", "mj": "player", "idle": "chair"}[plays]
		s.pale = plays == "idle"
	s.say(tr(GameData.FACTIONS[f].n), "%s. %s.\nClic : %s." % [s.who, s.state, tr("changer vos choix") if s.mine else tr("voir les options")])
	s.queue_redraw()
	s.heroes = figures
	if not s.card:
		_table.places.append({"at": spot, "heroes": figures, "ready": ready})


func _fill_letter() -> void:
	var net := main.net
	main.clear_children(_letter.col)
	while _mid.get_child_count() > 1:
		var c := _mid.get_child(1)
		_mid.remove_child(c)
		c.queue_free()
	var host := net.role == "host"
	line(_letter.col, tr("Invitation") if host else tr("Table de %s") % net.name_of(1), "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var say := tr("Envoyez ce lien à vos amis : il ouvre le jeu et rejoint cette table.") if host else tr("Choisissez une maison et deux héros, puis cliquez sur « Je suis prêt ».")
	if not net.resume.is_empty():
		say = tr("Partie reprise au tour %d. ") % net.resume.turn + (tr("Envoyez le lien à vos amis : chacun retrouve sa maison.") if host else tr("Reprenez votre maison, puis cliquez sur « Je suis prêt »."))
	text(_letter.col, say).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if host:
		var h := row(_mid, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
		h.add_child(CommandTile.make("copy", tr("Copier"), _copy, tr("Copie le lien d'invitation."), _no_link()))
		h.add_child(CommandTile.make("link", tr("Options"), _ask_link, LINK_TIP))
	if net.status != "":
		var l := text(_mid, net.status, "SmallLabel")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 380.0


func _copy() -> void:
	main.copy_text(main.net.link(), tr("Lien copié : envoyez-le à vos amis."))


## Why the link cannot be copied yet ("": it can).
func _no_link() -> String:
	return tr("Création du lien : un instant.") if main.net.code == "" else ""


func _fill_seal() -> void:
	var st := main.setup
	var net := main.net
	var why := st.choice_reason()
	_seal.house = st.pick_house
	if net.role == "client":
		_seal.words(tr("Prêt") if st.pick_ready else tr("Je suis prêt"), why if why != "" else ("Clic : annuler" if st.pick_ready else tr("Vos choix sont faits")))
		_seal.say(tr("Je suis prêt"), tr("L'hôte lance la partie quand tout le monde est prêt."))
	else:
		var left := net.problems()
		if why == "" and not left.is_empty():
			why = tr("En attente : %s.") % left[0]
		_seal.words(tr("Reprendre le tour %d") % net.resume.turn if not net.resume.is_empty() else tr("Commencer"), why if why != "" else (tr("Vous êtes seul à la table") if net.lobby.size() <= 1 else tr("Tout le monde est prêt")))
		_seal.say(_seal.caption, "\n".join(left) if not left.is_empty() else tr("La partie commence pour tous."))
	_seal.refuse(why)


# --- Sheets ----------------------------------------------------------------------------------

func _ask_chair(f: String) -> void:
	var net := main.net
	var st := main.setup
	var holder := net.peer_of(f)
	if holder == net.my_id():
		st.go("house")
		return
	var head: String = "%s, %s" % [tr(GameData.FACTIONS[f].n), _seats[f].who.to_lower() if holder == 0 else net.name_of(holder)]
	if holder != 0:
		var acts: Array[Order] = [Order.make("chat", tr("Écrire"), tr("Ouvre la discussion."), _open_chat)]
		if net.role == "host":
			acts.append(Order.make("exit", tr("Retirer"), tr("Sa place redevient libre."), func() -> void:
				main.ask.confirm("exit", tr("Retirer %s de la table ?") % net.name_of(holder), tr("Sa place redevient libre. Le lien d'invitation reste valable."), tr("Retirer"), net.exclude.bind(holder), tr("Annuler"))))
		acts.append(Order.make("close", tr("Fermer"), "", Callable()))
		main.ask.show("player", head, _seats[f].state + ".", acts)
		return
	var opts: Array[Order] = [Order.make("chair", tr("Choisir"), tr("Vous jouez cette maison."), st.choose_house.bind(f), st.house_reason(f))]
	if not net.i_lead() or (not main.online.resume_houses().is_empty() and f not in main.online.resume_houses()):
		opts.append(Order.make("close", tr("Fermer"), "", Callable()))
		main.ask.show("chair", head, _seats[f].state + ".", opts)
		return
	var locked := net.is_locked(f)
	var body := tr("Si personne ne prend cette maison, %s.") % {"ai": tr("l'ordinateur la joue"), "mj": tr("le maître du jeu la joue, en plus de la sienne"), "idle": tr("elle reste vide et passe ses tours")}[net.seat(f)]
	for o: Array in [["bot", tr("Ordinateur"), tr("L'ordinateur la joue."), "ai"], ["player", tr("Maître du jeu"), tr("Le maître du jeu la joue, en plus de la sienne."), "mj"], ["flag_down", tr("Vide"), tr("Elle passe tous ses tours."), "idle"]]:
		opts.append(Order.make(o[0], o[1], o[2], net.set_seat.bind(f, o[3]), tr("C'est déjà le cas.") if net.seat(f) == o[3] else ""))
	opts.append(Order.make("lock", tr("Libérer") if locked else tr("Réserver"), tr("Un joueur pourra de nouveau la choisir.") if locked else tr("Aucun joueur ne pourra la choisir."), net.set_lock.bind(f, not locked)))
	var manner: Control = null
	if net.resume.is_empty():
		manner = column(null)
		line(manner, tr("Style de jeu de l'ordinateur"), "SmallLabel")
		manner.add_child(SetupScreen.ai_style_button(net.ai_style(f), func(k: String) -> void: net.set_ai_style(f, k)))
	main.ask.show("chair", head, body, opts, Callable(), manner, "", 560.0)


func _ask_computers() -> void:
	var net := main.net
	var v := column(null, UITheme.SP_3)
	line(v, tr("Style de jeu"), "SmallLabel")
	v.add_child(SetupScreen.ai_style_button(SetupScreen.common_ai_style(net.ai_styles), func(k: String) -> void: net.set_ai_style("*", k)))
	var h := row(v, UITheme.SP_4)
	SetupScreen.ai_level_tiles(h, str(net.ai_styles.get(AI.LEVEL_KEY, AI.LEVEL_DEFAULT)), func(k: String) -> void:
		net.set_ai_style(AI.LEVEL_KEY, k)
		for t: CommandTile in h.get_children():
			t.set_pressed_no_signal(t.caption == AI.LEVELS[k].n)
			t.queue_redraw())
	main.ask.show("bot", tr("Maisons de l'ordinateur"), "", [Order.make("check", tr("Fermer"), "", Callable())], Callable(), v)


func _ask_lead() -> void:
	var st := main.setup
	var on := st.pick_mj
	main.ask.show("crown", tr("Maître du jeu"), tr("Il voit tout, peut modifier la partie ou la mettre en pause, et décide qui joue les maisons libres. Il peut aussi avoir sa propre maison. Un seul par table."), [
		Order.make("close", tr("Annuler"), tr("Ne change rien.\nRaccourci : Échap"), fill),
		Order.make("crown", tr("Laisser ce rôle") if on else tr("Prendre ce rôle"), "", func() -> void:
			st.pick_mj = not on
			st.pick_ready = false
			st.check())], fill)


func _ask_link() -> void:
	var net := main.net
	var v := column(null, UITheme.SP_3)
	var addr := LineEdit.new()
	addr.placeholder_text = tr("exemple.fr ou adresse IP")
	addr.tooltip_text = tr("Autre adresse\nVotre adresse IP publique si vous avez ouvert le port de votre box, ou votre adresse Tailscale ou ZeroTier.")
	field(v, tr("Autre adresse"), addr)
	var relay := LineEdit.new()
	relay.placeholder_text = tr("Aucun")
	relay.text = Net.saved_relay()
	relay.tooltip_text = tr("Serveur relais\nSeulement si vous ou un ami en avez un (port %d par défaut). Gardé pour les prochaines parties. Laissez vide pour ne pas en utiliser.") % Relay.DEFAULT_PORT
	field(v, tr("Serveur relais"), relay)
	var why := tr("À remplir seulement si le lien ne fonctionne pas chez vos amis.")
	if phone():
		why = tr("Si le lien ne fonctionne pas : une adresse Tailscale ou ZeroTier, ou votre adresse IP publique, port UDP %d redirigé.") % net.port()
	main.ask.show("link", tr("Options du lien"), why, [Order.make("close", tr("Fermer"), "", Callable()),
		Order.make("check", tr("Appliquer"), tr("Crée un nouveau lien avec ces réglages."), func() -> void:
			var err := net.set_public_addr(addr.text) if addr.text.strip_edges() != "" else ""
			if err == "" and relay.text.strip_edges() != Net.saved_relay():
				err = net.set_relay(relay.text)
			main.snack(err if err != "" else tr("Nouveau lien prêt : copiez-le à nouveau."), "warn" if err != "" else "ok"))], Callable(), v)


func _open_chat() -> void:
	var v := column(null, UITheme.SP_3)
	_chat = RichTextLabel.new()
	_chat.theme_type_variation = "NoteRich"
	_chat.bbcode_enabled = true
	_chat.scroll_following = true
	_chat.custom_minimum_size = Vector2(500, 130 if phone() else 240)
	v.add_child(_chat)
	var h := row(v)
	var say := LineEdit.new()
	say.placeholder_text = tr("Votre message…")
	say.max_length = 300
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(say)
	var send := func() -> void:
		main.net.say(say.text)
		say.clear()
	say.text_submitted.connect(func(_t: String) -> void: send.call())
	h.add_child(CommandTile.make("next", tr("Envoyer"), send, tr("Raccourci : Entrée")).sized(40.0))
	var done := func() -> void:
		_chat = null
		_read = main.net.chat.size()
		if is_open():
			fill()
	main.ask.show("chat", tr("Discussion"), "", [Order.make("close", tr("Fermer"), tr("Raccourci : Échap"), done)], done, v, "chat", 560.0)
	fill_chat()
	say.grab_focus.call_deferred()


## New line in the discussion.
func on_chat() -> void:
	if is_open():
		fill()


func fill_chat() -> void:
	if not is_instance_valid(_chat):
		return
	_read = main.net.chat.size()
	var out: Array[String] = []
	for e: Dictionary in main.net.chat:
		var t := str(e.text).replace("[", "[lb]")
		out.append("[i]%s[/i]" % t if e.who == "" else "[b]%s[/b] : %s" % [str(e.who).replace("[", "[lb]"), t])
	_chat.text = "\n".join(out) if not out.is_empty() else tr("[i]Aucun message.[/i]")
