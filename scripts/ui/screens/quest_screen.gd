class_name QuestScreen
extends GameScreen
## The charter of a quest your hero can take where it stands: its story, what it brings,
## the choice of the hero's reward. arg: hero id. The seal sends the hero.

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
	who.add_child(Mark.figure(Look.hero_tex(h), 160.0 if compact() else 240.0, "%s\nCe héros accomplira la quête." % h.name))
	line(who, h.name, "HeadingLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_charter(h_row, h, q)
	var end := column(h_row, UITheme.SP_5)
	end.alignment = BoxContainer.ALIGNMENT_CENTER
	var seal := _seal(h)
	seal.house = main.acting_house
	seal.words(seal.caption, "2 actions de héros")
	end.add_child(seal.sized(120.0 if compact() else 150.0))
	var tiles := row(end, UITheme.SP_4, BoxContainer.ALIGNMENT_CENTER)
	tiles.add_child(CommandTile.make("hourglass", "Plus tard", main.windows.close, "La quête reste ouverte jusqu'au tour %d.\nRaccourci : Échap" % Game.quest_end(q)))
	tiles.add_child(CommandTile.make("target", "Voir", show_place.bind(q.prov), "Affiche le lieu sur la carte."))


func _seal(h: Dictionary) -> WaxSeal:
	var why := main.game.quest_reason(main.acting_house, h.id)
	return WaxSeal.make("Partir en quête", _go, "Utilise toute l'activation du héros. Une quête accomplie ne s'annule pas.", why if why != "" or _gain != "" else "Choisissez d'abord une récompense.")


func _name(q: Dictionary) -> String:
	return q.title if q.get("title", "") != "" else "Une quête à %s" % main.game.provinces[q.prov].name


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
	line(top, "Annoncée au tour %d" % q.ann, "MutedLabel")
	spring(top)
	line(top, g.provinces[q.prov].name, "MutedLabel")
	text(sheet.col, _name(q), "ScreenLabel")
	var story: String = q.get("text", "")
	if story != "":
		text(sheet.col, story, "LoreLabel")
	sheet.col.add_child(BriefView.make(_gains(q), wide - 88.0))
	text(sheet.col, "Et au choix, pour %s :" % h.name, "StrongLabel")
	var picks := flow(sheet.col, UITheme.SP_3)
	for r: Array in _rewards(h):
		var b := Widgets.btn("%s\n%s" % [r[2], r[3]], func() -> void:
			_gain = r[0]
			main.windows.refresh(), "", "%s\n%s pour ce héros, jusqu'à la fin de la partie." % [r[2], r[3]], "ChipButton")
		b.icon = Icons.tex(r[1], 24, Color.WHITE)
		b.toggle_mode = true
		b.button_pressed = _gain == r[0]
		picks.add_child(b)
	_confirm(sheet.col, h)


## Below the rewards, once one is picked: breathes until hovered (still when animations are off).
func _confirm(parent: Node, h: Dictionary) -> void:
	if _gain == "":
		text(parent, "Choisissez une récompense pour partir en quête.", "MutedLabel")
		return
	var why := main.game.quest_reason(main.acting_house, h.id)
	var title: String = _rewards(h).filter(func(r: Array) -> bool: return r[0] == _gain)[0][2]
	var b := Widgets.btn("Confirmer : %s" % title, _go, why, "Part en quête avec cette récompense.\nUne quête accomplie ne s'annule pas.", "StrongButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	if why != "" or not KitButton.animate:
		return
	var breathe := func() -> void:
		var t := b.create_tween().set_loops()
		t.tween_property(b, "modulate", Color(1.22, 1.18, 1.05), 0.9).set_trans(Tween.TRANS_SINE)
		t.tween_property(b, "modulate", Color.WHITE, 0.9).set_trans(Tween.TRANS_SINE)
		b.set_meta("breath", t)
	var rest := func() -> void:
		var t: Variant = b.get_meta("breath", null)
		if t is Tween:
			(t as Tween).kill()
		b.modulate = Color.WHITE
	breathe.call()
	b.mouse_entered.connect(rest)
	b.mouse_exited.connect(func() -> void:
		rest.call()
		breathe.call())


## What the house gains.
func _gains(q: Dictionary) -> Brief:
	var first: bool = q.done.is_empty()
	return Brief.make().lead("key", "+%d Prestige" % (3 if first else 2), "%s Un objet en plus, si le héros peut le porter." % ("Première maison à réussir." if first else "%s a déjà réussi." % main.game.fname(q.done[0])), {"icon": "prestige", "ink": UITheme.INK_PRESTIGE})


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
	var v := phone_page(_name(q), LOW_SEAL)
	var r := row(v, UITheme.SP_5)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var who := column(r, UITheme.SP_1)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.custom_minimum_size.x = 170.0
	var m := Mark.figure(Look.hero_tex(h), 150.0, "%s\nCe héros accomplira la quête." % h.name)
	m.dye = Look.col(h.fac)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	who.add_child(m)
	line(who, HeroFigure.short_name(g, h), "NameLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sheet := Vellum.make(0.0, 18.0)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(sheet)
	if not tight():
		line(sheet.col, "%s, annoncée au tour %d, ouverte jusqu'au tour %d" % [g.provinces[q.prov].name, q.ann, Game.quest_end(q)], "MutedLabel")
	if q.get("text", "") != "":
		text(sheet.col, q.text, "LoreLabel")
	sheet.col.add_child(BriefView.make(_gains(q), v.get_viewport_rect().size.x - 330.0))
	var picks := row(sheet.col, UITheme.SP_3)
	for w: Array in _rewards(h):
		var b := PickRow.make(w[2], "", _gain == w[0], func() -> void:
			_gain = w[0]
			main.sfx.play("select")
			main.windows.refresh())
		b.icon = w[1]
		b.under = w[3]
		b.tall = 78.0   # two lines under the name
		b.say(w[2], "%s pour ce héros, jusqu'à la fin de la partie." % w[3])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picks.add_child(b)
	_confirm(sheet.col, h)
	phone_tile("target", "Voir sur la carte", show_place.bind(q.prov), "Affiche le lieu sur la carte.")
	line(_foot, "Coûte 2 actions de héros." + (" %s, jusqu'au tour %d." % [g.provinces[q.prov].name, Game.quest_end(q)] if tight() else ""), "MutedLabel")
	phone_seal(_seal(h))
