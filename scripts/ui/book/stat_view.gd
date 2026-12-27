class_name StatView
extends RefCounted
## What the statistics page shows together: readings of every house turn by turn, the turn
## under the cursor and the house pointed at. Charts and table follow its signals.

signal cursor_moved
signal focus_changed

## [key of Game.STATS, name, explanation]
const STATS := [
	["pr", "Prestige", "À la fin du tour 20, la maison qui en a le plus monte sur le trône."],
	["r", "Richesses", "Total au début de chaque tour."],
	["inc", "Revenu", "Richesses gagnées par tour. Une province disputée ne rapporte rien."],
	["prov", "Provinces", "Provinces possédées."],
	["cap", "Capitales", "Vos capitales et celles de vos alliés. Sept donnent la victoire militaire."],
	["units", "Compagnies", "Les vôtres et celles de vos alliés."],
	["force", "Puissance", "Attaque et Défense de toutes vos compagnies, alliés compris."],
	["allies", "Alliances", "Maisons neutres et Curie alliées."],
	["inf", "Influence", "Total des paliers auprès des autres maisons."],
]

var order: Array = []
var hidden := {}         # house -> true: left out of charts, radar and table
var _gid := 0
var names := {}
var me := ""
var over := false
var cur := 0
var pin := ""            # house kept in front
var focus := ""          # house under the mouse, for the moment
var _series := {}        # stat -> house -> readings
var _n := 1


static func name_of(k: String) -> String:
	for s: Array in STATS:
		if s[0] == k:
			return s[1]
	return k


## Name short enough for a narrow column.
static func short_of(k: String) -> String:
	return {"pr": Lang.t("Prest."), "r": Lang.t("Rich."), "inc": Lang.t("Rev."), "prov": Lang.t("Prov."), "cap": Lang.t("Cap."), "units": Lang.t("Comp."), "force": Lang.t("Puiss."), "allies": Lang.t("Alli."), "inf": Lang.t("Infl.")}.get(k, k)


static func ord(n: int) -> String:
	return "1er" if n == 1 else "%dᵉ" % n


## Reads the game again; the cursor keeps its turn, or rests on the last reading at first.
func load_game(g: Game, house: String) -> void:
	var first := g.get_instance_id() != _gid
	if first:
		_gid = g.get_instance_id()
		hidden.clear()
		pin = ""
	order = g.order.duplicate()
	for f: String in order:
		names[f] = g.fname(f)
	me = house
	over = g.over
	if pin == "" or not order.has(pin):
		pin = house
	_series.clear()
	_n = 1
	for s: Array in STATS:
		var per := {}
		for f: String in order:
			var v: Array = Array(Dictionary(g.hist.get(s[0], {})).get(f, [])).duplicate()
			if not g.over:
				v.append(g.stat_now(f, s[0]))
			per[f] = v
			_n = maxi(_n, v.size())
		_series[s[0]] = per
	cur = _n - 1 if first else clampi(cur, 0, _n - 1)


func nm(f: String) -> String:
	return names.get(f, f)


func count() -> int:
	return _n


func on(f: String) -> bool:
	return not hidden.has(f)


## Houses drawn, in the order of the game.
func houses() -> Array:
	return order.filter(on)


## The house drawn thick: under the mouse, else kept in front, else yours, else the first shown.
func shown() -> String:
	for f: String in [focus, pin, me]:
		if f != "" and on(f) and order.has(f):
			return f
	var all := houses()
	return all[0] if not all.is_empty() else me


func toggle_house(f: String) -> void:
	if hidden.has(f):
		hidden.erase(f)
	elif houses().size() > 1:
		hidden[f] = true
	focus_changed.emit()


func show_all() -> void:
	hidden.clear()
	focus_changed.emit()


func value(k: String, f: String, i: int) -> int:
	var v: Array = _series[k][f]
	return int(v[clampi(i, 0, v.size() - 1)]) if not v.is_empty() else 0


func lead(k: String, i: int) -> int:
	var best := 0
	for f: String in order:
		best = maxi(best, value(k, f, i))
	return best


func rank(k: String, f: String, i: int) -> int:
	var mine := value(k, f, i)
	var r := 1
	for o: String in order:
		r += 1 if value(k, o, i) > mine else 0
	return r


## "début du tour 13", "maintenant" or "fin de la partie".
func when(i: int) -> String:
	if i == _n - 1:
		return tr("fin de la partie") if over else tr("maintenant")
	return tr("début du tour %d") % (i + 1)


func short_when(i: int) -> String:
	if i == _n - 1:
		return tr("fin") if over else tr("maintenant")
	return tr("tour %d") % (i + 1)


func set_cursor(i: int) -> void:
	i = clampi(i, 0, _n - 1)
	if i != cur:
		cur = i
		cursor_moved.emit()


func set_focus(f: String) -> void:
	if f != focus:
		focus = f
		focus_changed.emit()


func set_pin(f: String) -> void:
	pin = f
	focus_changed.emit()


## Dye of a house on vellum.
static func dye(f: String) -> Color:
	return UITheme.readable(Look.map_col(f), UITheme.VELLUM, 3.0)
