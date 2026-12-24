class_name ChroniclePage
extends BookPage
## Chronicle: the entries of Game.logs by turn, filtered; the one chosen is told in full
## on the right page, with its place.

const BATCH := 50      # entries listed at first, then added by « Plus ancien »
const FILTERS := [["all", "journal", "Tout", "Toute la partie."], ["war", "attack", "Combats", "Batailles, duels, conquêtes."], ["move", "move", "Marches", "Marches, recrues, ravitaillement."],
	["inf", "influence", "Faveurs", "Influence et diplomatie."], ["quest", "quest", "Quêtes", "Quêtes, événements et héros."], ["me", "player", "Les miens", "Ce qui touche votre maison."]]
const KINDS := {"war": ["battle", "duel", "conquest", "end"], "move": ["move", "recruit", "supply"], "inf": ["influence"], "quest": ["quest", "event", "ether", "hero"]}
const ICONS := {"battle": "attack", "duel": "duel", "conquest": "flag_down", "end": "crown", "move": "move", "recruit": "recruit", "supply": "supply", "influence": "influence",
	"quest": "quest", "event": "warn", "ether": "ether", "hero": "helm", "income": "coin", "mj": "crown"}
const RULES := {"battle": "Bataille", "duel": "Héros", "conquest": "Provinces et conquête", "influence": "Influence", "quest": "Quêtes", "event": "Événements", "ether": "Événements",
	"move": "Actions d'Autorité", "recruit": "Troupes", "supply": "Actions d'Autorité", "hero": "Héros", "end": "Prestige", "income": "Déroulé du tour"}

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
	main.clear_children(left)
	main.clear_children(right)
	shown.clear()
	var logs: Array = main.game.logs
	if not logs.any(func(l: Dictionary) -> bool: return is_same(l, picked)):   # undo, state received, other game
		var i := logs.find(picked)
		picked = logs[i] if i >= 0 else {}
	line(left, "Chronique", "ScreenLabel")
	tiles(left, FILTERS, filter, func(k: String) -> void:
		filter = k
		picked = {}
		most = BATCH
		main.windows.refresh())
	var list := scroll(left, 0)
	var turn := -1
	for l: Dictionary in main.game.logs:
		if l.k == "turn" or not keeps(l):
			continue
		if shown.size() >= most:
			row(list, UITheme.SP_3, BoxContainer.ALIGNMENT_CENTER).add_child(CommandTile.make("journal", "Plus ancien", func() -> void:
				most += BATCH
				main.windows.refresh(), "Montre la suite de la chronique."))
			break
		if l.t != turn:
			turn = l.t
			line(list, "Tour %d" % turn, "NameLabel").custom_minimum_size.y = 40.0
		shown.append(l)
		_entry(list, l)
	if shown.is_empty():
		text(list, "Rien à raconter pour l'instant.", "MutedLabel")
	_tell()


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
	text(head, "Tour %d%s" % [l.t, ", à %s" % g.provinces[l.p].name if l.p >= 0 else ""], "HeadingLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if l.p >= 0:
		right.add_child(MapCrop.make(g.provinces[l.p], 150.0 if compact() else 210.0))
	var body := scroll(right)
	var told: String = l.d if l.d != "" else l.m
	body.add_child(main.hints.rich(main.hints.link_terms(Icons.rich(Widgets.lore(told.replace("[", "[lb]")), 18, true))))
	var i := shown.find_custom(func(e: Dictionary) -> bool: return is_same(e, l))
	var f := row(right, UITheme.SP_4)
	f.add_child(CommandTile.make("map", "Voir", func() -> void:
		main.windows.close()
		main.select_province(l.p, true), "Montre le lieu sur la carte.", "" if l.p >= 0 else "Cela ne s'est passé nulle part en particulier."))
	f.add_child(CommandTile.make("prev", "Avant", _step.bind(i + 1), "Ce qui s'est passé juste avant.", "" if i >= 0 and i + 1 < shown.size() else "C'est la plus ancienne."))
	f.add_child(CommandTile.make("next", "Après", _step.bind(i - 1), "Ce qui s'est passé juste après.", "" if i > 0 else "C'est la plus récente."))
	if RULES.has(l.k):
		f.add_child(rule_tile(RULES[l.k]))


func _step(i: int) -> void:
	picked = shown[i]
	main.windows.refresh()
