class_name GameMasterScreen
extends GameScreen
## Game master (online, a seat without a house): beside the map, the houses, who plays
## them, and touch-ups to the game. Each change is an mj_* call on Game, sent to the host
## who applies it (send / apply); the chronicle tells everyone.

const WIDE := 560.0
const CONTROL := {"ai": ["bot", "Ordinateur"], "player": ["player", "Son joueur"], "mj": ["crown", "Vous"], "idle": ["hourglass", "Personne"]}

var placing := {}        # {"kind": "unit"/"hero", "id"} waiting for a click on the map


func _init(m: Main) -> void:
	super(m)
	beside = true


func toggle_pause() -> void:
	send("mj_pause", [not main.paused])


## GM command: applied here if this is the host, otherwise sent to the host.
func send(method: String, args: Array = []) -> void:
	if main.net.role == "client":
		main.net_sync.send(method, args)
		return
	await apply(method, args)
	main.refresh()


## Host: applies a GM command. Rule tweaks go through game.mj_edit().
func apply(method: String, args: Array) -> void:
	match method:
		"mj_edit":
			if args.size() == 2 and args[0] is String and args[1] is Array:
				main.game.mj_edit(args[0], args[1])
		"mj_pause":
			if args.size() == 1 and args[0] is bool and args[0] != main.paused:
				main.paused = args[0]
				main.game.log_msg("MJ : partie en pause." if main.paused else "MJ : la partie reprend.", "", -1, "mj")
				if not main.online.halted() and not main.turns.ai_running:
					await main.turns.run_ai()
		"mj_end_turn":
			if not main.turns.ai_running and not main.game.over:
				main.game.log_msg("MJ : fin forcée du tour de %s." % main.game.fname(main.game.cur_pid()), main.game.cur_pid(), -1, "mj")
				main.game.end_turn()
				await main.turns.run_ai()
		"mj_control":
			if args.size() != 2 or not args[0] is String or not args[1] is String:
				return
			var pid: String = args[0]
			var c: String = args[1]
			if not pid in main.game.order or not c in ["ai", "player", "mj", "idle"] or main.house_control.get(pid, "") == c:
				return
			if c == "player" and main.net.peer_of(pid) == 0:
				return
			main.house_control[pid] = c
			main.game.humans[pid] = c in ["player", "mj"]
			var who: String = {"ai": "l'ordinateur", "player": tr("son joueur"), "mj": tr("le maître du jeu"), "idle": tr("personne (elle passe ses tours)")}[c]
			main.game.log_msg("MJ : %s est désormais jouée par %s." % [main.game.fname(pid), who], pid, -1, "mj")
			if c in ["ai", "idle"] and main.game.cur_pid() == pid and not main.turns.ai_running and not main.online.halted():
				await main.turns.run_ai()


# --- The panel -------------------------------------------------------------------------------

func fill() -> void:
	wipe()
	var g := main.game
	var board := PanelContainer.new()
	board.theme_type_variation = "Board"
	board.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	board.offset_left = Hud.EDGE
	board.offset_top = 110.0
	board.offset_right = Hud.EDGE + WIDE
	board.offset_bottom = -Hud.EDGE
	root.add_child(board)
	var v := column(board, UITheme.SP_3)
	var head := row(v)
	head.add_child(Mark.sign("crown", 30.0, "", UITheme.GOLD))
	line(head, tr("Maître du jeu"), "HeadingLabel")
	spring(head)
	head.add_child(CommandTile.make("close", tr("Fermer"), main.windows.close, tr("Raccourci : Échap")).sized(44.0))
	var list := scroll(v, UITheme.SP_3)
	line(list, "Tour %d, %s joue%s" % [g.turn, g.fname(g.cur_pid()), tr(". Partie en pause") if main.paused else ""], "MutedLabel")
	var tiles := row(list, UITheme.SP_5)
	tiles.add_child(CommandTile.make("play" if main.paused else "hourglass", tr("Reprendre") if main.paused else tr("Pause"), toggle_pause, tr("En pause, personne ne joue, pas même l'ordinateur.")))
	tiles.add_child(CommandTile.make("end_turn", tr("Finir le tour"), send.bind("mj_end_turn"), tr("%s perd ses ordres restants pour ce tour.") % g.fname(g.cur_pid()), tr("L'ordinateur joue en ce moment.") if main.turns.ai_running else ""))
	var events := _events()
	tiles.add_child(CommandTile.make("flag_down", tr("Événement"), main.ask.choose.bind(tr("Déclencher un événement"), tr("Il ne se produira pas une seconde fois."), events), tr("Déclenche dès maintenant un événement prévu plus tard."), "" if not events.is_empty() else tr("Tous les événements sont passés.")))
	rule(list)
	line(list, tr("Maisons"), "NameLabel")
	for pid: String in g.order:
		_house(list, pid)
	rule(list)
	_place(list)


