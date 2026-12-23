class_name AI
extends RefCounted
## AI for the houses nobody plays. Heroes lead armies (companies attached to them) or act alone
## as envoys (Influence in neutral capitals, quests); armies converge on one target capital and
## attack when the odds are good. Weights: a style per house (players[pid].ai, PROFILES) and a
## level (players[pid].lvl, LEVELS) that plays better or worse, never with extra resources.

## odds: lowest (wins − losses) out of 10 die faces to attack; envoys: heroes sent alone for
## Influence (0 none, 1 one Diplomat, 2 every Diplomat and an army-less Champion); garr: garrison
## companies wanted per capital; reserve: R kept for Influence and resupply; dist: weight of the
## distance against the defence when picking a capital; neutral: weight of a neutral capital as a
## target (0 never while invested); duel: a Champion challenges equals (true) or only weaker heroes.
const PROFILES := {
	"equilibre": {"n": "Équilibré", "odds": 1, "envoys": 1, "garr": 1, "reserve": 4, "dist": 2.0, "neutral": 1.0, "duel": true},
	"conquerant": {"n": "Conquérant", "odds": 0, "envoys": 0, "garr": 1, "reserve": 2, "dist": 1.5, "neutral": 1.2, "duel": true},
	"diplomate": {"n": "Diplomate", "odds": 2, "envoys": 2, "garr": 1, "reserve": 6, "dist": 3.0, "neutral": 0.0, "duel": false},
	"prudent": {"n": "Prudent", "odds": 2, "envoys": 1, "garr": 2, "reserve": 5, "dist": 2.5, "neutral": 0.8, "duel": false},
}

## slip: chance to stop the turn before each order; plan: armies gather on one target and wait
## for each other; odds: added to the style's threshold; second: buys a 2nd hero activation;
## care: items, potions, resupply before attacking, defence of threatened capitals; lead: aims at
## the Prestige leader; trade: buys spare garrison companies from other computer houses.
## hidden: kept out of the pickers (Difficile wins no more often than Normal in simulations).
const LEVELS := {
	"facile": {"n": "Facile", "slip": 0.1, "plan": false, "odds": -1, "second": false, "care": false, "lead": false, "trade": false},
	"normal": {"n": "Normal", "slip": 0.0, "plan": false, "odds": 0, "second": false, "care": true, "lead": false, "trade": false},
	"difficile": {"n": "Difficile", "hidden": true, "slip": 0.0, "plan": false, "odds": -2, "second": true, "care": true, "lead": true, "trade": true},
}
const LEVEL_DEFAULT := "normal"
## Key of the level in the styles dictionary given to assign() (setup screen, online lobby).
const LEVEL_KEY := "lvl"

## Orders of one turn at most (step() calls), free ones included.
const MAX_STEPS := 20

## Distance maps of the map (adjacency only), kept for the game they were computed on.
static var _dist := {}
static var _dist_for := 0


static func _dm(game: Game, p: int) -> Dictionary:
	if _dist_for != game.get_instance_id():
		_dist = {}
		_dist_for = game.get_instance_id()
	if not _dist.has(p):
		_dist[p] = game.dist_map(p)
	return _dist[p]


## Gives every house a style (styles: house -> PROFILES key, missing or "" = at random) and the
## level styles[LEVEL_KEY] (a LEVELS key, missing = LEVEL_DEFAULT).
static func assign(game: Game, styles := {}) -> void:
	var keys := PROFILES.keys()
	var level: String = str(styles.get(LEVEL_KEY, LEVEL_DEFAULT))
	for pid: String in game.order:
		var s: String = str(styles.get(pid, ""))
		game.players[pid].ai = s if PROFILES.has(s) else keys[game.rng.randi_range(0, keys.size() - 1)]
		game.players[pid].lvl = level if LEVELS.has(level) else LEVEL_DEFAULT


static func prof(game: Game, pid: String) -> Dictionary:
	return PROFILES.get(game.players[pid].get("ai", "equilibre"), PROFILES.equilibre)


static func lvl(game: Game, pid: String) -> Dictionary:
	return LEVELS.get(game.players[pid].get("lvl", LEVEL_DEFAULT), LEVELS[LEVEL_DEFAULT])


static func play_turn(game: Game, pid: String) -> void:
	var guard := 0
	while guard < MAX_STEPS and step(game, pid):
		guard += 1
	finish(game, pid)


