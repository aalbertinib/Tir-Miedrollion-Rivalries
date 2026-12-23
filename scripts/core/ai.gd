class_name AI
extends RefCounted
## Simple AI for the houses nobody plays: attacks when favourable, recruits,
## marches on the most accessible capital, buys Influence. Its weights come from a
## profile per house (players[pid].ai, set by AI.assign).

## edge: lowest strength edge to attack; units: army size to stop recruiting at; rich: Richesses
## from which Influence comes before marching; inf_min: lowest R to buy Influence; dist: weight
## of the distance against the defence when picking a capital; stack: companies per march;
## duel: a Champion challenges equals (true) or only weaker heroes.
const PROFILES := {
	"equilibre": {"n": "Équilibré", "edge": 0, "units": 12, "rich": 8, "inf_min": 4, "dist": 2.0, "stack": 3, "duel": true},
	"conquerant": {"n": "Conquérant", "edge": 0, "units": 15, "rich": 12, "inf_min": 6, "dist": 1.5, "stack": 4, "duel": true},
	"diplomate": {"n": "Diplomate", "edge": 1, "units": 9, "rich": 5, "inf_min": 3, "dist": 3.0, "stack": 3, "duel": false},
	"prudent": {"n": "Prudent", "edge": 1, "units": 14, "rich": 10, "inf_min": 5, "dist": 2.5, "stack": 3, "duel": false},
}


## Gives every house a profile: style (a PROFILES key), or "" for one at random each.
## styles: house -> PROFILES key; a house missing or "" gets one at random.
static func assign(game: Game, styles := {}) -> void:
	var keys := PROFILES.keys()
	for pid: String in game.order:
		var s: String = str(styles.get(pid, ""))
		game.players[pid].ai = s if PROFILES.has(s) else keys[game.rng.randi_range(0, keys.size() - 1)]


static func prof(game: Game, pid: String) -> Dictionary:
	return PROFILES.get(game.players[pid].get("ai", "equilibre"), PROFILES.equilibre)


static func play_turn(game: Game, pid: String) -> void:
	var guard := 0
	while guard < 10 and step(game, pid):
		guard += 1
	finish(game, pid)


