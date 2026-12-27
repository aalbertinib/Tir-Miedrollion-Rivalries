class_name UndoStack
extends RefCounted
## Solo undo (Ctrl+Z): the game state kept before each dice-free order, at most
## UNDO_MAX of them; a battle or a duel (dice) clears the stack.

## Dice-free actions that can be undone (solo) -> what the button shows.
const UNDO_WHAT := {"recruit": "recrutement",
	"resupply": "ravitaillement", "influence": "Influence", "levy": "recrutement", "curie_dhuir": "Dhuir de la Curie",
	"hero_move": "déplacement du héros", "do_quest": "quête", "ether": "Éther", "assign_company": "rattachement", "detach_company": "rattachement", "propose_truce": "trêve", "sell_company": "vente", "exchange": "échange diplomatique", "sell_province": "vente", "garrison": "garnison", "use_potion": "potion", "give_item": "échange"}
const UNDO_MAX := 30

## The main screen.
var main: Main

var stack: Array = []   # solo: [{s: Game.to_state(), what}] before each undoable action


func _init(m: Main) -> void:
	main = m


## Solo: keeps the state before a dice-free action so it can be undone (Ctrl+Z).
## A battle or a duel (dice rolls) empties the stack. True if a state was kept.
func snap(method: String) -> bool:
	if main.net.role != "":
		return false
	if method in ["battle", "duel"]:
		stack.clear()
		return false
	if not UNDO_WHAT.has(method):
		return false
	stack.append({"s": main.game.to_state(), "what": UNDO_WHAT[method]})
	if stack.size() > UNDO_MAX:
		stack.pop_front()
	return true


## Undo possible now: solo, something kept, your turn, the computer not playing.
func can_undo() -> bool:
	return main.net.role == "" and not stack.is_empty() and not main.game.over and main.my_turn() and not main.turns.ai_running


## Ctrl+Z: goes back to the state before the last undoable action.
func undo_last() -> void:
	if not can_undo():
		main.refresh()
		return
	main.mode = ""
	var what: String = stack.back().what
	main.game.load_state(stack.pop_back().s)
	for id: Variant in main.sel_units.keys():
		if main.game.unit(id).is_empty():
			main.sel_units.erase(id)
	main.sfx.play("undo")
	main.snack(tr("Annulé : %s") % what, "info")
	main.refresh()


## Forgets every kept state (end of the player's turn).
func clear() -> void:
	stack.clear()


## The order just snapped was refused: its kept state goes.
func drop_last() -> void:
	if not stack.is_empty():
		stack.pop_back()
