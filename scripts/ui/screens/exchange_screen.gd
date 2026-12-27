class_name ExchangeScreen
extends GameScreen
## Offer to a computer house: Richesses, companies, capitals, one sheet per side
## (Game.exchange). arg: that house. The choice lives here, a refresh lays it out again.

var _give := {}   # "r" -> Richesses, "u<id>" / "c<province>" -> true
var _ask := {}


func build() -> void:
	_give = {}
	_ask = {}


func fill() -> void:
	var g := main.game
	var me := main.acting_house
	if not arg is String or not g.players.has(arg):
		main.windows.close.call_deferred()
		return
	wipe()
	if phone():
		_fill_phone()
		return
	var v := page(90.0, 28.0)
	title_centred(v, tr("Échange avec %s") % g.fname(arg))
	var sides := row(v, UITheme.SP_6)
	sides.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side(sides, tr("Vous donnez"), me, arg, _give)
	var mid := Mark.sign("swap", 64.0, "", UITheme.TEXT)
	sides.add_child(mid)
	_side(sides, tr("Vous recevez"), arg, me, _ask)
	var offer := _items(_give)
	var ask := _items(_ask)
	var why := g.exchange_reason(me, arg, offer, ask)
	var verdict := row(v, UITheme.SP_2, BoxContainer.ALIGNMENT_CENTER)
	var col := UITheme.SUCCESS if why == "" else UITheme.DANGER
	verdict.add_child(Mark.sign("check" if why == "" else "close", 24.0, "", col))
	line(verdict, tr("%s accepte : votre offre vaut au moins autant que votre demande.") % g.fname(arg) if why == "" else why, "StrongLabel", col)
	var seal := _seal(why)
	seal.house = me
	foot(v, [CommandTile.make("close", tr("Renoncer"), main.windows.close, tr("Revient à la diplomatie sans rien échanger.\nRaccourci : Échap")),
		CommandTile.make("undo", tr("Vider"), _clear, tr("Retire tout de l'échange."), _nothing()),
		rule_tile("Diplomatie")], seal, _cost())


func _seal(why: String) -> WaxSeal:
	return WaxSeal.make(tr("Conclure"), _send, tr("L'échange se fait aussitôt."), why)


func _cost() -> String:
	return tr("Coûte 1 Action. Sympathie de %s : %s.") % [main.game.fname(arg), Game.signed(main.game.sympathy(arg, main.acting_house))]


func _clear() -> void:
	build()
	main.windows.refresh()


## Why there is nothing to clear ("": there is).
func _nothing() -> String:
	return tr("L'échange est vide.") if _items(_give).is_empty() and _items(_ask).is_empty() else ""


## Companies of house who already on the table.
func _held(who: String, pick: Dictionary) -> Array:
	return main.game.units.filter(func(u: Dictionary) -> bool: return u.fac == who and pick.has("u%d" % u.id))


func _put_capitals(parent: Node, who: String, pick: Dictionary) -> void:
	var g := main.game
	for c: int in g.owned_capitals(who):
		if pick.has("c%d" % c):
			_put(parent, "home", tr("%s et sa région") % g.provinces[c].name, "c%d" % c, g.exchange_value([["c", c]]), pick)


