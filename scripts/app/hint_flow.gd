class_name HintFlow
extends RefCounted
## Hints during play, each once (settings « hints_seen »): a part of the table the first time it
## matters, and a habit worth a word. Off with the setting « hints ». Not while the lesson guides.

var main: Main
var unspent := 0   # turns ended in a row with Actions left


func _init(m: Main) -> void:
	main = m


func _seen() -> PackedStringArray:
	return str(main.settings.hints_seen).split(",", false)


## Marks hint `key` read for good.
func mark(key: String) -> void:
	var s := _seen()
	if not s.has(key):
		s.append(key)
	main.prefs.set_value("hints_seen", ",".join(s))


func mute() -> void:
	main.prefs.set_value("hints", false)


## The player ends the turn: Actions left over count toward a hint.
func on_end_turn() -> void:
	if main.game == null:
		return
	unspent = unspent + 1 if int(main.game.players[main.acting_house].acts) > 0 else 0


## After each refresh: offers the hints whose moment has come.
func check() -> void:
	var g := main.game
	var t := main.tutorial
	if g == null or g.over or not main.settings.hints or not main.my_turn() or main.turns.ai_running:
		return
	if t.running() and not t.free_chapter():
		return
	var hud := main.hud
	var me := main.acting_house
	var P: Dictionary = g.players[me]
	var seen := _seen()
	var add := func(key: String, say: String, aim: Callable) -> void:
		if not seen.has(key):
			main.counsel.offer(key, say, aim)
	if int(P.pr) > 0:
		add.call("prestige", "Votre Prestige monte. Au tour 20, la maison qui en a le plus gagne.", func() -> Rect2: return _on(hud.pill) if hud.phone else _on(hud.banners))
	if int(P.acts) < 2:
		add.call("actions", "Une Action d'Autorité dépensée : vous en avez 2 par tour, elles reviennent au suivant.", func() -> Rect2: return _on(hud.corner.coins))
	if hud.hand.recruiting:
		add.call("riches", "Vos Richesses paient la recrue : 1 par province, 2 par capitale, à chaque tour.", func() -> Rect2: return _on(hud.purse))
	if g.turn >= 2:
		add.call("screens", "Vos écrans : armées, Influence auprès des maisons neutres, diplomatie." + ("" if hud.phone else " Survolez une icône : son nom et sa touche."), func() -> Rect2: return _on(hud.screens))
	if not g.quests.is_empty():
		add.call("quest", "Une quête est apparue : sa marque est sur la carte. Le bon héros la remplit en 2 actions.", Callable())
	if unspent >= 2:
		add.call("unspent", "Des Actions sont restées au dernier tour : elles ne se gardent pas, jouez-les avant le sceau.", func() -> Rect2: return _on(hud.corner.coins))


static func _on(c: Control) -> Rect2:
	return c.get_global_rect() if c != null and is_instance_valid(c) and c.is_visible_in_tree() else Rect2()
