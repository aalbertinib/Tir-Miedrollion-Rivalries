class_name PlaceSheet
extends Vellum
## Letter at the top left: the place chosen (who holds it, what it brings, what threatens
## it), the hero chosen (hearts, command, objects), or what the others did during their turn.

const WIDE := 330.0

var main: Main
var recap := false         # shows what the others did
var _key := ""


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


func _wide() -> float:
	return 270.0 if main.hud.small else WIDE


func fill() -> void:
	main.clear_children(col)
	custom_minimum_size.x = _wide()
	var g := main.game
	recap = recap and main.my_turn() and not main.recap.entries.is_empty()
	var key := "recap" if recap else "%s%d/%d" % [main.sel_kind, main.sel_prov, main.sel_hero]
	visible = true
	if recap:
		_fill_recap()
	elif main.sel_kind == "hero" and not g.hero(main.sel_hero).is_empty():
		_fill_hero(g.hero(main.sel_hero))
	elif main.sel_prov >= 0:
		_fill_place(g.provinces[main.sel_prov])
	else:
		visible = false
	if key != _key:
		_key = key
		main.fx.fade_in(self, UITheme.T_SHEET)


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
	var t := GameScreen.text(head, p.name + (", votre capitale" if p.capital and p.owner == me else (", à vous" if p.owner == me else ", à %s" % g.the(p.owner))), "HeadingLabel")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(t, _wide() - 90.0)
	var hostile := not g.hostile_in(p.id, p.owner).is_empty()
	_say("coin", "Disputée : aucun revenu tant que deux camps ennemis s'y trouvent." if hostile else "+%d par tour%s" % [p.inc, ", capitale" if p.capital and p.owner != me else ""], false, "%s\nRégion : %s." % [p.name, g.regions[p.region].name])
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
	if not main.recap.entries.is_empty() and main.my_turn():
		col.add_child(Widgets.btn("Pendant leur tour", show_recap, "", "Pendant leur tour\nCe que les autres maisons ont fait depuis votre dernier tour.", "RowButton"))