func _side(parent: Node, words: String, who: String, to: String, pick: Dictionary) -> void:
	var g := main.game
	var sheet := Vellum.make(0.0, 22.0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(sheet)
	var head := row(sheet.col)
	head.add_child(Mark.of_house(who, 46.0, g.fname(who)))
	line(head, words, "HeadingLabel")
	var list := scroll(sheet.col, UITheme.SP_2)
	_riches(list, who, pick)
	for u: Dictionary in _held(who, pick):
		_put(list, "attack", _unit_words(u), "u%d" % u.id, g.exchange_value([["u", u.id]]), pick)
	_put_capitals(list, who, pick)
	_add(list, "attack", tr("Ajouter une compagnie"), _companies(who, to, pick), pick)
	_add(list, "home", tr("Ajouter une capitale"), _capitals(who, to, pick), pick)
	var total := row(sheet.col, UITheme.SP_3, BoxContainer.ALIGNMENT_END)
	line(total, tr("Valeur"), "MutedLabel")
	line(total, str(g.exchange_value(_items(pick))), "TitleLabel")


func _unit_words(u: Dictionary) -> String:
	return tr("%s, à %s, Cohésion %d") % [tr(GameData.UNITS[u.type].n), main.game.provinces[u.prov].name, main.game.coh_of(u)]


func _riches(parent: Node, who: String, pick: Dictionary) -> void:
	var most: int = main.game.players[who].r
	var n: int = pick.get("r", 0)
	var r := row(parent, UITheme.SP_2)
	r.add_child(Mark.coin(str(n), 44.0, tr("Richesses\n%s en a %d.") % [main.game.fname(who), most]))
	var l := line(r, "Richesses, sur %d" % most, "StrongLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for d: int in [-1, 1]:
		var b := Widgets.btn("", func() -> void:
			pick["r"] = clampi(n + d, 0, most)
			main.windows.refresh(), "" if (n > 0 if d < 0 else n < most) else (tr("C'est déjà zéro.") if d < 0 else tr("C'est le maximum.")), tr("1 Richesse de %s") % ("moins" if d < 0 else "plus"))
		b.icon = Icons.tex("minus" if d < 0 else "plus", 22, Color.WHITE)
		b.custom_minimum_size = Vector2(UITheme.HIT, UITheme.HIT)
		r.add_child(b)


## A thing on the table; a click takes it back.
func _put(parent: Node, icon: String, words: String, key: String, value: int, pick: Dictionary) -> void:
	var b := Widgets.btn(words, func() -> void:
		pick.erase(key)
		main.windows.refresh(), "", words + "\nValeur %d. Clic : retirer." % value)
	b.icon = Icons.tex(icon, 22, Color.WHITE)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	var r := row(parent, UITheme.SP_2)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = UITheme.HIT
	r.add_child(b)
	line(r, str(value), "StrongLabel")


func _add(parent: Node, icon: String, words: String, rows: Array[Order], _pick: Dictionary) -> void:
	var ok := rows.any(func(o: Order) -> bool: return o.allowed())
	var why := "" if ok else (tr("Rien à échanger.") if rows.is_empty() else rows[0].reason)
	var b := Widgets.btn(words, main.ask.choose.bind(words, "", rows), why, words + tr("\nChoisissez dans la liste."), "RowButton")
	b.icon = Icons.tex(icon, 22, Color.WHITE)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = UITheme.HIT
	parent.add_child(b)


func _companies(who: String, to: String, pick: Dictionary) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for u: Dictionary in g.units:
		if u.fac == who and not pick.has("u%d" % u.id):
			out.append(_pick_order("attack", _unit_words(u), "u%d" % u.id, pick, g.cede_reason(who, to, [["u", u.id]])))
	return out


## Computer houses never part with a capital.
func _capitals(who: String, to: String, pick: Dictionary) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for c: int in g.owned_capitals(who):
		if not pick.has("c%d" % c):
			var why := g.cede_reason(who, to, [["c", c]]) if g.humans.get(who, false) else tr("%s ne cède pas ses capitales.") % g.fname(who)
			out.append(_pick_order("home", tr("%s et sa région") % g.provinces[c].name, "c%d" % c, pick, why))
	return out


func _pick_order(icon: String, words: String, key: String, pick: Dictionary, why: String) -> Order:
	return Order.make(icon, words, "", func() -> void:
		pick[key] = true
		main.windows.refresh(), why)


func _items(pick: Dictionary) -> Array:
	var out := []
	if int(pick.get("r", 0)) > 0:
		out.append(["r", int(pick.r)])
	for k: String in pick:
		if k != "r":
			out.append([k.substr(0, 1), int(k.substr(1))])
	return out


func _send() -> void:
	if main.act("exchange", [arg, _items(_give), _items(_ask)]):
		main.windows.close()
	else:
		main.refresh()


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone() -> void:
	var g := main.game
	var me := main.acting_house
	var v := phone_page(tr("Échange avec %s") % g.fname(arg), LOW_SEAL)
	var offer := _items(_give)
	var ask := _items(_ask)
	var why := g.exchange_reason(me, arg, offer, ask)
	var sides := row(v, UITheme.SP_4)
	sides.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phone_side(sides, tr("Vous donnez"), me, arg, _give)
	var mid := column(sides, UITheme.SP_2)
	mid.custom_minimum_size.x = 210.0
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var swap := Mark.sign("swap", 40.0, "", UITheme.GOLD)
	swap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(swap)
	line(mid, "%d pour %d" % [g.exchange_value(offer), g.exchange_value(ask)], "TitleLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var said := text(mid, "%s accepte." % g.fname(arg) if why == "" else why, "StrongLabel", UITheme.SUCCESS if why == "" else UITheme.DANGER)
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	widen(said, 210.0)
	_phone_side(sides, tr("Vous recevez"), arg, me, _ask)
	phone_tile("undo", tr("Vider"), _clear, tr("Retire tout de l'échange."), _nothing())
	phone_rule("Diplomatie")
	line(_foot, _cost(), "MutedLabel")
	phone_seal(_seal(why))


func _phone_side(parent: Node, words: String, who: String, to: String, pick: Dictionary) -> void:
	var g := main.game
	var sheet := Vellum.make(0.0, 16.0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(sheet)
	var head := row(sheet.col)
	head.add_child(Mark.of_house(who, 36.0, g.fname(who)))
	line(head, words, "NameLabel")
	_riches(sheet.col, who, pick)
	var cards := row(sheet.col, UITheme.SP_2)
	var held := _held(who, pick)
	var k := clampf((370.0 / (held.size() + 1) - 8.0) / UnitCard.FULL.x, 0.3, 0.64)
	for u: Dictionary in held:
		var c := UnitCard.of(g, u, k)
		c.say(_unit_words(u), "Valeur %d. Touchez : retirer." % g.exchange_value([["u", u.id]]))
		c.pressed.connect(func() -> void:
			pick.erase("u%d" % u.id)
			main.windows.refresh())
		cards.add_child(c)
	var rows := _companies(who, to, pick) + _capitals(who, to, pick)
	var ok := rows.filter(func(o: Order) -> bool: return o.allowed())
	var add := CardSlot.make(k, func() -> void:
		if ok.is_empty():
			main.snack(tr("Rien à échanger.") if rows.is_empty() else rows[0].reason, "warn")
		else:
			main.ask.choose(tr("Ajouter à l'échange"), "", ok))
	add.words = tr("Ajouter")
	add.say(tr("Ajouter"), tr("Une compagnie ou une capitale."))
	cards.add_child(add)
	_put_capitals(sheet.col, who, pick)
