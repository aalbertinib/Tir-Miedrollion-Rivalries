class_name EmbassyScreen
extends GameScreen
## The other houses of the throne: what each thinks of you, truces in force, and what you
## can offer them.

const BETWEEN_PLAYERS := "Trêves et alliances se négocient directement entre joueurs : le jeu ne les gère pas encore."

var _seen := ""       # phone: house shown


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var g := main.game
	var me := main.acting_house
	var v := page(56.0, 24.0)
	title(v, tr("Diplomatie"), tr("Ce que chaque maison pense de vous et ce que vous pouvez lui proposer."))
	var sheet := Vellum.make(0.0, 24.0)
	sheet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.add_child(sheet)
	var others := _others()
	for o: String in others:
		_house(sheet.col, o)
		if o != others[-1]:
			rule(sheet.col)
	spring(v)
	var f := row(v, UITheme.SP_4)
	f.add_child(back())
	f.add_child(CommandTile.make("influence", tr("Influence"), main.windows.open.bind("inf"), tr("Vos paliers auprès des maisons neutres et de la Curie."), "", "p_inf"))
	f.add_child(rule_tile("Diplomatie"))
	spring(f)
	f.add_child(Mark.coin(str(g.players[me].r), 46.0, tr("Vos Richesses")))
	line(f, tr("Une proposition coûte 1 Action. À −3 de sympathie ou moins, une maison refuse tout."), "MutedLabel")


func _others() -> Array:
	return main.game.order.filter(func(o: String) -> bool: return o != main.acting_house)


## The truce or alliance in force with house o, if any.
func _pact(parent: Node, o: String) -> void:
	var t := main.game.truce_with(main.acting_house, o)
	if t.is_empty():
		return
	var r := row(parent, UITheme.SP_2)
	r.add_child(Mark.sign("banner" if t.kind == "pact" else "treaty", 22.0, "", UITheme.INK_SUCCESS))
	line(r, tr("%s jusqu'au tour %d") % [tr("Alliance") if t.kind == "pact" else tr("En trêve"), t.until], "StrongLabel", UITheme.INK_SUCCESS)


func _house(parent: Node, o: String) -> void:
	var g := main.game
	var me := main.acting_house
	var r := row(parent, UITheme.SP_4)
	r.custom_minimum_size.y = 92.0 if compact() else 112.0
	r.add_child(Mark.of_house(o, 58.0, tr("%s\nClic : voir sa capitale sur la carte.") % g.house_name(o)).linked(func() -> void: show_place(g.capital_of(o))))
	var who := column(r, 0)
	who.custom_minimum_size.x = 170.0 if compact() else 230.0
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	line(who, g.fname(o), "NameLabel")
	line(who, main.seat_who(o)[0], "MutedLabel")
	var mind := column(r, UITheme.SP_1)
	mind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mind.alignment = BoxContainer.ALIGNMENT_CENTER
	if g.humans.get(o, false):
		text(mind, BETWEEN_PLAYERS, "MutedLabel")
	else:
		var s := g.sympathy(o, me)
		mind.add_child(RegardScale.make(s, tr("Sympathie : %s\nLes trêves et les échanges l'augmentent, vos attaques la diminuent.") % Game.signed(s)))
	_pact(mind, o)
	for order in main.order_list.diplomacy(o):
		r.add_child(tile_of(order))


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The houses at the left, the one touched at the right with what can be proposed.
func _fill_phone() -> void:
	var g := main.game
	var me := main.acting_house
	var v := phone_page(tr("Diplomatie"))
	var others := _others()
	if not _seen in others:
		_seen = others[0]
	var r := row(v, UITheme.SP_5)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := column(r, UITheme.SP_2)
	list.custom_minimum_size.x = 290.0
	for o: String in others:
		var t := PickRow.make(g.fname(o), Game.signed(g.sympathy(o, me)) if not g.humans.get(o, false) else "", _seen == o, func() -> void:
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
	phone_tile("influence", tr("Influence"), main.windows.open.bind("inf"), tr("Vos paliers auprès des maisons neutres et de la Curie."))
	phone_rule("Diplomatie")
	line(_foot, tr("Une proposition coûte 1 Action."), "MutedLabel")


func _phone_house(parent: Node, o: String) -> void:
	var g := main.game
	var me := main.acting_house
	var head := row(parent, UITheme.SP_3)
	line(head, g.fname(o), "HeadingLabel")
	line(head, main.seat_who(o)[0], "MutedLabel")
	spring(head)
	var see := Widgets.btn(tr("Voir"), func() -> void: show_place(g.capital_of(o)), "", tr("Voir\nSa capitale sur la carte."), "ChipButton")
	see.icon = Icons.tex("target", 20, Color.WHITE)
	head.add_child(see)
	if g.humans.get(o, false):
		text(parent, BETWEEN_PLAYERS, "MutedLabel")
	else:
		var mind := row(parent, UITheme.SP_4)
		var s := g.sympathy(o, me)
		mind.add_child(RegardScale.make(s, tr("Sympathie : %s\nLes trêves et les échanges l'augmentent, vos attaques la diminuent. À −3 ou moins, cette maison refuse tout.") % Game.signed(s)))
		line(mind, "Sympathie %s" % Game.signed(s), "StrongLabel")
	_pact(parent, o)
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
