class_name CampScreen
extends GameScreen
## Who commands what: one dyed band per hero with their companies and free places, then
## the garrisons and the companies without a hero. A card is dragged from one to the
## other, or clicked to pick its new place in a list.

const NONE := -1

var _who := ""     # phone: group shown (« h<hero> », « g<place> », « l<place> »)
var _uid := -1     # phone: company touched


func fill() -> void:
	wipe()
	if phone() or Platform.mobile():   # a tablet too: all in sight, no scroll
		_fill_phone()
		return
	var g := main.game
	var me := main.acting_house
	var v := page(56.0, 24.0, UITheme.SP_3)
	title(v, tr("Armées"), tr("Glissez une compagnie vers un héros ou une garnison de la même province."))
	var list := scroll(v, UITheme.SP_3)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for h: Dictionary in g.heroes:
		if h.fac == me:
			_hero_band(list, h)
	for p: int in g.owned_capitals(me):
		var posted := _posted(p)
		if not posted.is_empty() or g.units_in(p).any(func(u: Dictionary) -> bool: return u.fac == me):
			_box(list, tr("Garnison, à %s") % g.provinces[p].name, tr("Défend la capitale. Un héros sur place peut la prendre."), posted, "garnison", _to_garrison.bind(p), _garrison_no.bind(p))
	var loose := _loose()
	for p: int in loose:
		var stuck: bool = loose[p].any(func(u: Dictionary) -> bool: return u.get("stuck", false))
		_box(list, tr("Sans héros, à %s") % g.provinces[p].name, tr("Immobilisée : un de vos héros doit venir la chercher.") if stuck else tr("Défend sur place en attendant un héros."), loose[p], "", _to_loose.bind(p), _loose_no.bind(p))
	var foot_row := row(v, UITheme.SP_4)
	foot_row.add_child(back())
	foot_row.add_child(CommandTile.make("target", tr("Voir"), func() -> void:
		main.windows.close()
		main.go_capital(), tr("Affiche votre capitale sur la carte.")))
	foot_row.add_child(rule_tile("Héros"))


## Your companies in garrison in capital p.
func _posted(p: int) -> Array:
	return main.game.units_in(p).filter(func(u: Dictionary) -> bool: return u.fac == main.acting_house and u.get("garrison", false))


## Your companies without a hero nor a garrison: province -> companies.
func _loose() -> Dictionary:
	var g := main.game
	var by := {}
	for u: Dictionary in g.units:
		if g.ctrl(u.fac) == main.acting_house and not u.has("hero") and not u.get("garrison", false):
			by.get_or_add(u.prov, []).append(u)
	return by


static func _bonus(h: Dictionary) -> String:
	return Lang.t("+3 en bataille") if h.type == "str" else Lang.t("+2 en bataille")


## Marks the card of a company that cannot march or is about to break.
static func _warn(c: UnitCard, u: Dictionary) -> bool:
	if not u.get("stuck", false) and c.cohesion > 1:
		return false
	c.state_icon = "warn"
	c.state_red = true
	return true


# --- Bands -----------------------------------------------------------------------------------

