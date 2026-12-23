class_name EmbassyScreen
extends GameScreen
## The other houses of the throne: what each thinks of you, truces in force, and what you
## can offer them.


func fill() -> void:
	wipe()
	var g := main.game
	var me := main.acting_house
	var v := page(56.0, 24.0)
	title(v, "Les ambassades", "Ce que chaque maison pense de vous, et ce que vous pouvez lui proposer.")
	var sheet := Vellum.make(0.0, 24.0)
	sheet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.add_child(sheet)
	var others := g.order.filter(func(o: String) -> bool: return o != me)
	for o: String in others:
		_house(sheet.col, o)
		if o != others[-1]:
			rule(sheet.col)
	spring(v)
	var f := row(v, UITheme.SP_4)
	f.add_child(back())
	f.add_child(CommandTile.make("influence", "Faveurs", main.windows.open.bind("inf"), "Vos paliers auprès des maisons neutres et de la Curie.", "", "p_inf"))
	f.add_child(rule_tile("Diplomatie"))
	spring(f)
	f.add_child(Mark.coin(str(g.players[me].r), 46.0, "Vos Richesses"))
	line(f, "Une proposition coûte 1 Action. À −3 ou moins, une maison ne vous parle plus.", "MutedLabel")


func _house(parent: Node, o: String) -> void:
	var g := main.game
	var me := main.acting_house
	var r := row(parent, UITheme.SP_4)
	r.custom_minimum_size.y = 92.0 if compact() else 112.0
	r.add_child(Mark.of_house(o, 58.0, "Maison %s\nClic : sa capitale sur la carte." % g.fname(o)).linked(func() -> void:
		main.windows.close()
		main.select_province(g.capital_of(o), true)))
	var who := column(r, 0)
	who.custom_minimum_size.x = 170.0 if compact() else 230.0
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	line(who, g.fname(o), "NameLabel")
	line(who, main.seat_who(o)[0], "MutedLabel")
	var mind := column(r, UITheme.SP_1)
	mind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mind.alignment = BoxContainer.ALIGNMENT_CENTER
	if g.humans.get(o, false):
		text(mind, "Se décide à la table, entre joueurs : trêve et alliance ne se proposent pas encore d'un joueur à l'autre.", "MutedLabel")
	else:
		var s := g.sympathy(o, me)
		mind.add_child(RegardScale.make(s, "Sympathie : %+d\nElle monte avec les trêves et les échanges, elle baisse quand vous attaquez." % s))
	var t := g.truce_with(me, o)
	if not t.is_empty():
		var tr := row(mind, UITheme.SP_2)
		tr.add_child(Mark.sign("banner" if t.kind == "pact" else "treaty", 22.0, "", UITheme.INK_SUCCESS))
		line(tr, "%s jusqu'au tour %d" % ["Alliance" if t.kind == "pact" else "En trêve", t.until], "StrongLabel", UITheme.INK_SUCCESS)
	for order in main.order_list.diplomacy(o):
		r.add_child(tile_of(order))
