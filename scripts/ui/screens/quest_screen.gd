class_name QuestScreen
extends GameScreen
## The charter of a quest your hero can take where it stands: its story, what it brings,
## the choice of the hero's reward. arg: hero id. The seal sends the hero.

const REWARDS := [["cb", "attack", "Aguerri", "+1 Combativité"], ["pv", "heart", "Robuste", "+1 point de vie"], ["ab", "banner", "Meneur", "+1 compagnie à commander"]]

var _gain := "cb"


func _init(m: Main) -> void:
	super(m)
	veil = 0.88


func build() -> void:
	_gain = "cb"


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
	var seal := WaxSeal.make("Partir en quête", _go, "Utilise toute l'activation du héros. Une quête accomplie ne s'annule pas.", g.quest_reason(main.acting_house, h.id))
	seal.house = main.acting_house
	seal.words(seal.caption, "2 actions de héros")
	end.add_child(seal.sized(120.0 if compact() else 150.0))
	var tiles := row(end, UITheme.SP_4, BoxContainer.ALIGNMENT_CENTER)
	tiles.add_child(CommandTile.make("hourglass", "Plus tard", main.windows.close, "La quête reste ouverte jusqu'au tour %d.\nRaccourci : Échap" % Game.quest_end(q)))
	tiles.add_child(CommandTile.make("target", "Voir", func() -> void:
		main.windows.close()
		main.select_province(q.prov, true), "Affiche le lieu sur la carte."))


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
	text(sheet.col, q.title if q.get("title", "") != "" else "Une quête à %s" % g.provinces[q.prov].name, "ScreenLabel")
	var story: String = q.get("text", "")
	if story != "":
		text(sheet.col, story, "LoreLabel")
	rule(sheet.col)
	text(sheet.col, "Récompense pour %s :" % h.name, "StrongLabel")
	var picks := flow(sheet.col, UITheme.SP_3)
	for r: Array in REWARDS:
		if r[0] == "ab" and h.get("ab", 0) >= GameData.COMPANY_BONUS_MAX:
			continue
		var b := Widgets.btn("%s\n%s" % [r[2], r[3]], func() -> void:
			_gain = r[0]
			main.windows.refresh(), "", "%s\n%s pour ce héros, jusqu'à la fin de la partie." % [r[2], r[3]], "ChipButton")
		b.icon = Icons.tex(r[1], 24, Color.WHITE)
		b.toggle_mode = true
		b.button_pressed = _gain == r[0]
		picks.add_child(b)
	var first: bool = q.done.is_empty()
	text(sheet.col, "Et %d Prestige%s, plus un objet si le héros peut le porter." % [3 if first else 2, " (première maison à réussir)" if first else " (%s a déjà réussi)" % g.fname(q.done[0])], "StrongLabel")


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
	var named: bool = q.get("title", "") != ""
	var v := phone_page(q.title if named else "Une quête à %s" % g.provinces[q.prov].name, LOW_SEAL)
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
	line(sheet.col, "%s, annoncée au tour %d, ouverte jusqu'au tour %d" % [g.provinces[q.prov].name, q.ann, Game.quest_end(q)], "MutedLabel")
	if q.get("text", "") != "":
		text(sheet.col, q.text, "LoreLabel")
	var first: bool = q.done.is_empty()
	text(sheet.col, "%d Prestige%s, un objet si le héros peut le porter, et au choix :" % [3 if first else 2, "" if first else " (%s a déjà réussi)" % g.fname(q.done[0])], "StrongLabel")
	var picks := row(sheet.col, UITheme.SP_3)
	for w: Array in REWARDS:
		if w[0] == "ab" and h.get("ab", 0) >= GameData.COMPANY_BONUS_MAX:
			continue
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
	phone_tile("target", "Voir sur la carte", func() -> void:
		main.windows.close()
		main.select_province(q.prov, true), "Affiche le lieu sur la carte.")
	line(_foot, "Coûte 2 actions de héros.", "MutedLabel")
	phone_seal(WaxSeal.make("Partir en quête", _go, "Utilise toute l'activation du héros. Une quête accomplie ne s'annule pas.", g.quest_reason(main.acting_house, h.id)))
