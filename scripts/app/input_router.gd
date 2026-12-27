class_name InputRouter
extends RefCounted
## Keyboard and mouse shortcuts (Keybinds actions), Escape and the right click that take
## the way back from whatever is on top.

## The main screen.
var main: Main


func _init(m: Main) -> void:
	main = m


## Escape: takes the way back from what is on top, speeds up the computer, else opens the
## pause screen.
func escape() -> void:
	if close_top():
		return
	if main.game == null:
		if main.setup.shown():
			main.setup.go_back()
		return
	if main.turns.ai_running and not main.turns.ai_fast:
		main.turns.ai_fast = true
		main.snack(tr("Tour des autres maisons accéléré. Échap à nouveau : menu."), "info")
		return
	if main.mode != "":
		main.orders.cancel()
		return
	open_menu()


## Android back gesture: Escape, and on the title screen with nothing open, leaves the game.
func back_gesture() -> void:
	if main.tips.unpin():
		return
	if main.game == null and not main.setup.shown() and main.windows.current() == null and not main.ask.is_open():
		main.get_tree().quit()
		return
	escape()


## Closes the topmost thing open (pinned bubble, sheet, screen, recruiting hand); false if
## none is.
func close_top() -> bool:
	if main.tips.unpin() or main.ask.cancel():
		return true
	var s := main.windows.current()
	if s:
		if s.may_close():
			main.windows.close()
		return true
	if main.game != null and main.hud.hand.recruiting:
		main.hud.hand.stop_recruiting()
		return true
	if main.game != null and main.hud.sheet_open:   # phone: back
		main.hud.open_sheet(false)
		return true
	return false


## Controls with their own right click (text fields, toasts, shortcut chips).
func owns_right_click(c: Control) -> bool:
	while c != null:
		if c is LineEdit or c is TextEdit or c.has_meta("own_right_click"):
			return true
		c = c.get_parent() as Control
	return false


## The pause screen.
func open_menu() -> void:
	main.windows.open("pause")


## Screens reached by a key: Keybinds action -> WindowManager key.
const SCREEN_KEYS := {"p_inf": "inf", "p_armies": "armies", "p_info": "info", "p_stats": "stats", "p_journal": "journal",
	"p_embassy": "embassy", "p_mj": "mj", "p_rules": "rules", "p_settings": "settings", "p_keys": "keys"}
const ANYWHERE := ["p_rules", "p_settings", "p_keys"]   # before a game too


## Plays action id (scripts/app/keybinds.gd); false if it does nothing here.
func run_action(id: String) -> bool:
	if id == "":
		return false
	match id:
		"mute":
			main.prefs.toggle_mute()
			return true
		"mute_music":
			main.prefs.toggle_music()
			return true
	if main.ask.is_open():
		if id == "end_turn" and main.ask.is_open("todo"):
			main.turns.on_turn_button()
			return true
		if id == "todo" and main.ask.is_open("todo"):
			main.todo_menu.close()
			return true
		return false
	if SCREEN_KEYS.has(id):
		if (main.game == null and not id in ANYWHERE) or (id == "p_mj" and not main.is_mj):
			return false
		main.windows.toggle(SCREEN_KEYS[id])
		return true
	if main.game == null or main.windows.is_open():
		return false
	return _on_map(id)


## Actions that only make sense with the map in sight.
func _on_map(id: String) -> bool:
	match id:
		"end_turn":
			if not main.hud.corner.seal.disabled:
				main.turns.enter_end_turn()
		"p_heroes":
			main.orders.next_hero()
		"hide":
			main.hud.show_all(main.hud.alone)
		"next_ready":
			main.orders.next_ready()
		"select_all":
			main.orders.select_all()
		"todo":
			main.todo_menu.toggle()
		"next_prov", "prev_prov", "next_prov_all", "prev_prov_all":
			main.orders.step_province(1 if id.begins_with("next") else -1, id.ends_with("_all"))
		"undo":
			main.undo.undo_last()
		"next_path":
			if main.map == null or not main.map.key_action(id):
				return false
			main.orders.move_banner()
		_:
			return main.map != null and main.map.key_action(id)
	return true