## One order of the house (free ones too); false when it has nothing left to do.
static func step(game: Game, pid: String) -> bool:
	if game.over or game.cur_pid() != pid:
		return false
	var P: Dictionary = game.players[pid]
	if P.acts <= 0 and P.activ <= 0:
		return false
	if lvl(game, pid).slip > 0.0 and game.rng.randf() < lvl(game, pid).slip:
		return false
	_note_envoys(game, pid)
	_near = {}
	if _try_assign(game, pid) or _try_care(game, pid) or _try_challenge(game, pid) or _try_hero(game, pid, false):
		return true
	if P.acts <= 0:
		return false
	return _try_battle(game, pid) or _try_ungarrison(game, pid) or _try_recruit(game, pid) or _try_move(game, pid) \
		or _try_resupply(game, pid) or _try_hero(game, pid, true) or _try_levy(game, pid) or _try_trade(game, pid) \
		or _try_garrison(game, pid)


static func finish(game: Game, pid: String) -> void:
	game.close_orders()


# --- Roles ------------------------------------------------------------------------

static func _heroes(game: Game, pid: String) -> Array:
	return game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == pid)


## Heroes that act alone (Influence, quests) and take no company.
static func _envoys(game: Game, pid: String) -> Array:
	var want: int = prof(game, pid).envoys
	if want <= 0 or _targets_inf(game, pid).is_empty():
		return []
	var mine := _heroes(game, pid)
	var dips: Array = mine.filter(func(h: Dictionary) -> bool: return h.type == "dip")
	if want == 1:
		return dips.slice(0, 1) if mine.size() >= 3 else []   # with 2 heroes, both lead armies
	var chas: Array = mine.filter(func(h: Dictionary) -> bool: return h.type == "cha" and game.attached_to(h.id).is_empty())
	return dips + chas.slice(0, 1) if mine.size() > dips.size() + 1 else dips


## Envoy ids of the house, worked out once per step (_note_envoys).
static var _env := {}
static var _near := {}   # province -> _hostile_near(), for the current step


static func _note_envoys(game: Game, pid: String) -> void:
	_env = {}
	for e: Dictionary in _envoys(game, pid):
		_env[e.id] = true


static func _is_envoy(_game: Game, _pid: String, h: Dictionary) -> bool:
	return _env.has(h.id)


static func _room(game: Game, h: Dictionary) -> int:
	return game.hero_cmd(h) - game.attached_to(h.id).size()


# --- Free orders -----------------------------------------------------------------

## Companies without a hero go under a hero of the house in their province (free).
static func _try_assign(game: Game, pid: String) -> bool:
	var did := false
	for u: Variant in game.own_units(pid):
		if u.has("hero") or u.get("garrison", false) or u.fac != pid:
			continue
		for h: Variant in game.heroes_in(u.prov):
			if h.fac == pid and not _is_envoy(game, pid, h) and game.assign_company(pid, u.id, h.id):
				did = true
				break
	return did


## Potions on hurt heroes, items handed to the hero that uses them best (free).
static func _try_care(game: Game, pid: String) -> bool:
	if not lvl(game, pid).care:
		return false
	for h: Variant in _heroes(game, pid):
		if h.pv < game.max_pv(h) and game.potion_reason(pid, h.id) == "":
			return game.use_potion(pid, h.id)
	for h: Variant in _heroes(game, pid):
		for o: Variant in game.heroes_in(h.prov):
			if o.fac != pid or o.id == h.id:
				continue
			for it: Variant in h.get("items", []):
				if _item_worth(game, pid, o, it) > _item_worth(game, pid, h, it) and game.give_item_reason(pid, h.id, o.id, it) == "":
					return game.give_item(pid, h.id, o.id, it)
	return false


static func _item_worth(game: Game, pid: String, h: Dictionary, it: String) -> int:
	var lead := game.attached_to(h.id).size()
	match it:
		"banniere_a", "banniere_d":
			return lead * (3 if h.type == "str" else 2)
		"arme", "armure":
			return 4 if h.type == "cha" else 1
		"bottes":
			return 4 if _is_envoy(game, pid, h) else (2 if lead == 0 else 0)
	return 1


## Champion's challenge (free, once a turn) on a hero it should beat.
static func _try_challenge(game: Game, pid: String) -> bool:
	if game.players[pid].cha_used:
		return false
	for h: Variant in _heroes(game, pid):
		if h.type != "cha":
			continue
		for o: Variant in game.duel_targets(h):
			if game.duel_reason(pid, h.id, o.id, true) == "" and _duel_ok(game, pid, h, o):
				game.duel(pid, h.id, o.id, true)
				return true
	return false


