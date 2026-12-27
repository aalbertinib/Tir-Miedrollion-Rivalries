class_name RealmPage
extends BookPage
## Realm: the houses by rank, the two ways to win, quests and events.


func _init(m: Main) -> void:
	super(m, "info")


func fill() -> void:
	main.clear_children(left)
	main.clear_children(right)
	heading(tr("Royaume"))
	left.size_flags_stretch_ratio = 1.7 if phone() else 1.0
	var body := scroll(left)
	_ranking(body)
	var me := main.acting_house
	var need := maxi(0, GameData.CAPITAL_MAJORITY - main.game.capitals_for_victory(me))
	var pad := Control.new()
	pad.custom_minimum_size.y = UITheme.SP_3
	body.add_child(pad)
	var r: VBoxContainer = scroll(right) if phone() else null
	var ways := row(r if phone() else body)
	ways.add_child(Mark.sign("crown", 28.0))
	text(ways, tr("Deux façons de gagner : avoir le plus de Prestige à la fin du tour %d, ou tenir %d capitales à la fin de votre tour. Il vous en manque %d.") % [GameData.MAX_TURN, GameData.CAPITAL_MAJORITY, need], "SmallLabel" if tight() else "BodyLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f := flat(row(left, UITheme.SP_2 if phone() else UITheme.SP_4))
	f.add_child(CommandTile.make("chart", tr("Statistiques"), main.windows.turn_to.bind("stats"), tr("Courbes de chaque maison, combats, territoire.")))
	f.add_child(main.save_store.save_tile())
	f.add_child(rule_tile("Prestige"))
	if r == null:
		r = scroll(right)
	line(r, tr("Quêtes"), "HeadingLabel")
	_quests(r)
	line(r, tr("Événements"), "HeadingLabel")
	_events(r)


const COLS := [["Prestige", 84.0], ["Richesses", 92.0], ["Capitales", 90.0], ["Troupes", 80.0]]


func _ranking(parent: Node) -> void:
	var g := main.game
	var k_w := 0.84 if compact() else 1.0
	var gap := UITheme.SP_2 if compact() else UITheme.SP_3
	var head := row(parent, gap)
	spring(head)
	for c: Array in COLS:
		var h := line(head, c[0], "SectionLabel")
		h.custom_minimum_size.x = c[1] * k_w
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ranked := g.ranked()
	for i in ranked.size():
		var f: String = ranked[i]
		var P: Dictionary = g.players[f]
		var r := entry(parent, main.explain.house(f), f == main.acting_house, func() -> void:
			main.windows.close()
			main.select_province(g.capital_of(f), true))
		main.explain.house_brief(f).hang(r.get_parent() as Control)
		r.add_theme_constant_override("separation", int(gap))
		line(r, str(i + 1), "HeadingLabel").custom_minimum_size.x = 24.0
		r.add_child(Mark.of_house(f, 34.0 if compact() else 44.0))
		words(r, g.fname(f), main.seat_who(f)[0])
		var caps := g.capitals_for_victory(f)
		var vals := [P.pr, P.r, caps, g.own_units(f).size()]
		for k in vals.size():
			var near: bool = k == 2 and f != main.acting_house and GameData.CAPITAL_MAJORITY - caps <= 2
			var cell := line(r, str(vals[k]), "StrongLabel" if k == 0 or near else "BodyLabel", Widgets.color_if(near, UITheme.INK_DANGER))
			cell.custom_minimum_size.x = COLS[k][1] * k_w
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _quests(parent: Node) -> void:
	var g := main.game
	var any := false
	for q: Dictionary in g.quests:
		if not g.quest_seen(q, main.acting_house):
			continue
		any = true
		var name: String = tr("« %s »") % q.title if q.get("title", "") != "" else (tr("Quête à %s") % g.provinces[q.prov].name if q.kind == "prov" else tr("Vaincre un héros aguerri"))
		var under := "%s, pour %s" % [g.provinces[q.prov].name, g.quest_who(q.req)] if q.kind == "prov" else tr("%d de Combativité au moins : +2 Prestige") % GameData.DUEL_QUEST_MIN_COMB
		var done: Array = q.get("done", [])
		if not done.is_empty():
			under = tr("Réussie par %s") % ", ".join(done.map(func(f: String) -> String: return g.fname(f)))
		var r := entry(parent, name + "\n" + (q.get("text", "") + "\n" if q.get("text", "") != "" else "") + (tr("Clic : voir le lieu sur la carte.") if q.kind == "prov" else ""), false,
			(func() -> void:
				main.windows.close()
				main.select_province(q.prov, true)) if q.kind == "prov" else Callable())
		r.add_child(Mark.sign("check" if q.closed else ("quest" if q.kind == "prov" else "duel"), 24.0))
		var due := tr("terminée") if q.closed else tr("jusqu'au tour %d") % Game.quest_end(q)
		var w := words(r, name, under)
		if phone():   # the width goes to the names
			line(w, due, "SmallLabel")
		else:
			line(r, due, "SmallLabel")
	if not any:
		text(parent, tr("Aucune quête en cours. Une nouvelle arrive tous les 3 tours."), "MutedLabel")


func _events(parent: Node) -> void:
	var g := main.game
	for t: int in GameData.EVENTS:
		var e: Array = GameData.EVENTS[t]
		var known: bool = g.fired.has(t)
		var r := entry(parent, "%s\n%s" % [e[0] if known else tr("Événement à venir"), e[1] if known else tr("Vous le découvrirez à ce moment-là.")])
		r.add_child(Mark.sign("flag_down" if known else "help", 24.0))
		words(r, e[0] if known else tr("À venir"), tr("Passé") if known and g.turn > t else (tr("Encore inconnu") if not known else tr("Ce tour")))
		line(r, tr("tour %d") % t, "SmallLabel")
