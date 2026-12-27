class_name Herald
extends PanelContainer
## Under the purse: the last line of the chronicle, or why the game waits. A click opens
## the chronicle.

var main: Main
var _icon: Mark
var _words: Label


func _init(m: Main) -> void:
	main = m
	theme_type_variation = "Pill"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var h := GameScreen.row(self, UITheme.SP_2)
	_icon = Mark.sign("rules", 20.0)
	h.add_child(_icon)
	_words = Widgets.nowrap(Widgets.label("", "BodyLabel"))
	_words.add_theme_font_size_override("font_size", UITheme.FS_SMALL)
	_words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(_words)
	gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.windows.open("journal"))


func fill() -> void:
	var g := main.game
	var t := ""
	for l: Dictionary in g.logs:
		if l.k != "turn" and l.k != "income":
			t = str(l.m)
			break
	var wait := main.still_to_play()
	if not main.my_turn() and not wait.is_empty() and not g.over:
		t = tr("En attente de %s avant le tour %d") % [Game.nb(wait.size(), "joueur"), g.turn + 1]
		tooltip_text = tr("En attente\nN'ont pas fini leur tour : %s.") % ", ".join(wait.map(main.player_label))
	else:
		tooltip_text = tr("Dernière nouvelle\n%s\nClic : ouvrir la chronique") % t
	_words.text = t
	var most := 250.0 if main.hud.small else 330.0
	_words.custom_minimum_size.x = minf(ceilf(Paint.width(t, UITheme.sans, UITheme.FS_SMALL)) + 4.0, most)
	_words.clip_text = true
	visible = t != ""
