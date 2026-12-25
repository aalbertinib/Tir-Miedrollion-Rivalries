class_name JoinPage
extends FrontPage
## « Jouer en ligne »: your name, then open a table or join one with the letter received.

var _trouble: VBoxContainer
var _open_tile: CommandTile
var _join_tile: CommandTile
var _back_row: Control


func build() -> void:
	var st := main.setup
	var tall_room := not phone()
	var v := page(56.0, 34.0, UITheme.SP_3 if compact() else UITheme.SP_5) if tall_room else phone_page("Jouer en ligne", EDGE, UITheme.SP_3, st.go_back)
	if tall_room:
		title(v, "Jouer en ligne", "Indiquez votre nom, puis ouvrez une table ou rejoignez celle d'un ami.")
	var name := _edit(main.player_name, "Obligatoire", func(t: String) -> void:
		main.player_name = t.strip_edges()
		fill())
	name.max_length = 20
	name.custom_minimum_size.x = 420.0
	name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if tall_room:
		field(v, "Votre nom", name)
	else:
		var nr := row(v, UITheme.SP_4)
		line(nr, "Votre nom", "StrongLabel")
		nr.add_child(name)
	var h := row(v, UITheme.SP_5)
	var mine := _sheet(h, "table", "Ouvrir une table", "Vous êtes l'hôte : la partie tourne sur votre %s. Envoyez le lien d'invitation à vos amis." % ("téléphone" if Platform.mobile() else "PC"))
	var pr := row(mine.col)
	var port := _edit(st.port, "", func(t: String) -> void: st.port = t)
	port.custom_minimum_size.x = 130.0
	port.tooltip_text = "Port UDP\nLe jeu essaie de l'ouvrir automatiquement sur votre box."
	field(pr, "Port UDP", port)
	var tell := text(pr, "Ouvert automatiquement si votre box le permet.", "SmallLabel")
	tell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tell.size_flags_vertical = Control.SIZE_SHRINK_END
	_open_tile = CommandTile.make("table", "Ouvrir", main.online.host, "Ouvre une table sur cet appareil." if Platform.mobile() else "Ouvre une table sur ce PC.")
	if tall_room:
		spring(mine.col)
		row(mine.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END).add_child(_open_tile)
	else:   # the act beside its field
		pr.add_child(_open_tile.sized(46.0))
	var theirs := _sheet(h, "letter", "Rejoindre une table", "Collez le lien reçu, ou cliquez dessus dans votre messagerie.")
	var link := _edit(st.address, "tir-miedrollion://join/…", func(t: String) -> void:
		st.address = t
		fill())
	link.text_submitted.connect(func(_t: String) -> void: main.online.join())
	var jr: HBoxContainer
	if tall_room:
		field(theirs.col, "Lien d'invitation", link)
		spring(theirs.col)
		jr = row(theirs.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	else:
		jr = row(theirs.col)
		field(jr, "Lien d'invitation", link)
	jr.add_child(CommandTile.make("copy", "Coller", func() -> void:
		link.text = DisplayServer.clipboard_get().strip_edges()
		st.address = link.text
		fill(), "Colle le lien depuis le presse-papiers."))
	_join_tile = CommandTile.make("next", "Rejoindre", main.online.join, "Rejoint la table de l'hôte.")
	jr.add_child(_join_tile)
	if not tall_room:
		for b: CommandTile in jr.get_children().filter(func(c: Node) -> bool: return c is CommandTile):
			b.sized(46.0)
	_back_row = _return_row(v)
	_trouble = column(v)
	if not tall_room:
		return
	spring(v)
	row(v).add_child(CommandTile.make("prev", "Retour", st.go_back, "Revient à l'écran titre.\nRaccourci : Échap"))


static func _edit(t: String, hint: String, cb: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.placeholder_text = hint
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(cb)
	return e


func _sheet(parent: Node, icon: String, head: String, body: String) -> Vellum:
	var s := Vellum.make(0.0, 18.0 if phone() else 26.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 0.0 if phone() else 300.0
	parent.add_child(s)
	var h := row(s.col)
	h.add_child(Mark.sign(icon, 30.0))
	line(h, head, "HeadingLabel")
	text(s.col, body)
	return s


## The online game left behind: go back to it or forget it.
func _return_row(parent: Node) -> Control:
	var h := row(parent, UITheme.SP_4)
	h.visible = false
	var say := column(h, 0)
	line(say, "Votre partie en cours", "NameLabel")
	line(say, "Votre place est gardée tant que l'hôte est connecté.", "MutedLabel")
	h.add_child(CommandTile.make("link", "Revenir", main.reconnect.go_back, "Reprend votre place."))
	h.add_child(CommandTile.make("trash", "Oublier", main.reconnect.drop, "Abandonne cette partie et arrête la reconnexion.").red())
	return h


func fill() -> void:
	var no_name := "Indiquez d'abord votre nom." if main.player_name == "" else ""
	_open_tile.refuse(no_name)
	_join_tile.refuse(no_name if no_name != "" else ("Collez d'abord le lien reçu." if main.setup.address.strip_edges() == "" else ""))
	_back_row.visible = main.reconnect.known()
	main.clear_children(_trouble)
	if main.net.status != "":
		notice(_trouble, "hourglass", main.net.status, false)
	elif main.net_msg != "":
		notice(_trouble, "warn", main.net_msg)
