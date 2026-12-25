class_name PlaceSheet
extends Vellum
## Letter at the top left: the place chosen (who holds it, what it brings, what threatens
## it), another house's hero (hearts, command, objects), or what the others did during their turn.

const WIDE := 330.0
const PHONE := 420.0       # phone: its width, and the room inside
const INNER := PHONE - 36.0

var main: Main
var recap := false         # shows what the others did
var deck: HBoxContainer     # phone: where the company cards lie (CompanyHand), null when none do
var foe_side := false       # phone: shows who stands against you there
var _key := ""
var _made := 0             # what the sheet was last filled from (_inputs)


func _init(m: Main) -> void:
	main = m
	torn = true
	theme = UITheme.vellum()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxEmpty.new()
	for s: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(s, 18.0)
	add_theme_stylebox_override("panel", sb)
	col = GameScreen.column(self, 6)
	if main.hud.phone:
		Swipe.over(self, [Vector2.LEFT, Vector2.DOWN], func(_way: Vector2) -> void:
			if recap:
				recap = false
				main.refresh()
			else:
				main.hud.open_sheet(false))


func _wide() -> float:
	return PHONE if main.hud.phone else 270.0 if main.hud.small else WIDE


func fill() -> void:
	custom_minimum_size.x = _wide()
	var g := main.game
	recap = recap and main.my_turn() and not main.recap.entries.is_empty()
	var key := "recap" if recap else "%s%d/%d" % [main.sel_kind, main.sel_prov, main.sel_hero]
	var made := _inputs(key)
	if made == _made and deck == null:   # nothing it shows has changed (cards laid in it are dealt again: refilled)
		return
	_made = made
	main.clear_children(col)
	visible = true
	deck = null
	if main.hud.phone:
		if key != _key:
			foe_side = false
		_fill_phone()
	elif recap and Platform.mobile():   # a tablet: short too, nothing to scroll
		_phone_recap()
	elif recap:
		_fill_recap()
	elif main.hud.stage.shows():
		visible = false
	elif main.sel_kind == "hero" and not g.hero(main.sel_hero).is_empty():
		_fill_hero(g.hero(main.sel_hero))
	elif main.sel_prov >= 0:
		_fill_place(g.provinces[main.sel_prov])
	else:
		visible = false
	if key != _key:
		_key = key
		main.fx.fade_in(self, UITheme.T_SHEET)


## Everything the sheet is made from, in one number.
func _inputs(key: String) -> int:
	var g := main.game
	var h := main.hud
	return hash([key, g.provinces, g.units, g.heroes, g.players, g.quests, g.allies, g.alive, g.fallen, g.truces, g.sym,
		g.turn, g.cur, g.over, g.active_hero, g.hap, g.move_order, g.ether_prov, g.log_seq,
		main.sel_units, main.acting_house, main.my_turn(), main.learning, main.mode, main.mode_hero, g.players.keys().map(main.seat_who),
		main.settings.first_steps, main.recap.entries.size(), main.recap.since == null,
		h.phone, h.small, h.stage.shows(), h.sheet_open, h.away(), h.hand.recruiting, foe_side, _wide()])


