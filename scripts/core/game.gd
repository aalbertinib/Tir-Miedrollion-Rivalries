class_name Game
extends RefCounted
## Tir-Miedrollion : Rivalries rules engine. No display code here: the UI and the AI
## call these functions. The *_reason() functions return "" if the action
## is possible, otherwise the reason it is refused.
var rng := RandomNumberGenerator.new()
var turn := 1
var order: Array = []
var cur := 0
var humans := {}
var provinces: Array = []
var regions: Array = []
var units: Array = []
var heroes: Array = []
var players := {}
var allies := {}   # neutral house / curie -> allied player ("" if none)
var alive := {}    # neutral house / curie -> still independent
var fallen := {}   # neutral house / curie no longer independent -> player who took or integrated it
var quests: Array = []
var ether_prov := -1
var logs: Array = []
const LOG_MAX := 400    # entries kept in the log (most recent first)
## Entries added to the log by this instance (not in the state or the save):
## the online host sends each client only the new entries (main.net_sync.push).
var log_seq := 0
var popups: Array = []  # {title, text, kind, prov} to show to the human player
var next_id := 1
var over := false
var winner := ""
var win_reason := ""
var move_order := {}    # {"budget": 3, "ids": {uid: true}}
var active_hero := -1
var hap := 0            # hero actions left for active_hero
var fired := {}         # turn of GameData.EVENTS -> true once the event has happened
var pr_hist := {}       # player house -> Prestige at the start of each turn (index = turn − 1), then at the end
var hist := {}          # statistic (STATS) -> player house -> values, same indices as pr_hist
var dice_wait := false      # turn order being rolled, die by die (order_roll): the game waits
var dice_slots: Array = []   # during that roll: groups of houses in order, to be separated if > 1
var start_rolls: Array = []  # turn-order roll: [{group: [houses], rolls: {house: 11..66}, dice: {house: [d6, d6]}}], in the order of the rolls
var truces := {}        # "a|b" (houses sorted) -> {"until": last turn, "kind": "truce" or "pact"}
var sym := {}           # "a>b" -> how house a feels about b, -5..5
var learn_camp := -1    # learning game: the Routiers' province, where the first battle is always won (not saved)
var tally := {}         # player house -> {TALLY key: count}: battles, duels, conquests…
## Statistics recorded every turn (see stat_now); the display names them.
const STATS := ["pr", "r", "inc", "prov", "cap", "units", "force", "allies", "inf"]
## Game counters: battles won / drawn / lost, duels won / lost,
## regions conquered, recruitments, companies lost and destroyed on the enemy side.
const TALLY := ["bw", "bd", "bl", "dw", "dl", "conq", "rec", "lost", "kill"]


# --- Setup -------------------------------------------------------------------

## human_heroes: house played by a human -> its 2 hero types ({}: computer only).
## dice_live: the turn order is not rolled here; each die is rolled when it is thrown
## (order_roll), and the last one opens the game (dice_wait false). Otherwise: at once.
func setup(human_heroes: Dictionary, seed_v: int = 0, dice_live := false) -> void:
	if seed_v != 0:
		rng.seed = seed_v
	else:
		rng.randomize()
	_build_map()
	order = GameData.PLAYERS.duplicate()
	for f: String in GameData.FACTIONS:
		var k: String = GameData.FACTIONS[f].kind
		if k == "neutral" or k == "curie":
			allies[f] = ""
			alive[f] = true
	for pid: String in order:
		humans[pid] = human_heroes.has(pid)
		var types: Array = human_heroes[pid] if human_heroes.has(pid) else _random_heroes()
		var cap: int = capital_of(pid)
		var P := {"r": 0, "pr": 0, "acts": 3, "activ": 1, "traded": false, "inf": {}, "rec": [],
			"pending": [], "flags": {}, "cha_used": false, "ether_used": false}
		for f: String in allies:
			P.inf[f] = 0
		players[pid] = P
		for t: Variant in GameData.PLAYER_START:
			_spawn(t, pid, cap)
		for t: Variant in types:
			_spawn_hero("%s de %s" % [GameData.HERO_TYPES[t].n, fname(pid)], t, pid, cap)
		_auto_assign(pid, cap)
	for f: String in GameData.NEUTRAL_START:
		var s: Dictionary = GameData.NEUTRAL_START[f]
		var cap: int = capital_of(f)
		for t: Variant in s.units:
			_spawn(t, f, cap)
		if s.hero.size() == 2:
			_spawn_hero(s.hero[0], s.hero[1], f, cap)
	log_msg("La partie commence. Vous avez 20 tours pour conquérir le trône d'Almyr.")
	if dice_live:
		order_dice_open()
		return
	var lines := _roll_order()
	log_msg("Ordre du tour : %s." % ", ".join(order.map(fname)), "", -1, "turn", "\n".join(lines))
	begin_round()
	begin_turn()


# --- Turn order, die by die ---------------------------------------------------
## Same rule as _roll_order, but each die is rolled only when it is thrown:
## a house's player throws their own (online, on their own screen), nobody else.
## dice_slots: the order under construction, from first place to last; each
## slot is a group of houses still to be separated (a single one: its place is fixed).
## The roll in progress is start_rolls[-1]; it separates the first slot with several houses.

func order_dice_open() -> void:
	dice_wait = true
	dice_slots = [order.duplicate()]
	start_rolls = [{"group": order.duplicate(), "rolls": {}, "dice": {}}]


## Houses of the roll in progress ([]: order fixed).
func order_dice_group() -> Array:
	return start_rolls[-1].group if dice_wait and not start_rolls.is_empty() else []


func order_roll_reason(pid: String) -> String:
	if not dice_wait:
		return "L'ordre du tour est déjà fixé."
	if not order_dice_group().has(pid):
		return "Cette maison ne participe pas à ce lancer."
	if start_rolls[-1].rolls.has(pid):
		return "Ce dé a déjà été lancé."
	return ""


## Throws pid's two dice. The last throw of a roll separates them: ties re-roll
## among themselves, or, everything being separated, the order is fixed and turn 1 opens.
## Returns the score rolled (0: refused).
func order_roll(pid: String) -> int:
	if order_roll_reason(pid) != "":
		return 0
	var R: Dictionary = start_rolls[-1]
	var v := 0
	if R.has("dice"):
		R.dice[pid] = _two_dice()
		v = _score(R.dice[pid])
	else:   # roll begun in a save from before the second die
		v = rng.randi_range(1, 6)
	R.rolls[pid] = v
	if R.rolls.size() < R.group.size():
		return v
	# roll complete: its slot splits, from the highest face to the lowest
	var at := dice_slots.find(R.group)
	var faces: Array = R.rolls.values()
	faces.sort()
	faces.reverse()
	var parts := []
	for f: Variant in faces:
		var tied: Array = R.group.filter(func(p: Variant) -> bool: return R.rolls[p] == f)
		if not parts.has(tied):
			parts.append(tied)
	dice_slots.remove_at(at)
	for i in parts.size():
		dice_slots.insert(at + i, parts[i])
	for slot: Array in dice_slots:
		if slot.size() > 1:   # next tie to re-roll
			start_rolls.append({"group": slot.duplicate(), "rolls": {}, "dice": {}})
			return v
	_order_fixed()
	return v


## All the remaining dice, rolled from here (dice table not shown, game resumed mid-roll).
func order_roll_all() -> void:
	var guard := 0
	while dice_wait and guard < 200:
		guard += 1
		for pid: Variant in order_dice_group():
			order_roll(pid)


## Learning game: pid plays first (no dice), Routiers camp in a free province of pid's
## next to its capital. Returns that province (-1 if none).
func setup_learning(human_heroes: Dictionary, pid: String, seed_v := 0) -> int:
	setup(human_heroes, seed_v, true)
	dice_wait = false
	dice_slots = []
	start_rolls = []
	order.erase(pid)
	order.push_front(pid)
	cur = 0
	var cap := capital_of(pid)
	var near: Array = provinces[cap].adj.filter(func(p: Variant) -> Variant: return units_in(p).is_empty() and heroes_in(p).is_empty())
	near.sort_custom(func(a: Variant, b: Variant) -> bool: return int(provinces[a].owner != pid) * 10000 + a < int(provinces[b].owner != pid) * 10000 + b)
	var camp: int = near[0] if not near.is_empty() else -1
	learn_camp = camp
	if camp >= 0:
		_spawn("rout", "routiers", camp)
		log_msg("Des Routiers campent à %s." % provinces[camp].name, "", camp, "event")
	log_msg("Ordre du tour : %s." % ", ".join(order.map(fname)), "", -1, "turn")
	begin_round()
	begin_turn()
	return camp


func _order_fixed() -> void:
	order = []
	for slot: Array in dice_slots:
		order.append_array(slot)
	dice_wait = false
	dice_slots = []
	var lines := []
	for i in start_rolls.size():
		var R: Dictionary = start_rolls[i]
		lines.append(("Lancer : " if i == 0 else "Relance : ") + ", ".join(R.group.map(func(p: Variant) -> Variant: return _roll_text(R, p))))
	log_msg("Ordre du tour : %s." % ", ".join(order.map(fname)), "", -1, "turn", "\n".join(lines))
	begin_round()
	begin_turn()


## « Calande 4, départage 5 »; a save from before the second die: one face.
func _roll_text(R: Dictionary, pid: String) -> String:
	var d: Array = R.get("dice", {}).get(pid, [])
	return "%s %d" % [fname(pid), R.rolls[pid]] if d.size() != 2 else "%s %d, départage %d" % [fname(pid), d[0], d[1]]


## First die decides, the second breaks its ties: 4 then 5 scores 45.
static func _score(pair: Array) -> int:
	return pair[0] * 10 + pair[1]


func _two_dice() -> Array:
	return [rng.randi_range(1, 6), rng.randi_range(1, 6)]


## Turn order rolled with dice: each house throws two dice, ranked by the first,
## then the second; houses still tied re-roll among themselves.
## Stores the result in order, each roll in start_rolls (main.gd's dice table
## replays them), and returns the roll details (one line per roll).
func _roll_order() -> Array:
	var lines := []
	start_rolls = []
	order = _rank_by_dice(order, lines, 1)
	return lines


func _rank_by_dice(group: Array, lines: Array, depth: int) -> Array:
	var rolls := {}
	var dice := {}
	var parts := []
	for pid: Variant in group:
		dice[pid] = _two_dice()
		rolls[pid] = _score(dice[pid])
	var R := {"group": group.duplicate(), "rolls": rolls.duplicate(), "dice": dice}
	start_rolls.append(R)
	for pid: Variant in group:
		parts.append(_roll_text(R, pid))
	lines.append(("Lancer : " if depth == 1 else "Relance : ") + ", ".join(parts))
	var faces: Array = rolls.values()
	faces.sort()
	faces.reverse()
	var out := []
	var seen := {}
	for v: Variant in faces:
		if seen.has(v):
			continue
		seen[v] = true
		var tied: Array = group.filter(func(pid: String) -> bool: return rolls[pid] == v)
		out.append_array(tied if tied.size() == 1 else _rank_by_dice(tied, lines, depth + 1))
	return out


func _random_heroes() -> Array:
	var all := ["dip", "str", "cha"]
	all.remove_at(rng.randi_range(0, 2))
	return all


func _build_map() -> void:
	var by_name := {}
	for ri in GameData.REGIONS.size():
		var R: Dictionary = GameData.REGIONS[ri]
		var reg := {"id": R.id, "name": R.name, "fac": R.fac, "provs": [], "capital": -1}
		for i: int in R.provs.size():
			var nm: String = R.provs[i]
			var p := {"id": provinces.size(), "name": nm, "region": ri, "capital": i == 0,
				"pos": MapData.PROV[nm].token, "owner": R.fac, "inc": 2 if (i == 0 or nm in GameData.RICH) else 1, "adj": []}
			provinces.append(p)
			reg.provs.append(p.id)
			by_name[nm] = p.id
		reg.capital = reg.provs[0]
		regions.append(reg)
	for pair: Variant in MapData.ADJ:
		_link(by_name[pair[0]], by_name[pair[1]])


func _link(a: int, b: int) -> void:
	if not provinces[a].adj.has(b):
		provinces[a].adj.append(b)
		provinces[b].adj.append(a)


func _spawn(t: String, f: String, p: int) -> Dictionary:
	var u := {"id": next_id, "type": t, "fac": f, "prov": p, "dis": false, "coh": 5, "moves": 0, "abroad": false}
	next_id += 1
	units.append(u)
	return u


func _spawn_hero(nm: String, t: String, f: String, p: int) -> Dictionary:
	var h := {"id": next_id, "name": nm, "type": t, "fac": f, "prov": p, "cb": 0, "pb": 0, "pv": 3, "moves": 0, "did": []}
	next_id += 1
	heroes.append(h)
	return h


# --- Queries -----------------------------------------------------------------

func fname(f: String) -> String:
	return GameData.FACTIONS[f].n


## Name inside a sentence, with its article when it has one: « la Curie », « les Routiers », « Ceste ».
func the(f: String) -> String:
	return {"curie": "la Curie", "routiers": "les Routiers"}.get(f, fname(f))


## Name as a heading: « Maison Ceste », « La Curie », « Routiers ».
func house_name(f: String) -> String:
	return fname(f) if kind(f) in ["curie", "routiers"] else "Maison %s" % fname(f)


func kind(f: String) -> String:
	return GameData.FACTIONS[f].kind


func cur_pid() -> String:
	return order[cur]


func is_human_turn() -> bool:
	return not over and humans.get(cur_pid(), false)


## Who commands the troops of faction f (an ally commands the neutrals).
func ctrl(f: String) -> String:
	var a: String = allies.get(f, "")
	return a if a != "" else f


func capital_of(f: String) -> int:
	for r: Dictionary in regions:
		if r.fac == f:
			return r.capital
	return -1


func unit(id: int) -> Dictionary:
	for u: Dictionary in units:
		if u.id == id:
			return u
	return {}


func hero(id: int) -> Dictionary:
	for h: Dictionary in heroes:
		if h.id == id:
			return h
	return {}


## Renaming a hero: cosmetic, free, on your turn, your own heroes only.
const HERO_NAME_MAX := 24