func _hero_band(parent: Node, h: Dictionary) -> void:
	var g := main.game
	var led: Array = g.attached_to(h.id)
	var room: int = g.hero_cmd(h)
	var band := DyedBand.make(main.acting_house)
	band.set_meta("hero", h.id)
	parent.add_child(band)
	var r := row(band, UITheme.SP_5)
	r.add_child(Mark.figure(Look.hero_tex(h), 110.0 if compact() else 170.0, tr("%s\nClic : voir sur la carte.") % h.name).linked(_show_hero.bind(h)))
	var who := column(r, UITheme.SP_1)
	who.custom_minimum_size.x = 210.0 if compact() else 280.0
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	line(who, h.name, "HeadingLabel", UITheme.IVORY)
	text(who, tr("%s, à %s. %s.") % [tr(GameData.HERO_TYPES[h.type].n), g.provinces[h.prov].name, _bonus(h)], "SmallLabel", UITheme.IVORY)
	who.add_child(Mark.hearts(h.pv, g.max_pv(h)))
	line(who, "Commande %s sur %d" % [Game.nb(led.size(), "compagnie"), room], "StrongLabel", UITheme.IVORY)
	var cards := flow(r, UITheme.SP_2)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for u: Dictionary in led:
		cards.add_child(_card(u))
	for i in maxi(0, room - led.size()):
		_slot(cards, "place\nlibre", tr("Place libre\n%s peut commander une compagnie de plus présente à %s.") % [h.name, g.provinces[h.prov].name])
	var bag := column(r, UITheme.SP_4)
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line(bag, tr("Objets"), "SmallLabel", UITheme.IVORY)
	var things := row(bag, UITheme.SP_5)
	var items: Array = h.get("items", [])
	for i in GameData.ITEM_MAX:
		if i < items.size():
			things.add_child(_thing(h, items[i]))
		else:
			things.add_child(ItemRing.new())
	_takes(band, _to_hero.bind(h.id), _hero_no.bind(h))


func _show_hero(h: Dictionary) -> void:
	main.windows.close()
	main.show_hero(h.id)


## An object carried: a diamond; the potion is drunk, the rest is handed over.
func _thing(h: Dictionary, it: String) -> CommandTile:
	var g := main.game
	var spec: Dictionary = GameData.ITEMS[it]
	if it == "potion":
		return CommandTile.token(Icons.ITEMS[it], spec.n.replace(" de ", "\nde "), func() -> void:
			main.act("use_potion", [h.id])
			main.refresh(), spec.d + "\nClic : boire.", g.potion_reason(main.acting_house, h.id))
	var gifts := main.order_list.give(h).filter(func(o: Order) -> bool: return o.name.begins_with(spec.n))
	var why := tr("Aucun autre de vos héros n'est dans la même province.") if gifts.is_empty() else (gifts[0] as Order).reason
	return CommandTile.token(Icons.ITEMS[it], spec.n.replace(" d", "\nd"), func() -> void:
		var rows: Array[Order] = []
		rows.assign(gifts)
		main.ask.choose("Donner : %s" % spec.n, spec.d, rows), spec.d + tr("\nClic : donner à un autre de vos héros sur place."), why)


func _box(parent: Node, name: String, under: String, list: Array, free: String, drop: Callable, no: Callable) -> void:
	var band := PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.BG, 0.6), 0, Vector4(18, 14, 18, 14), Color(UITheme.GOLD, 0.45), 2)
	band.add_theme_stylebox_override("panel", sb)
	parent.add_child(band)
	var r := row(band, UITheme.SP_5)
	var who := column(r, UITheme.SP_1)
	who.custom_minimum_size.x = (110.0 + 210.0 if compact() else 170.0 + 280.0) + UITheme.SP_5
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	line(who, name, "HeadingLabel")
	text(who, under, "MutedLabel")
	var cards := flow(r, UITheme.SP_2)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for u: Dictionary in list:
		cards.add_child(_card(u))
	if free != "":
		_slot(cards, tr("déposez\nici"), tr("Garnison\nDéposez ici une compagnie de cette capitale."))
	_takes(band, drop, no)


func _slot(parent: Node, words: String, tip: String) -> void:
	parent.add_child(DropSlot.make(words, UnitCard.FULL * _zoom(), tip))


func _zoom() -> float:
	return 0.62 if compact() else 0.82


func _card(u: Dictionary) -> UnitCard:
	var g := main.game
	var id: int = u.id
	var c := UnitCard.of(g, u, _zoom())
	if not _warn(c, u) and u.get("garrison", false):
		c.state_icon = "garrison"
	c.say(tr(GameData.UNITS[u.type].n), tr("Attaque %d, Défense %d, Cohésion %d sur %d. À %s.\nGlissez-la vers un héros de la même province, ou cliquez pour choisir.") % [c.attack, c.defence, c.cohesion, UnitCard.PIPS, g.provinces[u.prov].name])
	c.pressed.connect(_ask_place.bind(id))
	_lift(c, id, _zoom())
	return c


