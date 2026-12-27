class_name TitleMenu
extends FrontPage
## Title screen, at launch and after a game: the last save under the wax seal, the other
## ways to play, and one vellum notice at a time (update, online game to go back to).

var _list: VBoxContainer
var _corner: HBoxContainer
var _notice: Control
var _late := false          # « Plus tard »: no update notice until the next launch
var _host_alive := false    # the online game left behind still answers


func shown() -> bool:
	return is_open() and root.is_inside_tree()


## Replaces whatever screen was there by the title.
func open() -> void:
	main.clear_children(main)
	main.game = null
	main.map = null
	main.turns.ai_running = false   # a computer turn left mid-way stops at its next step
	main.is_mj = false
	main.resume_data = {}
	main.clear_overlay()
	main.setup.leave_screen()
	mount(main)
	main.fx.fade_in(root, Fx.T_MID)


func build() -> void:
	var small := compact()
	root.add_child(MapOnTable.new(main))
	var v := page(100.0, 0.0, 0)
	spring(v)
	var name := line(v, "Tir-Miedrollion", "GameLabel")
	name.add_theme_font_size_override("font_size", 50 if phone() else 72 if small else 98)
	var sub := line(v, tr("Rivalries"), "ScreenLabel", UITheme.GOLD)
	if phone():
		sub.add_theme_font_size_override("font_size", 36)
	sub.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sub.add_theme_constant_override("line_spacing", 0)
	var lore := line(v, tr("Le trône d'Almyr est vacant. Cinq maisons le veulent."), "LoreLabel")
	for l: Label in [name, lore]:   # they may cross the edge of the map
		l.add_theme_constant_override("outline_size", 16 if l == name else 8)
		l.add_theme_color_override("font_outline_color", Color(UITheme.BG, 0.8))
	var gap := Control.new()
	gap.custom_minimum_size.y = 0.0 if phone() else 20.0 if small else 60.0
	v.add_child(gap)
	_list = column(v, 2)
	_list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	spring(v)
	_corner = HBoxContainer.new()
	_corner.add_theme_constant_override("separation", UITheme.SP_5)
	root.add_child(_corner)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -36.0
	_corner.offset_bottom = -28.0
	for t: CommandTile in [CommandTile.make("rules", tr("Règles"), main.rules_win.open.bind("", ""), tr("Toutes les règles, avec recherche."), "", "p_rules"),
			CommandTile.make("settings", tr("Réglages"), main.windows.open.bind("settings"), "Affichage, sons, aide, version, touches.", "", "p_settings"),
			CommandTile.make("info", "Version %s" % Version.current(), _open_version, tr("En ligne, tous les joueurs doivent avoir la même.")),
			CommandTile.make("quit", tr("Quitter"), main.ask_quit.bind("quit"), tr("Ferme le jeu."))]:
		t.halo = true
		_corner.add_child(t)


func _open_version() -> void:
	main.settings_win.section = "version"
	main.windows.open("settings")


func fill() -> void:
	if not shown():
		return
	main.clear_children(_list)
	var saves := main.save_store.list_all()
	if not saves.is_empty():
		var d: Dictionary = saves[0]
		var e := TitleEntry.make("play", tr("Reprendre"), _resume, tr("Votre dernière partie, %s.") % SaveStore.save_when(d.at).to_lower())
		e.sealed = true
		e.under = main.save_store.save_title(d)
		_list.add_child(e)
	_list.add_child(TitleEntry.make("banner", tr("Nouvelle partie"), main.setup.open.bind("house"), tr("Contre l'ordinateur, sur %s.") % (tr("cet appareil") if Platform.mobile() else tr("ce PC"))))
	_list.add_child(TitleEntry.make("link", tr("Jouer en ligne"), main.setup.open.bind("join"), tr("Ouvrir une table ou rejoindre celle d'un ami.")))
	_list.add_child(TitleEntry.make("tutorial", tr("Partie d'apprentissage"), main.learn.start_from_settings, tr("Une partie guidée pas à pas, sur votre seul domaine.")))
	if not saves.is_empty():
		_list.add_child(TitleEntry.make("folder", tr("Sauvegardes"), main.windows.open.bind("saves"), tr("%d en cours, à reprendre seul ou en ligne.") % saves.size()))
	fill_notice()