func _own_lines(p: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var kept: Array = g.units_in(p.id).filter(func(u: Dictionary) -> bool: return u.fac == me and u.get("garrison", false))
	if not kept.is_empty():
		_say("garrison", "En garnison : %s" % ", ".join(kept.map(func(u: Dictionary) -> String: return GameData.UNITS[u.type].s)))
	var coming: Array = g.players[me].pending.filter(func(d: Dictionary) -> bool: return d.cap == p.id)
	if not coming.is_empty():
		_say("hourglass", "Au tour %d : %s" % [g.turn + 1, ", ".join(coming.map(func(d: Dictionary) -> String: return GameData.UNITS[d.type].s))], false, "En route\nRecrutée ce tour, arrive au début du prochain.")
	var near: Array[String] = []
	for n: int in p.adj:
		for u: Dictionary in g.hostile_in(n, me):
			var who := g.ctrl(u.fac)
			var s := "%s, à %s" % [g.fname(who), g.provinces[n].name]
			if g.players.has(who) and not g.at_truce(me, who) and not near.has(s):
				near.append(s)
	if not near.is_empty():
		_say("warn", "À portée : " + " ; ".join(near.slice(0, 2)), true, "Menace\n" + "\n".join(near))
	if g.turn <= 1 and main.settings.first_steps and not main.learning and main.my_turn():
		_first_steps()


func _other_lines(p: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var f: String = p.owner
	if g.players.has(f):
		var who: Array = main.seat_who(f)
		_say(who[1], who[0])
		if not g.humans.get(f, false):
			_say("chat", "Sympathie envers vous : %+d" % g.sympathy(f, me), false, "Sympathie\nCe que cette maison pense de vous, de −5 à +5. Les attaques la font baisser, les échanges et les trêves respectées la font monter. À −3 ou moins, elle refuse toute proposition.")
		var tr := g.truce_with(me, f)
		if not tr.is_empty():
			_say("treaty", "%s jusqu'au tour %d" % ["Trêve" if tr.kind == "truce" else "Alliance", tr.until])
	elif g.players[me].inf.has(f):
		var ally: String = g.allies.get(f, "")
		_say("influence", "Votre Influence : palier %d sur 10" % g.players[me].inf[f], false, "Influence\nPalier 3 : une compagnie offerte. Palier 5 : alliance. Palier 10 : ses provinces sont à vous.")
		if ally != "":
			_say("banner", "Alliée de %s" % g.the(ally))


func _first_steps() -> void:
	GameScreen.rule(col)
	_say("recruit", "« Recruter » : une compagnie arrive ici au prochain tour.")
	_say("move", "Cliquez sur vos compagnies en bas, puis sur « Marcher ».")
	_say("heroes", "Vos héros sont en bas à gauche : cliquez pour voir leurs ordres.")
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
	var name_row := GameScreen.row(v, 4)
	var nm := GameScreen.text(name_row, h.name, "NameLabel" if main.hud.small else "HeadingLabel")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.widen(nm, _wide() - px - 98.0)
	if h.fac == main.acting_house and main.my_turn():
		_rename(name_row, nm, h)
	GameScreen.text(v, "%s, à %s" % [GameData.HERO_TYPES[h.type].n, g.provinces[h.prov].name], "MutedLabel")
	v.add_child(Mark.hearts(h.pv, g.max_pv(h), 20.0))
	_say("helm", "Combativité %d" % g.comb(h), false, main.hints.tip("comb"))
	_say("flag_down", "Commande %s sur %d" % [Game.nb(g.attached_to(h.id).size(), "compagnie"), g.hero_cmd(h)], false, "Commandement\n%s" % GameData.HERO_TYPES[h.type].tal)
	for i in GameData.ITEM_MAX:
		var it: String = h.get("items", [])[i] if i < h.get("items", []).size() else ""
		if it != "":
			_say(Icons.ITEMS[it], GameData.ITEMS[it].n, false, "%s\n%s" % [GameData.ITEMS[it].n, GameData.ITEMS[it].d])
	if h.fac != main.acting_house:
		return
	GameScreen.rule(col)
	var cost := hero_cost(h.id)
	_say("crown", cost[0], false, "Activation\n" + cost[1])
	var did: Array = h.get("did", [])
	if not did.is_empty():
		_say("check", "Déjà fait ce tour : %s" % ", ".join(did.map(func(k: String) -> String: return Game.HERO_ONCE.get(k, k))))


## Pencil that turns the name into a field.
func _rename(row: HBoxContainer, nm: Label, h: Dictionary) -> void:
	var ed := LineEdit.new()
	ed.text = h.name
	ed.max_length = Game.HERO_NAME_MAX
	ed.select_all_on_focus = true
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.visible = false
	row.add_child(ed)
	var pen := Button.new()
	pen.theme_type_variation = "BareButton"
	pen.icon = Icons.tex("feather", 20, Color.WHITE)
	pen.custom_minimum_size = Vector2(UITheme.HIT, UITheme.HIT)
	pen.tooltip_text = "Renommer\nChange le nom de ce héros."
	pen.pressed.connect(func() -> void:
		nm.visible = false
		pen.visible = false
		ed.visible = true
		ed.grab_focus())
	row.add_child(pen)
	ed.text_submitted.connect(func(t: String) -> void:
		if t.strip_edges() != h.name:
			main.act("rename_hero", [h.id, t])
		main.refresh.call_deferred())
	ed.focus_exited.connect(func() -> void:
		if is_instance_valid(nm) and is_instance_valid(ed):
			nm.visible = true
			pen.visible = true
			ed.visible = false)


## What the hero's next action costs: [short line, whole sentence].
func hero_cost(hid: int) -> Array[String]:
	var g := main.game
	var P: Dictionary = g.players[main.acting_house]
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
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var list := GameScreen.column(sc, 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in main.recap.houses():
		var r := GameScreen.row(list, UITheme.SP_2)
		if e.house != "":
			r.add_child(Mark.of_house(e.house, 26.0))
		GameScreen.line(r, main.game.fname(e.house) if e.house != "" else "Événements", "NameLabel").tooltip_text = e.counts
		for l: Array in e.lines:
			var entry: Dictionary = l[0]
			var b := Widgets.btn(str(entry.m) + (" (%d fois)" % l[1] if l[1] > 1 else ""), go.bind(int(entry.p)), "", "%s\nClic : voir le lieu" % entry.m, "RowButton")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = _wide() - 48.0
			b.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
			if main.recap.about_me(entry):
				b.add_theme_color_override("font_color", UITheme.INK_DANGER)
			list.add_child(b)
	var fit := func() -> void: sc.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, main.get_viewport_rect().size.y * 0.4)
	list.minimum_size_changed.connect(fit)
	fit.call()
	var foot := GameScreen.row(col, UITheme.SP_3, BoxContainer.ALIGNMENT_END)
	foot.add_child(CommandTile.make("check", "Fermer", func() -> void:
		recap = false
		main.refresh(), "Ferme ce résumé. Rouvrez-le depuis la fiche d'une province.").sized(46.0))


## The map shows a line of the recap; the recap stays.
func go(p: int) -> void:
	if p < 0:
		return
	main.map.focus(p)
	main.map.peek = p
	main.map.queue_redraw()