static func _duel_ok(game: Game, pid: String, h: Dictionary, o: Dictionary) -> bool:
	var d: Dictionary = game.duel_odds(h.id, o.id)
	var win: int = d.win1 + d.win2
	var lose: int = d.lose1 + d.lose2
	if h.pv <= 1 and d.both + lose > 0:
		return false
	return win >= lose if prof(game, pid).duel else win > lose + 4


# --- Hero activation ---------------------------------------------------------------

## One hero activation spent on the best job: a quest, Influence, a duel, the Ether, or a walk
## (envoys to a neutral capital, leaderless heroes to companies waiting for them).
## paid: the 2nd activation, for 1 Action (better levels, only for a job worth it).
static func _try_hero(game: Game, pid: String, paid: bool) -> bool:
	var P: Dictionary = game.players[pid]
	if paid:
		if not (lvl(game, pid).second or prof(game, pid).envoys >= 2) or P.activ > 0 or P.traded or P.acts < 1:
			return false
	elif P.activ <= 0:
		return false
	var best := {}
	var best_s := 0.0
	for h: Variant in _heroes(game, pid):
		if game.activate_reason(pid, h.id) != "":
			continue
		var job := _job(game, pid, h)
		if not job.is_empty() and job.s > best_s:
			best_s = job.s
			best = job
	if best.is_empty() or (paid and best_s < 7.0):
		return false
	return _do_job(game, pid, best)


static func _job(game: Game, pid: String, h: Dictionary) -> Dictionary:
	var P: Dictionary = game.players[pid]
	var lead := not game.attached_to(h.id).is_empty()
	var once: Array = h.get("did", [])
	if not "quest" in once and not game.quest_here(h).is_empty():
		return {"h": h, "k": "quest", "s": 10.0}
	if not "influence" in once and P.r >= GameData.HERO_INFL_COST:
		for f: Variant in _targets_inf(game, pid):
			if h.prov == game.capital_of(f) and game.influence_reason(pid, f, h.id) == "":
				return {"h": h, "k": "inf", "f": f, "s": 9.0 + (1.0 if P.inf[f] in [2, 4, 9] else 0.0)}
	if game.ether_reason(pid, h.id, "r") == "":
		return {"h": h, "k": "ether", "s": 8.0}
	if not "duel" in once:
		for o: Variant in game.duel_targets(h):
			if _duel_ok(game, pid, h, o) and game.duel_reason(pid, h.id, o.id, false) == "":
				return {"h": h, "k": "duel", "o": o, "s": 5.0}
	if lead and not _is_envoy(game, pid, h):
		return {}   # an army leader travels with its army (marches), never alone
	var goal := _walk_goal(game, pid, h)
	if goal < 0 or goal == h.prov:
		return {}
	var d: int = _dm(game, goal).get(h.prov, 99)
	return {"h": h, "k": "walk", "goal": goal, "s": 6.0 - 0.3 * d}


## Where a hero without an army goes: companies waiting for a hero, else (envoys) a neutral
## capital to invest in or a quest, else a quest, the Ether, or home.
static func _walk_goal(game: Game, pid: String, h: Dictionary) -> int:
	var envoy := _is_envoy(game, pid, h)
	var dist: Dictionary = _dm(game, h.prov)
	if not envoy and _room(game, h) > 0:
		var best := -1
		var best_d := 99
		for u: Variant in game.own_units(pid):
			if u.fac == pid and not u.has("hero") and dist.get(u.prov, 99) < best_d and (not u.get("garrison", false) or u.get("stuck", false) == false):
				best_d = dist[u.prov]
				best = u.prov
		if best >= 0 and best_d <= 6:
			return best
	var q := _quest_goal(game, pid, h, 4 if envoy else 6)
	if envoy:
		var f := _envoy_target(game, pid, h)
		if f != "" and (q < 0 or game.players[pid].inf[f] >= 1):
			return game.capital_of(f)
	if q >= 0:
		return q
	if game.ether_open(pid) and game.turn >= 10:
		return game.ether_prov
	if envoy:
		var f2 := _envoy_target(game, pid, h)
		if f2 != "":
			return game.capital_of(f2)
	var caps := game.owned_capitals(pid)
	return caps[0] if not caps.is_empty() else -1