func rename_hero_reason(pid: String, hid: int, name: String) -> String:
	if over:
		return "La partie est finie."
	var h := hero(hid)
	if h.is_empty() or ctrl(h.fac) != pid:
		return "Ce héros n'est pas à vous."
	var n := name.strip_edges()
	if n == "":
		return "Indiquez un nom."
	if n.length() > HERO_NAME_MAX:
		return "Nom trop long : %d caractères au plus." % HERO_NAME_MAX
	return ""


func rename_hero(pid: String, hid: int, name: String) -> bool:
	if rename_hero_reason(pid, hid, name) != "":
		return false
	var h := hero(hid)
	var old: String = h.name
	h.name = name.strip_edges()
	if h.name != old:
		log_msg("%s s'appelle désormais %s." % [old, h.name], pid)
	return true


func units_in(p: int) -> Array:
	return units.filter(func(u: Variant) -> bool: return u.prov == p)


func heroes_in(p: int) -> Array:
	return heroes.filter(func(h: Variant) -> bool: return h.prov == p)


func hostile_in(p: int, c: String) -> Array:
	return units.filter(func(u: Variant) -> bool: return u.prov == p and ctrl(u.fac) != c)


## A hero activation is left to pid this turn (one left and a hero to spend it on).
func hero_activation_left(pid: String) -> bool:
	return players[pid].activ > 0 and heroes.any(func(h: Variant) -> bool: return h.fac == pid)


func own_units(c: String) -> Array:
	return units.filter(func(u: Variant) -> bool: return ctrl(u.fac) == c)


func owned_capitals(pid: String) -> Array:
	return provinces.filter(func(p: Variant) -> bool: return p.capital and p.owner == pid).map(func(p: Variant) -> Variant: return p.id)


## Province p changes hands. A capital keeps its rank among the takings ("taken"; older saves
## lack it), so that a house can be shown its latest one.
func _hand_over(p: int, to: String) -> void:
	var pr: Dictionary = provinces[p]
	if pr.capital and pr.owner != to:
		pr["taken"] = provinces.reduce(func(n: int, q: Dictionary) -> int: return maxi(n, int(q.get("taken", 0))), 0) + 1
	pr.owner = to


## Player houses, highest Prestige first; ties in turn order.
func ranked() -> Array[String]:
	var out: Array[String] = []
	out.assign(order)
	out.sort_custom(func(a: String, b: String) -> bool:
		return players[a].pr > players[b].pr or players[a].pr == players[b].pr and order.find(a) < order.find(b))
	return out


## Capitals of pid: its own if it still holds it, then from the latest taken to the oldest.
func capitals_in_order(pid: String) -> Array:
	var home := capital_of(pid)
	var caps := owned_capitals(pid)
	caps.sort_custom(func(a: int, b: int) -> bool:
		if (a == home) != (b == home):
			return a == home
		var ta := int(provinces[a].get("taken", 0))
		var tb := int(provinces[b].get("taken", 0))
		return a < b if ta == tb else ta > tb)
	return caps


func owned_provinces(pid: String) -> Array:
	return provinces.filter(func(p: Variant) -> bool: return p.owner == pid).map(func(p: Variant) -> Variant: return p.id)


func status(p: int, c: String) -> String:
	var o: String = provinces[p].owner
	if o == c:
		return "Disputée" if not hostile_in(p, c).is_empty() else "Contrôlée"
	if (kind(o) == "neutral" or kind(o) == "curie") and ctrl(o) == c:
		return "Alliée"
	if kind(o) == "neutral" or kind(o) == "curie":
		return "Neutre"
	return "Adverse"


## Prestige change, counted by source for the top bar's detail (players[pid].pr_src).
func _gain_pr(pid: String, n: int, src: String) -> void:
	var P: Dictionary = players[pid]
	P.pr += n
	if not P.has("pr_src"):
		P["pr_src"] = {}
	P.pr_src[src] = P.pr_src.get(src, 0) + n


func income(pid: String) -> int:
	var t := 0
	for p: Dictionary in provinces:
		if p.owner == pid and hostile_in(p.id, pid).is_empty():
			t += p.inc
	return t


func capitals_for_victory(pid: String) -> int:
	var n := 0
	for p: Dictionary in provinces:
		if p.capital and (p.owner == pid or ((kind(p.owner) == "neutral" or kind(p.owner) == "curie") and allies.get(p.owner, "") == pid)):
			n += 1
	return n


func allies_of(pid: String) -> int:
	var n := 0
	for f: String in allies:
		if allies[f] == pid:
			n += 1
	return n


func max_pv(h: Dictionary) -> int:
	return 3 + h.pb


func comb(h: Dictionary) -> int:
	return GameData.HERO_TYPES[h.type].c + h.cb


func strength(list: Array, key: String) -> int:
	var t := 0
	for u: Variant in list:
		t += stat_of(u, key)
	return t


## Attack ("a") or Defence ("d") of a company as it stands, Cohésion counted.
func stat_of(u: Dictionary, key: String) -> int:
	return maxi(0, GameData.UNITS[u.type][key] - coh_penalty(u, key))


## Cohésion of a company (5 at full strength); saves without the key read the old « désorganisée ».
func coh_of(u: Dictionary) -> int:
	return u.get("coh", GameData.COH_MAX - (1 if u.get("dis", false) else 0))


## Stat lost to damage, cumulative: 4 −1 Attack, 3 −1 Defence, 2 −1 Attack, 1 −1 Defence.
func coh_penalty(u: Dictionary, key: String) -> int:
	var c := coh_of(u)
	if key == "a":
		return (1 if c <= 4 else 0) + (1 if c <= 2 else 0)
	return (1 if c <= 3 else 0) + (1 if c <= 1 else 0)


func _set_coh(u: Dictionary, v: int) -> void:
	u["coh"] = clampi(v, 0, GameData.COH_MAX)
	u["dis"] = u["coh"] < GameData.COH_MAX


## p: province concerned (-1 if none). k: kind ("battle", "move"…).
## d: full detail (several lines) when m is a summary.
## roll: dice of a fight, for the screen (FightDice): dice, houses a and b, their names na and
## nb in a duel, forces fa and fb, outcome out, win (1: a, -1: b, 0: nobody).
func log_msg(m: String, who: String = "", p := -1, k := "", d := "", roll := {}) -> void:
	var l := {"t": turn, "m": m, "f": who, "p": p, "k": k, "d": d}
	if not roll.is_empty():
		l["roll"] = roll
	logs.push_front(l)
	log_seq += 1
	if logs.size() > LOG_MAX:
		logs.resize(LOG_MAX)


## kind: "event", "end", "quest", "conquest", "battle", "duel", "influence".
## prov: province concerned (-1 if none).
## to: houses the message is addressed to ([]: all human players).
func popup(title: String, text: String, popup_kind := "info", prov := -1, to: Array = []) -> void:
	var mood := Flavour.pick(popup_kind, "%d %s" % [turn, text])
	popups.append({"title": title, "text": text + ("\n" + mood if mood != "" else ""), "kind": popup_kind, "prov": prov, "to": to})


func involves_human(a: String, b: String = "") -> bool:
	return humans.get(a, false) or humans.get(b, false)


## Human houses among those given (recipients of a message).
func humans_among(list: Array) -> Array:
	return list.filter(func(f: Variant) -> Variant: return humans.get(f, false))


## Is message p addressed to house pid?
## « 1 compagnie », « 3 compagnies »: n, then each word of `words` with an « s » when n > 1
## (words already ending in s, x or z, and « déjà », stay as they are).
static func nb(n: int, words: String) -> String:
	if n <= 1:
		return "%d %s" % [n, words]
	var out := []
	for w in words.split(" "):
		out.append(w if w == "déjà" or w[-1] in ["s", "x", "z"] else w + "s")
	return "%d %s" % [n, " ".join(out)]


static func popup_for(p: Dictionary, pid: String) -> bool:
	var to: Array = p.get("to", [])
	return to.is_empty() or to.has(pid)


# --- Full state (network game) ------------------------------------------------

const STATE_KEYS := ["turn", "order", "cur", "humans", "provinces", "regions", "units", "heroes",
	"players", "allies", "alive", "fallen", "quests", "ether_prov", "logs", "popups", "next_id", "over",
	"winner", "win_reason", "move_order", "active_hero", "hap", "fired", "pr_hist", "hist", "tally", "start_rolls", "dice_wait", "dice_slots", "truces", "sym"]


## State keys this version does not know (from a newer save: load_saved), written back unchanged.
var extra := {}


## Copy of the whole game state (plain types only: sendable over the network).
func to_state() -> Dictionary:
	var s := extra.duplicate(true)
	for k: Variant in STATE_KEYS:
		var v: Variant = get(k)
		s[k] = v.duplicate(true) if v is Array or v is Dictionary else v
	return s


## Replaces the state with the one received from the host. The client plays no action
## on it: it uses it to display and to ask the *_reason() functions.
func load_state(s: Dictionary) -> void:
	for k: Variant in STATE_KEYS:
		if s.has(k):
			set(k, s[k])
	for p: Dictionary in provinces:   # token spots follow the current map, also in older saves
		if MapData.PROV.has(p.name):
			p.pos = MapData.PROV[p.name].token


## From a save: load_state, and the unknown keys are kept for the next save.
func load_saved(s: Dictionary) -> void:
	load_state(s)
	extra = {}
	for k: Variant in s:
		if not k in STATE_KEYS:
			extra[k] = s[k]


## A saved state load_state can take: known keys of the right type, provinces of the current map.
## n > 0: a state from the host that may leave the provinces out (the map has n of them).
static func state_ok(s: Dictionary, n := 0) -> bool:
	var ref := Game.new()
	for k: Variant in STATE_KEYS:
		if s.has(k) and typeof(s[k]) != typeof(ref.get(k)):
			return false
	var provs: Variant = s.get("provinces", [])
	if n == 0 or s.has("provinces"):
		if provs.size() != MapData.PROV.size() or not provs.all(_prov_shape_ok):
			return false
		n = provs.size()
	var pieces: Array = s.get("units", []) + s.get("heroes", [])
	return pieces.all(func(u: Variant) -> bool: return _piece_shape_ok(u, n))


static func _prov_shape_ok(p: Variant) -> bool:
	return p is Dictionary and MapData.PROV.has(p.get("name", "")) and p.get("owner") is String \
		and p.get("adj") is Array and p.get("capital") is bool and p.get("id") is int \
		and p.adj.all(func(a: Variant) -> bool: return a is int and a >= 0 and a < MapData.PROV.size())


static func _piece_shape_ok(u: Variant, n: int) -> bool:
	return u is Dictionary and u.get("id") is int and u.get("fac") is String and u.get("type") is String \
		and u.get("prov") is int and u.prov >= 0 and u.prov < n


## Graph distances from `from`, ignoring troops.
func dist_map(from: int) -> Dictionary:
	var d := {from: 0}
	var q := [from]
	while not q.is_empty():
		var p: int = q.pop_front()
		for n: Variant in provinces[p].adj:
			if not d.has(n):
				d[n] = d[p] + 1
				q.push_back(n)
	return d


# --- Turn sequence -----------------------------------------------------------

func begin_round() -> void:
	_note_prestige(turn - 1)
	log_msg("— Tour %d —" % turn, "", -1, "turn")
	quests = quests.filter(func(q: Variant) -> bool: return not q.closed and turn <= quest_end(q))
	if turn % 3 == 0:
		_new_quest()
	_diplomacy_round()
	if turn == GameData.THIRD_HERO_TURN:
		_third_heroes()
	if GameData.EVENTS.has(turn) and not fired.has(turn):
		fire_event(turn)
	for f: String in alive:
		if alive[f] and kind(f) == "neutral" and units.filter(func(u: Variant) -> bool: return u.fac == f).is_empty():
			var cap := capital_of(f)
			if provinces[cap].owner == f and hostile_in(cap, ctrl(f)).is_empty():
				_spawn("dhuir", f, cap)
				log_msg("%s n'a plus de troupes et recrute un Clan Dhuir à %s." % [fname(f), provinces[cap].name], f, cap, "recruit")


## Triggers the event scheduled for turn t (GameData.EVENTS), once per game.
func fire_event(t: int) -> void:
	fired[t] = true
	var e: Array = GameData.EVENTS.get(t, GameData.EVENTS_SPARE.get(t, []))
	if t == 5:
		_event_routiers()
	elif t == 10:
		_event_ether()
	elif t == 7:
		for pid: String in order:
			players[pid].r += 3
	elif t == 13:
		for pid: String in order:
			players[pid].r = maxi(0, players[pid].r - 2)
	elif t == 18:
		for pid: String in order:
			for h: Dictionary in heroes:
				if h.fac == pid and h.get("items", []).size() < GameData.ITEM_MAX:
					_quest_item(h)
					break
	log_msg("Événement : %s. %s" % [e[0], e[1]], "", ether_prov if t == 10 else -1, "event")
	popup("Tour %d · %s" % [turn, e[0]], e[1] + ("\nProvince concernée : %s." % provinces[ether_prov].name if t == 10 else ""), "event", ether_prov if t == 10 else -1)


func begin_turn() -> void:
	var pid := cur_pid()
	var P: Dictionary = players[pid]
	P.acts = 3
	P.activ = 1
	P.traded = false
	P.rec = []
	P.cha_used = false
	move_order = {}
	active_hero = -1
	hap = 0
	for u: Dictionary in units:
		if ctrl(u.fac) == pid:
			u.moves = 0
			if u.get("stuck", false) and not heroes_in(u.prov).filter(func(h: Variant) -> bool: return h.fac == pid).is_empty():
				u.erase("stuck")
	for h: Dictionary in heroes:
		if h.fac == pid:
			h.moves = 0
			h["did"] = []
	var inc := income(pid)
	P.r += inc
	_deploy(pid)
	var n := 0
	for u: Dictionary in units:
		if n < 3 and u.dis and u.fac != pid and ctrl(u.fac) == pid:
			_set_coh(u, coh_of(u) + 1)
			n += 1
	log_msg("%s encaisse %d R (total %d)." % [fname(pid), inc, P.r], pid, -1, "income")