## Card c can be dragged: company uid follows the pointer.
func _lift(c: UnitCard, uid: int, k: float) -> void:
	var grab := func(_at: Vector2) -> Variant:
		if not main.my_turn():
			main.snack(tr("Ce n'est pas votre tour."), "warn")
			return null
		var ghost := UnitCard.of(main.game, main.game.unit(uid), k)
		ghost.rotation = 0.08
		ghost.position = -UnitCard.FULL * k / 2.0
		var holder := Control.new()
		holder.add_child(ghost)
		c.set_drag_preview(holder)
		return {"company": uid}
	c.set_meta("grab", grab)
	c.set_meta("company", uid)
	c.set_drag_forwarding(grab, Callable(), Callable())


# --- Moving a company ------------------------------------------------------------------------

## The whole row takes a dropped card, whatever it holds; to(company) -> Order, and
## is greyed with no(company) when it can't take the card dragged.
func _takes(line_of: Control, to: Callable, no: Callable) -> void:
	_accept(line_of, to)
	for c: Control in line_of.find_children("*", "Control", true, false):
		if c is DropSlot or c.mouse_filter == Control.MOUSE_FILTER_STOP:
			_accept(c, to)
	DropMark.over(line_of, no)


func _accept(c: Control, to: Callable) -> void:
	c.set_drag_forwarding(c.get_meta("grab", Callable()), func(_at: Vector2, data: Variant) -> bool:
		var ok: bool = data is Dictionary and data.has("company") and to.call(data.company).allowed()
		if c is DropSlot:
			(c as DropSlot).light(ok)
		return ok,
		func(_at: Vector2, data: Variant) -> void: to.call(data.company).play.call())


## Why hero h can't take company uid, in a few words for a row greyed during a drag.
func _hero_no(uid: int, h: Dictionary) -> String:
	var o := _to_hero(uid, h.id)
	if not o.allowed() and main.game.unit(uid).prov == h.prov and main.game.unit(uid).get("hero", NONE) != h.id and main.game.attached_to(h.id).size() >= main.game.hero_cmd(h):
		return tr("Complet")
	return _no(uid, h.prov, main.game.unit(uid).get("hero", NONE) == h.id, o)


func _garrison_no(uid: int, p: int) -> String:
	var u := main.game.unit(uid)
	return tr("Vos compagnies seulement") if u.fac != main.acting_house else _no(uid, p, u.get("garrison", false) and u.prov == p, _to_garrison(uid, p))


func _loose_no(uid: int, p: int) -> String:
	var u := main.game.unit(uid)
	return _no(uid, p, not u.has("hero") and not u.get("garrison", false) and u.prov == p, _to_loose(uid, p))


func _no(uid: int, p: int, here: bool, o: Order) -> String:
	var u := main.game.unit(uid)
	return tr("Déjà ici") if here else "" if o.allowed() else tr("Autre province") if u.prov != p else tr("Immobilisée") if u.get("stuck", false) else o.reason


func _to_hero(uid: int, hid: int) -> Order:
	var h := main.game.hero(hid)
	return _place("helm", "Sous %s" % h.name, "assign_company", [uid, hid], main.game.assign_reason(main.acting_house, uid, hid))


func _to_garrison(uid: int, p: int) -> Order:
	var u := main.game.unit(uid)
	var why := main.game.garrison_reason(main.acting_house, uid) if u.get("prov", -1) == p else tr("La compagnie doit se trouver à %s.") % main.game.provinces[p].name
	return _place("garrison", tr("En garnison à %s%s") % [main.game.provinces[p].name, "" if main.game.garrison_free(main.acting_house, p) else " (1 Action)"], "garrison", [uid], why)