static func _quest_goal(game: Game, pid: String, h: Dictionary, within: int) -> int:
	var dist: Dictionary = _dm(game, h.prov)
	var best := -1
	var best_d := within + 1
	for q: Dictionary in game.quests:
		if q.kind == "prov" and not q.closed and game.quest_fits(q, h) and not q.done.has(pid) and game.quest_seen(q, pid) \
				and dist.get(q.prov, 99) < best_d and game.turn < q.ann + 4:
			best_d = dist[q.prov]
			best = q.prov
	return best


## Neutral houses (and the Curie) where Influence still buys something for pid.
static func _targets_inf(game: Game, pid: String) -> Array:
	var out: Array = []
	for f: String in game.alive:
		if game.alive[f] and (game.allies[f] == "" or game.allies[f] == pid) and game.players[pid].inf[f] < 10:
			out.append(f)
	return out


## The house an envoy invests in: highest tier already reached first, then the nearest.
static func _envoy_target(game: Game, pid: String, h: Dictionary) -> String:
	var dist: Dictionary = _dm(game, h.prov)
	var best := ""
	var best_s := -1e9
	for f: Variant in _targets_inf(game, pid):
		var cap := game.capital_of(f)
		if not dist.has(cap):
			continue
		var s: float = 2.0 * game.players[pid].inf[f] - 1.5 * dist[cap] + (2.0 if game.kind(f) == "neutral" else 0.0)
		for o: String in game.order:
			if o != pid and game.players[o].inf[f] > game.players[pid].inf[f] + 2:
				s -= 4.0   # another house is far ahead there
		if s > best_s:
			best_s = s
			best = f
	return best


static func _do_job(game: Game, pid: String, job: Dictionary) -> bool:
	var h: Dictionary = job.h
	match job.k:
		"quest":
			return game.do_quest(pid, h.id, _quest_bonus(game, pid, h))
		"inf":
			if not game.influence(pid, job.f, h.id):
				return false
		"ether":
			if not game.ether(pid, h.id, _ether_choice(game, pid)):
				return false
		"duel":
			game.duel(pid, h.id, job.o.id, false)
		"walk":
			if not _walk(game, pid, h, job.goal):
				return false
	while game.hap > 0 and game.heroes.has(h) and game.active_hero == h.id:   # what is left of the activation
		var next := _job(game, pid, h)
		if next.is_empty() or next.k == "quest" and game.hap < 2:
			break
		if next.k == "walk" and not _walk(game, pid, h, next.goal):
			break
		if next.k != "walk" and not _do_job(game, pid, next):
			break
	return true


static func _walk(game: Game, pid: String, h: Dictionary, goal: int) -> bool:
	var to_goal: Dictionary = _dm(game, goal)
	var best := -1
	var best_d: int = to_goal.get(h.prov, 99)
	for d: Variant in game.hero_reach(h):
		if to_goal.get(d, 99) < best_d and not _hero_unsafe(game, pid, h, d):
			best_d = to_goal[d]
			best = d
	return best >= 0 and game.hero_move(pid, h.id, best)


## A lone hero stays off provinces where a stronger hostile hero waits.
static func _hero_unsafe(game: Game, pid: String, h: Dictionary, p: int) -> bool:
	for o: Variant in game.heroes_in(p):
		if game.ctrl(o.fac) != pid and game.players.has(game.ctrl(o.fac)) and game.comb(o) > game.comb(h):
			return true
	return false


static func _quest_bonus(game: Game, pid: String, h: Dictionary) -> String:
	if not _is_envoy(game, pid, h) and game.hero_cmd(h) < 4 and h.get("ab", 0) < GameData.COMPANY_BONUS_MAX:
		return "ab"
	return "pv" if h.pv < game.max_pv(h) or h.type != "cha" else "cb"


static func _ether_choice(game: Game, pid: String) -> String:
	var best := "r"
	for f: Variant in _targets_inf(game, pid):
		if game.kind(f) == "neutral" and game.players[pid].inf[f] in [1, 3, 8]:
			best = f
	return best


# --- Battles and marches -----------------------------------------------------------

static func _threshold(game: Game, pid: String) -> int:
	return prof(game, pid).odds + lvl(game, pid).odds


## The same threshold in (attack − defence) points: each point moves about 2 die faces of 10.
@warning_ignore("integer_division")
static func _edge_need(game: Game, pid: String) -> int:
	return (_threshold(game, pid) + 1) / 2