func end_turn() -> void:
	if over:
		return
	var pid := cur_pid()
	close_orders()
	if capitals_for_victory(pid) >= GameData.CAPITAL_MAJORITY:
		_win(pid, "Victoire militaire : %s tient %d capitales sur 12." % [fname(pid), capitals_for_victory(pid)])
		return
	cur += 1
	if cur >= order.size():
		cur = 0
		turn += 1
		if turn > GameData.MAX_TURN:
			_final_scoring()
			return
		begin_round()
	begin_turn()


## Keeps each house's Prestige at index `at` of pr_hist (gaps filled
## with the last known value). Feeds the end-of-game chart.
## Also records each STATS statistic in hist (Statistics window); a
## game from before hist fills its first turns with the current value.
func _note_prestige(at: int) -> void:
	for pid: String in order:
		pr_hist[pid] = _put(pr_hist.get(pid, []), at, players[pid].pr, 0)
		for k: String in STATS:
			var by: Dictionary = hist.get(k, {})
			var v := stat_now(pid, k)
			by[pid] = _put(by.get(pid, []), at, v, v)
			hist[k] = by


func _put(h: Array, at: int, v: int, first: int) -> Array:
	while h.size() < at:
		h.append(h.back() if not h.is_empty() else first)
	if h.size() == at:
		h.append(v)
	else:
		h[at] = v
	return h


## Current value of statistic k (STATS) for house pid.
func stat_now(pid: String, k: String) -> int:
	match k:
		"pr": return players[pid].pr
		"r": return players[pid].r
		"inc": return income(pid)
		"prov": return owned_provinces(pid).size()
		"cap": return capitals_for_victory(pid)
		"units": return own_units(pid).size()
		"force":
			var mine := own_units(pid)
			return strength(mine, "a") + strength(mine, "d")
		"allies": return allies_of(pid)
		"inf":
			var t := 0
			for f: Variant in players[pid].inf:
				t += int(players[pid].inf[f])
			return t
	return 0


## Game counter (TALLY) for a player house; the others do not count.
func _count(pid: String, k: String, n := 1) -> void:
	if not players.has(pid) or n == 0:
		return
	var t: Dictionary = tally.get(pid, {})
	t[k] = int(t.get(k, 0)) + n
	tally[pid] = t


func _win(pid: String, why: String) -> void:
	_note_prestige(turn)
	over = true
	winner = pid
	win_reason = why
	log_msg(why.split("\n")[0], pid, -1, "end", why)
	popup("Fin de partie", why, "end")


func _final_scoring() -> void:
	turn = GameData.MAX_TURN
	var places := order.duplicate()
	places.sort_custom(func(a: Variant, b: Variant) -> bool:
		var pa: int = players[a].pr
		var pb: int = players[b].pr
		if pa != pb:
			return pa > pb
		if allies_of(a) != allies_of(b):
			return allies_of(a) > allies_of(b)
		# Tie not settled by the rules: capitals, provinces, Resources, then turn order.
		var ca := owned_capitals(a).size()
		var cb := owned_capitals(b).size()
		if ca != cb:
			return ca > cb
		var oa := owned_provinces(a).size()
		var ob := owned_provinces(b).size()
		if oa != ob:
			return oa > ob
		if players[a].r != players[b].r:
			return players[a].r > players[b].r
		return order.find(a) < order.find(b))
	var lines := []
	for pid: Variant in places:
		lines.append("%s : %d Prestige" % [fname(pid), players[pid].pr])
	_win(places[0], "Fin du tour 20. %s monte sur le trône d'Almyr.\n\n%s" % [fname(places[0]), "\n".join(lines)])


func close_orders() -> void:
	if not move_order.is_empty() and move_order.ids.is_empty():
		players[cur_pid()].acts += 1  # march order opened but nothing moved: refunded
	move_order = {}
	active_hero = -1
	hap = 0


func _spend_act(pid: String) -> void:
	close_orders()
	players[pid].acts -= 1


func _deploy(pid: String) -> void:
	var P: Dictionary = players[pid]
	var keep := []
	for pd: Variant in P.pending:
		var dest := -1
		if provinces[pd.cap].owner == pid and hostile_in(pd.cap, pid).is_empty():
			dest = pd.cap
		else:
			for c: Variant in owned_capitals(pid):
				if hostile_in(c, pid).is_empty():
					dest = c
					break
		if dest < 0:
			keep.append(pd)
		else:
			var nu := _spawn(pd.type, pid, dest)
			if pd.get("garrison", false):
				nu["garrison"] = true
			else:
				_auto_assign(pid, dest)
			log_msg("%s : une compagnie arrive à %s, %s." % [fname(pid), provinces[dest].name, GameData.UNITS[pd.type].n], pid, dest, "recruit")
	P.pending = keep


# --- Events and quests -------------------------------------------------------

func _quest_pool() -> Array:
	return provinces.filter(func(p: Variant) -> bool: return not p.capital).map(func(p: Variant) -> Variant: return p.id)


func _new_quest() -> void:
	@warning_ignore("integer_division")
	var q := {"ann": turn, "closed": false, "done": [], "kind": "prov" if (turn / 3) % 2 == 1 else "duel", "prov": -1, "req": "", "title": "", "text": ""}
	if q.kind == "prov":
		# a named quest (GameData.QUESTS) in a province with no open quest; else a plain one
		var named := []
		for pr: Dictionary in provinces:
			if GameData.QUESTS.has(pr.name) and not quests.any(func(o: Variant) -> bool: return o.kind == "prov" and not o.closed and o.prov == pr.id):
				for nq: Variant in GameData.QUESTS[pr.name]:
					named.append([pr.id, nq])
		if not named.is_empty():
			var pick: Array = named[rng.randi_range(0, named.size() - 1)]
			q.prov = pick[0]
			q.title = pick[1][0]
			q.text = pick[1][1]
			q.req = pick[1][2]
		else:
			var pool := _quest_pool()
			q.prov = pool[rng.randi_range(0, pool.size() - 1)]
			q.req = ["dip", "str", "cha"][rng.randi_range(0, 2)]
		if (turn / 3) % 4 == 1 and not order.is_empty():
			_secret_quests()
			return
		var t := "%sQuête de province : envoyez %s à %s et dépensez 2 actions de héros. 1re maison : +3 Prestige ; 2e : +2." % [quest_head(q), quest_who(q.req), provinces[q.prov].name]
		log_msg(t, "", q.prov, "quest")
		popup("Tour %d · Nouvelle quête" % turn, t, "quest", q.prov)
	else:
		q.title = GameData.DUEL_QUEST[0]
		q.text = GameData.DUEL_QUEST[1] % GameData.DUEL_QUEST_MIN_COMB
		var t := "%sQuête de duel : +2 Prestige à la première maison qui bat en duel un héros d'au moins %d de Combativité." % [quest_head(q), GameData.DUEL_QUEST_MIN_COMB]
		log_msg(t, "", -1, "quest")
		popup("Tour %d · Nouvelle quête" % turn, t, "quest")
	quests.append(q)


## One secret quest per house, each in its own province: only that house sees it.
func _secret_quests() -> void:
	var pool := _quest_pool()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	for i in order.size():
		var pid: String = order[i]
		var q := {"ann": turn, "closed": false, "done": [], "kind": "prov", "prov": pool[i % pool.size()], "req": ["dip", "str", "cha"][rng.randi_range(0, 2)], "title": "", "text": "", "for": pid}
		quests.append(q)
		if humans.get(pid, false):
			popup("Tour %d · Quête secrète" % turn, "Vous seul connaissez cette quête : envoyez %s à %s et dépensez 2 actions de héros. +3 Prestige." % [quest_who(q.req), provinces[q.prov].name], "quest", q.prov, [pid])


## « Title » — text, then a space; "" for a quest without a name (older saves).
func quest_head(q: Dictionary) -> String:
	if q.get("title", "") == "":
		return ""
	return "« %s » — %s " % [q.title, q.get("text", "")] if q.get("text", "") != "" else "« %s » " % q.title


## Who may do it: "un Diplomate", or "n'importe quel héros".
func quest_who(req: String) -> String:
	return "n'importe quel héros" if req == "any" else "un %s" % GameData.HERO_TYPES[req].n


## Last turn quest q can be done.
static func quest_end(q: Dictionary) -> int:
	return int(q.ann) + GameData.QUEST_TURNS - 1


## Secret quest: only the house in "for" sees it and may do it.
func quest_seen(q: Dictionary, pid: String) -> bool:
	return q.get("for", "") == "" or q["for"] == pid


func quest_fits(q: Dictionary, h: Dictionary) -> bool:
	return q.req == "any" or q.req == h.type


func _event_routiers() -> void:
	# Left neighbour around the table (GameData.PLAYERS), not the next one in the dice-rolled turn order.
	var seats: Array = GameData.PLAYERS
	for i in seats.size():
		var target: String = seats[(i + 1) % seats.size()]
		var reg: Dictionary = regions[provinces[capital_of(target)].region]
		var free: Array = reg.provs.filter(func(prov: Variant) -> bool: return not provinces[prov].capital and units_in(prov).is_empty())
		if free.is_empty():
			continue
		var p: int = free[rng.randi_range(0, free.size() - 1)]
		_spawn("rout", "routiers", p)
		log_msg("%s attire des Routiers à %s, chez %s." % [fname(seats[i]), provinces[p].name, fname(target)], "", p, "event")


func _event_ether() -> void:
	var pool := _quest_pool()
	ether_prov = pool[rng.randi_range(0, pool.size() - 1)]


# --- Recruitment -------------------------------------------------------------

func type_limit(pid: String, t: String) -> int:
	var caps := owned_capitals(pid).size()
	match t:
		"levee": return owned_provinces(pid).size()
		"dhuir": return 3 * caps
		"arch": return 4 * caps
		"garde": return 2 * caps
		"varh": return 1
	return 0


func count_type(pid: String, t: String) -> int:
	var n := units.filter(func(u: Variant) -> bool: return u.fac == pid and u.type == t).size()
	return n + players[pid].pending.filter(func(pd: Variant) -> bool: return pd.type == t).size()


func recruit_reason(pid: String, p: int, t: String) -> String:
	var P: Dictionary = players[pid]
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if P.acts < 1:
		return "Plus aucune Action d'Autorité."
	if not _prov_ok(p) or not GameData.UNITS.has(t):
		return "Province ou compagnie inconnue."
	var pr: Dictionary = provinces[p]
	var lead := not heroes_in(p).filter(func(h: Variant) -> bool: return h.fac == pid and h.type == "str").is_empty()
	if pr.owner != pid or not (pr.capital or lead):
		return "On recrute dans une de vos capitales, ou avec un Stratège dans une de vos provinces."
	if not hostile_in(p, pid).is_empty():
		return "Un ennemi occupe la province."
	if p in P.rec:
		return "Vous avez déjà recruté ici ce tour."
	if t == "varh" and not fired.has(15):
		return "Les Varhliges se recrutent à partir du tour 15."
	if P.r < GameData.UNITS[t].c:
		return "Pas assez de Richesses."
	if count_type(pid, t) >= type_limit(pid, t):
		return "Vous avez déjà le maximum de compagnies de ce type."
	return ""


func recruit(pid: String, p: int, t: String, in_garrison := false) -> bool:
	if recruit_reason(pid, p, t) != "":
		return false
	var P: Dictionary = players[pid]
	_spend_act(pid)
	P.r -= GameData.UNITS[t].c
	P.rec.append(p)
	P.pending.append({"type": t, "cap": p, "garrison": in_garrison})
	_count(pid, "rec")
	log_msg("%s recrute à %s : %s (arrivée au prochain tour)." % [fname(pid), provinces[p].name, GameData.UNITS[t].n], pid, p, "recruit")
	return true


# --- Movement ----------------------------------------------------------------

func blocks(p: int, c: String) -> bool:
	for u: Dictionary in units:
		if u.prov == p and _bars(u, c):
			return true
	return false


## Does company u stop the marches of side c?
func _bars(u: Dictionary, c: String) -> bool:
	if ctrl(u.fac) == c:
		return false
	if u.fac == "curie" and players.has(c) and players[c].inf.curie >= 3 and allies.curie == "":
		return false  # Curie tier 3, while it has no ally: its troops can be crossed
	return not is_pact(c, ctrl(u.fac))  # temporary alliance: right of passage


## Under a truce, the partner's provinces are closed to our marches; a pact opens them.
func entry_barred(p: int, c: String) -> bool:
	var o: String = ctrl(provinces[p].owner)
	return o != c and players.has(c) and players.has(o) and truce_with(c, o).get("kind", "") == "truce"


## Breadth-first march from start: {"dist": province -> steps, "from": province -> previous one}.
func march_tree(start: int, rng_: int, c: String, ignore_units: bool, ignore_truce := false) -> Dictionary:
	var dist := {start: 0}
	var from := {}
	var q := [start]
	while not q.is_empty():
		var p: int = q.pop_front()
		if p != start and not ignore_units and blocks(p, c):
			continue  # entering enemy territory stops the movement
		for n: Variant in provinces[p].adj:
			if not dist.has(n) and dist[p] + 1 <= rng_ and (ignore_truce or not entry_barred(n, c)):
				dist[n] = dist[p] + 1
				from[n] = p
				q.push_back(n)
	return {"dist": dist, "from": from}


func reach_from(start: int, rng_: int, c: String, ignore_units: bool) -> Dictionary:
	var out := {}
	for n: Variant in march_tree(start, rng_, c, ignore_units).from:
		out[n] = true
	return out


## What a march of side c from start can do in rng_ steps, for march_refusal: "dist" as played,
## "free" with no troops in the way, "open" with neither troops nor truces. solo: heroes, whom troops never stop.
func march_scan(start: int, rng_: int, c: String, solo := false) -> Dictionary:
	return {"start": start, "rng": rng_, "c": c, "dist": march_tree(start, rng_, c, solo).dist,
		"free": march_tree(start, 99, c, true).dist, "open": march_tree(start, 99, c, true, true).dist}


