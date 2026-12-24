class_name HaltNotice
extends Vellum
## Over the map while an online game waits: paused by the game master, or for a player
## whose connection dropped; the lead decides here who plays that house meanwhile.

const WIDE := 520.0

var main: Main


func _init(m: Main) -> void:
	main = m
	theme = UITheme.vellum()
	add_theme_stylebox_override("panel", UITheme.sheet_box(22.0))
	col = GameScreen.column(self, UITheme.SP_3)
	visible = false


func fill() -> void:
	visible = main.online.halted() and not main.game.over
	if not visible:
		return
	main.clear_children(col)
	custom_minimum_size.x = WIDE
	var lead := main.online.is_lead()
	if main.waiting.is_empty():
		_head("hourglass", "Partie en pause", "Le maître du jeu relancera la partie. Vous pouvez encore consulter la carte.")
		if main.is_mj:
			_tiles([CommandTile.make("play", "Reprendre", main.mj_panel.toggle_pause, "Relance la partie pour tous.")])
	for pid: String in main.waiting:
		_head("warn", "%s est déconnecté" % main.waiting[pid], "La maison %s attend son retour : sa place est gardée.%s" % [main.game.fname(pid), "" if lead else " L'hôte ou le maître du jeu peut la confier à quelqu'un d'autre."])
		if lead:
			_tiles([CommandTile.make("bot", "Ordinateur", main.online.lead_decide.bind(pid, "ai"), "L'ordinateur joue cette maison jusqu'à son retour."),
				CommandTile.make("player", "Moi-même", main.online.lead_decide.bind(pid, "mj"), "Vous la jouez en plus de la vôtre."),
				CommandTile.make("chair", "Personne", main.online.lead_decide.bind(pid, "idle"), "Elle passe ses tours.")])


func _head(icon: String, title: String, body: String) -> void:
	var h := GameScreen.row(col)
	h.add_child(Mark.sign(icon, 28.0))
	GameScreen.line(h, title, "HeadingLabel")
	GameScreen.widen(GameScreen.text(col, body), WIDE - 44.0)


func _tiles(tiles: Array[CommandTile]) -> void:
	var h := GameScreen.row(col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	for t in tiles:
		h.add_child(t)