static func _try_battle(game: Game, pid: String) -> bool:
	var seen := {}
	for u: Variant in game.own_units(pid):
		if seen.has(u.prov):
			continue
		seen[u.prov] = true
		var p: int = u.prov
		for t: Variant in game.battle_targets(pid, p):
			if game.battle_reason(pid, p, t) != "" or not _may_attack(game, pid, t):
				continue
			var o: Dictionary = game.battle_odds(pid, p, [], t)
			var need := _threshold(game, pid)
			if game.provinces[p].owner == pid:
				need -= 2   # the enemy stands on our land: drive it out
			if o.win - o.lose >= need or not lvl(game, pid).plan and o.A >= o.Df:
				game.battle(pid, p, [], t)
				return true
	return false


## Attacking a neutral house wipes the Influence invested in it: the Diplomate never does it
## while it has some there, others weigh what they lose against rivals.
static func _may_attack(game: Game, pid: String, t: String) -> bool:
	if game.players.has(t):
		return true
	var mine: int = game.players[pid].inf.get(t, 0)
	if mine <= 0:
		return true
	if prof(game, pid).neutral <= 0.0:
		return false
	return mine <= 2


## Capital the house's armies converge on (-1: none). from: an army's province (no plan) or -1.
static func _target(game: Game, pid: String, from := -1) -> int:
	var armies := _armies(game, pid)
	if armies.is_empty():
		return -1
	var dists: Array = []
	if from >= 0:
		dists.append(_dm(game, from))
	else:
		for p: Variant in armies:
			dists.append(_dm(game, p))
	var leader := _leader(game, pid)
	var force: Array = game.own_units(pid).filter(func(u: Variant) -> bool: return u.has("hero") and not u.get("stuck", false)) if from < 0 else _movable(game, pid, from)
	var best := -1
	var best_s := 1e9
	for pr: Dictionary in game.provinces:
		if not pr.capital or game.ctrl(pr.owner) == pid or game.at_truce(pid, game.ctrl(pr.owner)):
			continue
		var owner: String = game.ctrl(pr.owner)
		var d := 0.0
		var ok := true
		for dm: Dictionary in dists:
			if not dm.has(pr.id):
				ok = false
				break
			d += dm[pr.id]
		if not ok:
			continue
		d /= dists.size()
		if not game.hostile_in(pr.id, pid).is_empty() and _edge(game, pid, force, pr.id) < _edge_need(game, pid):
			continue   # more than all our armies together can take
		var s: float = d * prof(game, pid).dist + game.strength(game.hostile_in(pr.id, pid), "d") + game.hero_bonus(owner, pr.id).b
		if not game.players.has(owner):
			var w: float = prof(game, pid).neutral
			if w <= 0.0 and game.players[pid].inf.get(pr.owner, 0) > 0 or not _may_attack(game, pid, pr.owner):
				continue
			s /= maxf(w, 0.1)
			for o: String in game.order:
				if o != pid and game.players[o].inf.get(pr.owner, 0) >= 3:
					s -= 1.5   # breaks a rival's investment
		elif lvl(game, pid).lead and owner == leader:
			s -= 3.0
		if s < best_s:
			best_s = s
			best = pr.id
	return best


## House with the most Prestige other than pid.
static func _leader(game: Game, pid: String) -> String:
	var best := ""
	for o: String in game.order:
		if o != pid and (best == "" or game.players[o].pr > game.players[best].pr):
			best = o
	return best


## Provinces where the house has companies under its heroes (field armies).
static func _armies(game: Game, pid: String) -> Array:
	var out: Array = []
	for u: Variant in game.own_units(pid):
		if u.has("hero") and not out.has(u.prov):
			out.append(u.prov)
	return out


## Field companies of pid in p that can march now, grouped by leading hero (≤ 3 per order).
static func _movable(game: Game, pid: String, p: int) -> Array:
	return game.own_units(pid).filter(func(u: Variant) -> bool: return u.prov == p and u.has("hero") and game.unit_range(u) > 0 and not u.get("stuck", false))


## Strength-based odds shortcut: (attack − defence) of my companies + hero against the hostiles of p.
static func _edge(game: Game, pid: String, mine: Array, p: int) -> int:
	var hostile: Array = game.hostile_in(p, pid)
	if hostile.is_empty():
		return 99
	var foe := game.ctrl(hostile[0].fac)
	var hb := 0
	for u: Variant in mine:
		var h := game.hero(u.get("hero", -1))
		if not h.is_empty():
			hb = maxi(hb, (3 if h.type == "str" else 2) + (1 if game.has_item(h, "banniere_a") else 0))
	return game.strength(mine, "a") + hb - game.strength(hostile, "d") - game.hero_bonus(foe, p, -2, "d").b