## An icon and a sentence; red when it warns.
func _say(icon: String, t: String, red := false, tip := "") -> Label:
	var h := GameScreen.row(col, UITheme.SP_2)
	var ink: Color = UITheme.INK_DANGER if red else UITheme.INK
	h.add_child(Mark.sign(icon, 20.0, "", ink))
	var l := GameScreen.text(h, t, "StrongLabel" if red else "BodyLabel", ink)
	l.add_theme_font_size_override("font_size", UITheme.FS_NOTE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(l, _wide() - 72.0)
	if tip != "":
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_STOP
	return l


# --- A place ----------------------------------------------------------------------------------

func _fill_place(p: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var head := GameScreen.row(col)
	head.add_child(Mark.of_house(p.owner, 38.0, g.fname(p.owner)))
	var who := GameScreen.column(head, 0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(GameScreen.text(who, p.name, "HeadingLabel"), _wide() - 90.0)
	var what := "capitale" if p.capital else "province"
	GameScreen.widen(GameScreen.text(who, "Votre %s" % what if p.owner == me else ("%s de %s" % [what.capitalize(), g.the(p.owner)]).replace("de les ", "des "), "MutedLabel"), _wide() - 90.0)
	GameScreen.rule(col)
	var hostile := not g.hostile_in(p.id, p.owner).is_empty()
	_say("coin", "Disputée : aucun revenu tant que deux camps ennemis s'y trouvent." if hostile else "+%d par tour" % p.inc, false, "%s\nRégion : %s." % [p.name, g.regions[p.region].name])
	if p.owner == me:
		_own_lines(p)
	else:
		_other_lines(p)
	for q: Dictionary in g.quests:
		if q.kind == "prov" and not q.closed and q.prov == p.id and g.quest_seen(q, me):
			_say("quest", "Quête%s, pour %s." % [" « %s »" % q.title if q.get("title", "") != "" else "", g.quest_who(q.req)], false, "Quête\nCoûte 2 actions de héros. La première maison gagne 3 Prestige, la deuxième 2.")
	if g.ether_prov == p.id and g.ether_open(me):
		_say("ether", "Émanation d'Éther : un héros sur place peut y puiser.", false, "Éther\nUne seule fois par maison : 3 Richesses, ou 2 paliers auprès d'une maison neutre.")
	var away: Array = main.sel_units.keys().filter(func(id: int) -> bool: return not main.sel_here().has(id))
	if not away.is_empty():
		var b := Widgets.btn("Désélectionner %s" % Game.nb(away.size(), "compagnie"), func() -> void:
			for id: int in away:
				main.sel_units.erase(id)
			main.refresh(), "", "Autres compagnies sélectionnées\nElles marcheraient avec celles d'ici.", "ChipButton")
		col.add_child(b)
	if not main.recap.entries.is_empty() and main.my_turn() and not main.hud.phone:
		var b := Widgets.btn("Pendant leur tour", show_recap, "", "Pendant leur tour\nCe que les autres maisons ont fait depuis votre dernier tour.", "ChipButton")
		b.icon = Icons.tex("hourglass", 20, Color.WHITE)
		col.add_child(b)


func _own_lines(p: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var kept: Array = g.units_in(p.id).filter(func(u: Dictionary) -> bool: return u.fac == me and u.get("garrison", false))
	if not kept.is_empty():
		_say("garrison", "En garnison : %s" % ", ".join(kept.map(func(u: Dictionary) -> String: return GameData.UNITS[u.type].s)))
	var coming: Array = g.players[me].pending.filter(func(d: Dictionary) -> bool: return d.cap == p.id)
	if not coming.is_empty():
		_say("hourglass", "Au tour %d : %s" % [g.turn + 1, ", ".join(coming.map(func(d: Dictionary) -> String: return GameData.UNITS[d.type].s))], false, "En route\nRecrutée ce tour, arrive au début du prochain.")
	var near := threats(p)
	if not near.is_empty():
		_say("warn", "À portée : " + " ; ".join(near.slice(0, 2)), true, "Menace\n" + "\n".join(near))
	if g.turn <= 1 and not main.hud.phone and main.settings.first_steps and not main.learning and main.my_turn():
		_first_steps()


## Rival companies next to your province p, « house, place ».
func threats(p: Dictionary) -> Array[String]:
	var g := main.game
	var me := main.acting_house
	var near: Array[String] = []
	if p.owner != me:
		return near
	for n: int in p.adj:
		for u: Dictionary in g.hostile_in(n, me):
			var who := g.ctrl(u.fac)
			var s := "%s, à %s" % [g.fname(who), g.provinces[n].name]
			if g.players.has(who) and not g.at_truce(me, who) and not near.has(s):
				near.append(s)
	return near


func _other_lines(p: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var f: String = p.owner
	if g.players.has(f):
		var who: Array = main.seat_who(f)
		_say(who[1], who[0])
		if not g.humans.get(f, false):
			_say("chat", "Sympathie envers vous : %+d" % g.sympathy(f, me), false, "Sympathie\nCe que cette maison pense de vous, de −5 à +5. Les attaques la font baisser, les échanges et les trêves respectées la font monter. À −3 ou moins, elle refuse toute proposition.")
		var pact := g.truce_with(me, f)
		if not pact.is_empty():
			_say("treaty", "%s jusqu'au tour %d" % ["Trêve" if pact.kind == "truce" else "Alliance", pact.until])
	elif g.players[me].inf.has(f):
		var ally: String = g.allies.get(f, "")
		_say("influence", "Votre Influence : palier %d sur 10" % g.players[me].inf[f], false, "Influence\nPalier 3 : une compagnie offerte. Palier 5 : alliance. Palier 10 : ses provinces sont à vous.")
		if ally != "":
			_say("banner", "Alliée de %s" % g.the(ally))


func _first_steps() -> void:
	GameScreen.rule(col)
	_say("recruit", "« Recruter » : une compagnie arrive ici au prochain tour.")
	_say("heroes", "Cliquez sur un héros pour voir ses ordres et ses compagnies.")
	col.add_child(Widgets.btn("Compris", func() -> void:
		main.prefs.set_value("first_steps", false)
		main.refresh(), "", "Compris\nMasque ces conseils.", "ChipButton"))


# --- A hero ------------------------------------------------------------------------------------

func _fill_hero(h: Dictionary) -> void:
	var g := main.game
	var head := GameScreen.row(col, UITheme.SP_2)
	var px := 60.0 if main.hud.small else 92.0
	head.add_child(Mark.figure(Look.hero_tex(h), px, GameData.HERO_TYPES[h.type].n))
	var v := GameScreen.column(head, 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := GameScreen.text(v, h.name, "NameLabel" if main.hud.small else "HeadingLabel")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(nm, _wide() - px - 98.0)
	GameScreen.text(v, "%s, à %s" % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name], "MutedLabel")
	v.add_child(Mark.hearts(h.pv, g.max_pv(h), 20.0))
	_say("helm", "Combativité %d" % g.comb(h), false, main.hints.tip("comb"))
	_say("flag_down", "Commande %s sur %d" % [Game.nb(g.attached_to(h.id).size(), "compagnie"), g.hero_cmd(h)], false, "Commandement\n%s" % GameData.HERO_TYPES[h.type].tal)
	_items(h)


func _items(h: Dictionary) -> void:
	for it: String in h.get("items", []):
		_say(Icons.ITEMS[it], GameData.ITEMS[it].n, false, "%s\n%s" % [GameData.ITEMS[it].n, GameData.ITEMS[it].d])


## What the hero's next action costs: [short line, whole sentence].
func hero_cost(hid: int) -> Array[String]:
	var g := main.game
	var other := ""
	if g.active_hero >= 0 and g.active_hero != hid and g.hap > 0:
		other = " Cela termine l'activation de %s." % g.hero(g.active_hero).name
	match g.hero_cost(main.acting_house, hid):
		"action":
			return ["Activé : il lui reste %s" % Game.nb(g.hap, "action"), "Une activation donne 2 actions, à jouer à la suite. Une Action d'Autorité y met fin."]
		"free":
			return ["Activation gratuite", "Son premier ordre l'active : il aura 2 actions.%s" % other]
	var why := g.activate_reason(main.acting_house, hid)
	if why != "":
		return [why, "Une activation gratuite par tour, puis une seconde contre 1 Action."]
	return ["L'activer coûte 1 Action", "L'activation gratuite du tour est utilisée. Son premier ordre l'active : il aura 2 actions.%s" % other]


# --- During the others' turn --------------------------------------------------------------------

func show_recap() -> void:
	recap = true
	main.refresh()


func _fill_recap() -> void:
	var head := GameScreen.row(col)
	head.add_child(Mark.sign("hourglass", 24.0))
	GameScreen.line(head, "Pendant leur tour", "HeadingLabel")
	var short := ShortList.make(0.4, 4)
	col.add_child(short)
	var list := short.col
	for e: Dictionary in main.recap.houses():
		var r := GameScreen.row(list, UITheme.SP_2)
		if e.house != "":
			r.add_child(Mark.of_house(e.house, 26.0))
		GameScreen.line(r, main.game.fname(e.house) if e.house != "" else "Événements", "NameLabel").tooltip_text = e.counts
		for l: Array in e.lines:
			var entry: Dictionary = l[0]
			_told(list, entry, str(entry.m) + (" (%d fois)" % l[1] if l[1] > 1 else ""), Vector2(_wide() - 48.0, 0))
	short.fit()
	var foot := GameScreen.row(col, UITheme.SP_3, BoxContainer.ALIGNMENT_END)
	foot.add_child(CommandTile.make("check", "Fermer", func() -> void:
		recap = false
		main.refresh(), "Ferme ce résumé. Rouvrez-le depuis la fiche d'une province.").sized(46.0))


## One fact of the recap, red when it is about you; a click shows the place.
func _told(parent: Node, l: Dictionary, words: String, room: Vector2) -> void:
	var b := Widgets.btn(words, go.bind(int(l.p)), "", "%s\nClic : voir le lieu" % l.m, "RowButton")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = room.x
	if room.y > 0.0:
		b.custom_minimum_size.y = room.y
	b.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	if main.recap.about_me(l):
		b.add_theme_color_override("font_color", UITheme.INK_DANGER)
	parent.add_child(b)


# --- Phone: one sheet at a time, opened from the line at the bottom ------------------------------

func _fill_phone() -> void:
	var g := main.game
	if recap:
		_phone_recap()
	elif not main.hud.sheet_open or main.hud.away() or main.mode != "" or main.hud.hand.recruiting:
		visible = false
	elif foe_side and not _others(main.sel_prov).is_empty():
		_phone_foes()
	elif main.sel_kind == "hero" and not g.hero(main.sel_hero).is_empty():
		_phone_hero(g.hero(main.sel_hero))
	elif main.sel_prov >= 0:
		var p: Dictionary = g.provinces[main.sel_prov]
		_fill_place(p)
		if not main.hud.hand.own().is_empty():
			_deck("Vos compagnies : touchez pour choisir")
		_foe_link(p.id)
	else:
		visible = false


func _deck(words: String) -> void:
	if words != "":
		GameScreen.line(col, words, "MutedLabel")
	deck = GameScreen.row(col, UITheme.SP_2)


## Companies in province p that are not yours, by house.
func _others(p: int) -> Dictionary:
	var by := {}
	for u: Dictionary in main.game.units_in(p) if p >= 0 else []:
		if main.game.ctrl(u.fac) != main.acting_house:
			by.get_or_add(u.fac, []).append(u)
	return by


func _foe_link(p: int) -> void:
	var by := _others(p)
	if by.is_empty():
		return
	var n := 0
	for f: String in by:
		n += by[f].size()
	var b := Widgets.btn("En face : %s, %s" % [", ".join(by.keys().map(main.game.fname)), Game.nb(n, "compagnie")], func() -> void:
		foe_side = true
		main.refresh(), "", "En face\nLeurs compagnies et vos chances.", "ChipButton")
	b.icon = Icons.tex("shield", 20, Color.WHITE)
	col.add_child(b)


func _phone_foes() -> void:
	var g := main.game
	var p: int = main.sel_prov
	var by := _others(p)
	var targets := g.battle_targets(main.acting_house, p)
	for f: String in by:
		var head := GameScreen.row(col, UITheme.SP_2)
		head.add_child(Mark.of_house(f, 32.0, g.fname(f)))
		GameScreen.line(head, "%s, %s" % [g.fname(f), Game.nb(by[f].size(), "compagnie")] if by.size() > 1 else "%s à %s" % [g.fname(f), g.provinces[p].name], "NameLabel")
		var units: Array = by[f] if by.size() == 1 else []   # several camps: their numbers and your chances only
		var line := GameScreen.row(col, UITheme.SP_2)
		line.visible = not units.is_empty()
		var k := 0.6
		var wide := UnitCard.FULL.x * k
		if units.size() > 1:
			line.add_theme_constant_override("separation", int(minf(8.0, (INNER - wide) / (units.size() - 1) - wide)))
		for u: Dictionary in units:
			var c := UnitCard.of(g, u, k)
			c.mirrored = true
			c.focus_mode = Control.FOCUS_NONE
			line.add_child(c)
		if targets.has(f):
			var od := g.battle_odds(main.acting_house, p, main.sel_here(), f, main.sel_hero if main.sel_kind == "hero" else -1)
			var bar := OddsBar.new()
			bar.show_odds(od)
			bar.tooltip_text = "Vos chances\n" + main.explain.battle(od)
			col.add_child(bar)
	for h: Dictionary in g.heroes_in(p):
		if h.fac != main.acting_house:
			_say("helm", "%s, Combativité %d" % [h.name, g.comb(h)])
	if main.sel_kind == "hero" or not main.hud.hand.own().is_empty():
		var b := Widgets.btn("Votre côté", func() -> void:
			foe_side = false
			main.refresh(), "", "Votre côté\nVos compagnies présentes ici.", "ChipButton")
		b.icon = Icons.tex("prev", 20, Color.WHITE)
		col.add_child(b)


func _phone_hero(h: Dictionary) -> void:
	var g := main.game
	var mine: bool = h.fac == main.acting_house
	var head := GameScreen.row(col, UITheme.SP_3)
	GameScreen.line(head, HeroFigure.short_name(g, h) if mine else h.name, "HeadingLabel")
	if mine and main.my_turn():
		var pen := Button.new()
		pen.theme_type_variation = "BareButton"
		pen.icon = Icons.tex("feather", 18, Color.WHITE)
		pen.custom_minimum_size = Vector2(UITheme.HIT, 32)
		pen.tooltip_text = "Renommer\nChange le nom de ce héros."
		pen.pressed.connect(_rename.bind(h))
		head.add_child(pen)
	GameScreen.spring(head)
	head.add_child(Mark.hearts(h.pv, g.max_pv(h), 20.0))
	GameScreen.line(col, "%s, à %s" % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name], "MutedLabel")
	if mine:
		_deck("")
	_say("helm", "Combativité %d. Commande %s sur %d." % [g.comb(h), Game.nb(g.attached_to(h.id).size(), "compagnie"), g.hero_cmd(h)], false, main.hints.tip("comb"))
	if mine and main.my_turn():
		var cost := hero_cost(h.id)
		_say("hourglass", cost[0], false, cost[0] + "\n" + cost[1])
	_items(h)
	_foe_link(h.prov)


func _rename(h: Dictionary) -> void:
	var ed := LineEdit.new()
	ed.text = h.name
	ed.max_length = Game.HERO_NAME_MAX
	ed.select_all_on_focus = true
	main.ask.show("feather", "Renommer ce héros", "", [Order.make("close", "Annuler", "", Callable()), Order.make("check", "Renommer", "", func() -> void:
		if ed.text.strip_edges() != h.name:
			main.act("rename_hero", [h.id, ed.text])
		main.refresh())], Callable(), ed)
	ed.grab_focus.call_deferred()


## Your turn starts: the three things that matter most, yours first; the chronicle has the rest.
func _phone_recap() -> void:
	GameScreen.line(col, "À vous de jouer", "HeadingLabel")
	var lines: Array[Dictionary] = []
	for e: Dictionary in main.recap.houses():
		for l: Array in e.lines:
			lines.append(l[0])
	var weight := func(l: Dictionary) -> int: return (0 if main.recap.about_me(l) else 100) + Recap.TOLD.find(l.k)
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weight.call(a) < weight.call(b))
	if lines.is_empty():
		GameScreen.text(col, "Rien ne vous a concerné pendant leur tour.", "MutedLabel")
	for l: Dictionary in lines.slice(0, 3):
		var r := GameScreen.row(col, UITheme.SP_2)
		r.add_child(Mark.of_house(l.f, 30.0) if l.f != "" else Mark.sign("bell", 26.0))
		_told(r, l, str(l.m).get_slice(" (", 0), Vector2(INNER - 40.0, UITheme.HIT))
	var foot := GameScreen.row(col, UITheme.SP_3)
	var play := Widgets.btn("Jouer", func() -> void:
		recap = false
		main.refresh(), "", "Jouer\nFerme ce résumé.")
	var all := Widgets.btn("Tout voir (%d)" % main.recap.entries.size(), func() -> void:
		recap = false
		main.windows.open("journal"), "", "Tout voir\nOuvre la chronique.", "ChipButton")
	for b: Button in [play, all]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = UITheme.HIT
		foot.add_child(b)


## The map shows a line of the recap; the recap stays.
func go(p: int) -> void:
	if p < 0:
		return
	main.map.focus(p)
	main.map.peek = p
	main.map.queue_redraw()
