class_name TurnCorner
extends HBoxContainer
## Bottom right: the seal that ends the turn, the Actions left as coins, and the
## tiles always at hand (capital, windows, news, undo).

var main: Main
var small := false
var seal: WaxSeal
var home: CommandTile
var menu: CommandTile
var news: CommandTile
var undo: CommandTile
var coins: HBoxContainer
var fast: CommandTile      # phone: speeds up the other houses


func _init(m: Main) -> void:
	main = m
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", UITheme.SP_4)
	var v := GameScreen.column(self, UITheme.SP_4)
	v.alignment = BoxContainer.ALIGNMENT_END
	var tiles := GameScreen.row(v, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	home = CommandTile.make("home", tr("Capitale"), main.next_capital, "", "", "home").sized(46.0)
	menu = CommandTile.make("panels", tr("Menu"), main.shortcuts.open_menu, tr("Armées, Influence, Diplomatie, règles, réglages, sauvegarde.\nRaccourci : Échap")).sized(46.0)
	news = CommandTile.make("bell", tr("Nouvelles"), func() -> void: main.notifs.toggle(), tr("Tout ce qui vous concerne depuis le début de la partie.")).sized(46.0)
	undo = CommandTile.make("undo", tr("Annuler"), main.undo.undo_last, "", "", "undo").sized(46.0)
	for t: CommandTile in [home, menu, news, undo]:
		t.halo = true
		t.caption = ""
		tiles.add_child(t)
	var w: BoxContainer = v   # PC: the Actions stand over the seal, in its own column
	if not main.hud.phone:
		w = GameScreen.column(self, UITheme.SP_1)
		w.alignment = BoxContainer.ALIGNMENT_END
	coins = GameScreen.row(w, 6, BoxContainer.ALIGNMENT_CENTER if w != v else BoxContainer.ALIGNMENT_END)
	coins.mouse_filter = Control.MOUSE_FILTER_STOP
	coins.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	coins.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.todo_menu.toggle())
	seal = WaxSeal.make(tr("Fin du tour"), main.turns.on_turn_button, "", "", "end_turn")
	seal.size_flags_vertical = Control.SIZE_SHRINK_END
	if w == v:
		add_child(seal)
	else:
		w.add_child(seal)
	if main.hud.phone:
		_scatter(v)


## Phone: the seal alone keeps the corner; the tiles go to the edges (Hud._place_phone).
func _scatter(gone: Node) -> void:
	fast = CommandTile.token("end_turn", tr("Accélérer"), func() -> void:
		main.turns.ai_fast = true
		fast.visible = false, tr("Passe vite le tour des autres maisons.")).sized(86.0)
	for t: CommandTile in [menu, undo]:
		t.halo = false
		t.caption = ""
		t.bare = true
		t.touch = 6.0
		t.sized(46.0)
	undo.shape = CommandTile.Shape.TOKEN
	undo.sized(66.0)
	seal.touch = 6.0
	home.lean = true
	home.touch = Hud.PHONE_SIDE
	coins.draw.connect(func() -> void:
		coins.draw_style_box(UITheme.box(UITheme.PLATE, 13, Vector4.ZERO), Rect2(Vector2(-10, -4), coins.size + Vector2(20, 8))))
	for c: Control in [home, menu, news, undo, coins]:
		c.get_parent().remove_child(c)
	remove_child(gone)
	gone.queue_free()


func fill() -> void:
	var g := main.game
	seal.sized(66.0 if main.hud.phone else 92.0 if small else 126.0)
	seal.house = main.acting_house
	_fill_coins()
	_fill_seal()
	_fill_home()
	var can := main.undo.can_undo()
	undo.refuse("" if can else (tr("En ligne, on ne peut pas annuler un ordre.") if main.net.role != "" else tr("Rien à annuler. Un ordre avec un jet de dé est définitif.")))
	undo.say(tr("Annuler"), "Annule : %s." % main.undo.stack.back().what if can else tr("Annule le dernier ordre joué sans dé."), "undo")
	news.count = str(mini(main.notifs.fresh, 99)) if main.notifs.fresh > 0 else ""
	news.queue_redraw()
	if main.hud.phone:
		_fill_phone(can)
	coins.visible = not (main.hud.phone and main.hud.away()) and not g.over and g.players.has(main.acting_house)