## Why the march scanned cannot reach dest, {} if it can: {"kind": "spent", "truce", "cut", "far" or "none",
## "text": French reason, "short": the same in two words, "blockers": provinces that stop it,
## "near": within range if nothing stood in the way}.
func march_refusal(scan: Dictionary, dest: int) -> Dictionary:
	var c: String = scan.c
	var rng_: int = scan.rng
	if dest == scan.start or scan.dist.has(dest):
		return {}
	if rng_ <= 0:
		return {"kind": "spent", "text": "plus de déplacement possible ce tour", "short": "Déjà marché", "blockers": [], "near": false}
	var open: int = scan.open.get(dest, 999)
	var near := open <= rng_
	if entry_barred(dest, c):
		return {"kind": "truce", "text": "la trêve avec %s vous ferme cette province" % fname(ctrl(provinces[dest].owner)), "short": "Trêve", "blockers": [], "near": near}
	if open == 999:
		return {"kind": "none", "text": "aucun chemin n'y mène", "short": "Aucun chemin", "blockers": [], "near": false}
	if not near:
		return {"kind": "far", "text": "trop loin (distance : %s, portée : %d)" % [nb(open, "province"), rng_], "short": "Trop loin : %d" % open, "blockers": [], "near": false}
	var troops: bool = scan.free.get(dest, 999) <= rng_   # else a truce closes the way
	var ahead: Dictionary = scan.free if troops else scan.open
	var back: Dictionary = march_tree(dest, rng_, c, true, not troops).dist
	var bl := []
	var names := []
	var who := []
	for p: int in ahead:
		if p == scan.start or p == dest or ahead[p] + back.get(p, 99) > rng_ or not (blocks(p, c) if troops else entry_barred(p, c)):
			continue
		bl.append(p)
		names.append(provinces[p].name)
		for f: String in (_foreign(p, c) if troops else [ctrl(provinces[p].owner)]):
			if not who.has(fname(f)):
				who.append(fname(f))
	var by := ", ".join(who)
	return {"kind": "cut", "text": ("passage bloqué par %s à %s" if troops else "passage fermé par la trêve avec %s à %s") % [by, " et ".join(names)],
		"short": "Bloqué : %s" % by if troops else "Trêve : %s" % by, "blockers": bl, "near": true}


## Houses whose troops in p stop side c.
func _foreign(p: int, c: String) -> Array:
	var out := []
	for u: Dictionary in units_in(p):
		if _bars(u, c) and not out.has(u.fac):
			out.append(u.fac)
	return out


## One march_scan per company of ids: [[company, scan]…].
func _march_scans(pid: String, ids: Array) -> Array:
	var done := {}
	var out := []
	for id: Variant in ids:
		var u := unit(id)
		if u.is_empty():
			continue
		var key := Vector2i(u.prov, unit_range(u))
		if not done.has(key):
			done[key] = march_scan(u.prov, unit_range(u), pid)
		out.append([u, done[key]])
	return out


## The first refusal of these scans, blockers of all of them.
func _scans_refusal(scans: Array, dest: int) -> Dictionary:
	var out := {}
	for s: Array in scans:
		var w := march_refusal(s[1], dest)
		if s[0].prov == dest and scans.size() > 1:
			w = {"kind": "here", "text": "elle y est déjà", "short": "Déjà là", "blockers": [], "near": false}
		if w.is_empty():
			continue
		if out.is_empty():
			out = w
			if scans.size() > 1:
				out.text = "%s à %s : %s" % [GameData.UNITS[s[0].type].s, provinces[s[0].prov].name, w.text]
		for b: Variant in w.blockers:
			if not out.blockers.has(b):
				out.blockers.append(b)
	return out


## Why the companies ids of pid cannot all march to dest (march_refusal), {} if they can.
func move_why(pid: String, ids: Array, dest: int) -> Dictionary:
	return _scans_refusal(_march_scans(pid, ids), dest)


func hero_why(h: Dictionary, dest: int) -> Dictionary:
	return march_refusal(march_scan(h.prov, hero_range(h), h.fac, true), dest)


## Everything that limits a march of the companies ids, for the map: province -> march_refusal with "ok" false,
## or "ok" true and kind "stop" where they can go but no farther (foreign troops).
func move_limits(pid: String, ids: Array) -> Dictionary:
	var scans := _march_scans(pid, ids)
	var out := {}
	if scans.is_empty():
		return out
	for p: Dictionary in provinces:
		if scans.all(func(s: Array) -> bool: return s[0].prov == p.id):
			continue
		var w := _scans_refusal(scans, p.id)
		if not w.is_empty():
			w["ok"] = false
			out[p.id] = w
		elif _march_ends(p.id, pid, scans):
			out[p.id] = _stop_limit(p.id, pid)
	return out


## Would these companies go past p, were it not for the troops there?
func _march_ends(p: int, c: String, scans: Array) -> bool:
	return blocks(p, c) and scans.any(func(s: Array) -> bool: return s[1].dist.get(p, 99) < s[1].rng)


func _stop_limit(p: int, c: String) -> Dictionary:
	var by := ", ".join(_foreign(p, c).map(fname))
	return {"ok": true, "kind": "stop", "text": "les troupes de %s arrêtent la marche ici" % by, "short": "Arrêt : %s" % by, "blockers": [], "near": true}


## The same for hero h; kind "leave" ("ok" true): attached companies that cannot follow there.
## Those that can follow nowhere are told once, on the hero's own province. "cut": foreign troops hold some back.
## Kind "stop": the companies can follow there but no farther.
func hero_limits(h: Dictionary) -> Dictionary:
	var scan := march_scan(h.prov, hero_range(h), h.fac, true)
	var fixed := []    # [company, why it stays wherever the hero goes]
	var scans := []
	for u: Dictionary in attached_to(h.id):
		if u.get("garrison", false):
			continue
		var still := _company_still(u)
		if still != "":
			fixed.append([u, still])
		else:
			scans.append_array(_march_scans(h.fac, [u.id]))
	var out := {}
	for p: Dictionary in provinces:
		var w := march_refusal(scan, p.id)
		if not w.is_empty():
			w["ok"] = false
			out[p.id] = w
			continue
		var n := fixed.size()
		var why := [] if fixed.is_empty() else [fixed[0][1]]
		var cut := false
		if p.id != h.prov:
			for s: Array in scans:
				var r := march_refusal(s[1], p.id)
				if not r.is_empty():
					n += 1
					cut = cut or r.kind == "cut"
					if not why.has(r.text):
						why.append(r.text)
		if n == fixed.size() and p.id != h.prov and _march_ends(p.id, h.fac, scans):
			out[p.id] = _stop_limit(p.id, h.fac)
			if n > 0:
				out[p.id].text += " ; %s" % why[0]
		elif n > 0:
			out[p.id] = {"ok": true, "kind": "leave", "cut": cut, "text": "%s : %s" % ["%d compagnies ne suivent pas" % n if n > 1 else "une compagnie ne suit pas", " ; ".join(why)],
				"short": "%d restent" % n if n > 1 else "1 reste", "blockers": [], "near": n > fixed.size() or p.id == h.prov}
	return out


func unit_range(u: Dictionary) -> int:
	return max(0, 2 - u.moves)  # 1st move: 2 provinces, 2nd: 1


func unit_reach(c: String, ids: Array) -> Dictionary:
	var res: Variant = null
	for id: Variant in ids:
		var u := unit(id)
		var r := reach_from(u.prov, unit_range(u), c, false)
		if res == null:
			res = r
		else:
			for k: Variant in res.keys():
				if not r.has(k):
					res.erase(k)
	return res if res != null else {}


func move_budget_left() -> int:
	return 3 - move_order.ids.size() if not move_order.is_empty() else 0


## Open a march order (1 Action); "" also when an order is already open.
func start_move_reason(pid: String) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if move_order.is_empty() and players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	return ""


func start_move(pid: String) -> bool:
	if start_move_reason(pid) != "":
		return false
	if not move_order.is_empty():
		return true
	_spend_act(pid)
	move_order = {"budget": 3, "ids": {}}
	return true


## True if moving `ids` needs a new march order (hence 1 Action):
## no order open, or one of these companies already marched in the open order
## (its 2nd move of the turn is another Action).
func move_needs_new_order(ids: Array) -> bool:
	if move_order.is_empty():
		return true
	return ids.any(func(id: Variant) -> bool: return move_order.ids.has(id))


## Why company u can march nowhere this turn, "" if it can.
func _company_still(u: Dictionary) -> String:
	var n: String = GameData.UNITS[u.type].s
	if u.get("garrison", false):
		return "compagnie en garnison (%s)" % n
	if u.get("stuck", false):
		return "compagnie immobilisée (%s), un de vos héros doit la rejoindre" % n
	if not u.has("hero"):
		return "compagnie sans héros (%s), il en faut un pour marcher" % n
	if unit_range(u) <= 0:
		return "compagnie déjà déplacée 2 fois ce tour (%s)" % n
	return ""


## Companies of pid in p that can march nowhere this turn: the reasons, each once.
func still_here(pid: String, p: int) -> Array:
	var out := []
	for u: Dictionary in units_in(p):
		var why := _company_still(u) if ctrl(u.fac) == pid else ""
		if why != "" and not out.has(why):
			out.append(why)
	return out


func move_reason(pid: String, ids: Array, dest: int) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if ids.is_empty():
		return "Aucune compagnie sélectionnée."
	var seen := {}
	for id: Variant in ids:
		if seen.has(id):
			return "Compagnie sélectionnée deux fois."
		seen[id] = true
	var new_order := move_needs_new_order(ids)
	if new_order and players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	var room: int = 3 if new_order else 3 - move_order.ids.size()
	if ids.size() > room:
		return "Une Action déplace 3 compagnies au plus."
	for id: Variant in ids:
		var u := unit(id)
		if u.is_empty() or ctrl(u.fac) != pid:
			return "Cette compagnie n'est pas à vous."
		var still := _company_still(u)
		if still != "":
			return still.left(1).to_upper() + still.substr(1) + "."
	if dest >= 0 and not unit_reach(pid, ids).has(dest):
		var w := move_why(pid, ids, dest)
		return "%s : hors de portée%s." % [provinces[dest].name, (" : " + w.text + ("" if w.blockers.is_empty() else " (rencontrer des troupes étrangères arrête la marche)")) if not w.is_empty() else ""]
	return ""


func move_units(pid: String, ids: Array, dest: int) -> bool:
	if dest < 0 or dest >= provinces.size() or move_reason(pid, ids, dest) != "":
		return false
	if not move_order.is_empty() and move_needs_new_order(ids):
		close_orders()  # 2nd move of a company in the order: new Action
	if not start_move(pid):
		return false
	var froms: Array = []
	for id: Variant in ids:
		var u := unit(id)
		if not froms.has(provinces[u.prov].name):
			froms.append(provinces[u.prov].name)
		u.prov = dest
		u.moves += 1
		u.abroad = false
		move_order.ids[id] = true
	var leaders := {}
	for id: Variant in ids:
		leaders[unit(id).get("hero", -1)] = true
	for hid: Variant in leaders:
		if hid >= 0 and not hero(hid).is_empty():
			hero(hid).prov = dest
	log_msg("%s déplace %s de %s vers %s." % [fname(pid), nb(ids.size(), "compagnie"), " et ".join(froms) if froms.size() < 3 else ", ".join(froms.slice(0, -1)) + " et " + froms[-1], provinces[dest].name], pid, dest, "move")
	_sync_attachments()
	check_capture(dest, pid)
	if move_order.ids.size() >= 3:
		move_order = {}
	return true


# --- Conquest ----------------------------------------------------------------

func check_capture(p: int, c: String) -> void:
	var pr: Dictionary = provinces[p]
	if not players.has(c) or not pr.capital or pr.owner == c or ctrl(pr.owner) == c or at_truce(c, ctrl(pr.owner)):
		return
	if units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == c).is_empty() or not hostile_in(p, c).is_empty():
		return
	_conquer(pr.region, c)


func _conquer(ri: int, pid: String) -> void:
	var reg: Dictionary = regions[ri]
	var cap: int = reg.capital
	var prev: String = provinces[cap].owner
	for p: int in reg.provs:
		_hand_over(p, pid)
	var P: Dictionary = players[pid]
	var key := "cap%d" % cap
	var gain := 0
	if not P.flags.has(key):
		P.flags[key] = true
		gain = 5 if provinces[cap].name == "Demetras" else 3
		_gain_pr(pid, gain, "Capitales")
	_count(pid, "conq")
	var t := "%s prend %s : toute la région (%s) passe sous sa bannière%s." % [fname(pid), provinces[cap].name, reg.name, (" (+%d Prestige)" % gain) if gain > 0 else ""]
	log_msg(t, pid, cap, "conquest")
	if kind(prev) == "neutral" or kind(prev) == "curie":
		var ally: String = allies.get(prev, "")
		if ally != "" and ally != pid:
			_gain_pr(ally, -3, "Alliances")
			log_msg("%s perd son alliée %s (−3 Prestige)." % [fname(ally), fname(prev)], ally, cap, "conquest")
		allies[prev] = ""
		alive[prev] = false
		fallen[prev] = pid
		units = units.filter(func(u: Variant) -> bool: return u.fac != prev)
		heroes = heroes.filter(func(h: Variant) -> bool: return h.fac != prev)
	if involves_human(pid, prev):
		popup("Conquête", t, "conquest", cap, humans_among([pid, prev]))


# --- Battles -----------------------------------------------------------------

func battle_targets(c: String, p: int) -> Array:
	if units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == c).is_empty():
		return []
	var out := []
	for u: Variant in hostile_in(p, c):
		var k := ctrl(u.fac)
		if not out.has(k):
			out.append(k)
	return out


## Hero who declares for side c in province p and their bonus. hid: -2 = the best one
## present (defender, computer), -1 = none, otherwise that hero if they are there.
func _has_garrison(c: String, p: int) -> bool:
	return units_in(p).any(func(u: Variant) -> bool: return u.fac == c and u.get("garrison", false))


func hero_bonus(c: String, p: int, hid := -2, side := "") -> Dictionary:
	var best := {}
	var bonus := 0
	for h: Variant in heroes_in(p):
		var friend: bool = ctrl(h.fac) == c or (hid == -2 and is_pact(c, ctrl(h.fac)))
		if friend and (hid == -2 or h.id == hid) and (not players.has(h.fac) or not attached_to(h.id).is_empty() or _has_garrison(h.fac, p)):
			var b := 3 if h.type == "str" else 2
			if side == "a" and has_item(h, "banniere_a") or side == "d" and has_item(h, "banniere_d"):
				b += 1
			if b > bonus:
				bonus = b
				best = h
	return {"b": bonus, "h": best}


