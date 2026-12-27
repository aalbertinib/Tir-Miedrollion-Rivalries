class_name QuestScreen
extends GameScreen
## The charter of a quest your hero can take where it stands: its story, what it brings,
## the choice of the hero's reward. arg: hero id. The seal, under the rewards, sends the hero.

const REWARDS := [["cb", "attack", "Aguerri", "+1 Combativité"], ["pv", "heart", "Robuste", "+1 point de vie"], ["ab", "banner", "Meneur", "+1 compagnie à commander"]]

var _gain := ""


func _init(m: Main) -> void:
	super(m)
	veil = 0.88


func build() -> void:
	_gain = ""


func fill() -> void:
	var g := main.game
	var h := g.hero(arg)
	var q: Dictionary = g.quest_here(h) if not h.is_empty() else {}
	if q.is_empty():
		main.windows.close.call_deferred()
		return
	wipe()
	if phone():
		_fill_phone(h, q)
		return
	var v := page(60.0, 40.0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var h_row := row(v, UITheme.SP_6, BoxContainer.ALIGNMENT_CENTER)
	var who := column(h_row, UITheme.SP_1)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(Mark.figure(Look.hero_tex(h), 160.0 if compact() else 240.0, tr("%s\nCe héros accomplira la quête.") % h.name))
	line(who, h.name, "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_charter(h_row, h, q)
	var end := column(h_row, UITheme.SP_5)
	end.alignment = BoxContainer.ALIGNMENT_CENTER
	var tiles := row(end, UITheme.SP_4, BoxContainer.ALIGNMENT_CENTER)
	tiles.add_child(CommandTile.make("hourglass", tr("Plus tard"), main.windows.close, tr("La quête reste ouverte jusqu'au tour %d.\nRaccourci : Échap") % Game.quest_end(q)))
	tiles.add_child(CommandTile.make("target", tr("Voir"), show_place.bind(q.prov), tr("Affiche le lieu sur la carte.")))


func _seal(h: Dictionary) -> WaxSeal:
	var why := main.game.quest_reason(main.acting_house, h.id)
	return WaxSeal.make(tr("Partir en quête"), _go, tr("Utilise les 2 actions du héros. Une quête accomplie ne s'annule pas."), why if why != "" or _gain != "" else tr("Choisissez d'abord une récompense."))


func _name(q: Dictionary) -> String:
	return q.title if q.get("title", "") != "" else tr("Une quête à %s") % main.game.provinces[q.prov].name


## Rewards hero h can still take.
func _rewards(h: Dictionary) -> Array:
	return REWARDS.filter(func(r: Array) -> bool: return r[0] != "ab" or h.get("ab", 0) < GameData.COMPANY_BONUS_MAX)


func _charter(parent: Node, h: Dictionary, q: Dictionary) -> void:
	var g := main.game
	var wide := 560.0 if compact() else 760.0
	var sheet := Vellum.make(wide, 44.0, true)
	sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(sheet)
	var top := row(sheet.col)
	line(top, tr("Annoncée au tour %d") % q.ann, "MutedLabel")
	spring(top)
	line(top, g.provinces[q.prov].name, "MutedLabel")
	text(sheet.col, _name(q), "ScreenLabel")
	var story: String = q.get("text", "")
	if story != "":
		text(sheet.col, story, "LoreLabel")
	sheet.col.add_child(BriefView.make(main.explain.quest_gain(q), wide - 88.0))
	text(sheet.col, tr("Et au choix, pour %s :") % h.name, "StrongLabel")
	var picks := flow(sheet.col, UITheme.SP_3)
	for r: Array in _rewards(h):
		var b := Widgets.btn("%s\n%s" % [r[2], r[3]], func() -> void:
			_gain = r[0]
			main.windows.refresh(), "", tr("%s\n%s pour ce héros, jusqu'à la fin de la partie.") % [r[2], r[3]], "ChipButton")
		Icons.put(b, r[1], 24)
		b.toggle_mode = true
		b.button_pressed = _gain == r[0]
		picks.add_child(b)
	_stamp(sheet.col, h, 96.0 if compact() else 120.0)


## The seal under the rewards: cold until one is picked, then it breathes until hovered (still when animations are off).
func _stamp(parent: Node, h: Dictionary, side: float) -> void:
	if _gain == "":
		text(parent, tr("Choisissez une récompense pour partir en quête."), "MutedLabel")
	var seal := _seal(h)
	seal.house = main.acting_house
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(seal.sized(side))
	if seal.disabled or not KitButton.animate:
		return
	var breathe := func() -> void:
		var t := seal.create_tween().set_loops()
		t.tween_property(seal, "glow", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
		t.tween_property(seal, "glow", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
		seal.set_meta("breath", t)
	var rest := func() -> void:
		var t: Variant = seal.get_meta("breath", null)
		if t is Tween:
			(t as Tween).kill()
		seal.glow = 0.0
	breathe.call()
	seal.mouse_entered.connect(rest)
	seal.mouse_exited.connect(func() -> void:
		rest.call()
		breathe.call())


func _go() -> void:
	var hid: int = arg
	main.windows.close()
	main.act("do_quest", [hid, _gain])
	main.refresh()


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone(h: Dictionary, q: Dictionary) -> void:
	var g := main.game
	var v := phone_page(_name(q))
	var r := row(v, UITheme.SP_5)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var who := column(r, UITheme.SP_1)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.custom_minimum_size.x = 170.0
	var m := Mark.figure(Look.hero_tex(h), 150.0, tr("%s\nCe héros accomplira la quête.") % h.name)
	m.dye = Look.col(h.fac)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	who.add_child(m)
	line(who, HeroFigure.short_name(g, h), "NameLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sheet := Vellum.make(0.0, 18.0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(sheet)
	if not tight():
		line(sheet.col, tr("%s, annoncée au tour %d, ouverte jusqu'au tour %d") % [g.provinces[q.prov].name, q.ann, Game.quest_end(q)], "MutedLabel")
	if q.get("text", "") != "":
		text(sheet.col, q.text, "LoreLabel")
	sheet.col.add_child(BriefView.make(main.explain.quest_gain(q), v.get_viewport_rect().size.x - 330.0))
	var picks := row(sheet.col, UITheme.SP_3)
	for w: Array in _rewards(h):
		var b := PickRow.make(w[2], "", _gain == w[0], func() -> void:
			_gain = w[0]
			main.sfx.play("select")
			main.windows.refresh())
		b.icon = w[1]
		b.under = w[3]
		b.tall = 78.0   # two lines under the name
		b.say(w[2], tr("%s pour ce héros, jusqu'à la fin de la partie.") % w[3])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picks.add_child(b)
	_stamp(sheet.col, h, 64.0)
	phone_tile("target", tr("Voir sur la carte"), show_place.bind(q.prov), tr("Affiche le lieu sur la carte."))
	line(_foot, tr("Coûte 2 actions de héros.") + (tr(" %s, jusqu'au tour %d.") % [g.provinces[q.prov].name, Game.quest_end(q)] if tight() else ""), "MutedLabel")
