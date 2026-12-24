class_name CampScreen
extends GameScreen
## Who commands what: one dyed band per hero with their companies and free places, then
## the garrisons and the companies without a hero. A card is dragged from one to the
## other, or clicked to pick its new place in a list.

const NONE := -1


func fill() -> void:
	wipe()
	var g := main.game
	var me := main.acting_house
	var v := page(56.0, 24.0, UITheme.SP_3)
	title(v, "Armées", "Glissez une compagnie d'un héros à l'autre. Sans héros, elle ne marche pas.")
	var list: BoxContainer = row(v, UITheme.SP_2) if phone() else scroll(v, UITheme.SP_3)   # phone: one column a band, side by side
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for h: Dictionary in g.heroes:
		if h.fac == me:
			_hero_band(list, h)
	for p: int in g.owned_capitals(me):
		var posted: Array = g.units_in(p).filter(func(u: Dictionary) -> bool: return u.fac == me and u.get("garrison", false))
		if not posted.is_empty() or g.units_in(p).any(func(u: Dictionary) -> bool: return u.fac == me):
			_box(list, "Garnison de %s" % g.provinces[p].name, "Défend la capitale sans héros, mais ne marche pas. Y entrer ou en sortir coûte 1 Action.", posted, "garnison", _to_garrison.bind(p))
	var loose := {}   # province -> companies
	for u: Dictionary in g.units:
		if g.ctrl(u.fac) == me and not u.has("hero") and not u.get("garrison", false):
			loose.get_or_add(u.prov, []).append(u)
	for p: int in loose:
		var stuck: bool = loose[p].any(func(u: Dictionary) -> bool: return u.get("stuck", false))
		_box(list, "Sans héros, à %s" % g.provinces[p].name, "Immobilisée : un de vos héros doit venir la chercher." if stuck else "Défend sur place en attendant un héros.", loose[p], "", Callable())
	var foot_row := row(v, UITheme.SP_4)
	foot_row.add_child(back())
	foot_row.add_child(CommandTile.make("target", "Voir", func() -> void:
		main.windows.close()
		main.go_capital(), "Affiche votre capitale sur la carte."))
	foot_row.add_child(rule_tile("Héros"))


# --- Bands -----------------------------------------------------------------------------------

func _hero_band(parent: Node, h: Dictionary) -> void:
	var g := main.game
	var led: Array = g.attached_to(h.id)
	var room: int = g.hero_cmd(h)
	var band := DyedBand.make(main.acting_house)
	parent.add_child(band)
	_accept(band, _to_hero.bind(h.id))
	var r: BoxContainer = _lay(band)
	r.add_child(Mark.figure(Look.hero_tex(h), 60.0 if phone() else 110.0 if compact() else 170.0, "%s\nClic : voir sur la carte." % h.name).linked(func() -> void:
		main.windows.close()
		main.show_hero(h.id)))
	var who := column(r, UITheme.SP_1)
	who.custom_minimum_size.x = 0.0 if phone() else 210.0 if compact() else 280.0
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	_wrap(line(who, h.name, "HeadingLabel", UITheme.IVORY))
	_wrap(text(who, "%s, à %s. %s." % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name, "+3 en bataille" if h.type == "str" else "+2 en bataille"], "SmallLabel", UITheme.IVORY))
	who.add_child(Mark.hearts(h.pv, g.max_pv(h)))
	_wrap(line(who, "Commande %s sur %d" % [Game.nb(led.size(), "compagnie"), room], "StrongLabel", UITheme.IVORY))
	var cards := flow(r, UITheme.SP_2)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for u: Dictionary in led:
		cards.add_child(_card(u))
	for i in maxi(0, room - led.size()):
		_slot(cards, "place\nlibre", "Place libre\n%s peut commander une compagnie de plus présente à %s." % [h.name, g.provinces[h.prov].name], _to_hero.bind(h.id))
	var bag := column(r, UITheme.SP_1)
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line(bag, "Objets", "SmallLabel", UITheme.IVORY)
	var things := row(bag, UITheme.SP_4)
	var items: Array = h.get("items", [])
	for i in GameData.ITEM_MAX:
		if i < items.size():
			things.add_child(_thing(h, items[i]))
		else:
			things.add_child(ItemRing.new())


## An object carried: a round counter; the potion is drunk, the rest is handed over.
func _thing(h: Dictionary, it: String) -> CommandTile:
	var g := main.game
	var spec: Dictionary = GameData.ITEMS[it]
	if it == "potion":
		return CommandTile.token(Icons.ITEMS[it], spec.n.replace(" de ", "\nde "), func() -> void:
			main.act("use_potion", [h.id])
			main.refresh(), spec.d + "\nClic : boire.", g.potion_reason(main.acting_house, h.id))
	var gifts := main.order_list.give(h).filter(func(o: Order) -> bool: return o.name.begins_with(spec.n))
	var why := "Aucun autre de vos héros n'est dans la même province." if gifts.is_empty() else (gifts[0] as Order).reason
	return CommandTile.token(Icons.ITEMS[it], spec.n.replace(" d", "\nd"), func() -> void:
		var rows: Array[Order] = []
		rows.assign(gifts)
		main.ask.choose("Donner : %s" % spec.n, spec.d, rows), spec.d + "\nClic : donner à un autre de vos héros sur place.", why)


