class_name FightDice
extends RefCounted
## Battles and duels: throws on screen the dice the rules rolled (« roll » of the journal, the
## same on every screen online), before anything else shows how the fight ended. Shown to the
## houses that fight, or to someone who only watches; never over an open screen or sheet, nor
## with the animations off. The computer's fights between themselves go on without it.

const MOST := 3   # fights shown in a row

## The main screen.
var main: Main

var scene: FightThrow
var test := false                # tests: shown although the player's settings are left alone
var _last: Dictionary = {}       # most recent journal entry already seen
var _known := false              # false: nothing seen yet of this game


func _init(m: Main) -> void:
	main = m


func build(parent: Control) -> void:
	scene = FightThrow.new()
	scene.sfx = main.sfx
	scene.ended.connect(main.refresh)
	parent.add_child(scene)


## Another game, or none: what its journal holds is not news.
func reset() -> void:
	scene.stop()
	_last = {}
	_known = false


func playing() -> bool:
	return scene.playing()


## Main.refresh: true while dice are thrown, the screen changes after them.
func hold() -> bool:
	if playing():
		return true
	var fights := _fresh()
	if fights.is_empty():
		return false
	scene.play(fights)
	return true


## Ends when no dice are thrown any more.
func over() -> void:
	while playing() and main.is_inside_tree():
		await main.get_tree().process_frame


## New fights of the journal to show, oldest first.
func _fresh() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var logs := main.game.logs
	var at := logs.find(_last) if _known and not _last.is_empty() else (logs.size() if _known else 0)
	_known = true
	_last = logs[0] if not logs.is_empty() else {}
	if at <= 0 or not _wanted():
		return out
	for i in at:
		var l: Dictionary = logs[i]
		if l.has("roll") and _mine(l.roll) and out.size() < MOST:
			out.push_front(_words(l))
	return out


func _wanted() -> bool:
	return main.settings.anim and (main.settings_io or test) and not main.turns.ai_fast and not main.windows.is_open() and not main.ask.is_open() \
		and not (main.turns.ai_running and main.settings.ai_pause <= 0.0)


## A house played here fights, or no house is played here.
func _mine(r: Dictionary) -> bool:
	if main.player_house == "" and not main.house_control.values().has("mj"):
		return true
	return [r.a, r.b].any(func(f: String) -> bool:
		return f == main.player_house or (main.house_control.get(f, "") == "mj" and main.online.is_lead()))


func _words(l: Dictionary) -> Dictionary:
	var g := main.game
	var r: Dictionary = l.roll
	var f := {"duel": l.k == "duel", "a": r.a, "b": r.b, "dice": r.dice, "out": r.out, "col": UITheme.GOLD_HI}
	if r.win != 0:
		var lost: bool = main.acting_house == (r.b if r.win > 0 else r.a)
		f.col = UITheme.DANGER if lost else UITheme.SUCCESS
	var where: String = g.provinces[l.p].name
	if f.duel:
		return f.merged({"title": tr("Duel à %s") % where, "na": r.na, "nb": r.nb, "fa": tr("Combativité %d") % r.fa, "fb": tr("Combativité %d") % r.fb,
			"sum": "%s : %d + %d = %d.  %s : %d + %d = %d." % [r.na, r.dice[0], r.fa, r.dice[0] + r.fa, r.nb, r.dice[1], r.fb, r.dice[1] + r.fb]})
	return f.merged({"title": tr("Bataille à %s") % where, "na": g.fname(r.a), "nb": g.fname(r.b), "fa": "Attaque %d" % r.fa, "fb": tr("Défense %d") % r.fb,
		"sum": tr("Dé %d, plus attaque %d, moins défense %d : %d.") % [r.dice[0], r.fa, r.fb, r.dice[0] + r.fa - r.fb]})
