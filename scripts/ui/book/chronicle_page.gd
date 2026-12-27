class_name ChroniclePage
extends BookPage
## Chronicle: the entries of Game.logs by turn, filtered; the one chosen is told in full
## on the right page, with its place.

const BATCH := 50      # entries listed at first, then added by « Plus ancien »
const FILTERS := [["all", "journal", "Tout", "Toute la partie."], ["war", "attack", "Combats", "Batailles, duels, conquêtes."], ["move", "move", "Voyages", "Voyages, recrutements, ravitaillements."],
	["inf", "influence", "Politique", "Influence et diplomatie."], ["quest", "quest", "Quêtes", "Quêtes, événements et héros."], ["me", "player", "Ma maison", "Ce qui concerne votre maison."]]
const KINDS := {"war": ["battle", "duel", "conquest", "end"], "move": ["move", "recruit", "supply"], "inf": ["influence"], "quest": ["quest", "event", "ether", "hero"]}
const ICONS := {"battle": "attack", "duel": "duel", "conquest": "flag_down", "end": "crown", "move": "move", "recruit": "recruit", "supply": "supply", "influence": "influence",
	"quest": "quest", "event": "warn", "ether": "ether", "hero": "helm", "income": "coin", "mj": "crown"}
const RULES := {"battle": "Bataille", "duel": "Héros", "conquest": "Provinces et conquête", "influence": "Influence", "quest": "Quêtes", "event": "Événements", "ether": "Événements",
	"move": "Héros", "recruit": "Troupes", "supply": "Actions d'Autorité", "hero": "Héros", "end": "Prestige", "income": "Déroulé du tour"}

var filter := "all"
var most := BATCH
var shown: Array[Dictionary] = []   # entries listed, most recent first
var picked := {}                    # the one told on the right


func _init(m: Main) -> void:
	super(m, "journal")


func keeps(l: Dictionary) -> bool:
	if filter == "all":
		return true
	if filter == "me":
		return l.f == main.acting_house or main.game.fname(main.acting_house) in l.m
	return l.k in KINDS[filter]


func fill() -> void:
	var logs: Array = main.game.logs
	if not logs.any(func(l: Dictionary) -> bool: return is_same(l, picked)):   # undo, state received, other game
		var i := logs.find(picked)
		picked = logs[i] if i >= 0 else {}
	if _same_view() and _add_new(logs):
		return
	main.clear_children(left)
	main.clear_children(right)
	main.clear_children(acts)
	shown.clear()
	heading(tr("Chronique"))
	tiles(left, FILTERS, filter, func(k: String) -> void:
		filter = k
		picked = {}
		most = BATCH
		main.windows.refresh())
	_list = scroll(left, 0)
	_head_turn = -1
	_top_line = null
	var turn := -1
	for l: Dictionary in logs:
		if l.k == "turn" or not keeps(l):
			continue
		if shown.size() >= most:
			row(_list, UITheme.SP_3, BoxContainer.ALIGNMENT_CENTER).add_child(CommandTile.make("journal", tr("Plus ancien"), func() -> void:
				most += BATCH
				main.windows.refresh(), tr("Affiche les événements plus anciens.")))
			break
		if l.t != turn:
			turn = l.t
			var h := _turn_line(_list, turn)
			if _top_line == null:
				_top_line = h
				_head_turn = turn
		shown.append(l)
		_entry(_list, l)
	if shown.is_empty():
		text(_list, tr("Rien pour l'instant."), "MutedLabel")
	_tell()
	_top = logs[0] if not logs.is_empty() else {}
	_view = _view_key()


# --- Refresh without rebuilding: the computer plays while the chronicle is open --------------

var _list: VBoxContainer
var _top_line: Control        # line of the most recent turn listed
var _head_turn := -1
var _top: Dictionary = {}   # most recent entry when the list was made
var _view: Array = []


func _view_key() -> Array:
	return [main.game, filter, most, main.acting_house, picked]


func _same_view() -> bool:
	return is_instance_valid(_list) and is_instance_valid(left) and left.is_ancestor_of(_list) and not shown.is_empty() \
		and _view.size() == 5 and is_same(_view[0], main.game) and _view[1] == filter and _view[2] == most and _view[3] == main.acting_house and is_same(_view[4], picked)