## Left on the spot without a hero; in one of your capitals the garrison is for that.
func _to_loose(uid: int, p: int) -> Order:
	var g := main.game
	var why := g.detach_reason(main.acting_house, uid)
	if why == "" and g.unit(uid).prov != p:
		why = tr("La compagnie doit se trouver à %s.") % g.provinces[p].name
	elif why == "" and g.provinces[p].capital and g.provinces[p].owner == main.acting_house and g.unit(uid).fac == main.acting_house:
		why = tr("Posez-la en garnison")
	return _place("close", tr("Sans héros"), "detach_company", [uid], why)


func _place(icon: String, name: String, method: String, args: Array, why: String) -> Order:
	return Order.make(icon, name, "", func() -> void:
		main.act(method, args)
		main.sfx.play("select")
		main.refresh(), why)


func _ask_place(uid: int) -> void:
	if not main.my_turn():
		main.snack(tr("Ce n'est pas votre tour."), "warn")
		return
	var u := main.game.unit(uid)
	var rows := _places(uid)
	if not rows.is_empty():
		main.ask.choose(tr(GameData.UNITS[u.type].n), tr("À %s. Où l'affecter ?") % main.game.provinces[u.prov].name, rows)


## Where company uid can be put.
func _places(uid: int) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var u := g.unit(uid)
	var rows: Array[Order] = []
	for h: Dictionary in g.heroes:
		if h.fac == me and u.get("hero", NONE) != h.id:
			rows.append(_to_hero(uid, h.id))
	if g.provinces[u.prov].capital and g.provinces[u.prov].owner == me and u.fac == me:
		if not u.get("garrison", false):
			rows.append(_to_garrison(uid, u.prov))
	elif u.has("hero"):
		rows.append(_to_loose(uid, u.prov))
	return rows


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


## The groups at the left; the one touched at the right with its cards, and where the card
## touched can go.
func _fill_phone() -> void:
	var g := main.game
	var me := main.acting_house
	var v := phone_page(tr("Armées"))
	var groups: Array[Dictionary] = []
	for h: Dictionary in g.heroes:
		if h.fac == me:
			groups.append({"key": "h%d" % h.id, "name": HeroFigure.short_name(g, h), "list": g.attached_to(h.id), "room": g.hero_cmd(h), "hero": h, "to": _to_hero.bind(h.id), "no": _hero_no.bind(h), "say": tr("À %s, %s") % [g.provinces[h.prov].name, _bonus(h)]})
	for p: int in g.owned_capitals(me):
		var posted := _posted(p)
		if not posted.is_empty() or g.units_in(p).any(func(u: Dictionary) -> bool: return u.fac == me):
			groups.append({"key": "g%d" % p, "name": tr("Garnison"), "list": posted, "prov": p, "to": _to_garrison.bind(p), "no": _garrison_no.bind(p), "icon": "garrison", "say": tr("À %s. Défend la capitale.") % g.provinces[p].name})
	var loose := _loose()
	for p: int in loose:
		groups.append({"key": "l%d" % p, "name": tr("Sans héros"), "list": loose[p], "prov": p, "to": _to_loose.bind(p), "no": _loose_no.bind(p), "icon": "hourglass", "say": tr("À %s. Attend un héros pour partir.") % g.provinces[p].name})
	if groups.is_empty():
		text(v, tr("Vous n'avez plus ni héros ni compagnie."), "MutedLabel")
		return
	var at := groups.find_custom(func(e: Dictionary) -> bool: return e.key == _who)
	if at < 0:   # at first the hero chosen on the map
		at = maxi(0, groups.find_custom(func(e: Dictionary) -> bool: return main.sel_kind == "hero" and e.key == "h%d" % main.sel_hero))
	var r := row(v, UITheme.SP_5)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var high := root.get_viewport_rect().size.y - HEAD - LOW - 24.0
	var two := high / groups.size() < 46.0   # too many for one line of rows
	var list := GridContainer.new()
	list.columns = 2 if two else 1
	list.add_theme_constant_override("h_separation", 8)
	list.add_theme_constant_override("v_separation", 8)
	r.add_child(list)
	for e in groups:
		var n: int = e.list.size()
		var t := PickRow.make(e.name, "%d/%d" % [n, e.room] if e.has("room") else str(n), e == groups[at], func() -> void:
			_who = e.key
			_uid = -1
			main.sfx.play("select")
			main.windows.refresh())
		t.custom_minimum_size.x = 175.0 if two else 270.0
		t.tall = clampf(high / ceili(float(groups.size()) / list.columns) - 8.0, 38.0, 46.0 if two else 62.0)
		t.icon = e.get("icon", "")
		t.under = "" if two or t.tall < 58.0 else str(e.say).get_slice(",", 0).get_slice(".", 0)
		if t.under == "" and not e.has("hero"):   # no room for two lines: the icon says what, the words where
			t.words = g.provinces[e.prov].name
		if e.has("hero"):
			t.picture = Look.hero_tex(e.hero)
			t.set_meta("hero", e.hero.id)
		list.add_child(t)
		_takes(t, e.to, e.no)
	var left := root.size.x - clear_x() - EDGE - 358.0 - UITheme.SP_5 - 36.0 if two else INF   # beside two columns of rows
	_phone_group(r, groups[at], left)
	phone_tile("target", tr("Voir sur la carte"), func() -> void:
		var e: Dictionary = groups[at]
		if e.has("hero"):
			_show_hero(e.hero)
		else:
			show_place(e.prov), tr("Montre ce groupe sur la carte."))
	phone_rule("Héros")