func battle_reason(pid: String, p: int, target: String) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if not battle_targets(pid, p).has(target):
		return "Aucun ennemi à combattre ici."
	if at_truce(pid, target):
		return "Trêve en cours avec %s." % fname(target)
	if attackers(pid, p, []).is_empty():
		var stuck := units_in(p).any(func(u: Variant) -> bool: return ctrl(u.fac) == pid and u.get("stuck", false))
		return "Armée immobilisée : un de vos héros doit la rejoindre." if stuck else "La garnison n'attaque qu'avec un héros présent."
	return ""


## Attacks `target` in province p. Empty att_ids = all companies.
## hid: attacking hero who declares (-1 none, -2 the best one present).
## Companies that fight for pid in p: the chosen ones, else all; immobilised ones never attack.
func attackers(pid: String, p: int, att_ids: Array) -> Array:
	var lead := not heroes_in(p).filter(func(h: Variant) -> bool: return ctrl(h.fac) == pid).is_empty()
	var free: Array = units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == pid and not u.get("stuck", false) and (lead if u.get("garrison", false) else u.has("hero")))
	var chosen: Array = free.filter(func(u: Variant) -> bool: return att_ids.has(u.id))
	return chosen if not att_ids.is_empty() and not chosen.is_empty() else free


func battle(pid: String, p: int, att_ids: Array, target: String, hid := -2) -> Dictionary:
	if battle_reason(pid, p, target) != "":
		return {}
	_spend_act(pid)
	_drop_investments(target)
	if players.has(target):
		_sym_add(target, pid, -2)
	var att := attackers(pid, p, att_ids)
	var dfn: Array = units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == target)
	var ha := hero_bonus(pid, p, hid, "a")
	var hd := hero_bonus(target, p, -2, "d")
	var A: int = strength(att, "a") + ha.b
	var Df: int = strength(dfn, "d") + hd.b
	var roll := _learn_roll(p, target, rng.randi_range(1, 10), A, Df)
	var total := roll + A - Df
	var eff := clampi(total, 2, 10)  # outside the table: counts as 2 or 10 (game aid, « Choix de cette version »)
	for u: Variant in att + dfn:
		_set_coh(u, coh_of(u) - 1)
	var res: Array = GameData.OUTCOMES[eff]
	var lines := ["%s attaque %s à %s." % [fname(pid), the(target), provinces[p].name],
		"Attaque %d%s contre Défense %d%s. Dé : %d, résultat : %d%s. %s." % [A, (" (héros +%d)" % ha.b) if ha.b else "", Df, (" (héros +%d)" % hd.b) if hd.b else "", roll, total, (" (ramené à %d)" % eff) if eff != total else "", res[0]]]
	var loser := ""
	var winner_c := ""
	var losers: Array = []
	if eff <= 4:
		loser = pid; winner_c = target; losers = att
	elif eff >= 7:
		loser = target; winner_c = pid; losers = dfn
	if loser != "":
		for u: Variant in losers:
			_set_coh(u, coh_of(u) - (GameData.COH_MAX if p == learn_camp and loser == "routiers" else int(GameData.COH_LOSS.get(eff, 0))))
	var dead := {}
	for u: Variant in att + dfn:
		if coh_of(u) <= 0:
			units.erase(u)
			dead[ctrl(u.fac)] = int(dead.get(ctrl(u.fac), 0)) + 1
	for f: Variant in dead:
		lines.append("%s : %s." % [fname(f), nb(dead[f], "compagnie détruite")])
	if loser != "":
		var left: Array = losers.filter(func(u: Variant) -> bool: return units.has(u))
		if not left.is_empty():
			lines.append(_retreat(left, loser, p))
		var gone: int = losers.filter(func(u: Variant) -> bool: return not units.has(u)).size()   # also without a possible retreat
		_count(loser, "lost", gone)
		_count(winner_c, "kill", gone)
		_count(winner_c, "bw")
		_count(loser, "bl")
		var lh: Dictionary = (ha if loser == pid else hd).h
		if not lh.is_empty():
			lines.append(_hurt_hero(lh, 1, left if loser == lh.fac else []))
		if players.has(winner_c):
			_gain_pr(winner_c, 2, "Batailles")
			lines.append("%s gagne la bataille (+2 Prestige)." % fname(winner_c))
	else:
		_count(pid, "bd")
		_count(target, "bd")
	_sync_attachments()
	var txt := "\n".join(lines)
	log_msg(lines[0] + " " + res[0] + ".", pid, p, "battle", txt,
		{"dice": [roll], "a": pid, "b": target, "fa": A, "fb": Df, "out": res[0], "win": 1 if winner_c == pid else (-1 if winner_c == target else 0)})
	if involves_human(pid, target):
		popup("Bataille à %s" % provinces[p].name, txt, "battle", p, humans_among([pid, target]))
	if winner_c == pid:
		check_capture(p, pid)
	return {"roll": roll, "total": total, "eff": eff, "txt": txt}


## Odds of a battle, without playing anything: same companies and bonuses as battle().
## {A, Df, n: {result read: rolls out of 10}, lose, draw, win, att_dis, def_dis}
func battle_odds(pid: String, p: int, att_ids: Array, target: String, hid := -2) -> Dictionary:
	var att := attackers(pid, p, att_ids)
	var dfn: Array = units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == target)
	var ha := hero_bonus(pid, p, hid, "a")
	var hd := hero_bonus(target, p, -2, "d")
	var A: int = strength(att, "a") + ha.b
	var Df: int = strength(dfn, "d") + hd.b
	var n := {}
	var out := {"A": A, "Df": Df, "n": n, "lose": 0, "draw": 0, "win": 0,
		"att": att.map(func(u: Variant) -> Variant: return [u.type, stat_of(u, "a")]),   # calculation detail (display)
		"def": dfn.map(func(u: Variant) -> Variant: return [u.type, stat_of(u, "d")]),
		"att_hero": [ha.h.get("name", ""), ha.h.get("type", ""), ha.b], "def_hero": [hd.h.get("name", ""), hd.h.get("type", ""), hd.b],
		"rolls": {},
		"att_dis": att.filter(func(u: Variant) -> Variant: return coh_of(u) <= 1).size(),
		"def_dis": dfn.filter(func(u: Variant) -> Variant: return coh_of(u) <= 1).size()}
	for r in range(1, 11):
		var roll := _learn_roll(p, target, r, A, Df)
		var eff := clampi(roll + A - Df, 2, 10)
		n[eff] = n.get(eff, 0) + 1
		var k := "lose" if eff <= 4 else ("draw" if eff <= 6 else "win")
		out[k] += 1
		if not out.rolls.has(k):
			out.rolls[k] = []
		out.rolls[k].append(r)
	return out


## Learning game, Routiers' camp: the die reads high enough for a decisive victory.
func _learn_roll(p: int, target: String, roll: int, A: int, Df: int) -> int:
	if p != learn_camp or target != "routiers":
		return roll
	return clampi(10 - A + Df, roll, 10)


## Combativité of h in a duel, before the die. item: "arme" for the challenger, "armure" for the other.
func duel_force(h: Dictionary, item: String) -> int:
	return comb(h) + (1 if has_item(h, item) else 0)


## Odds of a duel, without playing anything: {both, win1, win2, lose1, lose2}, out of 36.
func duel_odds(hid: int, tid: int) -> Dictionary:
	var h := hero(hid)
	var o := hero(tid)
	var out := {"both": 0, "win1": 0, "win2": 0, "lose1": 0, "lose2": 0}
	if h.is_empty() or o.is_empty():
		return out
	for da in range(1, 7):
		for db in range(1, 7):
			var ta: int = da + duel_force(h, "arme")
			var tb: int = db + duel_force(o, "armure")
			var gap := absi(ta - tb)
			if gap <= 3:
				out.both += 1
			elif ta > tb:
				out["win1" if gap <= 6 else "win2"] += 1
			else:
				out["lose1" if gap <= 6 else "lose2"] += 1
	return out


## An independent neutral house or the Curie is attacked: whoever invested Influence in it loses it.
func _drop_investments(f: String) -> void:
	if kind(f) != "neutral" and kind(f) != "curie":
		return
	for pid: String in players:
		var n: int = players[pid].inf.get(f, 0)
		if n <= 0:
			continue
		players[pid].inf[f] = 0
		var t := "%s est attaquée : %s y perd toute son Influence (%d/10)." % [fname(f), fname(pid), n]
		log_msg(t, pid, capital_of(f), "influence")
		if humans.get(pid, false):
			popup("Influence perdue", t, "influence", capital_of(f), [pid])


func _retreat(list: Array, c: String, from: int) -> String:
	var best := -1
	var best_score := -1
	for n: Variant in provinces[from].adj:
		if not hostile_in(n, c).is_empty():
			continue
		var s := 1
		if provinces[n].owner == c or (not list.is_empty() and provinces[n].owner == list[0].fac):
			s = 3
		elif ctrl(provinces[n].owner) == c:
			s = 2
		if s > best_score:
			best_score = s
			best = n
	if best < 0:
		for u: Variant in list:
			units.erase(u)
		return "%s ne peut pas se replier : %s." % [fname(c), nb(list.size(), "compagnie perdue")]
	for u: Variant in list:
		u.prov = best
		u.abroad = false
		u.erase("garrison")
	return "%s : repli vers %s." % [fname(c), provinces[best].name]


# --- Resupply ----------------------------------------------------------------

## ids: only these companies (the ticked ones); [] = every one that qualifies.
func resupply_targets(pid: String, p: int, ids: Array = []) -> Array:
	if not _prov_ok(p) or not hostile_in(p, pid).is_empty():
		return []
	var dis: Array = units_in(p).filter(func(u: Variant) -> bool: return ctrl(u.fac) == pid and u.dis and (ids.is_empty() or ids.has(u.id)))
	var pr: Dictionary = provinces[p]
	if pr.owner == pid and pr.capital:
		return dis  # in a city: the whole capital
	if pr.owner != pid:
		dis = dis.filter(func(u: Variant) -> bool: return not u.abroad)  # outside your provinces: once
	return dis.slice(0, 3)


func resupply_reason(pid: String, p: int, ids: Array = []) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	var t := resupply_targets(pid, p, ids)
	if t.is_empty():
		return "Aucune compagnie à ravitailler ici, ou un ennemi bloque le ravitaillement."
	if players[pid].r < 2 * t.size():
		return "Pas assez de Richesses : il en faut %d." % (2 * t.size())
	return ""


func resupply(pid: String, p: int, ids: Array = []) -> bool:
	if resupply_reason(pid, p, ids) != "":
		return false
	var t := resupply_targets(pid, p, ids)
	_spend_act(pid)
	players[pid].r -= 2 * t.size()
	for u: Variant in t:
		_set_coh(u, coh_of(u) + 1)
		if provinces[p].owner != pid:
			u.abroad = true
	for h: Variant in heroes_in(p):
		if h.fac == pid and h.pv < max_pv(h):
			h.pv += 1
	log_msg("%s ravitaille %s à %s." % [fname(pid), nb(t.size(), "compagnie"), provinces[p].name], pid, p, "supply")
	return true


# --- Influence ---------------------------------------------------------------

func infl_cost(pid: String, f: String) -> int:
	var n: int = players[pid].inf[f]
	var c := 2 if n < 5 else 3
	var cap := capital_of(f)
	for h: Dictionary in heroes:
		if h.fac == pid and h.type == "dip" and h.prov == cap:
			return c - 1
	return c


## Tiers a hero's investment gives with `f`: 0 if its type or army forbids it.
## Diplomat: 2 below tier 5 (stops at 5), then 1. Champion without an army: 1. Strategist: none.
func hero_infl_steps(h: Dictionary, f: String) -> int:
	var n: int = players[h.fac].inf[f]
	var room: int = 10 - n
	match h.type:
		"dip":
			return mini(room, mini(2, 5 - n) if n < 5 else 1)
		"cha":
			return mini(room, 1) if attached_to(h.id).is_empty() else 0
	return 0


func influence_reason(pid: String, f: String, via_hero: int = -1) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if not alive.get(f, false):
		return "Cette maison n'existe plus."
	var P: Dictionary = players[pid]
	if P.inf[f] >= 10:
		return "Palier maximal atteint."
	if via_hero < 0:
		return "Seul un Diplomate, ou un Champion sans armée, peut gagner de l'Influence."
	var h := hero(via_hero)
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	if hero_infl_steps(h, f) <= 0:
		return "Un Champion à la tête d'une armée ne peut pas gagner d'Influence." if h.type == "cha" else "Un %s ne peut pas gagner d'Influence." % GameData.HERO_TYPES[h.type].n
	if P.r < GameData.HERO_INFL_COST:
		return "Pas assez de Richesses : il en faut %d." % GameData.HERO_INFL_COST
	var once := hero_once_reason(via_hero, "influence")
	if once != "":
		return once
	if h.get("prov", -1) != capital_of(f):
		return "Le héros doit être dans la capitale : %s." % provinces[capital_of(f)].name
	return hero_ready_reason(pid, via_hero)


## First hero of the house that can invest with `f` now, or -1.
func influence_hero(pid: String, f: String) -> int:
	for h: Dictionary in heroes:
		if h.fac == pid and influence_reason(pid, f, h.id) == "":
			return h.id
	return -1


func influence(pid: String, f: String, via_hero: int = -1) -> bool:
	if influence_reason(pid, f, via_hero) != "":
		return false
	var P: Dictionary = players[pid]
	var steps := hero_infl_steps(hero(via_hero), f)
	_ready_hero(pid, via_hero)
	hap -= 1
	_hero_did(via_hero, "influence")
	P.r -= GameData.HERO_INFL_COST
	_gain_palier(pid, f, steps, "%d R" % GameData.HERO_INFL_COST)
	return true