## The entries written since: on top of the list, the rest stays. false: the list must be made again.
func _add_new(logs: Array) -> bool:
	var k := -1
	for i in mini(logs.size(), 200):
		if is_same(logs[i], _top):
			k = i
			break
	if k < 0:
		return false
	if k == 0:
		return true
	var fresh: Array[Dictionary] = []
	for i in k:
		var l: Dictionary = logs[i]
		if l.k != "turn" and keeps(l):
			fresh.append(l)
	_top = logs[0]
	if fresh.is_empty():
		return true
	var at := 0
	var turn := -1
	var first: Control = null
	for l: Dictionary in fresh:
		if l.t != turn:
			turn = l.t
			var h := _turn_line(_list, turn)
			_list.move_child(h, at)
			at += 1
			if first == null:
				first = h
		_entry(_list, l)
		_list.move_child(_list.get_child(_list.get_child_count() - 1), at)
		at += 1
	if turn == _head_turn and is_instance_valid(_top_line):   # the old top turn goes on under the new lines
		_top_line.queue_free()
	_top_line = first
	_head_turn = fresh[0].t
	fresh.append_array(shown)
	shown = fresh
	main.clear_children(acts)
	_tools()
	return true


func _turn_line(parent: Node, turn: int) -> Label:
	var h := line(parent, "Tour %d" % turn, "NameLabel")
	h.custom_minimum_size.y = 40.0
	return h


func _entry(parent: Node, l: Dictionary) -> void:
	var r := entry(parent, "Tour %d\n%s" % [l.t, l.m], is_same(l, picked), func() -> void:
		picked = l
		main.windows.refresh())
	r.add_child(Mark.sign(ICONS.get(l.k, "info"), 22.0, "", UITheme.INK_DANGER if l.k in KINDS.war else Color(0, 0, 0, 0)))
	if l.f != "":
		r.add_child(Mark.of_house(l.f, 28.0))
	words(r, l.m)
	if l.f == main.acting_house:
		line(r, "vous", "SmallLabel")


## The entry chosen (the most recent one until then).
func _tell() -> void:
	if picked.is_empty() and not shown.is_empty():
		picked = shown[0]
	if picked.is_empty():
		return
	var g := main.game
	var l := picked
	var head := row(right)
	head.add_child(Mark.sign(ICONS.get(l.k, "info"), 28.0))
	text(head, "Tour %d%s" % [l.t, tr(", à %s") % g.provinces[l.p].name if l.p >= 0 else ""], "HeadingLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if l.p >= 0:
		right.add_child(MapCrop.make(g.provinces[l.p], 90.0 if tight() else (150.0 if compact() else 210.0)))
	var body := scroll(right)
	var fit := func() -> void:   # as wide as the page, known once laid out
		if is_instance_valid(body) and body.size.x > 1.0:
			main.clear_children(body)
			body.add_child(BriefView.make(main.explain.report(l), body.size.x - 4.0, 0.0, main.hints.told))
	body.resized.connect(fit, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_tools()


## Tiles under the entry told: where it took place, the one before, the one after, its rule.
func _tools() -> void:
	var l := picked
	if l.is_empty():
		return
	var i := shown.find_custom(func(e: Dictionary) -> bool: return is_same(e, l))
	var f := acts
	f.add_child(CommandTile.make("map", tr("Voir"), func() -> void:
		main.windows.close()
		main.select_province(l.p, true), tr("Affiche le lieu sur la carte."), "" if l.p >= 0 else tr("Cet événement n'est lié à aucun lieu.")))
	f.add_child(CommandTile.make("prev", tr("Précédent"), _step.bind(i + 1), tr("L'événement d'avant."), "" if i >= 0 and i + 1 < shown.size() else tr("C'est le plus ancien.")))
	f.add_child(CommandTile.make("next", tr("Suivant"), _step.bind(i - 1), tr("L'événement d'après."), "" if i > 0 else tr("C'est le plus récent.")))
	if RULES.has(l.k):
		f.add_child(rule_tile(RULES[l.k]))


func _step(i: int) -> void:
	picked = shown[i]
	main.windows.refresh()