func _fill_phone(can: bool) -> void:
	undo.visible = can
	seal.visible = not main.hud.away()
	seal.sub = ""
	fast.visible = main.turns.ai_running and not main.turns.ai_fast
	home.hue = UITheme.GOLD if main.sel_kind == "prov" and main.sel_prov >= 0 and main.game.capitals_in_order(main.acting_house).has(main.sel_prov) else Color(0, 0, 0, 0)
	home.queue_redraw()


## Phone: the menu wears the red counter while the row has no room for the news.
func count_news() -> void:
	menu.count = "" if news.visible else news.count
	menu.queue_redraw()


func _fill_home() -> void:
	var g := main.game
	var caps := g.capitals_in_order(main.acting_house)
	home.refuse("" if not caps.is_empty() else tr("Vous ne possédez plus aucune capitale."))
	home.visible = not (main.hud.phone and home.disabled)   # phone: nothing on the map that does nothing
	var body := tr("Montre votre capitale. Si elle est perdue : la dernière que vous avez prise.")
	if not caps.is_empty():
		body = "Montre %s%s." % [g.provinces[caps[0]].name, "" if caps[0] == g.capital_of(main.acting_house) else tr(", votre dernière prise")]
		if caps.size() > 1:
			body += "\nEncore : %s." % ", puis ".join(caps.slice(1).map(func(p: int) -> String: return g.provinces[p].name))
	home.say(tr("Capitale"), body, "home")


func _fill_coins() -> void:
	main.clear_children(coins)
	var g := main.game
	var P: Dictionary = g.players[main.acting_house]
	var free := g.heroes_left(main.acting_house)
	var tiny := main.hud.phone
	var px := 18.0 if tiny else 22.0 if small else 24.0
	for i in maxi(GameData.ACTS, P.acts):
		var c := Mark.coin("", px, "", "crown")
		c.modulate = Color.WHITE if i < P.acts else Color(0.45, 0.48, 0.52, 0.8)
		coins.add_child(c)
	var h := Mark.sign("heroes", 18.0 if tiny else 24.0, "", UITheme.ETHER if free > 0 else UITheme.OFF_LINE)
	coins.add_child(h)
	coins.tooltip_text = tr("Il vous reste\n%s d'Autorité.\n%s\nClic : voir les ordres encore possibles.") % [Game.nb(P.acts, tr("Action")),
		tr("%s à jouer, sans dépenser d'Action.") % Game.nb(free, tr("héros")) if free > 0 else tr("Tous vos héros ont joué.")]
	coins.queue_redraw()


func _fill_seal() -> void:
	var g := main.game
	if g.over:
		seal.words(tr("Fin de partie"))
		seal.refuse("")
		seal.say(tr("Fin de partie"), tr("Rouvre l'écran de fin."))
	elif main.turns.ai_running or not main.my_turn():
		var cur := g.cur_pid()
		seal.words(tr("Fin du tour"), "" if main.online.halted() else tr("%s joue") % g.fname(cur))
		seal.refuse(tr("Partie suspendue.") if main.online.halted() else tr("Ce n'est pas votre tour : %s joue.") % main.player_label(cur))
		seal.say(tr("Fin du tour"), tr("Disponible quand ce sera à vous."), "end_turn")
	else:
		var left := main.turns.left_to_play()
		seal.words(tr("Fin du tour"))
		seal.refuse("")
		seal.say(tr("Fin du tour"), tr("Il vous reste : %s.") % ", ".join(left) if not left.is_empty() else tr("Vous avez tout joué. Au tour des autres maisons."), "end_turn")
	main.feedback.turn_glow(not g.over and main.my_turn() and not main.turns.ai_running and main.turns.left_to_play().is_empty())