func _events() -> Array[Order]:
	var out: Array[Order] = []
	for t: int in GameData.EVENTS:
		if not main.game.fired.has(t):
			out.append(Order.make("flag_down", GameData.EVENTS[t][0], tr("Prévu au tour %d.") % t, send.bind("mj_edit", ["event", [t]])))
	return out


func _house(parent: Node, pid: String) -> void:
	var g := main.game
	var P: Dictionary = g.players[pid]
	var r := row(parent, UITheme.SP_2)
	r.add_child(Mark.of_house(pid, 40.0, tr("%s\nClic : voir la partie comme cette maison.") % g.fname(pid)).linked(func() -> void:
		main.acting_house = pid
		main.refresh()))
	var name := line(r, g.fname(pid), "StrongLabel", Widgets.color_if(pid == main.acting_house, UITheme.GOLD_HI))
	name.custom_minimum_size.x = 100.0
	var now: String = main.house_control.get(pid, "ai")
	var spec: Array = CONTROL.get(now, CONTROL.ai)
	var who := Widgets.btn("", _ask_control.bind(pid), "", tr("Jouée par : %s\nClic : changer de joueur.") % (main.seat_name(pid) if now == "player" and main.seat_name(pid) != "" else spec[1]), "RowButton")
	who.icon = Icons.tex(spec[0], 24, Color.WHITE)
	who.custom_minimum_size = Vector2(UITheme.HIT, UITheme.HIT)
	r.add_child(who)
	spring(r)
	_counter(r, pid, "r", P.r, 5, "coin", tr("Richesses"), UITheme.RICHES)
	_counter(r, pid, "pr", P.pr, 1, "prestige", tr("Prestige"), UITheme.PRESTIGE)


func _counter(parent: Node, pid: String, key: String, n: int, step: int, icon: String, words: String, col: Color) -> void:
	for d: int in [-step, step]:
		if d > 0:
			parent.add_child(Mark.sign(icon, 20.0, words, col))
			var l := line(parent, str(n), "StrongLabel")
			l.custom_minimum_size.x = 28.0
		var b := Widgets.btn("", send.bind("mj_edit", ["res", [pid, key, d]]), "", "%+d %s pour %s" % [d, words, main.game.fname(pid)], "RowButton")
		b.icon = Icons.tex("minus" if d < 0 else "plus", 18, Color.WHITE)
		b.custom_minimum_size = Vector2(34, UITheme.HIT)
		parent.add_child(b)


func _ask_control(pid: String) -> void:
	var rows: Array[Order] = []
	for c: String in CONTROL:
		if c != main.house_control.get(pid, ""):
			rows.append(Order.make(CONTROL[c][0], CONTROL[c][1], "", send.bind("mj_control", [pid, c]),
				tr("Aucun joueur connecté n'a cette maison.") if c == "player" and main.net.peer_of(pid) == 0 else ""))
	main.ask.choose(tr("Qui joue %s ?") % main.game.fname(pid), "", rows)