static func _try_move(game: Game, pid: String) -> bool:
	var plan: bool = lvl(game, pid).plan
	var threat := _threatened(game, pid) if lvl(game, pid).care else -1
	var target := _target(game, pid) if plan else -1
	var armies := _armies(game, pid)
	armies.sort_custom(func(a: Variant, b: Variant) -> bool: return _movable(game, pid, a).size() > _movable(game, pid, b).size())
	for p: Variant in armies:
		var here := _movable(game, pid, p)
		if here.is_empty():
			continue
		if not game.battle_targets(pid, p).is_empty() and _edge(game, pid, here, p) >= -2:
			continue   # stay to fight (or to be reinforced)
		var goal := threat if threat >= 0 and _dm(game, threat).get(p, 99) <= 3 and p != threat else (target if plan else _target(game, pid, p))
		var q := _army_quest(game, pid, p)
		if q >= 0 and threat < 0:
			goal = q
		var refill := _refill_goal(game, pid, p)
		if refill >= 0 and threat < 0 and q < 0:
			goal = refill
		if goal < 0 or goal == p:
			continue
		var ids := _order_ids(game, here)
		if game.provinces[p].capital and game.provinces[p].owner == pid and _home_guard(game, pid, p) - ids.size() < 1 and not _hostile_near(game, pid, p).is_empty() and threat != goal:
			continue   # the last defenders of a threatened capital stay
		var dest := _prey(game, pid, ids, p)
		if dest < 0:
			dest = _step_dest(game, pid, ids, p, goal, plan)
		if dest >= 0 and game.move_units(pid, ids, dest):
			game.close_orders()
			return true
	return false


## Companies of one march order: those of the hero with the most companies here, then others, 3 at most.
static func _order_ids(game: Game, here: Array) -> Array:
	var by_hero := {}
	for u: Variant in here:
		by_hero[u.hero] = by_hero.get(u.hero, []) + [u]
	var groups: Array = by_hero.values()
	groups.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	var ids: Array = []
	for g: Array in groups:
		if ids.size() + g.size() > 3:
			continue
		for u: Variant in g:
			ids.append(u.id)
	if ids.is_empty():
		for u: Variant in groups[0].slice(0, 3):
			ids.append(u.id)
	return ids


## Best province to march to towards goal; into hostile troops only with enough strength
## (with plan: the whole stack here and what is already there).
static func _step_dest(game: Game, pid: String, ids: Array, p: int, goal: int, plan: bool) -> int:
	var to_goal: Dictionary = _dm(game, goal)
	var reach: Dictionary = game.unit_reach(pid, ids)
	var moving: Array = ids.map(func(id: Variant) -> Dictionary: return game.unit(id))
	var stack: Array = _movable(game, pid, p) if plan else moving
	var best := -1
	var best_d: int = to_goal.get(p, 99)
	for d: Variant in reach:
		var dd: int = to_goal.get(d, 99)
		if dd >= best_d:
			continue
		if not game.hostile_in(d, pid).is_empty():
			var there: Array = game.own_units(pid).filter(func(u: Variant) -> bool: return u.prov == d and u.has("hero"))
			var need := _edge_need(game, pid) if plan else -2
			if _edge(game, pid, stack + there, d) < need:
				continue
			if plan and stack.size() > ids.size() and game.players[pid].acts < 3:
				continue   # the rest of the stack could not follow and fight this turn
		best_d = dd
		best = d
	return best


## A province within this march where hostile field troops (not a neutral capital) can be beaten.
static func _prey(game: Game, pid: String, ids: Array, p: int) -> int:
	var moving: Array = ids.map(func(id: Variant) -> Dictionary: return game.unit(id))
	var best := -1
	var best_e := _edge_need(game, pid)
	for d: Variant in game.unit_reach(pid, ids):
		var hostile: Array = game.hostile_in(d, pid)
		if d == p or hostile.is_empty() or game.at_truce(pid, game.ctrl(hostile[0].fac)) or not _may_attack(game, pid, game.ctrl(hostile[0].fac)):
			continue
		if game.provinces[d].capital and not game.players.has(game.ctrl(game.provinces[d].owner)):
			continue
		var e := _edge(game, pid, moving, d)
		if e > best_e:
			best_e = e
			best = d
	return best