func _gain_palier(pid: String, f: String, steps: int, how: String) -> void:
	var P: Dictionary = players[pid]
	for i in steps:
		if P.inf[f] >= 10 or not alive[f]:
			return
		P.inf[f] += 1
		var n: int = P.inf[f]
		log_msg("%s gagne un palier d'Influence auprès de %s (%d/10, %s)." % [fname(pid), the(f), n, how], pid, capital_of(f), "influence")
		if kind(f) == "neutral":
			if n == 3:
				var dest := _free_capital(pid)
				if dest >= 0:
					_spawn("dhuir", pid, dest)
					_note(pid, "%s vous offre un Clan Dhuir. Il est à vous pour de bon." % fname(f))
			if n >= 5 and allies[f] == "":
				allies[f] = pid
				_gain_pr(pid, 3, "Alliances")
				_note(pid, "Alliance avec %s : vous commandez ses troupes (+3 Prestige)." % fname(f))
			if n == 10 and (allies[f] == "" or allies[f] == pid):
				_integrate(pid, f)
		else:
			if n == 3 and allies[f] == "":
				_note(pid, "La Curie reconnaît votre foi : ses troupes n'arrêtent plus vos marches.")
			if n == 10 and allies[f] == "":
				allies[f] = pid
				_gain_pr(pid, 3, "Alliances")
				_note(pid, "Alliance sacrée avec la Curie : vous commandez ses troupes (+3 Prestige).")


func _note(pid: String, t: String) -> void:
	log_msg("%s · %s" % [fname(pid), t], pid, -1, "influence")
	if humans.get(pid, false):
		popup("Influence", t, "influence", -1, [pid])


func _free_capital(pid: String) -> int:
	for c: Variant in owned_capitals(pid):
		if hostile_in(c, pid).is_empty():
			return c
	return -1


func _integrate(pid: String, f: String) -> void:
	var reg: Dictionary = regions[provinces[capital_of(f)].region]
	for p: int in reg.provs:
		_hand_over(p, pid)
	for u: Dictionary in units:
		if u.fac == f:
			u.fac = pid
	heroes = heroes.filter(func(h: Variant) -> bool: return h.fac != f)
	allies[f] = ""
	alive[f] = false
	fallen[f] = pid
	_note(pid, "%s rejoint votre maison : ses provinces et leurs revenus sont à vous." % fname(f))


## Ally: for the price of 1 tier, the house (or the Curie) levies 1 Dhuir in its capital.
func levy_reason(pid: String, f: String) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if allies.get(f, "") != pid or kind(f) not in ["neutral", "curie"]:
		return "Vous n'êtes pas son allié."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	var cap := capital_of(f)
	if not hostile_in(cap, pid).is_empty():
		return "Un ennemi occupe sa capitale."
	if players[pid].r < infl_cost(pid, f):
		return "Pas assez de Richesses : il en faut %d." % infl_cost(pid, f)
	return ""


func levy(pid: String, f: String) -> bool:
	if levy_reason(pid, f) != "":
		return false
	_spend_act(pid)
	players[pid].r -= infl_cost(pid, f)
	_spawn("curie" if f == "curie" else "dhuir", f, capital_of(f))
	log_msg("%s fait recruter un %s par %s." % [fname(pid), "Dhuir" if f == "curie" else "Clan Dhuir", the(f)], pid, capital_of(f), "recruit")
	return true


## Curie, tiers 5 to 9: paying 3 tiers = 1 Dhuir of the Curie.
func curie_reason(pid: String) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if not alive.get("curie", false):
		return "La Curie est tombée."
	if allies.curie not in ["", pid]:
		return "La Curie est l'alliée de %s." % fname(allies.curie)
	var P: Dictionary = players[pid]
	if P.inf.curie < 5:
		return "Il faut le palier 5 auprès de la Curie."
	if P.inf.curie >= 10:
		return "La Curie ne vend ses Dhuirs qu'aux paliers 5 à 9."
	if P.acts < 1:
		return "Plus aucune Action d'Autorité."
	if _free_capital(pid) < 0:
		return "Il vous faut une capitale sans ennemi."
	if P.r < 3 * infl_cost(pid, "curie"):
		return "Pas assez de Richesses : il en faut %d." % (3 * infl_cost(pid, "curie"))
	return ""


func curie_dhuir(pid: String) -> bool:
	if curie_reason(pid) != "":
		return false
	_spend_act(pid)
	players[pid].r -= 3 * infl_cost(pid, "curie")
	var dest := _free_capital(pid)
	_spawn("curie", pid, dest)
	_auto_assign(pid, dest)
	log_msg("La Curie envoie un de ses Dhuirs à %s, pour %s." % [provinces[dest].name, fname(pid)], pid, dest, "recruit")
	return true


# --- Heroes ------------------------------------------------------------------

func activate_reason(pid: String, hid: int) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	var h := hero(hid)
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	var P: Dictionary = players[pid]
	if P.activ < 1 and (P.traded or P.acts < 1):
		return "Plus d'activation de héros ce tour : une gratuite, puis une contre 1 Action d'Autorité."
	return ""


func activate(pid: String, hid: int) -> bool:
	if activate_reason(pid, hid) != "":
		return false
	var P: Dictionary = players[pid]
	close_orders()
	if P.activ > 0:
		P.activ -= 1
	else:
		P.acts -= 1
		P.traded = true
	active_hero = hid
	hap = 2
	return true


## "" if the hero can do `need` actions now: already activated with enough
## actions, or activatable (its first action then activates it by itself).
## An activated hero with no action left can be reactivated; an activated hero
## with fewer than `need` actions left cannot.
func hero_ready_reason(pid: String, hid: int, need := 1) -> String:
	if active_hero == hid and hap > 0 and not over and cur_pid() == pid:
		return "" if hap >= need else "Il faut %d actions de héros, il en reste %d." % [need, hap]
	return activate_reason(pid, hid)


## Price of the hero's next action: "action" (already activated), "free"
## (free activation) or "act" (activation for 1 Authority Action).
func hero_cost(pid: String, hid: int) -> String:
	if active_hero == hid and hap > 0:
		return "action"
	return "free" if players[pid].activ > 0 else "act"


## Each hero does each kind of action once per turn (influence, duel, quest,
## Ether), not twice in the same activation; only moves repeat.
## Rule given by the author (the aid says « Influence : 1 fois par tour » without saying more):
## Influence is therefore counted per hero, not per house.
const HERO_ONCE := {"influence": "Influence", "duel": "duel", "quest": "quête", "ether": "Éther"}


func hero_once_reason(hid: int, once_kind: String) -> String:
	var h := hero(hid)
	if h.is_empty() or not once_kind in h.get("did", []):
		return ""
	return "%s a déjà fait cette action ce tour : %s. Seuls les voyages se répètent." % [h.name, HERO_ONCE[once_kind]]


func _hero_did(hid: int, once_kind: String) -> void:
	var h := hero(hid)
	if h.is_empty():
		return
	if not h.has("did"):
		h["did"] = []
	h.did.append(once_kind)


## Activates the hero if its next action requires it (after its *_reason()).
func _ready_hero(pid: String, hid: int) -> void:
	if active_hero != hid or hap < 1:
		activate(pid, hid)


func hero_range(h: Dictionary) -> int:
	var r := 3 if h.moves == 0 else 2
	if has_item(h, "bottes") and units_in(h.prov).filter(func(u: Variant) -> bool: return ctrl(u.fac) == h.fac).is_empty():
		r += 1
	return r


func hero_reach(h: Dictionary) -> Dictionary:
	return reach_from(h.prov, hero_range(h), h.fac, true)


## dest < 0: only find out whether the hero can move.
func hero_move_reason(pid: String, hid: int, dest: int) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	var h := hero(hid)
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	if dest >= provinces.size():
		return "Province inconnue."
	if dest >= 0 and not hero_reach(h).has(dest):
		var w := hero_why(h, dest)
		return "%s : hors de portée%s." % [provinces[dest].name, (" : " + w.text) if not w.is_empty() else ""]
	return hero_ready_reason(pid, hid)


## Attached companies that follow the hero to dest ("go": they can march there) and those that stay ("stay").
func hero_escort(hid: int, dest: int) -> Dictionary:
	var go: Array = []
	var stay: Array = []
	var h := hero(hid)
	for u: Dictionary in attached_to(hid):
		if u.get("garrison", false):
			continue
		if _company_still(u) != "" or not reach_from(u.prov, unit_range(u), h.fac, false).has(dest):
			stay.append(u.id)
		else:
			go.append(u.id)
	return {"go": go, "stay": stay}


func hero_move(pid: String, hid: int, dest: int) -> bool:
	if dest < 0 or hero_move_reason(pid, hid, dest) != "":
		return false
	var h := hero(hid)
	var esc := hero_escort(hid, dest)
	_ready_hero(pid, hid)
	hap -= 1
	h.moves += 1
	h.prov = dest
	for id: Variant in esc.go:
		var u := unit(id)
		u.prov = dest
		u.moves += 1
		u.abroad = false
	_sync_attachments()
	if not esc.go.is_empty():
		check_capture(dest, pid)
	log_msg("%s se rend à %s." % [h.name, provinces[dest].name], pid, dest, "hero")
	return true


func quest_here(h: Dictionary) -> Dictionary:
	for q: Dictionary in quests:
		if q.kind == "prov" and not q.closed and q.prov == h.prov and quest_fits(q, h) and not q.done.has(h.fac) and quest_seen(q, h.fac):
			return q
	return {}


func quest_reason(pid: String, hid: int) -> String:
	var h := hero(hid)
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	if quest_here(h).is_empty():
		return "Aucune quête pour ce héros dans cette province."
	var once := hero_once_reason(hid, "quest")
	if once != "":
		return once
	return hero_ready_reason(pid, hid, 2)


## bonus: "cb" (+1 Combativity) or "pv" (+1 HP)
func do_quest(pid: String, hid: int, bonus: String) -> bool:
	if quest_reason(pid, hid) != "":
		return false
	var h := hero(hid)
	var q := quest_here(h)
	_ready_hero(pid, hid)
	hap = 0
	_hero_did(hid, "quest")
	q.done.append(pid)
	var gain := 3 if q.done.size() == 1 else 2
	_gain_pr(pid, gain, "Quêtes")
	if q.done.size() >= 2 or q.get("for", "") != "":
		q.closed = true
	var b := _hero_bonus_gain(h, bonus) + _quest_item(h)
	var t := "%s accomplit la quête %s(+%d Prestige%s)." % [h.name, "« %s » à %s " % [q.title, provinces[h.prov].name] if q.get("title", "") != "" else "de %s " % provinces[h.prov].name, gain, b]
	log_msg(t, pid, h.prov, "quest")
	if humans.get(pid, false):
		popup("Quête accomplie", t, "quest", h.prov, [pid])
	return true


func _hero_bonus_gain(h: Dictionary, bonus: String) -> String:
	if bonus == "ab" and h.get("ab", 0) < GameData.COMPANY_BONUS_MAX:
		h["ab"] = h.get("ab", 0) + 1
		return ", +1 compagnie à commander"
	if h.cb + h.pb >= 3:
		return ""
	if bonus == "pv" and max_pv(h) < 6:
		h.pb += 1
		h.pv += 1
		return ", +1 PV"
	h.cb += 1
	return ", +1 Combativité"


## Heroes of another side in the same province (not an ally's).
func duel_targets(h: Dictionary) -> Array:
	return heroes_in(h.prov).filter(func(o: Variant) -> bool: return ctrl(o.fac) != ctrl(h.fac))


func duel_reason(pid: String, hid: int, tid: int, free: bool) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	var h := hero(hid)
	var o := hero(tid)
	if h.is_empty() or o.is_empty() or h.fac != pid or o.prov != h.prov or ctrl(o.fac) == pid:
		return "Aucun adversaire ici."
	if at_truce(pid, ctrl(o.fac)):
		return "Trêve en cours avec %s." % fname(ctrl(o.fac))
	var once := hero_once_reason(hid, "duel")   # the Champion's Challenge counts as its duel of the turn
	if once != "":
		return once
	if free:
		if h.type != "cha" or players[pid].cha_used:
			return "Votre Champion a déjà lancé son défi ce tour."
	else:
		return hero_ready_reason(pid, hid)
	return ""


func duel(pid: String, hid: int, tid: int, free: bool) -> Dictionary:
	if duel_reason(pid, hid, tid, free) != "":
		return {}
	if free:
		players[pid].cha_used = true
	else:
		_ready_hero(pid, hid)
		hap -= 1
	_hero_did(hid, "duel")
	var h := hero(hid)
	var o := hero(tid)
	var where: int = h.prov
	var da := rng.randi_range(1, 6)
	var db := rng.randi_range(1, 6)
	var ca := duel_force(h, "arme")
	var cb := duel_force(o, "armure")
	var ta := da + ca
	var tb := db + cb
	var gap := absi(ta - tb)
	var lines := ["Duel à %s : %s (%d + %d = %d) contre %s (%d + %d = %d)." % [provinces[h.prov].name, h.name, da, ca, ta, o.name, db, cb, tb]]
	var won := false
	var victor := ""   # player house that commands the winning hero ("": draw, or a lone neutral)
	var loser_comb := 0   # the duel quest needs a beaten hero of Combativity 2 or more
	if gap <= 3:
		lines.append("Écart de %d : les deux héros perdent 1 point de vie." % gap)
		lines.append(_hurt_hero(h, 1))
		lines.append(_hurt_hero(o, 1))
	else:
		var w := h if ta > tb else o
		var l := o if ta > tb else h
		loser_comb = comb(l)
		won = w == h
		victor = ctrl(w.fac) if players.has(ctrl(w.fac)) else ""
		_count(ctrl(w.fac), "dw")
		_count(ctrl(l.fac), "dl")
		var loss := 1 if gap <= 6 else 2
		lines.append("Écart de %d : %s l'emporte, %s perd %s." % [gap, w.name, l.name, "1 point de vie" if loss == 1 else "%d points de vie" % loss])
		var knocked_out: bool = l.pv <= loss  # at 0 HP, it already goes back to its capital
		lines.append(_hurt_hero(l, loss))
		if loss == 2 and heroes.has(l) and not knocked_out:
			# Forced retreat: to a province without enemy, its own by preference.
			var dest := -1
			for n: Variant in provinces[l.prov].adj:
				if not hostile_in(n, ctrl(l.fac)).is_empty():
					continue
				if dest < 0 or provinces[n].owner == l.fac:
					dest = n
				if provinces[n].owner == l.fac:
					break
			if dest >= 0:
				l.prov = dest
				lines.append("%s recule vers %s." % [l.name, provinces[dest].name])
	if victor != "" and loser_comb >= GameData.DUEL_QUEST_MIN_COMB:   # duel quest: to the first winner, challenger or not
		for q: Dictionary in quests:
			if q.kind == "duel" and not q.closed:
				q.closed = true
				_gain_pr(victor, 2, "Quêtes")
				lines.append("Quête %sremportée : +2 Prestige pour %s." % ["« %s » " % q.title if q.get("title", "") != "" else "de duel ", fname(victor)])
				break
	_sync_attachments()
	var txt := "\n".join(lines.filter(func(s: Variant) -> bool: return s != ""))
	# journal line: who and the outcome; the dice and the gap stay in its detail
	var fell: String = lines[1].get_slice(" : ", 1)
	log_msg("Duel à %s : %s contre %s. %s" % [provinces[where].name, h.name, o.name, fell.left(1).to_upper() + fell.substr(1)], pid, where, "duel", txt,
		{"dice": [da, db], "a": pid, "b": ctrl(o.fac), "na": h.name, "nb": o.name, "fa": ca, "fb": cb, "out": lines[1], "win": 0 if gap <= 3 else (1 if ta > tb else -1)})
	if involves_human(pid, o.fac):
		popup("Duel", txt, "duel", where, humans_among([pid, o.fac]))
	return {"txt": txt, "won": won}


