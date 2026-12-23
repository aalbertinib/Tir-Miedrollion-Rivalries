class_name RealmPage
extends BookPage
## Realm: the houses by rank, the two ways to win, quests and events.


func _init(m: Main) -> void:
	super(m, "info")


func fill() -> void:
	main.clear_children(left)
	main.clear_children(right)
	line(left, "Royaume", "ScreenLabel")
	var body := scroll(left)
	_ranking(body)
	var me := main.acting_house
	var need := maxi(0, GameData.CAPITAL_MAJORITY - main.game.capitals_for_victory(me))
	var ways := row(body)
	ways.add_child(Mark.sign("crown", 28.0))
	text(ways, "Deux chemins : le plus de Prestige à la fin du tour %d, ou %d capitales tout de suite. Il vous en manque %d." % [GameData.MAX_TURN, GameData.CAPITAL_MAJORITY, need]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f := row(left, UITheme.SP_4)
	f.add_child(CommandTile.make("chart", "Comptes", main.windows.turn_to.bind("stats"), "Courbes de chaque maison, combats, territoire."))
	f.add_child(CommandTile.make("save", "Enregistrer", func() -> void:
		var err := main.save_store.save_game()
		main.snack(err if err != "" else "Partie enregistrée, tour %d." % main.game.turn, "error" if err != "" else "ok"), "La partie s'enregistre aussi d'elle-même à chaque tour.",
		"L'hôte enregistre la partie ; vous en recevez une copie à chaque tour." if main.net.role == "client" else ""))
	f.add_child(rule_tile("Prestige"))
	var r := scroll(right)
	line(r, "Quêtes", "HeadingLabel")
	_quests(r)
	line(r, "Événements", "HeadingLabel")
	_events(r)


const COLS := [["Prestige", 84.0], ["Richesses", 92.0], ["Capitales", 90.0], ["Troupes", 80.0]]


func _ranking(parent: Node) -> void:
	var g := main.game
	var k_w := 0.84 if compact() else 1.0
	var gap := UITheme.SP_2 if compact() else UITheme.SP_3
	var head := row(parent, gap)
	spring(head)
	for c: Array in COLS:
		line(head, c[0], "SectionLabel").custom_minimum_size.x = c[1] * k_w
	var ranked: Array = g.order.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool: return g.players[a].pr > g.players[b].pr)
	for i in ranked.size():
		var f: String = ranked[i]
		var P: Dictionary = g.players[f]
		var r := entry(parent, main.explain.house(f), f == main.acting_house, func() -> void:
			main.windows.close()
			main.select_province(g.capital_of(f), true))
		r.add_theme_constant_override("separation", int(gap))
		line(r, str(i + 1), "HeadingLabel").custom_minimum_size.x = 24.0
		r.add_child(Mark.of_house(f, 34.0 if compact() else 44.0))
		words(r, g.fname(f), main.seat_who(f)[0])
		var caps := g.capitals_for_victory(f)
		var vals := [P.pr, P.r, caps, g.own_units(f).size()]
		for k in vals.size():
			var near: bool = k == 2 and f != main.acting_house and GameData.CAPITAL_MAJORITY - caps <= 2
			line(r, str(vals[k]), "StrongLabel" if k == 0 or near else "BodyLabel", Widgets.color_if(near, UITheme.INK_DANGER)).custom_minimum_size.x = COLS[k][1] * k_w


func _quests(parent: Node) -> void:
	var g := main.game
	var any := false
	for q: Dictionary in g.quests:
		if not g.quest_seen(q, main.acting_house):
			continue
		any = true
		var name: String = "« %s »" % q.title if q.get("title", "") != "" else ("Quête à %s" % g.provinces[q.prov].name if q.kind == "prov" else "Battre un héros aguerri")
		var under := "%s, pour %s" % [g.provinces[q.prov].name, g.quest_who(q.req)] if q.kind == "prov" else "Combativité %d au moins : +2 Prestige" % GameData.DUEL_QUEST_MIN_COMB
		var done: Array = q.get("done", [])
		if not done.is_empty():
			under = "Réussie par %s" % ", ".join(done.map(func(f: String) -> String: return g.fname(f)))
		var r := entry(parent, name + "\n" + (q.get("text", "") + "\n" if q.get("text", "") != "" else "") + ("Clic : le lieu sur la carte." if q.kind == "prov" else ""), false,
			(func() -> void:
				main.windows.close()
				main.select_province(q.prov, true)) if q.kind == "prov" else Callable())
		r.add_child(Mark.sign("check" if q.closed else ("quest" if q.kind == "prov" else "duel"), 24.0))
		words(r, name, under)
		line(r, "close" if q.closed else "jusqu'au tour %d" % (q.ann + 4), "SmallLabel")
	if not any:
		text(parent, "Aucune quête en cours. Il en arrive une tous les 3 tours.", "MutedLabel")


func _events(parent: Node) -> void:
	var g := main.game
	for t: int in GameData.EVENTS:
		var e: Array = GameData.EVENTS[t]
		var known: bool = g.fired.has(t)
		var r := entry(parent, "%s\n%s" % [e[0] if known else "Événement inconnu", e[1] if known else "Il se révèle quand il survient."])
		r.add_child(Mark.sign("flag_down" if known else "help", 24.0))
		words(r, e[0] if known else "Inconnu", "Passé" if known and g.turn > t else ("Révélé quand il survient" if not known else "Ce tour"))
		line(r, "tour %d" % t, "SmallLabel")
