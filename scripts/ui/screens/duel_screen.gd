class_name DuelScreen
extends GameScreen
## Two heroes face to face: what each brings, what the dice can do. arg: your hero's id.
## The seal throws the dice. A Champion may also use the free challenge of the turn.

var _foe := -1


func build() -> void:
	_foe = -1


func fill() -> void:
	var g := main.game
	var me := main.acting_house
	var h := g.hero(arg)
	var foes: Array = g.duel_targets(h) if not h.is_empty() else []
	if foes.is_empty():
		main.windows.close.call_deferred()
		return
	var ids := foes.map(func(f: Dictionary) -> int: return f.id)
	if not ids.has(_foe):
		_foe = ids[0]
	var o := g.hero(_foe)
	wipe()
	if phone():
		_fill_phone(h, o, foes, ids)
		return
	var v := page(80.0, 28.0)
	title_centred(v, tr("Duel à %s") % g.provinces[h.prov].name)
	var ring := row(v, UITheme.SP_6, BoxContainer.ALIGNMENT_CENTER)
	ring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var od := _odds(h.id)
	_fighter(ring, h, "arme", false)
	var mid := column(ring, UITheme.SP_4)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var force := row(mid, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	line(force, str(_force(h, "arme")), "GameLabel")
	line(force, tr("+ un dé chacun"), "MutedLabel")
	line(force, str(_force(o, "armure")), "GameLabel")
	main.explain.duel_brief(h.id, _foe, tr("Le calcul")).hang(force)
	force.mouse_filter = Control.MOUSE_FILTER_PASS
	var outs := row(mid, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	for i in od.size():
		var c := _outcome(outs, od[i], 150.0 if compact() else 210.0, 24.0)
		text(c, [tr("Victoire : l'adversaire perd 1 ou 2 points de vie."), tr("Égalité (écart de 3 au plus) : chacun perd 1 point de vie."), tr("Défaite : votre héros perd 1 ou 2 points de vie.")][i], "MutedLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fighter(ring, o, "armure", true)
	var free := _free(h.id)
	var seal := _seal(h.id, free)
	seal.house = me
	var tiles: Array[CommandTile] = [CommandTile.make("close", tr("Renoncer"), main.windows.close, tr("Revient à la carte sans défier personne.\nRaccourci : Échap"))]
	if foes.size() > 1:
		tiles.append(CommandTile.make("swap", "Changer\nd'adversaire", _next_foe.bind(ids), tr("%d adversaires présents ici.") % foes.size()))
	tiles.append(rule_tile("Duel"))
	foot(v, tiles, seal, _cost(free))


## Whether hero hid may use the free challenge of the turn.
func _free(hid: int) -> bool:
	return main.game.duel_reason(main.acting_house, hid, _foe, true) == ""


func _cost(free: bool) -> String:
	return tr("Défi du Champion : gratuit, une fois par tour.") if free else tr("Coûte 1 action de héros.")


func _seal(hid: int, free: bool) -> WaxSeal:
	return WaxSeal.make(tr("Lancer le défi"), _throw.bind(hid, free), tr("Lance les dés. Un duel lancé ne s'annule pas."), "" if free else main.game.duel_reason(main.acting_house, hid, _foe, false))


func _next_foe(ids: Array) -> void:
	_foe = ids[(ids.find(_foe) + 1) % ids.size()]
	main.windows.refresh()


## Victory, tie, defeat: [icon, pairs of dice out of 36, colour].
func _odds(hid: int) -> Array[Array]:
	var od := main.game.duel_odds(hid, _foe)
	return [["check", od.win1 + od.win2, UITheme.SUCCESS], ["duel", od.both, UITheme.TEXT], ["close", od.lose1 + od.lose2, UITheme.DANGER]]


func _force(h: Dictionary, item: String) -> int:
	return main.game.comb(h) + (1 if main.game.has_item(h, item) else 0)


func _fighter(parent: Node, h: Dictionary, item: String, theirs: bool) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 230.0 if compact() else 330.0
	_figure(col, h, 200.0 if compact() else 300.0, theirs)
	line(col, h.name, "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var under := tr("Combativité %d%s") % [g.comb(h), ", %s +1" % tr(GameData.ITEMS[item].n) if g.has_item(h, item) else ""]
	line(col, ("%s. " % g.house_name(h.fac) if theirs else "") + under, "StrongLabel", UITheme.GOLD_HI).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hearts := Mark.hearts(h.pv, g.max_pv(h), 22.0)
	hearts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(hearts)


## Column with the chance of one outcome of _odds; its words go under.
func _outcome(parent: Node, o: Array, wide: float, px: float, gap := 0) -> VBoxContainer:
	var c := column(parent, gap)
	c.custom_minimum_size.x = wide
	var top := row(c, UITheme.SP_2, BoxContainer.ALIGNMENT_CENTER)
	top.add_child(Mark.sign(o[0], px, "", o[2]))
	line(top, "%d %%" % roundi(o[1] * 100.0 / 36.0), "TitleLabel", o[2])
	return c


func _figure(parent: Node, h: Dictionary, px: float, theirs: bool) -> void:
	var m := Mark.figure(Look.hero_tex(h), px, "%s\n%s" % [h.name, tr(GameData.HERO_TYPES[h.type].tal)], theirs)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(m)


func _throw(hid: int, free: bool) -> void:
	var foe := _foe
	main.windows.close()
	main.act("duel", [hid, foe, free])
	main.refresh()


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone(h: Dictionary, o: Dictionary, foes: Array, ids: Array) -> void:
	var g := main.game
	root.add_child(Arena.make(h.fac, o.fac))
	var v := phone_page(tr("Duel à %s") % g.provinces[h.prov].name, LOW_SEAL)
	var r := row(v, UITheme.SP_4)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_fighter(r, h, "arme", false)
	var mid := column(r, UITheme.SP_4)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.explain.duel_brief(h.id, _foe, tr("Le calcul")).hang(mid)
	mid.mouse_filter = Control.MOUSE_FILTER_PASS
	var force := row(mid, UITheme.SP_4, BoxContainer.ALIGNMENT_CENTER)
	line(force, tr("%d + dé") % _force(h, "arme"), "GameLabel")
	force.add_child(Mark.sign("duel", 30.0, "", UITheme.GOLD))
	line(force, tr("%d + dé") % _force(o, "armure"), "GameLabel")
	var outs := row(mid, UITheme.SP_1, BoxContainer.ALIGNMENT_CENTER)
	var od := _odds(h.id)
	for i in od.size():
		var c := _outcome(outs, od[i], 148.0, 22.0, -2)
		line(c, [tr("Victoire"), tr("Égalité"), tr("Défaite")][i], "StrongLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text(c, [tr("il perd 1 ou 2 vies"), tr("chacun perd 1 vie"), tr("vous perdez 1 ou 2 vies")][i], "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone_fighter(r, o, "armure", true)
	var free := _free(h.id)
	if foes.size() > 1:
		phone_tile("swap", tr("Changer d'adversaire"), _next_foe.bind(ids), tr("%d adversaires présents ici.") % foes.size())
	phone_rule("Duel")
	line(_foot, _cost(free), "StrongLabel")
	phone_seal(_seal(h.id, free))


func _phone_fighter(parent: Node, h: Dictionary, item: String, theirs: bool) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var view := root.get_viewport_rect().size   # small phone: the figure gives way before the words
	col.custom_minimum_size.x = clampf(view.x * 0.24, 200.0, 280.0)
	_figure(col, h, clampf(view.y - 264.0, 150.0, 250.0), theirs)
	line(col, h.name if theirs else HeroFigure.short_name(g, h), "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var low := row(col, UITheme.SP_3, BoxContainer.ALIGNMENT_CENTER)
	low.add_child(Mark.hearts(h.pv, g.max_pv(h), 22.0))
	line(low, tr("Combativité %d%s") % [g.comb(h), " +1" if g.has_item(h, item) else ""], "StrongLabel")