func _hurt_hero(h: Dictionary, n: int, army: Array = []) -> String:
	h.pv -= n
	if h.pv > 0:
		return ""
	var lost := _strand_army(h, army)
	var home := capital_of(h.fac)
	if players.has(h.fac) and provinces[home].owner != h.fac:
		var caps := owned_capitals(h.fac)
		if not caps.is_empty():
			home = caps[0]
	h.prov = home
	h.pv = max_pv(h)  # at 0 HP: back to the capital; HP restored to max (prototype reading)
	return "%s est à bout de forces et rentre à %s.%s" % [h.name, provinces[home].name, lost]


## Hero at 0 HP: its army falls back to a nearby friendly province and stays there, immobile,
## until a hero of the house joins it again. army: companies already retreated by a battle.
func _strand_army(h: Dictionary, army: Array) -> String:
	if not players.has(h.fac):
		return ""
	var list: Array = army.filter(func(u: Variant) -> bool: return units.has(u))
	var text := ""
	if army.is_empty():
		list = units_in(h.prov).filter(func(u: Variant) -> bool: return ctrl(u.fac) == h.fac and not u.get("garrison", false))
		if list.is_empty():
			return ""
		var home_ground: bool = provinces[h.prov].owner == h.fac or ctrl(provinces[h.prov].owner) == h.fac
		if not home_ground:
			text = _retreat(list, h.fac, h.prov)
	var kept: Array = list.filter(func(u: Variant) -> bool: return units.has(u))
	for u: Variant in kept:
		u["stuck"] = true
	var tail := " Son armée est immobilisée." if not kept.is_empty() else ""
	return (" " + text if text != "" else "") + tail


# --- Diplomacy with the computer's houses -------------------------------------
# Basics: a sympathy gauge (-5..5) per house towards each other, truces and pacts
# bought with Richesses, companies and provinces sold. Only computer houses answer.

const TRUCE_TURNS := 3
const PACT_TURNS := 5