## `left`: width inside the panel, when it is short.
func _phone_group(parent: Node, e: Dictionary, left: float) -> void:
	var g := main.game
	var col := panel(parent, 18.0)
	(col.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(col.get_parent() as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var near: Array = _near(e.hero) if _uid < 0 and main.my_turn() and e.has("hero") else []
	var head := row(col, UITheme.SP_3)
	line(head, e.name, "HeadingLabel")
	if e.has("hero"):
		head.add_child(Mark.hearts(e.hero.pv, g.max_pv(e.hero), 20.0))
	line(head, e.say, "MutedLabel")
	if not e.list.any(func(u: Dictionary) -> bool: return u.id == _uid):
		_uid = -1
	var stack := left < INF and _uid < 0 and near.is_empty()   # what goes beside the cards goes under them
	var body: BoxContainer = column(col, UITheme.SP_2) if stack else row(col, UITheme.SP_5)
	var cards := row(body, UITheme.SP_3)
	var room: int = e.get("room", 0)
	var stacks: Array = CompanyHand.alike(g, e.list, {_uid: true}) if e.list.size() > CompanyHand.MANY else e.list.map(func(u: Dictionary) -> Array: return [u])
	var n := maxi(stacks.size(), room)
	var wide := root.get_viewport_rect().size.x
	var k := clampf((maxf(420.0, wide * 0.42) / maxf(n, 1.0) - 12.0) / UnitCard.FULL.x, 0.45, 0.9 if phone() else 1.4)
	if not near.is_empty():   # both on one line
		k = clampf(((wide - 400.0) / (n + near.size()) - 12.0) / UnitCard.FULL.x, 0.4, 0.8 if phone() else 1.3)
	if left < INF:
		k = clampf(minf(k, ((left - (0.0 if stack else UITheme.SP_5 if not near.is_empty() else 214.0)) / (n + near.size()) - 12.0) / UnitCard.FULL.x), 0.4, 0.6)
	for same: Array in stacks:
		var u: Dictionary = same[0]
		var id: int = u.id
		var c := UnitCard.of(g, u, k)
		c.times = same.size()
		c.chosen = id == _uid
		_warn(c, u)
		c.pressed.connect(func() -> void:
			_uid = -1 if _uid == id else id
			main.sfx.play("select")
			main.windows.refresh())
		_lift(c, id, k)
		cards.add_child(c)
	for i in maxi(0, room - e.list.size()):
		var slot := CardSlot.make(k, main.snack.bind(tr("Choisissez une compagnie de la garnison ou d'un autre héros de la même province, puis ce héros."), "info"))
		cards.add_child(slot)
	var side := column(body, UITheme.SP_2)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	if e.has("hero") and _uid < 0:   # items beside the cards, or at the top when others stand there
		var bag: Container = row(side, UITheme.SP_2) if stack else side
		if not near.is_empty():
			spring(head)
			bag = head
		for it: String in e.hero.get("items", []):
			var b := _phone_thing(e.hero, it)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.custom_minimum_size.y = UITheme.HIT
			bag.add_child(b)
	if not near.is_empty():
		_phone_near(side, near, e.hero, k)
		return
	if _uid < 0 or not main.my_turn():
		text(side, (tr("Touchez une compagnie, ou glissez-la vers un groupe à gauche.") if not e.list.is_empty() else tr("Aucune compagnie. Touchez-en une dans un autre groupe, puis envoyez-la ici.")) if main.my_turn() else tr("Ce n'est pas votre tour."), "MutedLabel")
		return
	for o in _places(_uid):
		var b := PickRow.make(o.name, "", false, func() -> void:
			_uid = -1
			o.play.call())
		b.icon = o.icon
		b.under = o.reason
		b.tall = 70.0 if o.reason != "" else 50.0
		b.refuse(o.reason)
		side.add_child(b)


## Companies on the spot that the hero can take, those alike together.
func _near(h: Dictionary) -> Array:
	var g := main.game
	return CompanyHand.alike(g, g.units_in(h.prov).filter(func(u: Dictionary) -> bool: return not u.has("hero") and _to_hero(u.id, h.id).allowed()), {})


## One touch and the company follows the hero.
func _phone_near(col: VBoxContainer, stacks: Array, h: Dictionary, k: float) -> void:
	var r := row(col, UITheme.SP_3)
	if stacks.any(func(same: Array) -> bool: return same.size() > 1):   # the count hangs below the card
		column(col).custom_minimum_size.y = 6.0
	line(col, tr("Sur place : touchez pour prendre"), "StrongLabel")
	for same: Array in stacks:
		var c := UnitCard.of(main.game, same[0], k)
		c.times = same.size()
		c.pressed.connect(func() -> void: _to_hero(same[0].id, h.id).play.call())
		_lift(c, same[0].id, k)
		r.add_child(c)


func _phone_thing(h: Dictionary, it: String) -> Button:
	var from := _thing(h, it)   # its order and its reason, as on a computer
	var why := from.reason
	var b := Widgets.btn(tr(GameData.ITEMS[it].n), func() -> void: from.pressed.emit(), why, from.tooltip_text, "ChipButton")
	Icons.put(b, Icons.ITEMS[it], 20)
	b.tree_exiting.connect(from.queue_free)
	return b


## Empty place for an object.
class ItemRing extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(76, 76 + 24)
		tooltip_text = tr("Emplacement libre\nLes quêtes rapportent des objets.")
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var c := Vector2(38, 38)
		for i in 4:
			draw_dashed_line(c + Vector2.UP.rotated(i * PI / 2.0) * 36.0, c + Vector2.UP.rotated((i + 1) * PI / 2.0) * 36.0, Color(UITheme.IVORY, 0.7), 2.0, 7.0, true, true)
		Paint.text(self, Vector2(0, 76), "vide", UITheme.sans, UITheme.FS_SMALL, UITheme.IVORY, 76.0, HORIZONTAL_ALIGNMENT_CENTER)