## One order of the house; false when it has nothing left to do.
static func step(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	if P.acts <= 0 or game.over:
		return false
	return _try_assign(game, pid) or _try_ungarrison(game, pid) or _try_battle(game, pid) or _try_garrison(game, pid) or _try_recruit(game, pid) or (P.r >= prof(game, pid).rich and _try_influence(game, pid)) \
		or _try_move(game, pid) or _try_influence(game, pid) or _try_resupply(game, pid)


## Heroes, then the orders are closed.
static func finish(game: Game, pid: String) -> void:
	if not game.over:
		_hero_turn(game, pid)
	game.close_orders()


## Companies without a hero go under one of the house's heroes in their province (free, no Action).
static func _try_assign(game: Game, pid: String) -> bool:
	var did := false
	for u: Variant in game.own_units(pid):
		if u.has("hero") or u.get("garrison", false):
			continue
		for h: Variant in game.heroes_in(u.prov):
			if h.fac == pid and game.assign_company(pid, u.id, h.id):
				did = true
				break
	return did


## Command slots of the house's heroes not yet filled.
static func _free_slots(game: Game, pid: String) -> int:
	var n := game.command_cap(pid)
	for u: Variant in game.own_units(pid):
		if u.has("hero"):
			n -= 1
	return n


## A company with no hero cannot march: in a capital it goes into garrison only when every hero's command is full.
static func _try_garrison(game: Game, pid: String) -> bool:
	if game.players[pid].acts < 2 or _free_slots(game, pid) > 0:
		return false
	for u: Variant in game.own_units(pid):
		if not u.has("hero") and not u.get("garrison", false) and game.garrison_reason(pid, u.id) == "":
			return game.garrison(pid, u.id)
	return false


## A garrison company beside one of the house's heroes with room goes back to the field.
static func _try_ungarrison(game: Game, pid: String) -> bool:
	if game.players[pid].acts < 2:
		return false
	for u: Variant in game.own_units(pid):
		if not u.get("garrison", false):
			continue
		for h: Variant in game.heroes_in(u.prov):
			if h.fac == pid and game.attached_to(h.id).size() < game.hero_cmd(h) and game.ungarrison(pid, u.id):
				return true
	return false


## Province of the nearest company (free or garrison) that a hero with room could take, or -1.
static func _pickup_goal(game: Game, pid: String, h: Dictionary) -> int:
	if game.attached_to(h.id).size() >= game.hero_cmd(h):
		return -1
	var dist: Dictionary = game.dist_map(h.prov)
	var best := -1
	var best_d := 1000
	for u: Variant in game.own_units(pid):
		if u.has("hero") or not dist.has(u.prov):
			continue
		if dist[u.prov] < best_d:
			best_d = dist[u.prov]
			best = u.prov
	return best


static func _try_battle(game: Game, pid: String) -> bool:
	var seen := {}
	for u: Variant in game.own_units(pid):
		if seen.has(u.prov):
			continue
		seen[u.prov] = true
		for t: Variant in game.battle_targets(pid, u.prov):
			var mine: Array = game.units_in(u.prov).filter(func(x: Variant) -> bool: return game.ctrl(x.fac) == pid)
			var theirs: Array = game.units_in(u.prov).filter(func(x: Variant) -> bool: return game.ctrl(x.fac) == t)
			var edge: int = game.strength(mine, "a") + game.hero_bonus(pid, u.prov).b - game.strength(theirs, "d") - game.hero_bonus(t, u.prov).b
			if edge >= prof(game, pid).edge and game.battle_reason(pid, u.prov, t) == "":
				game.battle(pid, u.prov, [], t)
				return true
	return false


static func _try_recruit(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	if game.own_units(pid).size() >= prof(game, pid).units or P.r < 3:
		return false
	var prefs := ["varh", "garde", "arch", "dhuir", "levee"] if game.rng.randf() < 0.6 else ["dhuir", "arch", "garde", "levee"]
	for c: Variant in game.owned_capitals(pid):
		for t: Variant in prefs:
			if game.recruit_reason(pid, c, t) == "":
				return game.recruit(pid, c, t)
	return false


static func _target_capital(game: Game, pid: String, from: int) -> int:
	var dist: Dictionary = game.dist_map(from)
	var best := -1
	var best_score := 1e9
	for p: Dictionary in game.provinces:
		if not p.capital or p.owner == pid or game.ctrl(p.owner) == pid or not dist.has(p.id) or game.at_truce(pid, game.ctrl(p.owner)):
			continue
		var def: int = game.strength(game.hostile_in(p.id, pid), "d")
		var score: float = dist[p.id] * prof(game, pid).dist + def
		if score < best_score:
			best_score = score
			best = p.id
	return best


static func _try_move(game: Game, pid: String) -> bool:
	var stacks := {}
	for u: Variant in game.own_units(pid):
		if game.unit_range(u) > 0 and u.has("hero"):
			stacks[u.prov] = stacks.get(u.prov, []) + [u]
	var provs := stacks.keys()
	provs.sort_custom(func(a: Variant, b: Variant) -> bool: return stacks[a].size() > stacks[b].size())
	for p: Variant in provs:
		if not game.battle_targets(pid, p).is_empty():
			continue  # stay put to fight
		var movable: Array = stacks[p]
		if game.provinces[p].capital and game.provinces[p].owner == pid:
			var here: int = game.units_in(p).filter(func(x: Variant) -> bool: return game.ctrl(x.fac) == pid).size()
			if here <= 1:
				continue
			movable = movable.slice(0, mini(movable.size(), here - 1))  # leave a garrison
		movable = movable.slice(0, mini(prof(game, pid).stack, 3))   # one march order moves 3 companies at most
		if movable.is_empty():
			continue
		var target := _target_capital(game, pid, p)
		if target < 0:
			continue
		var to_t: Dictionary = game.dist_map(target)
		var ids := movable.map(func(x: Variant) -> Variant: return x.id)
		var reach: Dictionary = game.unit_reach(pid, ids)
		var atk: int = game.strength(movable, "a")
		var best := -1
		var best_d: int = to_t.get(p, 99)
		for d: Variant in reach:
			var hostile: Array = game.hostile_in(d, pid)
			if not hostile.is_empty() and atk + 1 < game.strength(hostile, "d"):
				continue
			if to_t.get(d, 99) < best_d:
				best_d = to_t[d]
				best = d
		if best >= 0 and game.move_units(pid, ids, best):
			game.close_orders()
			return true
	return false


static func _try_influence(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	if P.r < prof(game, pid).inf_min:
		return false
	var best := ""
	var best_n := -1
	for f: String in game.alive:
		if game.allies[f] != "" and game.allies[f] != pid:
			continue
		if game.influence_hero(pid, f) >= 0 and P.inf[f] > best_n:
			best_n = P.inf[f]
			best = f
	if best == "":
		return false
	return game.influence(pid, best, game.influence_hero(pid, best))


static func _try_resupply(game: Game, pid: String) -> bool:
	for u: Variant in game.own_units(pid):
		if u.dis and game.resupply_reason(pid, u.prov) == "":
			return game.resupply(pid, u.prov)
	return false


static func _hero_turn(game: Game, pid: String) -> void:
	var mine: Array = game.heroes.filter(func(hero: Dictionary) -> bool: return hero.fac == pid)
	if mine.is_empty():
		return
	for h: Variant in mine:
		if game.potion_reason(pid, h.id) == "" and h.pv < game.max_pv(h) - 1:
			game.use_potion(pid, h.id)
	for h: Variant in mine:
		if h.type == "cha":
			for o: Variant in game.duel_targets(h):
				var bold: bool = prof(game, pid).duel
				if (game.comb(h) >= game.comb(o) if bold else game.comb(h) > game.comb(o)) and game.duel_reason(pid, h.id, o.id, true) == "":
					game.duel(pid, h.id, o.id, true)
					break
	var h: Dictionary = mine[game.rng.randi_range(0, mine.size() - 1)]
	var picker: Array = mine.filter(func(x: Variant) -> bool: return _pickup_goal(game, pid, x) >= 0 and _pickup_goal(game, pid, x) != x.prov)
	if not picker.is_empty():
		h = picker[game.rng.randi_range(0, picker.size() - 1)]
	if not game.activate(pid, h.id):
		return
	var goal := _pickup_goal(game, pid, h)
	for q: Dictionary in game.quests:
		if goal < 0 and q.kind == "prov" and not q.closed and game.quest_fits(q, h) and not q.done.has(pid) and game.quest_seen(q, pid):
			goal = q.prov
	if goal < 0 and game.ether_prov >= 0 and game.turn >= 10 and not game.players[pid].ether_used:
		goal = game.ether_prov
	if goal < 0:
		var army: Array = game.own_units(pid)
		goal = army[0].prov if not army.is_empty() else h.prov
	var steps := 0
	while game.hap > 0 and steps < 4 and game.heroes.has(h):
		steps += 1
		if game.quest_reason(pid, h.id) == "":
			game.do_quest(pid, h.id, "cb" if game.rng.randf() < 0.5 else "pv")
			break
		if game.ether_reason(pid, h.id) == "":
			game.ether(pid, h.id, "r")
			continue
		var foes: Array = game.duel_targets(h)
		if not foes.is_empty() and game.comb(h) > game.comb(foes[0]) and h.pv > 1:
			game.duel(pid, h.id, foes[0].id, false)
			continue
		if h.prov == goal or not game.quest_here(h).is_empty():
			if game.quest_here(h).is_empty():
				break
			continue
		var to_goal: Dictionary = game.dist_map(goal)
		var best := -1
		var best_d: int = to_goal.get(h.prov, 99)
		for d: Variant in game.hero_reach(h):
			if to_goal.get(d, 99) < best_d:
				best_d = to_goal[d]
				best = d
		if best < 0 or not game.hero_move(pid, h.id, best):
			break