## Latest unfinished save, read again at the click (the book may have deleted it).
func _resume() -> void:
	var saves := main.save_store.list_all()
	if saves.is_empty():
		fill()
	else:
		main.save_store.resume(saves[0], "solo")


## The online game left behind still has its host (AutoReconnect.try_at_launch).
func offer_return(alive: bool) -> void:
	_host_alive = alive
	fill_notice()


## The one thing to say now, on a vellum at the top right.
func fill_notice() -> void:
	if not shown():
		return
	if is_instance_valid(_notice):
		_notice.queue_free()
		_notice = null
	var u := main.updater
	var o: Dictionary = u.offer if is_instance_valid(u) else {}
	if is_instance_valid(u) and u.state in ["downloading", "installing"]:
		_say("down", tr("Téléchargement : %s") % o.get("v", tr("nouvelle version")), u.message, [])
	elif is_instance_valid(u) and u.state == "error" and not _late:
		_say("warn", tr("Mise à jour impossible"), u.message + tr(" Vous pouvez continuer à jouer avec votre version."), [_later(),
			CommandTile.make("undo", tr("Réessayer"), u.install, tr("Recommence le téléchargement."))] if Updater.apk_install() else [_later(),
			CommandTile.make("folder", tr("Dossier"), func() -> void: OS.shell_open(OS.get_executable_path().get_base_dir()), tr("Ouvre le dossier du jeu pour le mettre à jour à la main.")),
			CommandTile.make("undo", tr("Réessayer"), u.install, tr("Recommence le téléchargement."))])
	elif not o.is_empty() and not _late and Updater.apk_install():
		_say("info", tr("Version %s disponible") % o.v, tr("Vous avez la version %s. Touchez Installer : Android télécharge la nouvelle version, puis touchez sa notification pour l'installer par-dessus. Vos parties sont gardées. %s") % [Version.current(), o.get("why", "")], [_later(),
			CommandTile.make("down", tr("Installer"), u.install, tr("Télécharge la nouvelle version ; Android la propose ensuite à l'installation."))])
	elif not o.is_empty() and not _late and Updater.page_only():
		_say("info", tr("Version %s disponible") % o.v, tr("Vous avez la version %s. Téléchargez la nouvelle sur sa page, puis installez-la par-dessus : vos parties sont gardées. %s") % [Version.current(), o.get("why", "")], [_later(),
			CommandTile.make("link", tr("Voir"), u.open_page, tr("Ouvre la page de la nouvelle version dans le navigateur."))])
	elif not o.is_empty() and not _late:
		_say("info", tr("Version %s disponible") % o.v, tr("Vous avez la version %s. Le jeu redémarre après l'installation. %s") % [Version.current(), o.get("why", "")], [_later(),
			CommandTile.make("down", tr("Installer"), u.install, tr("Télécharge la nouvelle version et redémarre le jeu."))])
	elif _host_alive and main.reconnect.known():
		_say("link", tr("Votre partie en ligne vous attend"), tr("L'hôte est toujours connecté et votre maison est gardée."), [
			CommandTile.make("trash", tr("Oublier"), main.reconnect.drop, tr("Ne plus proposer cette partie.")).red(),
			CommandTile.make("link", tr("Revenir"), main.reconnect.go_back, tr("Reprend votre place."))])


func _later() -> CommandTile:
	return CommandTile.make("close", tr("Plus tard"), func() -> void:
		_late = true
		fill_notice(), tr("Masque ce message jusqu'au prochain lancement."))


func _say(icon: String, head: String, body: String, answers: Array) -> void:
	var s := Vellum.make(440.0, 24.0)
	var h := row(s.col)
	h.add_child(Mark.sign(icon, 28.0))
	text(h, head, "HeadingLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text(s.col, body.strip_edges())
	var f := row(s.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	for t: CommandTile in answers:
		f.add_child(t)
	root.add_child(s)
	_notice = s
	UITheme.keep_fitted(s, func() -> void: s.position = Vector2(root.size.x - s.size.x - 36.0, 28.0))
