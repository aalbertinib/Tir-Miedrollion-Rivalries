class_name EndScreen
extends GameScreen
## The crowning: the five banners by rank, the winner in the middle with their heroes,
## the moments that made the game, what to do next.

const PLACE := [2, 1, 3, 0, 4]   # where the 1st, 2nd… hang, left to right
const KEY_MOMENTS := 4

var reason := ""         # why the game ended (TurnFlow)


func _init(m: Main) -> void:
	super(m)


func fill() -> void:
	wipe()
	var g := main.game
	var ranked := g.ranked()   # the winner first, even without the most Prestige (capitals)
	if g.winner in ranked:
		ranked.erase(g.winner)
		ranked.push_front(g.winner)
	if phone():
		_fill_phone(ranked)
		return
	var v := page(70.0, 0.0, UITheme.SP_2)
	_banners(v, ranked)
	spring(v)
	var mid := row(v, UITheme.SP_5)
	_moments(mid)
	_heroes(mid)
	var tiles := flow(mid, UITheme.SP_5)
	tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tiles.size_flags_vertical = Control.SIZE_SHRINK_END
	tiles.alignment = FlowContainer.ALIGNMENT_END
	var ways := _next()
	ways.insert(2, ["map", tr("Carte"), main.windows.close, tr("Affiche la carte. Le bouton « Fin de partie » rouvre cet écran.")])
	for t in ways:
		tiles.add_child(CommandTile.make(t[0], t[1], t[2], t[3]))
	var foot_col := column(v, 0)
	var words := line(foot_col, tr("%s monte sur le trône d'Almyr") % g.fname(g.winner), "ScreenLabel", Widgets.color_if(g.winner == main.acting_house, UITheme.GOLD_HI))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line(foot_col, _why(), "MutedLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column(v).custom_minimum_size.y = 12.0


## One sentence: the ranking that Game adds below it is what the banners show.
func _why() -> String:
	var g := main.game
	if reason == "":
		return tr("Fin du tour %d. %d Prestige, %s.") % [g.turn, g.players[g.winner].pr, Game.nb(g.capitals_for_victory(g.winner), "capitale")]
	var why := reason.get_slice("\n", 0)
	return tr("Fin du tour %d. %s") % [g.turn, tr("Le plus de Prestige l'emporte.") if why.begins_with("Fin du tour") else why]


## What can be done next, but for the way back to the map: [icon, name, call, sentence].
func _next() -> Array[Array]:
	var out: Array[Array] = [["journal", tr("Chronique"), main.windows.open.bind("journal"), tr("Toute la partie, tour par tour.")], ["chart", tr("Statistiques"), main.windows.open.bind("stats"), tr("Courbes de chaque maison, combats, territoire.")]]
	if not main.net.is_online():
		out.append(["banner", tr("Revanche"), main.leave_game.bind("again"), tr("Lance une nouvelle partie.")])
	out.append(["title", tr("Écran titre"), main.leave_game.bind("main"), tr("Revient à l'écran titre.")])
	return out


## Banner of house f with its Prestige.
func _banner(f: String, wide: float, tall: float) -> HouseBanner:
	var b := HouseBanner.make(f, wide, tall)
	b.name_under = main.game.fname(f)
	b.value = str(main.game.players[f].pr)
	b.mine = f == main.acting_house
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return b


func _banners(parent: Node, ranked: Array) -> void:
	var g := main.game
	var small := compact()
	var r := row(parent, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	r.custom_minimum_size.y = 290.0 if small else 520.0
	var hung := {}
	for i in ranked.size():
		var f: String = ranked[i]
		var first := i == 0
		var tall := (284.0 if small else 510.0) if first else (214.0 if small else 400.0) - i * (12.0 if small else 40.0)
		var b := _banner(f, (170.0 if small else 260.0) if first else (120.0 if small else 160.0), tall)
		b.crest_px = b.breadth * ((0.34 if small else 0.42) if first else (0.3 if small else 0.4))
		b.top_pad = 14.0 if small else 26.0
		b.crown = first
		b.say("%s%s" % [g.fname(f), ", vous" if b.mine else ""], tr("%s au classement.\n%s") % [tr("Premier") if first else "%dᵉ" % (i + 1), main.explain.house(f).get_slice("\n", 1)])
		hung[PLACE[i]] = b
	for at in PLACE.size():
		if hung.has(at):
			r.add_child(hung[at])


func _heroes(parent: Node) -> void:
	var r := row(parent, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	r.size_flags_vertical = Control.SIZE_SHRINK_END
	for h: Dictionary in main.game.heroes:
		if h.fac == main.game.winner:
			r.add_child(Mark.figure(Look.hero_tex(h), 120.0 if compact() else 180.0, "%s\n%s de %s." % [h.name, tr(GameData.HERO_TYPES[h.type].n), main.game.fname(h.fac)], r.get_child_count() > 0))


## Conquests, and your own fights: a click shows the place.
func _moments(parent: Node) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_END
	line(col, tr("Moments clés"), "NameLabel")
	var keys: Array = g.logs.filter(func(l: Dictionary) -> bool: return l.k == "conquest" or l.k == "end" and not phone() or (l.k in ["battle", "duel"] and g.fname(main.acting_house) in l.m))
	keys = keys.slice(0, KEY_MOMENTS)
	keys.reverse()
	if keys.is_empty():
		line(col, tr("Une partie sans conquête."), "MutedLabel")
	for l: Dictionary in keys:
		var r := row(col, UITheme.SP_2)
		if l.f != "":
			r.add_child(Mark.of_house(l.f, 30.0))
		var b := Widgets.btn("Tour %d : %s" % [l.t, l.m], func() -> void:
			main.windows.close()
			if l.p >= 0:
				main.select_province(l.p, true), "", "Tour %d\n%s" % [l.t, l.m], "BareButton")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(b)


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone(ranked: Array) -> void:
	var g := main.game
	var v := phone_page(tr("%s monte sur le trône d'Almyr") % g.fname(g.winner))
	line(v, _why(), "MutedLabel")
	var r := row(v, UITheme.SP_6)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hang := row(r, UITheme.SP_3)
	for i in ranked.size():
		var f: String = ranked[i]
		var b := _banner(f, 116.0 if i == 0 else 92.0, minf(350.0, root.get_viewport_rect().size.y - 196.0) - i * (14.0 if tight() else 38.0))
		b.crest_px = b.breadth * 0.42
		b.top_pad = 14.0
		b.crown = i == 0
		b.say("%s%s" % [g.fname(f), ", vous" if b.mine else ""], main.explain.house(f).get_slice("\n", 1))
		hang.add_child(b)
	_moments(r)
	(r.get_child(-1) as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for t in _next():
		phone_tile(t[0], t[1], t[2], t[3])