static func _pair(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


func sympathy(a: String, b: String) -> int:
	return sym.get("%s>%s" % [a, b], 0)


func _sym_add(a: String, b: String, n: int) -> void:
	sym["%s>%s" % [a, b]] = clampi(sympathy(a, b) + n, -5, 5)


func truce_with(a: String, b: String) -> Dictionary:
	var t: Dictionary = truces.get(_pair(a, b), {})
	return t if not t.is_empty() and turn <= t.until else {}


func is_pact(a: String, b: String) -> bool:
	return players.has(a) and players.has(b) and a != b and truce_with(a, b).get("kind", "") == "pact"


func at_truce(a: String, b: String) -> bool:
	return not truce_with(a, b).is_empty()


func _diplomacy_round() -> void:
	for k: String in truces.keys():
		if turn > truces[k].until:
			var ab := k.split("|")
			log_msg("La %s entre %s et %s prend fin." % ["trêve" if truces[k].kind == "truce" else "alliance temporaire", fname(ab[0]), fname(ab[1])], "", -1, "influence")
			truces.erase(k)
		else:
			var ab := k.split("|")
			_sym_add(ab[0], ab[1], 1)
			_sym_add(ab[1], ab[0], 1)


func truce_price(pid: String, other: String, pact_kind: String) -> int:
	return maxi(1, (3 if pact_kind == "truce" else 7) - sympathy(other, pid))


func diplo_reason(pid: String, other: String, pact_kind: String) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if not players.has(other) or other == pid or not (pact_kind == "truce" or pact_kind == "pact"):
		return "Maison inconnue."
	if humans.get(other, false):
		return "Seules les maisons de l'ordinateur acceptent de négocier ici."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if at_truce(pid, other):
		return "Vous êtes déjà en trêve ou alliés."
	if sympathy(other, pid) <= -3:
		return "%s refuse de négocier (sympathie : %d)." % [fname(other), sympathy(other, pid)]
	if pact_kind == "pact" and sympathy(other, pid) < 2:
		return "L'alliance temporaire demande une sympathie d'au moins 2."
	if players[pid].r < truce_price(pid, other, pact_kind):
		return "Pas assez de Richesses : il en faut %d." % truce_price(pid, other, pact_kind)
	return ""


func propose_truce(pid: String, other: String, pact_kind: String) -> bool:
	if diplo_reason(pid, other, pact_kind) != "":
		return false
	var price := truce_price(pid, other, pact_kind)
	_spend_act(pid)
	players[pid].r -= price
	players[other].r += price
	truces[_pair(pid, other)] = {"until": turn + (TRUCE_TURNS if pact_kind == "truce" else PACT_TURNS), "kind": pact_kind}
	_sym_add(other, pid, 1)
	var t := "%s obtient %s avec %s pour %d R." % [fname(pid), "une trêve" if pact_kind == "truce" else "une alliance temporaire", fname(other), price]
	log_msg(t, pid, -1, "influence")
	if humans.get(pid, false):
		popup("Diplomatie", t, "influence", -1, [pid])
	return true


@warning_ignore("integer_division")
func sell_company_price(uid: int) -> int:
	var u := unit(uid)
	return 0 if u.is_empty() else maxi(1, GameData.UNITS[u.type].c * 3 / 4)


func sell_company_reason(pid: String, other: String, uid: int) -> String:
	var u := unit(uid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if u.is_empty() or u.fac != pid or not players.has(other) or other == pid:
		return "Compagnie ou maison inconnue."
	if humans.get(other, false):
		return "Seules les maisons de l'ordinateur acceptent de négocier ici."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if sympathy(other, pid) < 0:
		return "%s refuse de négocier : sa sympathie envers vous est négative." % fname(other)
	if GameData.UNITS[u.type].rec and count_type(other, u.type) >= type_limit(other, u.type):
		return "%s a déjà le maximum de compagnies de ce type." % fname(other)
	if _free_capital(other) < 0:
		return "%s n'a aucune capitale sans ennemi." % fname(other)
	if players[other].r < sell_company_price(uid):
		return "%s n'a pas %d Richesses." % [fname(other), sell_company_price(uid)]
	return ""


func sell_company(pid: String, other: String, uid: int) -> bool:
	if sell_company_reason(pid, other, uid) != "":
		return false
	var price := sell_company_price(uid)
	var u := unit(uid)
	_spend_act(pid)
	players[pid].r += price
	players[other].r -= price
	u.fac = other
	u.prov = _free_capital(other)
	u.erase("stuck")
	u.erase("garrison")
	_sym_add(other, pid, 1)
	log_msg("%s vend %s à %s pour %d R." % [fname(pid), GameData.UNITS[u.type].s, fname(other), price], pid, u.prov, "recruit")
	return true


func sell_province_price(p: int) -> int:
	return 4 * provinces[p].inc


func sell_province_reason(pid: String, other: String, p: int) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if not _prov_ok(p) or not players.has(other) or other == pid:
		return "Province ou maison inconnue."
	if provinces[p].owner != pid or provinces[p].capital:
		return "Vous ne pouvez vendre que vos provinces, hors capitales."
	if humans.get(other, false):
		return "Seules les maisons de l'ordinateur acceptent de négocier ici."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if not units_in(p).is_empty() or not heroes_in(p).is_empty():
		return "Retirez d'abord les troupes et les héros de cette province."
	if sympathy(other, pid) < 0:
		return "%s refuse de négocier : sa sympathie envers vous est négative." % fname(other)
	if players[other].r < sell_province_price(p):
		return "%s n'a pas %d Richesses." % [fname(other), sell_province_price(p)]
	return ""


func sell_province(pid: String, other: String, p: int) -> bool:
	if sell_province_reason(pid, other, p) != "":
		return false
	var price := sell_province_price(p)
	_spend_act(pid)
	players[pid].r += price
	players[other].r -= price
	provinces[p].owner = other
	_sym_add(other, pid, 1)
	log_msg("%s vend %s à %s pour %d R." % [fname(pid), provinces[p].name, fname(other), price], pid, p, "conquest")
	return true


# --- Exchange between houses (no hero needed) -------------------------------------
## offer / ask: lists of ["r", amount], ["u", company id] or ["c", capital province].

func exchange_value(items: Array) -> int:
	var t := 0
	for it: Variant in items:
		if not it is Array or it.size() != 2:
			continue
		match it[0]:
			"r":
				t += int(it[1])
			"u":
				var u := unit(int(it[1]))
				if not u.is_empty():
					t += maxi(2, GameData.UNITS[u.type].c)
			"c":
				var inc := 0
				for q: Variant in regions[provinces[int(it[1])].region].provs:
					if provinces[q].owner == provinces[int(it[1])].owner:
						inc += provinces[q].inc
				t += 8 + 4 * inc
	return t


func _exchange_items_reason(who: String, to: String, items: Array) -> String:
	var seen := {}
	var caps := 0
	var types := {}
	for it: Variant in items:
		if not it is Array or it.size() != 2 or not (it[0] in ["r", "u", "c"]) or not (it[1] is int or it[1] is float):
			return "Échange invalide."
		var k := "%s%d" % [it[0], int(it[1])]
		if seen.has(k) or (it[0] == "r" and seen.has("r")):
			return "Le même élément figure deux fois."
		seen[k] = true
		var v := int(it[1])
		match it[0]:
			"r":
				if v < 1 or v > players[who].r:
					return "%s n'a pas %d Richesses." % [fname(who), v]
			"u":
				var u := unit(v)
				if u.is_empty() or u.fac != who:
					return "Compagnie inconnue."
				var tp: String = u.type
				types[tp] = int(types.get(tp, 0)) + 1
				if GameData.UNITS[tp].rec and count_type(to, tp) + int(types[tp]) > type_limit(to, tp):
					return "%s a déjà le maximum de compagnies de ce type." % fname(to)
			"c":
				if not _prov_ok(v) or not provinces[v].capital or provinces[v].owner != who:
					return "Capitale inconnue."
				for q: Variant in regions[provinces[v].region].provs:
					if not units_in(q).filter(func(u: Variant) -> bool: return ctrl(u.fac) == who).is_empty() or not heroes_in(q).filter(func(h: Variant) -> bool: return h.fac == who).is_empty():
						return "Retirez d'abord les troupes et les héros de la région de %s." % provinces[v].name
				caps += 1
	if caps > 0 and owned_capitals(who).size() <= caps:
		return "%s ne peut pas céder sa dernière capitale." % fname(who)
	var n_units := items.filter(func(it: Variant) -> bool: return it is Array and it.size() == 2 and it[0] == "u").size()
	if n_units > 0 and _free_capital(to) < 0:
		return "%s n'a aucune capitale sans ennemi." % fname(to)
	return ""


## Why `who` may not hand these items to `to` ("": it may), before any price is weighed.
func cede_reason(who: String, to: String, items: Array) -> String:
	return _exchange_items_reason(who, to, items)


func exchange_reason(pid: String, other: String, offer: Array, ask: Array) -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if not players.has(other) or other == pid:
		return "Maison inconnue."
	if humans.get(other, false):
		return "Seules les maisons de l'ordinateur acceptent de négocier ici."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if offer.is_empty() and ask.is_empty():
		return "Ajoutez quelque chose à échanger."
	if sympathy(other, pid) < 0:
		return "%s refuse de négocier : sa sympathie envers vous est négative." % fname(other)
	if ask.any(func(it: Variant) -> bool: return it is Array and it.size() == 2 and it[0] == "c"):
		return "%s ne cède pas ses capitales." % fname(other)
	var r := _exchange_items_reason(pid, other, offer)
	if r == "":
		r = _exchange_items_reason(other, pid, ask)
	if r != "":
		return r
	if exchange_value(offer) < exchange_value(ask):
		return "%s refuse : votre offre vaut %d, votre demande %d." % [fname(other), exchange_value(offer), exchange_value(ask)]
	return ""


func exchange(pid: String, other: String, offer: Array, ask: Array) -> bool:
	if exchange_reason(pid, other, offer, ask) != "":
		return false
	_spend_act(pid)
	_exchange_move(pid, other, offer)
	_exchange_move(other, pid, ask)
	if exchange_value(offer) >= 3:
		_sym_add(other, pid, 1)
	var t := "%s et %s échangent : %s contre %s." % [fname(pid), fname(other), _exchange_text(offer), _exchange_text(ask)]
	log_msg(t, pid, -1, "influence")
	_sync_attachments()
	return true


func _exchange_text(items: Array) -> String:
	var out := []
	for it: Variant in items:
		match it[0]:
			"r":
				out.append("%d R" % int(it[1]))
			"u":
				out.append(GameData.UNITS[unit(int(it[1])).type].s)
			"c":
				out.append(provinces[int(it[1])].name)
	return "rien" if out.is_empty() else ", ".join(out)


func _exchange_move(from: String, to: String, items: Array) -> void:
	for it: Variant in items:
		var v := int(it[1])
		match it[0]:
			"r":
				players[from].r -= v
				players[to].r += v
			"u":
				var u := unit(v)
				u.fac = to
				u.prov = _free_capital(to)
				u.erase("stuck")
				u.erase("garrison")
				u.erase("hero")
			"c":
				for q: Variant in regions[provinces[v].region].provs:
					if provinces[q].owner == from:
						_hand_over(q, to)


# --- Heroes: command, items, garrisons -------------------------------------------

func has_item(h: Dictionary, it: String) -> bool:
	return it in h.get("items", [])


func hero_cmd(h: Dictionary) -> int:
	return GameData.HERO_CMD[h.type] + h.get("ab", 0)


## Companies a house may keep in the field: what its heroes command.
func command_cap(pid: String) -> int:
	var n := 0
	for h: Dictionary in heroes:
		if h.fac == pid:
			n += hero_cmd(h)
	return n


## Field companies (not garrisons), plus those being recruited.
func field_count(pid: String) -> int:
	var n := units.filter(func(u: Variant) -> bool: return u.fac == pid and not u.get("garrison", false)).size()
	return n + players[pid].pending.size()


## Companies attached to a hero (unit key "hero"): at most hero_cmd, in the hero's province.
func attached_to(hid: int) -> Array:
	return units.filter(func(u: Variant) -> bool: return u.get("hero", -1) == hid)


func assign_reason(pid: String, uid: int, hid: int) -> String:
	var u := unit(uid)
	var h := hero(hid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if u.is_empty() or h.is_empty() or ctrl(u.fac) != pid or h.fac != pid:
		return "Compagnie ou héros inconnu."
	if u.get("garrison", false):
		return "Une garnison n'a pas de héros."
	if u.prov != h.prov:
		return "La compagnie et le héros doivent être dans la même province."
	if u.get("hero", -1) == hid:
		return "Ce héros commande déjà cette compagnie."
	if attached_to(hid).size() >= hero_cmd(h):
		return "%s commande déjà %d compagnies, son maximum." % [h.name, hero_cmd(h)]
	return ""


func assign_company(pid: String, uid: int, hid: int) -> bool:
	if assign_reason(pid, uid, hid) != "":
		return false
	var u := unit(uid)
	u["hero"] = hid
	log_msg("%s passe sous les ordres de %s." % [GameData.UNITS[u.type].s, hero(hid).name], pid, u.prov, "hero")
	return true


func detach_reason(pid: String, uid: int) -> String:
	var u := unit(uid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if u.is_empty() or ctrl(u.fac) != pid:
		return "Compagnie inconnue."
	if u.get("hero", -1) < 0:
		return "Aucun héros ne commande cette compagnie."
	return ""


func detach_company(pid: String, uid: int) -> bool:
	if detach_reason(pid, uid) != "":
		return false
	unit(uid).erase("hero")
	return true


## Free companies of pid in province p go under heroes that have room (new recruits, start).
func _auto_assign(pid: String, p: int) -> void:
	for u: Dictionary in units_in(p):
		if ctrl(u.fac) != pid or u.has("hero") or u.get("garrison", false):
			continue
		for h: Dictionary in heroes_in(p):
			if h.fac == pid and attached_to(h.id).size() < hero_cmd(h):
				u["hero"] = h.id
				break


## An attachment ends when the company and its hero are no longer together.
func _sync_attachments() -> void:
	for u: Dictionary in units:
		if u.has("hero"):
			var h := hero(u.hero)
			if h.is_empty() or h.prov != u.prov or h.fac != ctrl(u.fac) or u.get("garrison", false):
				u.erase("hero")


func _third_heroes() -> void:
	for pid: String in order:
		var count := {"dip": 0, "str": 0, "cha": 0}
		for h: Dictionary in heroes:
			if h.fac == pid:
				count[h.type] += 1
		var types: Array = count.keys().filter(func(k: Variant) -> bool: return count[k] < 2)
		if types.is_empty():
			continue
		var t: String = types[rng.randi_range(0, types.size() - 1)]
		var cap := capital_of(pid)
		if provinces[cap].owner != pid:
			var caps := owned_capitals(pid)
			if caps.is_empty():
				continue
			cap = caps[0]
		var h := _spawn_hero("%s de %s (2e)" % [GameData.HERO_TYPES[t].n, fname(pid)] if count[t] > 0 else "%s de %s" % [GameData.HERO_TYPES[t].n, fname(pid)], t, pid, cap)
		_auto_assign(pid, cap)
		var m := "%s accueille un troisième héros : %s." % [fname(pid), h.name]
		log_msg(m, pid, cap, "hero")
		if humans.get(pid, false):
			popup("Nouveau héros", m, "info", cap, [pid])


func _quest_item(h: Dictionary) -> String:
	var items: Array = h.get("items", [])
	if items.size() >= GameData.ITEM_MAX:
		return ""
	var keys: Array = GameData.ITEMS.keys()
	var it: String = keys[rng.randi_range(0, keys.size() - 1)]
	items.append(it)
	h["items"] = items
	return ", objet trouvé : %s" % GameData.ITEMS[it].n


func potion_reason(pid: String, hid: int) -> String:
	var h := hero(hid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	if not has_item(h, "potion"):
		return "Ce héros n'a pas de potion."
	if h.pv >= max_pv(h):
		return "Le héros est en pleine santé."
	return ""


func use_potion(pid: String, hid: int) -> bool:
	if potion_reason(pid, hid) != "":
		return false
	var h := hero(hid)
	h.items.erase("potion")
	h.pv += 1
	log_msg("%s boit une potion (+1 point de vie)." % h.name, pid, h.prov, "hero")
	return true


func give_item_reason(pid: String, hid: int, tid: int, it: String) -> String:
	var h := hero(hid)
	var o := hero(tid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if h.is_empty() or o.is_empty() or h.fac != pid or o.fac != pid or hid == tid:
		return "Héros inconnu."
	if not has_item(h, it):
		return "Le héros n'a pas cet objet."
	if h.prov != o.prov:
		return "Les héros doivent être dans la même province."
	if not hostile_in(h.prov, pid).is_empty():
		return "Un ennemi est dans la province."
	if o.get("items", []).size() >= GameData.ITEM_MAX:
		return "Ce héros porte déjà %d objets, son maximum." % GameData.ITEM_MAX
	return ""


func give_item(pid: String, hid: int, tid: int, it: String) -> bool:
	if give_item_reason(pid, hid, tid, it) != "":
		return false
	var h := hero(hid)
	var o := hero(tid)
	h.items.erase(it)
	var items: Array = o.get("items", [])
	items.append(it)
	o["items"] = items
	log_msg("%s donne %s à %s." % [h.name, GameData.ITEMS[it].n, o.name], pid, h.prov, "hero")
	return true


## Garrison: a company in one of your capitals stays there, defends it, and reinforces a hero's army.
func garrison_reason(pid: String, uid: int, on := true) -> String:
	var u := unit(uid)
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	if u.is_empty() or u.fac != pid:
		return "Compagnie inconnue."
	if players[pid].acts < 1:
		return "Plus aucune Action d'Autorité."
	if on:
		if u.get("garrison", false):
			return "Déjà en garnison."
		if not provinces[u.prov].capital or provinces[u.prov].owner != pid:
			return "Une garnison ne se place que dans une de vos capitales."
	elif not u.get("garrison", false):
		return "Cette compagnie n'est pas en garnison."
	return ""


func garrison(pid: String, uid: int) -> bool:
	if garrison_reason(pid, uid) != "":
		return false
	_spend_act(pid)
	var u := unit(uid)
	u["garrison"] = true
	u.erase("hero")
	log_msg("%s met %s en garnison à %s." % [fname(pid), GameData.UNITS[u.type].s, provinces[u.prov].name], pid, u.prov, "move")
	return true


func ungarrison(pid: String, uid: int) -> bool:
	if garrison_reason(pid, uid, false) != "":
		return false
	_spend_act(pid)
	unit(uid).erase("garrison")
	log_msg("%s lève une garnison à %s." % [fname(pid), provinces[unit(uid).prov].name], pid, unit(uid).prov, "move")
	return true


## Whether the Ether emanation still concerns pid (it is spent once per game per house).
func ether_open(pid: String) -> bool:
	return ether_prov >= 0 and not (players.has(pid) and players[pid].ether_used)


## choice: "r" (3 R) or a neutral house still independent (+2 tiers).
func ether_reason(pid: String, hid: int, choice := "r") -> String:
	if over or cur_pid() != pid:
		return "Ce n'est pas votre tour."
	var h := hero(hid)
	if choice != "r" and not (alive.get(choice, false) and kind(choice) == "neutral"):
		return "L'Éther ne donne de l'Influence qu'auprès d'une maison neutre."
	if ether_prov < 0:
		return "Aucune Émanation d'Éther pour l'instant."
	if h.is_empty() or h.fac != pid:
		return "Héros inconnu."
	if players[pid].ether_used:
		return "Votre maison y a déjà puisé."
	var once := hero_once_reason(hid, "ether")
	if once != "":
		return once
	if h.prov != ether_prov:
		return "Le héros doit être à %s." % provinces[ether_prov].name
	return hero_ready_reason(pid, hid)


## choice: "r" for 3 R, otherwise the id of a neutral house (+2 tiers).
func ether(pid: String, hid: int, choice: String) -> bool:
	if ether_reason(pid, hid, choice) != "":
		return false
	_ready_hero(pid, hid)
	hap -= 1
	_hero_did(hid, "ether")
	players[pid].ether_used = true
	if choice == "r":
		players[pid].r += 3
		log_msg("%s puise dans l'Éther : +3 R." % hero(hid).name, pid, hero(hid).prov, "ether")
	else:
		_gain_palier(pid, choice, 2, "Éther")
	return true


# --- Game master ---------------------------------------------------------------
## Off-rules adjustments, requested by the game master; each is noted in the log.
##   "res"       [house, "r" or "pr", delta]     Resources or Prestige (never below 0)
##   "add_unit"  [type, faction, province]
##   "del_unit"  [id]
##   "move_unit" [id, province]                   no battle or capture
##   "move_hero" [id, province]
##   "hero_pv"   [id, delta]                      between 1 and the maximum
##   "owner"     [province, faction]
##   "event"     [turn of GameData.EVENTS]               the event happens at once

const MJ_ARGS := {"res": [TYPE_STRING, TYPE_STRING, TYPE_INT], "add_unit": [TYPE_STRING, TYPE_STRING, TYPE_INT],
	"del_unit": [TYPE_INT], "move_unit": [TYPE_INT, TYPE_INT], "move_hero": [TYPE_INT, TYPE_INT],
	"hero_pv": [TYPE_INT, TYPE_INT], "owner": [TYPE_INT, TYPE_STRING], "event": [TYPE_INT]}


func _prov_ok(p: int) -> bool:
	return p >= 0 and p < provinces.size()


func mj_reason(op: String, a: Array) -> String:
	if not MJ_ARGS.has(op):
		return "Modification inconnue."
	var sig: Array = MJ_ARGS[op]
	if a.size() != sig.size():
		return "Modification invalide."
	for i in sig.size():
		if typeof(a[i]) != sig[i]:
			return "Modification invalide."
	if over:
		return "La partie est terminée."
	match op:
		"res":
			if not players.has(a[0]) or not a[1] in ["r", "pr"]:
				return "Maison ou valeur inconnue."
		"add_unit":
			if not GameData.UNITS.has(a[0]) or not GameData.FACTIONS.has(a[1]) or not _prov_ok(a[2]):
				return "Type, faction ou province inconnu."
		"del_unit":
			if unit(a[0]).is_empty():
				return "Compagnie inconnue."
		"move_unit":
			if unit(a[0]).is_empty() or not _prov_ok(a[1]):
				return "Compagnie ou province inconnue."
		"move_hero", "hero_pv":
			if hero(a[0]).is_empty():
				return "Héros inconnu."
			if op == "move_hero" and not _prov_ok(a[1]):
				return "Province inconnue."
		"owner":
			if not _prov_ok(a[0]) or not GameData.FACTIONS.has(a[1]):
				return "Province ou faction inconnue."
		"event":
			if not GameData.EVENTS.has(a[0]):
				return "Événement inconnu."
			if fired.has(a[0]):
				return "Cet événement a déjà eu lieu."
	return ""


func mj_edit(op: String, a: Array) -> bool:
	if mj_reason(op, a) != "":
		return false
	match op:
		"res":
			var P: Dictionary = players[a[0]]
			P[a[1]] = max(0, P[a[1]] + a[2])
			log_msg("MJ : %s %+d %s (%d)." % [fname(a[0]), a[2], "R" if a[1] == "r" else "Prestige", P[a[1]]], a[0], -1, "mj")
		"add_unit":
			var u := _spawn(a[0], a[1], a[2])
			log_msg("MJ : %s pour %s à %s." % [GameData.UNITS[u.type].n, fname(a[1]), provinces[a[2]].name], a[1], a[2], "mj")
		"del_unit":
			var u := unit(a[0])
			units.erase(u)
			log_msg("MJ : %s de %s retirée de %s." % [GameData.UNITS[u.type].s, fname(u.fac), provinces[u.prov].name], u.fac, u.prov, "mj")
		"move_unit":
			var u := unit(a[0])
			u.prov = a[1]
			log_msg("MJ : %s de %s placée à %s." % [GameData.UNITS[u.type].s, fname(u.fac), provinces[a[1]].name], u.fac, a[1], "mj")
		"move_hero":
			var h := hero(a[0])
			h.prov = a[1]
			log_msg("MJ : %s placé à %s." % [h.name, provinces[a[1]].name], h.fac, a[1], "mj")
		"hero_pv":
			var h := hero(a[0])
			h.pv = clampi(h.pv + a[1], 1, max_pv(h))
			log_msg("MJ : %s a maintenant %d PV." % [h.name, h.pv], h.fac, h.prov, "mj")
		"owner":
			_hand_over(a[0], a[1])
			log_msg("MJ : %s passe à %s." % [provinces[a[0]].name, fname(a[1])], a[1], a[0], "mj")
		"event":
			fire_event(a[0])
	return true