## Nearest province (3 or less) with companies waiting for a hero, when the heroes here have room.
static func _refill_goal(game: Game, pid: String, p: int) -> int:
	var room := 0
	for h: Variant in game.heroes_in(p):
		if h.fac == pid and not _is_envoy(game, pid, h):
			room += _room(game, h)
	if room <= 0:
		return -1
	var dist: Dictionary = _dm(game, p)
	var best := -1
	var best_d := 4
	for u: Variant in game.own_units(pid):
		if u.fac == pid and u.prov != p and not u.has("hero") and not u.get("garrison", false) and dist.get(u.prov, 99) < best_d and game.hostile_in(u.prov, pid).is_empty():
			best_d = dist[u.prov]
			best = u.prov
	return best


## A quest the army's hero fits within one march, when nothing more urgent waits.
static func _army_quest(game: Game, pid: String, p: int) -> int:
	for h: Variant in game.heroes_in(p):
		if h.fac != pid or game.attached_to(h.id).is_empty() or "quest" in h.get("did", []):
			continue
		var q := _quest_goal(game, pid, h, 3)
		if q >= 0 and game.hostile_in(q, pid).is_empty():
			return q
	return -1


## Own capital an enemy army next door could take (-1: none).
static func _threatened(game: Game, pid: String) -> int:
	for c: Variant in game.owned_capitals(pid):
		var foes := _hostile_near(game, pid, c)
		if foes.is_empty():
			continue
		var def: int = game.strength(game.own_units(pid).filter(func(u: Variant) -> bool: return u.prov == c), "d") + game.hero_bonus(pid, c, -2, "d").b
		if game.strength(foes, "a") + 3 > def + 2:
			return c
	return -1


## Player-house field companies one march (2 provinces) or less from p.
static func _hostile_near(game: Game, pid: String, p: int) -> Array:
	if _near.has(p):
		return _near[p]
	var out: Array = []
	var dist: Dictionary = _dm(game, p)
	for n: Variant in dist:
		if dist[n] > 2:
			continue
		for u: Variant in game.hostile_in(n, pid):
			if game.players.has(game.ctrl(u.fac)) and not u.get("garrison", false) and not game.at_truce(pid, game.ctrl(u.fac)):
				out.append(u)
	_near[p] = out
	return out


static func _home_guard(game: Game, pid: String, c: int) -> int:
	return game.own_units(pid).filter(func(u: Variant) -> bool: return u.prov == c).size()


# --- Recruits, garrisons, resupply ----------------------------------------------------------

## Command slots of heroes not yet filled, minus companies already waiting for one.
static func _free_slots(game: Game, pid: String) -> int:
	var n := 0
	for h: Variant in _heroes(game, pid):
		if not _is_envoy(game, pid, h):
			n += _room(game, h)
	for u: Variant in game.own_units(pid):
		if u.fac == pid and not u.has("hero") and not u.get("garrison", false):
			n -= 1
	for pd: Variant in game.players[pid].pending:
		if not pd.get("garrison", false):
			n -= 1
	return n


## Garrisons (in place or recruited) a capital still lacks.
static func _garr_missing(game: Game, pid: String, c: int) -> int:
	var have: int = game.own_units(pid).filter(func(u: Variant) -> bool: return u.prov == c and u.get("garrison", false)).size()
	have += game.players[pid].pending.filter(func(pd: Variant) -> bool: return pd.cap == c and pd.get("garrison", false)).size()
	var want: int = prof(game, pid).garr + (1 if game.players[pid].r > 20 else 0)
	if not _hostile_near(game, pid, c).is_empty():
		want += 1
	return want - have