func _box(parent: Node, name: String, under: String, list: Array, free: String, drop: Callable) -> void:
	var band := PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.BG, 0.6), 0, Vector4(18, 14, 18, 14), Color(UITheme.GOLD, 0.45), 2)
	band.add_theme_stylebox_override("panel", sb)
	parent.add_child(band)
	if drop.is_valid():
		_accept(band, drop)
	var r: BoxContainer = _lay(band)
	var who := column(r, UITheme.SP_1)
	who.custom_minimum_size.x = 0.0 if phone() else (110.0 + 210.0 if compact() else 170.0 + 280.0) + UITheme.SP_5
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	_wrap(line(who, name, "HeadingLabel"))
	_wrap(text(who, under, "MutedLabel"))
	var cards := flow(r, UITheme.SP_2)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for u: Dictionary in list:
		cards.add_child(_card(u))
	if free != "":
		_slot(cards, "déposez\nici", "Garnison\nDéposez une compagnie qui se trouve dans cette capitale.", drop)


func _slot(parent: Node, words: String, tip: String, drop: Callable) -> void:
	var s := DropSlot.make(words, UnitCard.FULL * _zoom(), tip)
	parent.add_child(s)
	_accept(s, drop)


func _zoom() -> float:
	return 0.45 if phone() else 0.62 if compact() else 0.82


func _wrap(l: Label) -> void:
	if phone():
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 120.0


## Inside a band: a row, or on a phone a column that shares the width with the others.
func _lay(band: Control) -> BoxContainer:
	if not phone():
		return row(band, UITheme.SP_5)
	band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band.custom_minimum_size.x = 3.0 * UnitCard.FULL.x * _zoom() + 2.0 * UITheme.SP_2 + 36.0
	return column(band, UITheme.SP_1)


func _card(u: Dictionary) -> UnitCard:
	var g := main.game
	var id: int = u.id
	var c := UnitCard.of(g, u, _zoom())
	if u.get("stuck", false) or c.cohesion <= 1:
		c.state_icon = "warn"
		c.state_red = true
	elif u.get("garrison", false):
		c.state_icon = "garrison"
	c.say(GameData.UNITS[u.type].n, "Attaque %d, Défense %d, Cohésion %d sur %d. À %s.\nGlissez-la vers un héros, ou cliquez pour choisir." % [c.attack, c.defence, c.cohesion, UnitCard.PIPS, g.provinces[u.prov].name])
	c.pressed.connect(_ask_place.bind(id))
	c.set_drag_forwarding(func(_at: Vector2) -> Variant:
		if not main.my_turn():
			main.snack("Ce n'est pas votre tour.", "warn")
			return null
		var ghost := UnitCard.of(g, g.unit(id), _zoom())
		ghost.rotation = 0.08
		ghost.position = -UnitCard.FULL * _zoom() / 2.0
		var holder := Control.new()
		holder.add_child(ghost)
		c.set_drag_preview(holder)
		return {"company": id}, Callable(), Callable())
	return c


# --- Moving a company ------------------------------------------------------------------------

## c takes a dropped card: to(company, true) says why not, to(company, false) does it.
func _accept(c: Control, to: Callable) -> void:
	c.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool:
		if not (data is Dictionary and data.has("company")):
			return false
		if c is DropSlot:
			(c as DropSlot).light(to.call(data.company).reason == "")
		return true,
		func(_at: Vector2, data: Variant) -> void:
			var o: Order = to.call(data.company)
			if o.allowed():
				o.play.call()
			else:
				main.sfx.play("error")
				main.snack(o.reason, "warn"))


func _to_hero(uid: int, hid: int) -> Order:
	var h := main.game.hero(hid)
	return _place("helm", "Sous %s" % h.name, "assign_company", [uid, hid], main.game.assign_reason(main.acting_house, uid, hid))


func _to_garrison(uid: int, p: int) -> Order:
	var u := main.game.unit(uid)
	var why := main.game.garrison_reason(main.acting_house, uid) if u.get("prov", -1) == p else "La compagnie doit se trouver à %s." % main.game.provinces[p].name
	return _place("garrison", "En garnison à %s (1 Action)" % main.game.provinces[p].name, "garrison", [uid], why)


func _place(icon: String, name: String, method: String, args: Array, why: String) -> Order:
	return Order.make(icon, name, "", func() -> void:
		main.act(method, args)
		main.sfx.play("select")
		main.refresh(), why)


func _ask_place(uid: int) -> void:
	if not main.my_turn():
		main.snack("Ce n'est pas votre tour.", "warn")
		return
	var g := main.game
	var me := main.acting_house
	var u := g.unit(uid)
	var rows: Array[Order] = []
	for h: Dictionary in g.heroes:
		if h.fac == me and u.get("hero", NONE) != h.id:
			rows.append(_to_hero(uid, h.id))
	if u.get("garrison", false):
		rows.append(_place("move", "Lever la garnison (1 Action)", "ungarrison", [uid], g.garrison_reason(me, uid, false)))
	elif g.provinces[u.prov].capital:
		rows.append(_to_garrison(uid, u.prov))
	if u.has("hero"):
		rows.append(_place("close", "Sans héros", "detach_company", [uid], g.detach_reason(me, uid)))
	if not rows.is_empty():
		main.ask.choose(GameData.UNITS[u.type].n, "À %s. Où l'affecter ?" % g.provinces[u.prov].name, rows)


## Empty place for an object.
class ItemRing extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(62, 62 + 28)
		tooltip_text = "Emplacement libre\nLes quêtes rapportent des objets."
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		for i in 20:
			draw_arc(Vector2(31, 31), 29.0, TAU * i / 20.0, TAU * (i + 0.55) / 20.0, 4, Color(UITheme.IVORY, 0.7), 2.0, true)
		Paint.text(self, Vector2(0, 67), "vide", UITheme.sans, UITheme.FS_SMALL, UITheme.IVORY, 62.0, HORIZONTAL_ALIGNMENT_CENTER)