## Touch-ups to the province chosen on the map.
func _place(parent: Node) -> void:
	var g := main.game
	if main.sel_prov < 0:
		line(parent, tr("Province sélectionnée"), "NameLabel")
		text(parent, tr("Cliquez sur une province de la carte."), "MutedLabel")
		return
	var pr: Dictionary = g.provinces[main.sel_prov]
	line(parent, tr("Province sélectionnée : %s, à %s") % [pr.name, g.the(pr.owner)], "NameLabel")
	var tiles := row(parent, UITheme.SP_5)
	tiles.add_child(CommandTile.make("defense", tr("Compagnie"), _ask_company_house, tr("Ajoute une compagnie dans cette province.")))
	tiles.add_child(CommandTile.make("banner", tr("Maison"), _ask_owner, tr("Donne la province à une autre maison.")))
	for u: Dictionary in g.units_in(main.sel_prov):
		var r := row(parent, UITheme.SP_2)
		r.add_child(Mark.of_house(u.fac, 30.0, g.fname(u.fac)))
		line(r, tr("%s, Cohésion %d") % [tr(GameData.UNITS[u.type].n), g.coh_of(u)])
		spring(r)
		r.add_child(_small("move", tr("Déplacer\nCliquez ensuite sur la carte."), start_placing.bind("unit", u.id)))
		r.add_child(_small("trash", tr("Retirer cette compagnie"), func() -> void:
			main.ask.confirm("trash", tr("Retirer cette compagnie ?"), tr("%s, maison %s : elle disparaîtra de la partie.") % [tr(GameData.UNITS[u.type].n), g.fname(u.fac)], tr("Retirer"), send.bind("mj_edit", ["del_unit", [u.id]]))))
	for h: Dictionary in g.heroes_in(main.sel_prov):
		var r := row(parent, UITheme.SP_2)
		r.add_child(Mark.of_house(h.fac, 30.0, g.fname(h.fac)))
		line(r, h.name)
		r.add_child(Mark.hearts(h.pv, g.max_pv(h), 16.0))
		spring(r)
		r.add_child(_small("minus", tr("Un point de vie de moins"), send.bind("mj_edit", ["hero_pv", [h.id, -1]])))
		r.add_child(_small("plus", tr("Un point de vie de plus"), send.bind("mj_edit", ["hero_pv", [h.id, 1]])))
		r.add_child(_small("move", tr("Déplacer\nCliquez ensuite sur la carte."), start_placing.bind("hero", h.id)))


func _small(icon: String, tip: String, cb: Callable) -> Button:
	var b := Widgets.btn("", cb, "", tip, "RowButton")
	b.icon = Icons.tex(icon, 20, Color.WHITE)
	b.custom_minimum_size = Vector2(UITheme.HIT, 38)
	return b


func _houses(words: String, body: String, cb: Callable) -> void:
	var rows: Array[Order] = []
	for f: String in GameData.FACTIONS:
		rows.append(Order.make("banner", tr(GameData.FACTIONS[f].n), "", cb.bind(f)))
	main.ask.choose(words, body, rows)


func _ask_owner() -> void:
	var p := main.sel_prov
	_houses("Donner %s" % main.game.provinces[p].name, "", func(f: String) -> void: send("mj_edit", ["owner", [p, f]]))


func _ask_company_house() -> void:
	var p := main.sel_prov
	_houses(tr("Pour quelle maison ?"), tr("À %s.") % main.game.provinces[p].name, func(f: String) -> void:
		var rows: Array[Order] = []
		for t: String in GameData.UNITS:
			rows.append(Order.make("defense", tr(GameData.UNITS[t].n), "", send.bind("mj_edit", ["add_unit", [t, f, p]])))
		main.ask.choose(tr("Quelle compagnie ?"), tr("Pour %s, à %s.") % [main.game.the(f), main.game.provinces[p].name], rows))


## The next click on the map chooses where to put the company or the hero.
func start_placing(kind: String, id: int) -> void:
	placing = {"kind": kind, "id": id}
	main.windows.close()
	main.mode = "mj_place"
	main.refresh()
