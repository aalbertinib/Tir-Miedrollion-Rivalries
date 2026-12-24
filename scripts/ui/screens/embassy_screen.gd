class_name EmbassyScreen
extends GameScreen
## The other houses of the throne: what each thinks of you, truces in force, and what you
## can offer them.


var _seen := ""       # phone: house shown


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var g := main.game
	var me := main.acting_house
	var v := page(56.0, 24.0)
	title(v, "Diplomatie", "Ce que chaque maison pense de vous et ce que vous pouvez lui proposer.")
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
	f.add_child(CommandTile.make("influence", "Influence", main.windows.open.bind("inf"), "Vos paliers auprès des maisons neutres et de la Curie.", "", "p_inf"))
	f.add_child(rule_tile("Diplomatie"))
	spring(f)
	f.add_child(Mark.coin(str(g.players[me].r), 46.0, "Vos Richesses"))
	line(f, "Une proposition coûte 1 Action. À −3 de sympathie ou moins, une maison refuse tout.", "MutedLabel")


func _house(parent: Node, o: String) -> void:
	var g := main.game
	var me := main.acting_house
	var r := row(parent, UITheme.SP_4)
	r.custom_minimum_size.y = 92.0 if compact() else 112.0
	r.add_child(Mark.of_house(o, 58.0, "%s\nClic : voir sa capitale sur la carte." % g.house_name(o)).linked(func() -> void:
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
		text(mind, "Trêves et alliances se négocient directement entre joueurs : le jeu ne les gère pas encore.", "MutedLabel")
	else:
		var s := g.sympathy(o, me)
		mind.add_child(RegardScale.make(s, "Sympathie : %+d\nLes trêves et les échanges l'augmentent, vos attaques la diminuent." % s))
	var t := g.truce_with(me, o)
	if not t.is_empty():
		var pact := row(mind, UITheme.SP_2)
		pact.add_child(Mark.sign("banner" if t.kind == "pact" else "treaty", 22.0, "", UITheme.INK_SUCCESS))
		line(pact, "%s jusqu'au tour %d" % ["Alliance" if t.kind == "pact" else "En trêve", t.until], "StrongLabel", UITheme.INK_SUCCESS)
	for order in main.order_list.diplomacy(o):
		r.add_child(tile_of(order))


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The houses at the left, the one touched at the right with what can be proposed.
func _fill_phone() -> void:
	var g := main.game
	var me := main.acting_house
	var v := phone_page("Diplomatie")
	var others := g.order.filter(func(o: String) -> bool: return o != me)
	if not _seen in others:
		_seen = others[0]
	var r := row(v, UITheme.SP_5)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := column(r, UITheme.SP_2)
	list.custom_minimum_size.x = 290.0
	for o: String in others:
		var t := PickRow.make(g.fname(o), "%+d" % g.sympathy(o, me) if not g.humans.get(o, false) else "", _seen == o, func() -> void:
			_seen = o
			main.sfx.play("select")
			main.windows.refresh())
		t.house = o
		t.say(g.fname(o), main.seat_who(o)[0])
		list.add_child(t)
	var sheet := Vellum.make(0.0, 18.0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r.add_child(sheet)
	_phone_house(sheet.col, _seen)
	phone_tile("influence", "Influence", main.windows.open.bind("inf"), "Vos paliers auprès des maisons neutres et de la Curie.")
	phone_rule("Diplomatie")
	line(_foot, "Une proposition coûte 1 Action.", "MutedLabel")


func _phone_house(parent: Node, o: String) -> void:
	var g := main.game
	var me := main.acting_house
	var head := row(parent, UITheme.SP_3)
	line(head, g.fname(o), "HeadingLabel")
	line(head, main.seat_who(o)[0], "MutedLabel")
	spring(head)
	var see := Widgets.btn("Voir", func() -> void:
		main.windows.close()
		main.select_province(g.capital_of(o), true), "", "Voir\nSa capitale sur la carte.", "ChipButton")
	see.icon = Icons.tex("target", 20, Color.WHITE)
	head.add_child(see)
	var t := g.truce_with(me, o)
	if g.humans.get(o, false):
		text(parent, "Trêves et alliances se négocient directement entre joueurs : le jeu ne les gère pas encore.", "MutedLabel")
	else:
		var mind := row(parent, UITheme.SP_4)
		var s := g.sympathy(o, me)
		mind.add_child(RegardScale.make(s, "Sympathie : %+d\nLes trêves et les échanges l'augmentent, vos attaques la diminuent. À −3 ou moins, cette maison refuse tout." % s))
		line(mind, "Sympathie %+d" % s, "StrongLabel")
	if not t.is_empty():
		var pact := row(parent, UITheme.SP_2)
		pact.add_child(Mark.sign("banner" if t.kind == "pact" else "treaty", 22.0, "", UITheme.INK_SUCCESS))
		line(pact, "%s jusqu'au tour %d" % ["Alliance" if t.kind == "pact" else "En trêve", t.until], "StrongLabel", UITheme.INK_SUCCESS)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UITheme.SP_3)
	grid.add_theme_constant_override("v_separation", UITheme.SP_3)
	parent.add_child(grid)
	for order in main.order_list.diplomacy(o):
		var b := PickRow.make(order.name.replace("\n", " "), "", false, order.play)
		b.icon = order.icon
		b.under = order.reason if order.reason != "" else order.body.get_slice("\n", 1 if order.body.contains("\n") else 0).get_slice(" ;", 0).trim_suffix(".") + "."
		b.say(order.name, order.body)
		b.refuse(order.reason)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tall = 78.0
		grid.add_child(b)
