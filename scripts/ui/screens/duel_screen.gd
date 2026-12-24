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
	var v := page(80.0, 28.0)
	title_centred(v, "Duel à %s" % g.provinces[h.prov].name)
	var ring := row(v, UITheme.SP_6, BoxContainer.ALIGNMENT_CENTER)
	ring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var od := g.duel_odds(h.id, _foe)
	_fighter(ring, h, "arme", false)
	var mid := column(ring, UITheme.SP_4)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var force := row(mid, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	line(force, str(_force(h, "arme")), "GameLabel")
	line(force, "+ un dé chacun", "MutedLabel")
	line(force, str(_force(o, "armure")), "GameLabel")
	force.tooltip_text = "Le calcul\n" + main.explain.duel(h.id, _foe)
	force.mouse_filter = Control.MOUSE_FILTER_PASS
	var outs := row(mid, UITheme.SP_5, BoxContainer.ALIGNMENT_CENTER)
	_outcome(outs, "check", od.win1 + od.win2, UITheme.SUCCESS, "Victoire : l'adversaire perd 1 ou 2 points de vie.")
	_outcome(outs, "duel", od.both, UITheme.TEXT, "Égalité (écart de 3 au plus) : chacun perd 1 point de vie.")
	_outcome(outs, "close", od.lose1 + od.lose2, UITheme.DANGER, "Défaite : votre héros perd 1 ou 2 points de vie.")
	_fighter(ring, o, "armure", true)
	var free := g.duel_reason(me, h.id, _foe, true) == ""
	var why := "" if free else g.duel_reason(me, h.id, _foe, false)
	var seal := WaxSeal.make("Lancer le défi", _throw.bind(h.id, free), "Lance les dés. Un duel lancé ne s'annule pas.", why)
	seal.house = me
	var tiles: Array[CommandTile] = [CommandTile.make("close", "Renoncer", main.windows.close, "Revient à la carte sans défier personne.\nRaccourci : Échap")]
	if foes.size() > 1:
		tiles.append(CommandTile.make("swap", "Changer\nd'adversaire", func() -> void:
			_foe = ids[(ids.find(_foe) + 1) % ids.size()]
			main.windows.refresh(), "%d adversaires présents ici." % foes.size()))
	tiles.append(rule_tile("Duel"))
	foot(v, tiles, seal, "Défi du Champion : gratuit, une fois par tour." if free else "Coûte 1 action de héros.")


func _force(h: Dictionary, item: String) -> int:
	return main.game.comb(h) + (1 if main.game.has_item(h, item) else 0)


func _fighter(parent: Node, h: Dictionary, item: String, theirs: bool) -> void:
	var g := main.game
	var col := column(parent, UITheme.SP_1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 230.0 if compact() else 330.0
	var m := Mark.figure(Look.hero_tex(h), 200.0 if compact() else 300.0, "%s\n%s" % [h.name, GameData.HERO_TYPES[h.type].tal], theirs)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(m)
	line(col, h.name, "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var under := "Combativité %d%s" % [g.comb(h), ", %s +1" % GameData.ITEMS[item].n if g.has_item(h, item) else ""]
	line(col, ("%s. " % g.house_name(h.fac) if theirs else "") + under, "StrongLabel", UITheme.GOLD_HI).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hearts := Mark.hearts(h.pv, g.max_pv(h), 22.0)
	hearts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(hearts)


## n pairs of dice out of 36.
func _outcome(parent: Node, icon: String, n: int, col: Color, words: String) -> void:
	var c := column(parent, 0)
	c.custom_minimum_size.x = 150.0 if compact() else 210.0
	var top := row(c, UITheme.SP_2, BoxContainer.ALIGNMENT_CENTER)
	top.add_child(Mark.sign(icon, 24.0, "", col))
	line(top, "%d %%" % roundi(n * 100.0 / 36.0), "TitleLabel", col)
	text(c, words, "MutedLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _throw(hid: int, free: bool) -> void:
	var foe := _foe
	main.windows.close()
	main.act("duel", [hid, foe, free])
	main.refresh()
