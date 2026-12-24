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
var _left: Label


func _init(m: Main) -> void:
	main = m
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", UITheme.SP_4)
	var v := GameScreen.column(self, UITheme.SP_4)
	v.alignment = BoxContainer.ALIGNMENT_END
	var tiles := GameScreen.row(v, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	home = CommandTile.make("home", "Capitale", main.next_capital, "", "", "home").sized(46.0)
	menu = CommandTile.make("panels", "Fenêtres", main.shortcuts.open_menu, "Toutes les fenêtres du jeu : armées, faveurs, ambassades, livre, réglages.\nRaccourci : Échap").sized(46.0)
	news = CommandTile.make("bell", "Nouvelles", func() -> void: main.notifs.toggle(), "Ce qui vous concerne depuis le début de la partie, la plus récente en haut.").sized(46.0)
	undo = CommandTile.make("undo", "Annuler", main.undo.undo_last, "", "", "undo").sized(46.0)
	for t: CommandTile in [home, menu, news, undo]:
		t.halo = true
		tiles.add_child(t)
	coins = GameScreen.row(v, 6, BoxContainer.ALIGNMENT_END)
	coins.mouse_filter = Control.MOUSE_FILTER_STOP
	coins.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	coins.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.todo_menu.toggle())
	seal = WaxSeal.make("Fin du tour", main.turns.on_turn_button, "", "", "end_turn")
	seal.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(seal)


func fill() -> void:
	var g := main.game
	seal.sized(92.0 if small else 126.0)
	seal.house = main.acting_house
	_fill_coins()
	_fill_seal()
	_fill_home()
	var can := main.undo.can_undo() and main.mode != "move"
	undo.refuse("" if can else ("En ligne, un ordre donné est donné." if main.net.role != "" else "Rien à annuler : un jet de dé ne se reprend pas."))
	undo.say("Annuler", "Reprend : %s." % main.undo.stack.back().what if can else "Reprend le dernier ordre joué sans dé.", "undo")
	news.count = str(mini(main.notifs.unread(), 99)) if main.notifs.unread() > 0 else ""
	news.queue_redraw()
	coins.visible = not g.over and g.players.has(main.acting_house)


func _fill_home() -> void:
	var g := main.game
	var caps := g.capitals_in_order(main.acting_house)
	home.refuse("" if not caps.is_empty() else "Vous ne possédez plus aucune capitale.")
	var body := "Montre votre capitale. Si elle est perdue : la dernière que vous avez prise."
	if not caps.is_empty():
		body = "Montre %s%s." % [g.provinces[caps[0]].name, "" if caps[0] == g.capital_of(main.acting_house) else ", votre dernière prise"]
		if caps.size() > 1:
			body += "\nEncore : %s." % ", puis ".join(caps.slice(1).map(func(p: int) -> String: return g.provinces[p].name))
	home.say("Capitale", body, "home")


func _fill_coins() -> void:
	main.clear_children(coins)
	var g := main.game
	var P: Dictionary = g.players[main.acting_house]
	var free := g.hero_activation_left(main.acting_house)
	var px := 28.0 if small else 32.0
	for i in 3:
		var c := Mark.coin("", px, "", "crown")
		c.modulate = Color.WHITE if i < P.acts else Color(0.45, 0.48, 0.52, 0.8)
		coins.add_child(c)
	var h := Mark.sign("heroes", 24.0, "", UITheme.ETHER if free else UITheme.OFF_LINE)
	coins.add_child(h)
	_left = GameScreen.line(coins, Game.nb(P.acts, "action"), "StrongLabel")
	_left.add_theme_constant_override("outline_size", 6)
	_left.add_theme_color_override("font_outline_color", Color(UITheme.BG, 0.85))
	coins.tooltip_text = "Il vous reste\n%s d'Autorité.\n%s\nClic : tout ce qui est encore possible." % [Game.nb(P.acts, "Action"),
		"Une activation de héros gratuite." if free else "Plus d'activation gratuite de héros%s." % ("" if P.traded or P.acts < 1 else " ; une Action peut en acheter une")]


func _fill_seal() -> void:
	var g := main.game
	if g.over:
		seal.words("Fin de partie")
		seal.refuse("")
		seal.say("Fin de partie", "Revoit le couronnement.")
	elif main.turns.ai_running or not main.my_turn():
		var cur := g.cur_pid()
		seal.words("Fin du tour", "" if main.online.halted() else "%s joue" % g.fname(cur))
		seal.refuse("Partie suspendue." if main.online.halted() else "Pas votre tour : %s joue." % main.player_label(cur))
		seal.say("Fin du tour", "Le sceau se réchauffe quand c'est à vous.", "end_turn")
	else:
		var left := main.turns.left_to_play()
		seal.words("Fin du tour")
		seal.refuse("")
		seal.say("Fin du tour", "Il vous reste : %s." % ", ".join(left) if not left.is_empty() else "Tout est joué. Les autres maisons prennent la suite.", "end_turn")
	main.feedback.turn_glow(not g.over and main.my_turn() and not main.turns.ai_running and main.turns.left_to_play().is_empty())