static func _try_recruit(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	var spare: int = P.r - prof(game, pid).reserve
	if spare < 2:
		return false
	var field := _free_slots(game, pid) > 0
	var places: Array = game.owned_capitals(pid)
	for h: Variant in _heroes(game, pid):
		if h.type == "str" and not places.has(h.prov) and game.provinces[h.prov].owner == pid:
			places.append(h.prov)
	places.sort_custom(func(a: Variant, b: Variant) -> bool: return _recruit_rank(game, pid, a) > _recruit_rank(game, pid, b))
	for c: Variant in places:
		var garr := not field or (_garr_missing(game, pid, c) > 0 and not _hero_room_at(game, pid, c))
		if garr and (not game.provinces[c].capital or _garr_missing(game, pid, c) <= 0):
			continue
		for t: Variant in (_garr_types(spare) if garr else _field_types(game, spare)):
			if game.recruit_reason(pid, c, t) == "" and GameData.UNITS[t].c <= P.r:
				return game.recruit(pid, c, t, garr)
	return false


static func _recruit_rank(game: Game, pid: String, c: int) -> int:
	var r := 0
	if _hero_room_at(game, pid, c):
		r += 4
	if _garr_missing(game, pid, c) > 0:
		r += 2
	if not _hostile_near(game, pid, c).is_empty():
		r += 3
	return r


static func _hero_room_at(game: Game, pid: String, p: int) -> bool:
	return game.heroes_in(p).any(func(h: Variant) -> bool: return h.fac == pid and not _is_envoy(game, pid, h) and _room(game, h) > 0)


static func _field_types(game: Game, spare: int) -> Array:
	if spare >= 8:
		return ["varh", "garde", "arch", "dhuir", "levee"]
	if spare >= 5:
		return ["garde", "arch", "dhuir", "levee"] if game.rng.randf() < 0.6 else ["arch", "garde", "dhuir", "levee"]
	return ["arch", "dhuir", "levee"]


static func _garr_types(spare: int) -> Array:
	return ["garde", "dhuir", "levee"] if spare >= 8 else ["dhuir", "levee", "garde"]


## A company with no hero cannot march: in a capital it goes into garrison when no hero will take it.
static func _try_garrison(game: Game, pid: String) -> bool:
	if game.players[pid].acts < 1 or _free_slots(game, pid) >= 0:
		return false
	for u: Variant in game.own_units(pid):
		if u.fac == pid and not u.has("hero") and not u.get("garrison", false) and game.garrison_reason(pid, u.id) == "":
			return game.garrison(pid, u.id)
	return false


## A garrison company beside a hero with room goes back to the field, while the capital keeps one.
static func _try_ungarrison(game: Game, pid: String) -> bool:
	if game.players[pid].acts < 2:
		return false
	for u: Variant in game.own_units(pid):
		if not u.get("garrison", false) or u.fac != pid:
			continue
		if _garr_missing(game, pid, u.prov) >= 0 or not _hostile_near(game, pid, u.prov).is_empty():
			continue
		if _hero_room_at(game, pid, u.prov) and game.garrison_reason(pid, u.id, false) == "":
			return game.ungarrison(pid, u.id)
	return false


static func _try_resupply(game: Game, pid: String) -> bool:
	if not lvl(game, pid).care and game.rng.randf() < 0.5:
		return false
	var P: Dictionary = game.players[pid]
	var best := -1
	var best_n := 0
	for p: Variant in _armies(game, pid) + game.owned_capitals(pid):
		if game.resupply_reason(pid, p) != "":
			continue
		var n := 0
		for u: Variant in game.resupply_targets(pid, p):
			n += GameData.COH_MAX - game.coh_of(u)
		for h: Variant in game.heroes_in(p):
			if h.fac == pid and h.pv < game.max_pv(h):
				n += 2
		if n > best_n:
			best_n = n
			best = p
	if best < 0 or best_n < 2 or P.r < prof(game, pid).reserve / 2:
		return false
	return game.resupply(pid, best)


## An ally levies a Dhuir (it guards a capital that counts for us), or the Curie sends one.
static func _try_levy(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	if not lvl(game, pid).care or P.r < prof(game, pid).reserve + 6:
		return false
	if _free_slots(game, pid) > 0 and game.curie_reason(pid) == "":
		return game.curie_dhuir(pid)
	for f: String in game.allies:
		if game.allies[f] == pid and game.levy_reason(pid, f) == "" and game.units.filter(func(u: Variant) -> bool: return u.fac == f).size() < 3:
			return game.levy(pid, f)
	return false


## Buys a garrison company another computer house keeps beyond its needs, when its own heroes have
## room and Richesses pile up (offer = the company's price, which the exchange accepts).
static func _try_trade(game: Game, pid: String) -> bool:
	var P: Dictionary = game.players[pid]
	if not lvl(game, pid).trade or _free_slots(game, pid) <= 0 or P.r < 20 or game.turn < 4:
		return false
	for o: String in game.order:
		if o == pid or game.humans.get(o, false) or game.at_truce(pid, o):
			continue
		for u: Variant in game.units:
			if u.fac != o or not u.get("garrison", false) or not game.provinces[u.prov].capital:
				continue
			if game.units.filter(func(x: Variant) -> bool: return x.prov == u.prov and x.fac == o).size() <= 2 + prof(game, o).garr:
				continue
			var offer := [["r", game.exchange_value([["u", u.id]])]]
			if game.exchange_reason(pid, o, offer, [["u", u.id]]) == "":
				return game.exchange(pid, o, offer, [["u", u.id]])
	return false
