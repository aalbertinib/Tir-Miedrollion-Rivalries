class_name DevRuleTests
extends RefCounted
## --ruletest: the rules engine alone, one bare game per case, no screen.

## The main screen being driven.
var main: Main


func _init(m: Main) -> void:
	main = m


## Rules of 0.7.0 on a bare game (godot --headless -- --ruletest): garrison, items, potion,
## swap, third hero, command cap, truce, pact, sales, stranded army, neutral attack.
func ruletest() -> void:
	var fails := []
	var check := func(name: String, ok: bool) -> void:
		print("ruletest %s : %s" % [name, "ok" if ok else "ÉCHEC"])
		if not ok:
			fails.append(name)
	var g := Game.new()
	g.setup({}, 11)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	var mine: Array = g.units.filter(func(u: Variant) -> bool: return u.fac == pid)
	var heroes: Array = g.heroes.filter(func(h: Variant) -> bool: return h.fac == pid)
	var u: Dictionary = mine[0]
	P.acts = 3
	check.call("garnison : ordre", g.garrison(pid, u.id) and u.get("garrison", false))
	check.call("garnison : ne bouge pas", g.move_reason(pid, [u.id], -1) != "")
	check.call("garnison : hors commandement", g.field_count(pid) == mine.size() - 1)
	check.call("garnison : lever", g.ungarrison(pid, u.id) and not u.get("garrison", false))
	var cmd := g.command_cap(pid)
	check.call("commandement : somme des héros", cmd == heroes.reduce(func(a: int, h: Variant) -> int: return a + g.hero_cmd(h), 0))
	P.r = 99
	var guard := 0
	while g.field_count(pid) < cmd and guard < 20:
		P.pending.append({"type": "levee", "cap": cap})
		guard += 1
	check.call("commandement : pas de plafond global au recrutement", g.recruit_reason(pid, cap, "dhuir") == "" or g.count_type(pid, "dhuir") >= g.type_limit(pid, "dhuir"))
	P.pending.clear()
	var h: Dictionary = heroes[0]
	var h2: Dictionary = heroes[1]
	h["items"] = ["potion", "arme"]
	h.pv = 1
	check.call("potion : +1 PV et consommée", g.use_potion(pid, h.id) and h.pv == 2 and not g.has_item(h, "potion"))
	check.call("potion : refusée sans objet", g.potion_reason(pid, h.id) != "")
	check.call("échange : même province", h.prov != h2.prov or g.give_item(pid, h.id, h2.id, "arme") and g.has_item(h2, "arme"))
	h2["items"] = ["armure", "bottes"]
	h["items"] = ["arme"]
	check.call("échange : plein refusé", g.give_item_reason(pid, h.id, h2.id, "arme") != "")
	h2["items"] = []
	h.prov = cap
	h2.prov = cap
	check.call("échange : objet donné", g.give_item(pid, h.id, h2.id, "arme") and g.has_item(h2, "arme") and not g.has_item(h, "arme"))
	var base: int = g.hero_range(h)
	h["items"] = ["bottes"]
	g.units = g.units.filter(func(x: Variant) -> bool: return x.fac != pid)
	check.call("bottes : +1 sans armée", g.hero_range(h) == base + 1)
	g.units.append(u)
	u.prov = h.prov
	check.call("bottes : pas avec une armée", g.hero_range(h) == base)
	var before := g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid).size()
	g._third_heroes()
	var after := g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	check.call("troisième héros", after.size() == before + 1)
	var kinds := {}
	for x: Variant in after:
		kinds[x.type] = kinds.get(x.type, 0) + 1
	check.call("troisième héros : jamais trois du même type", kinds.values().all(func(n: Variant) -> bool: return n <= 2))
	P.acts = 3
	P.r = 50
	g.players[o].r = 50
	var t0: int = P.r
	check.call("trêve : achetée", g.propose_truce(pid, o, "truce") and g.at_truce(pid, o) and P.r < t0)
	check.call("trêve : déjà en cours", g.diplo_reason(pid, o, "truce") != "")
	g.truces.clear()
	check.call("alliance : sympathie requise", g.diplo_reason(pid, o, "pact") != "")
	g.sym["%s>%s" % [o, pid]] = 3
	check.call("alliance : achetée", g.propose_truce(pid, o, "pact") and g.truce_with(pid, o).kind == "pact")
	g.units.append({"id": 9001, "type": "dhuir", "fac": o, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	g.units.append({"id": 9002, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	check.call("trêve : bataille refusée", g.battle_reason(pid, cap, o) != "")
	g.truces.clear()
	g.units = g.units.filter(func(x: Variant) -> bool: return x.id < 9001)
	g.sym.clear()
	var ids := g.units.filter(func(x: Variant) -> bool: return x.fac == pid).map(func(x: Variant) -> Variant: return x.id)
	var r0: int = P.r
	g.players[o].pending.clear()
	var held: Array = g.units.filter(func(x: Variant) -> bool: return x.fac == o)
	while g.field_count(o) >= g.command_cap(o) and not held.is_empty():
		g.units.erase(held.pop_back())
	check.call("vente de compagnie", g.sell_company(pid, o, ids[0]) and g.unit(ids[0]).fac == o and P.r > r0)
	var sold: Array = g.provinces.filter(func(p: Variant) -> bool: return p == null or not p.capital and p.owner == pid)
	if sold.is_empty():
		g.provinces[g.regions[g.provinces[cap].region].provs.back()].owner = pid
		sold = g.provinces.filter(func(p: Variant) -> bool: return p == null or not p.capital and p.owner == pid)
	var sp: int = sold[0].id
	P.acts = 3
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != sp)
	g.heroes.filter(func(x: Variant) -> bool: return x.prov == sp).map(func(x: Variant) -> void: x.prov = cap)
	check.call("vente de province", g.sell_province(pid, o, sp) and g.provinces[sp].owner == o)
	check.call("vente de capitale refusée", g.sell_province_reason(pid, o, cap) != "")
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != cap)
	var hero: Dictionary = h
	hero.prov = cap
	g.units.append({"id": 9101, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false})
	hero.pv = 1
	g._hurt_hero(hero, 1)
	var st := g.unit(9101)
	check.call("0 PV : héros à la capitale, PV pleins", hero.pv == g.max_pv(hero))
	check.call("0 PV : armée immobilisée", st.is_empty() or st.get("stuck", false))
	if not st.is_empty():
		check.call("0 PV : ne bouge pas", g.move_reason(pid, [9101], -1) != "")
		hero.prov = st.prov
		P.acts = 3
		g.begin_turn()
		check.call("0 PV : libérée au retour d'un héros", not g.unit(9101).get("stuck", false))
	var g2 := Game.new()
	g2.setup({}, 17)
	var p2: String = g2.cur_pid()
	var hs: Array = g2.heroes.filter(func(x: Variant) -> bool: return x.fac == p2)
	var us: Array = g2.units.filter(func(x: Variant) -> bool: return x.fac == p2)
	check.call("rattachement : compagnies de départ sous un héros", us.all(func(x: Variant) -> bool: return x.get("hero", -1) >= 0))
	var cap2: int = g2.capital_of(p2)
	g2.players[p2].acts = 3
	var first: Dictionary = us[0]
	var boss: Dictionary = g2.hero(first.hero)
	var other: Dictionary = hs[0] if hs[0].id != boss.id else hs[1]
	check.call("rattachement : plafond du héros", g2.attached_to(other.id).size() <= g2.hero_cmd(other))
	check.call("rattachement : détacher", g2.detach_company(p2, first.id) and not first.has("hero"))
	check.call("rattachement : rattacher", g2.assign_company(p2, first.id, boss.id) and first.hero == boss.id)
	check.call("rattachement : héros d'un autre", g2.assign_reason(p2, first.id, 999999) != "")
	check.call("rattachement : bonus du héros avec compagnie", g2.hero_bonus(p2, cap2).b > 0)
	for x: Variant in us:
		x.erase("hero")
	check.call("rattachement : pas de bonus sans compagnie", g2.hero_bonus(p2, cap2).b == 0)
	g2.assign_company(p2, first.id, boss.id)
	var away: int = g2.provinces[cap2].adj[0]
	boss.prov = away
	g2._sync_attachments()
	check.call("rattachement : fin si le héros s'éloigne", not first.has("hero"))
	var full: Array = []
	boss.prov = cap2
	for i in g2.hero_cmd(boss) + 1:
		full.append(g2._spawn("levee", p2, cap2))
	for x: Variant in full:
		g2.assign_company(p2, x.id, boss.id)
	check.call("rattachement : jamais au-delà du commandement", g2.attached_to(boss.id).size() <= g2.hero_cmd(boss))
	var nf := "danebois"
	g.players[pid].inf[nf] = 4
	g._drop_investments(nf)
	check.call("neutre attaquée : Influence perdue", g.players[pid].inf[nf] == 0)
	_holes(check)
	_influence(check)
	_regions(check)
	_tie(check)
	_truce_moves(check)
	_march_limits(check)
	_secret_events(check)
	_exchange(check)
	_capitals(check)
	_cohesion(check)
	_audit_choices(check)
	for f: Variant in fails:
		print("ruletest ÉCHEC : ", f)
	print("ruletest : %d échec(s)" % fails.size())
	main.get_tree().quit(1 if not fails.is_empty() else 0)


## Audit cases: cap after ungarrison, truce holds against capture and duel, garrison leaves on retreat or stranding.
func _tie(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 15)
	var pid: String = g.cur_pid()
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	P.acts = 3
	var hs: Array = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	var h: Dictionary = hs[0]
	var mine: Array = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)
	var a: Dictionary = mine[0]
	var b: Dictionary = mine[1]
	var dest: int = g.provinces[cap].adj[0]
	for x: Dictionary in mine:
		x.erase("hero")
	check.call("lien : compagnie sans héros ne bouge pas", g.move_reason(pid, [a.id], dest) != "")
	check.call("lien : sans héros n'attaque pas", g.attackers(pid, cap, []).is_empty())
	check.call("lien : rattachement", g.assign_company(pid, a.id, h.id) and g.assign_company(pid, b.id, h.id))
	var nxt: int = -1
	for n: Variant in g.provinces[cap].adj:
		if g.hostile_in(n, pid).is_empty() and g.units_in(n).is_empty() and g.heroes_in(n).is_empty():
			nxt = n
			break
	check.call("lien : province libre trouvée", nxt >= 0)
	check.call("lien : compagnie rattachée avance", g.move_reason(pid, [a.id], nxt) == "")
	g.move_units(pid, [a.id], nxt)
	check.call("lien : le héros suit sa compagnie", h.prov == nxt and a.prov == nxt)
	check.call("lien : compagnie laissée détachée", not b.has("hero") and b.prov == cap)
	check.call("lien : la compagnie laissée ne bouge plus", g.move_reason(pid, [b.id], nxt) != "")
	var c: Dictionary = g._spawn("levee", pid, nxt)
	g._auto_assign(pid, nxt)
	check.call("lien : arrivée auto-rattachée si place", c.has("hero") or g.attached_to(h.id).size() >= g.hero_cmd(h))
	h.pv = 1
	g.provinces[nxt].owner = pid
	var lost: String = g._hurt_hero(h, 1)
	check.call("lien : KO en territoire ami, l'armée reste", a.prov == nxt and a.get("stuck", false) and lost.contains("immobilisée"))


func _truce_moves(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var mine: int = g.capital_of(pid)
	var border: int = g.provinces[mine].adj[0]
	g.provinces[border].owner = o
	check.call("trêve et marche : ouvert sans trêve", g.reach_from(mine, 1, pid, true).has(border))
	g.truces[Game._pair(pid, o)] = {"until": 99, "kind": "truce"}
	check.call("trêve : entrée chez le partenaire interdite", not g.reach_from(mine, 1, pid, true).has(border))
	g.truces[Game._pair(pid, o)] = {"until": 99, "kind": "pact"}
	check.call("alliance : entrée permise", g.reach_from(mine, 1, pid, true).has(border))
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	h.prov = mine
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	u.prov = mine
	u["hero"] = h.id
	check.call("alliance : bonus du héros allié", g.hero_bonus(pid, mine, -2, "a").b >= 2)
	g.truces.clear()
	check.call("sans alliance : pas de bonus d'un héros étranger", g.hero_bonus(pid, mine, -2, "a").b == 0 or g.hero_bonus(pid, mine, -2, "a").h.fac == pid)


## What the map says of a march (move_limits, hero_limits) is what the orders accept, everywhere.
func _march_limits(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var pid: String = g.cur_pid()
	var o: String = g.order.filter(func(x: String) -> bool: return x != pid)[0]
	var cap: int = g.capital_of(pid)
	var kinds := {}
	var wrong := []
	for turn in 3:
		if turn == 1:   # a foreign company next door
			g._spawn("levee", o, g.provinces[cap].adj[0])
		elif turn == 2:   # and a truce on the other side
			g.provinces[g.provinces[cap].adj[1]].owner = o
			g.truces[Game._pair(pid, o)] = {"until": 99, "kind": "truce"}
		var mine: Array = g.units.filter(func(u: Dictionary) -> bool: return u.fac == pid and u.has("hero")).map(func(u: Dictionary) -> int: return u.id)
		for ids: Array in [mine.slice(0, 1), mine.slice(0, 2)]:
			var lim := g.move_limits(pid, ids)
			var reach := g.unit_reach(pid, ids)
			for p: Dictionary in g.provinces:
				var refused: bool = lim.has(p.id) and not lim[p.id].ok
				if ids.all(func(id: int) -> bool: return g.unit(id).prov == p.id):
					continue
				if refused == reach.has(p.id) or (refused and lim[p.id].text == "") or refused == (g.move_reason(pid, ids, p.id) == ""):
					wrong.append("compagnies %s > %s" % [ids, p.name])
				if lim.has(p.id):
					kinds[lim[p.id].kind] = true
		for h: Dictionary in g.heroes.filter(func(x: Dictionary) -> bool: return x.fac == pid):
			var lim := g.hero_limits(h)
			var reach := g.hero_reach(h)
			for p: Dictionary in g.provinces:
				if p.id == h.prov:
					continue
				var w: Dictionary = lim.get(p.id, {})
				if (w.is_empty() or w.ok) != reach.has(p.id):
					wrong.append("%s > %s" % [h.name, p.name])
				elif reach.has(p.id) and w.get("kind", "") != "stop" and w.is_empty() != g.hero_escort(h.id, p.id).stay.is_empty():
					wrong.append("%s > %s : suite" % [h.name, p.name])
				if not w.is_empty():
					kinds[w.kind] = true
	check.call("limites de marche : la carte dit ce que la règle refuse %s" % [wrong.slice(0, 5)], wrong.is_empty())
	check.call("limites de marche : arrêt, trêve, trop loin, suite vus (%s)" % [kinds.keys()], kinds.has_all(["stop", "truce", "far", "leave"]))


func _secret_events(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 16)
	var a: String = g.order[0]
	var b: String = g.order[1]
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == a)[0]
	var q := {"ann": 1, "closed": false, "done": [], "kind": "prov", "prov": h.prov, "req": "any", "title": "", "text": "", "for": b}
	g.quests.append(q)
	check.call("quête secrète : invisible aux autres", not g.quest_seen(q, a) and g.quest_seen(q, b))
	check.call("quête secrète : pas faisable par les autres", g.quest_here(h).is_empty())
	q["for"] = a
	check.call("quête secrète : faisable par son destinataire", not g.quest_here(h).is_empty())
	var r0: int = g.players[a].r
	g.fire_event(7)
	check.call("événement récolte : +3 R", g.players[a].r == r0 + 3)
	g.players[a].r = 1
	g.fire_event(13)
	check.call("événement disette : plancher à 0", g.players[a].r == 0)
	h["items"] = []
	g.fire_event(18)
	check.call("événement largesse : un objet", h.items.size() == 1 or g.heroes.filter(func(x: Variant) -> bool: return x.fac == a).size() > 1)


func _exchange(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 21)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	g.players[pid].r = 10
	g.players[o].r = 10
	check.call("échange : vide refusé", g.exchange_reason(pid, o, [], []) != "")
	check.call("échange : R contre R", g.exchange_reason(pid, o, [["r", 5]], [["r", 3]]) == "")
	check.call("échange : offre trop faible refusée", g.exchange_reason(pid, o, [["r", 2]], [["r", 6]]) != "")
	check.call("échange : plus de R qu'on n'en a", g.exchange_reason(pid, o, [["r", 50]], []) != "")
	g.exchange(pid, o, [["r", 5]], [["r", 3]])
	check.call("échange : R transférés", g.players[pid].r == 8 and g.players[o].r == 12)
	var mine: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var theirs: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	g.exchange(pid, o, [["u", mine.id]], [["u", theirs.id]])
	check.call("échange : compagnies échangées", mine.fac == o and theirs.fac == pid)
	check.call("échange : dernière capitale refusée", g.exchange_reason(pid, o, [["c", g.capital_of(pid)]], []) != "")
	g._conquer(g.provinces[g.capital_of(o)].region, pid)
	var cap: int = g.capital_of(o)
	check.call("échange : capitale cédée", g.exchange_reason(pid, o, [["c", cap]], []) == "" and g.exchange(pid, o, [["c", cap]], []) and g.provinces[cap].owner == o)
	g.players[pid].acts = 3
	g.recruit(pid, g.capital_of(pid), "dhuir", true)
	g.players[pid].pending[0].cap = g.capital_of(pid)
	g._deploy(pid)
	check.call("recrutement en garnison", g.units.any(func(x: Variant) -> bool: return x.fac == pid and x.get("garrison", false) and x.type == "dhuir" and x.id > mine.id + 5))
	g.turn = 3
	g.quests.clear()
	g._secret_quests()
	var provs := {}
	var fors := {}
	for q: Dictionary in g.quests:
		provs[q.prov] = true
		fors[q["for"]] = true
	check.call("quêtes secrètes : une par maison, provinces distinctes", g.quests.size() == g.order.size() and provs.size() == g.order.size() and fors.size() == g.order.size())


func _cohesion(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 22)
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.type == "garde")[0]
	var a0: int = GameData.UNITS.garde.a
	var d0: int = GameData.UNITS.garde.d
	g._set_coh(u, 4)
	check.call("cohésion 4 : −1 Attaque", g.strength([u], "a") == a0 - 1 and g.strength([u], "d") == d0)
	g._set_coh(u, 3)
	check.call("cohésion 3 : −1 Défense", g.strength([u], "a") == a0 - 1 and g.strength([u], "d") == d0 - 1)
	g._set_coh(u, 1)
	check.call("cohésion 1 : −2 / −2", g.strength([u], "a") == maxi(0, a0 - 2) and g.strength([u], "d") == maxi(0, d0 - 2))
	g._set_coh(u, 5)
	check.call("cohésion pleine : stats de base", g.strength([u], "a") == a0 and not u.dis)
	var old := {"type": "garde", "dis": true}
	check.call("ancienne sauvegarde : désorganisée = 4", g.coh_of(old) == 4)


func _regions(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 14)
	var dem: int = g.capital_of("curie")
	var aul: int = g.capital_of("beuvron")
	check.call("Curie : réduite à Demetras", g.provinces[dem].name == "Demetras" and g.regions[g.provinces[dem].region].provs.size() == 1)
	check.call("Beuvron : capitale Aulps, 4 provinces", g.provinces[aul].name == "Aulps" and g.regions[g.provinces[aul].region].provs.size() == 4)
	check.call("Beuvron : neutre, indépendante", g.kind("beuvron") == "neutral" and g.alive.get("beuvron", false) and g.allies.has("beuvron"))
	var pid: String = g.cur_pid()
	check.call("Beuvron : compteur d'Influence", g.players[pid].inf.has("beuvron") and g.players[pid].inf.has("curie"))
	var owners := {}
	for p: Dictionary in g.provinces:
		owners[p.owner] = owners.get(p.owner, 0) + 1
	check.call("Provinces : Curie 1, Beuvron 4", owners.get("curie", 0) == 1 and owners.get("beuvron", 0) == 4)


func _influence(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 13)
	var pid: String = g.cur_pid()
	var P: Dictionary = g.players[pid]
	var f := ""
	for k: String in g.alive:
		if g.kind(k) == "neutral":
			f = k
			break
	var cap_f: int = g.capital_of(f)
	var hs: Array = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)
	var dip: Dictionary = hs[0]
	dip.type = "dip"
	dip.prov = cap_f
	P.acts = 3
	P.r = 50
	P.inf[f] = 0
	check.call("influence : plus d'ordre du joueur", g.influence_reason(pid, f) != "" and not g.influence(pid, f))
	g.units = g.units.filter(func(x: Variant) -> bool: return x.fac != pid)
	dip.items = []
	check.call("influence : Diplomate 2 R pour 2 paliers", g.influence(pid, f, dip.id) and P.inf[f] == 2 and P.r == 48)
	check.call("influence : une fois par tour", g.influence_reason(pid, f, dip.id) != "")
	dip["did"] = []
	P.inf[f] = 4
	check.call("influence : Diplomate s'arrête au palier 5", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 6
	check.call("influence : Diplomate 1 palier dès le 5", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 10
	check.call("influence : palier 10 refusé", g.influence_reason(pid, f, dip.id) != "")
	P.inf[f] = 2
	dip.type = "cha"
	check.call("influence : Champion sans armée 1 palier", g.hero_infl_steps(dip, f) == 1)
	P.inf[f] = 7
	check.call("influence : Champion 1 palier à tout niveau", g.hero_infl_steps(dip, f) == 1)
	var camp: Dictionary = g._spawn("levee", pid, cap_f)
	g.assign_company(pid, camp.id, dip.id)
	var other: String = g.order.filter(func(x: String) -> bool: return x != pid)[0]
	var guard: Dictionary = g.units.filter(func(x: Dictionary) -> bool: return x.fac == "curie")[0]
	g._gain_palier(other, "curie", 6, "test")
	check.call("Curie : droit de passage au palier 3", not g._bars(guard, other))
	var pr0: int = P.pr
	g._gain_palier(pid, "curie", 10, "test")
	check.call("Curie : alliance, +3 Prestige", P.pr == pr0 + 3)
	check.call("Curie : alliée, plus de passage pour les autres", g._bars(guard, other) and not g._bars(guard, pid))
	var dem: int = g.capital_of("curie")
	check.call("Curie : palier 10, alliance sans intégration", P.inf.curie == 10 and g.allies.curie == pid and g.alive.curie and g.provinces[dem].owner == "curie" and g.units.any(func(x: Dictionary) -> bool: return x.fac == "curie"))
	g._gain_palier(other, "curie", 10, "test")
	check.call("Curie : une seule alliance sacrée", g.allies.curie == pid and g.provinces[dem].owner == "curie")
	P.acts = 3
	P.r = 50
	var n0: int = g.units_in(dem).size()
	var cost: int = g.infl_cost(pid, "curie")
	check.call("Curie : alliée, recrute un Dhuir à Demetras", g.levy(pid, "curie") and g.units_in(dem).size() == n0 + 1 and g.units[-1].type == "curie" and g.units[-1].fac == "curie" and P.r == 50 - cost and P.acts == 2)
	P.inf.curie = 7
	g.allies.curie = other
	check.call("Curie : alliée d'un autre, ni Dhuir ni recrutement", not g.curie_dhuir(pid) and not g.levy(pid, "curie"))
	g.allies.curie = pid
	P.inf.curie = 10
	check.call("influence : Champion avec armée refusé", g.hero_infl_steps(dip, f) == 0 and g.influence_reason(pid, f, dip.id) != "")
	dip.type = "str"
	check.call("influence : Stratège ne peut pas", g.hero_infl_steps(dip, f) == 0)


## Capitals in order: one's own, then from the latest taken; the rank survives a save.
func _capitals(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 11)
	var pid := g.cur_pid()
	var home := g.capital_of(pid)
	var others: Array = g.provinces.filter(func(p: Dictionary) -> bool: return p.capital and p.id != home).map(func(p: Dictionary) -> int: return p.id)
	check.call("capitales : la sienne seule", g.capitals_in_order(pid) == [home])
	g._conquer(g.provinces[others[3]].region, pid)
	g._conquer(g.provinces[others[1]].region, pid)
	check.call("capitales : la sienne, puis la dernière prise", g.capitals_in_order(pid) == [home, others[1], others[3]])
	g._conquer(g.provinces[home].region, "framee" if pid != "framee" else "ceste")
	check.call("capitales : la sienne perdue, la dernière prise d'abord", g.capitals_in_order(pid) == [others[1], others[3]])
	var back := Game.new()
	back.load_state(g.to_state())
	check.call("capitales : ordre gardé dans l'état", back.capitals_in_order(pid) == [others[1], others[3]])


func _holes(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 12)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	var P: Dictionary = g.players[pid]
	var cap: int = g.capital_of(pid)
	var u: Dictionary = g.units.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	P.acts = 3
	g.garrison(pid, u.id)
	while g.field_count(pid) < g.command_cap(pid):
		P.pending.append({"type": "levee", "cap": cap})
	check.call("garnison : levée sans plafond global", g.garrison_reason(pid, u.id, false) == "")
	P.pending.clear()
	var cap_o: int = g.capital_of(o)
	g.units = g.units.filter(func(x: Variant) -> bool: return x.prov != cap_o)
	g.truces[Game._pair(pid, o)] = {"until": g.turn + 3, "kind": "truce"}
	g.units.append({"id": 9201, "type": "dhuir", "fac": pid, "prov": cap_o, "dis": false, "moves": 0, "abroad": false})
	g.check_capture(cap_o, pid)
	check.call("trêve : pas de prise de capitale", g.provinces[cap_o].owner == o)
	var hm: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var ho: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == o)[0]
	ho.prov = hm.prov
	check.call("trêve : duel refusé", g.duel_reason(pid, hm.id, ho.id, false).begins_with("Trêve"))
	g.truces.clear()
	g.units.append({"id": 9202, "type": "dhuir", "fac": pid, "prov": cap, "dis": false, "moves": 0, "abroad": false, "garrison": true})
	g._retreat([g.unit(9202)], pid, cap)
	check.call("repli : garnison levée", not g.unit(9202).is_empty() and not g.unit(9202).get("garrison", false))
	g.units.append({"id": 9203, "type": "dhuir", "fac": pid, "prov": hm.prov, "dis": false, "moves": 0, "abroad": false, "garrison": true})
	g._strand_army(hm, [])
	check.call("0 PV : la garnison reste", g.unit(9203).prov == hm.prov and not g.unit(9203).get("stuck", false))
	var qs := [{"for": "ceste"}, {"for": "framee"}, {"for": ""}, {}]
	var worn: Dictionary = g.unit(9203)
	g._set_coh(worn, 2)
	check.call("carte : Attaque et Défense comptent la Cohésion", UnitCard.of(g, worn).attack == g.strength([worn], "a") and UnitCard.of(g, worn).defence == g.strength([worn], "d") and g.stat_of(worn, "a") == GameData.UNITS.dhuir.a - 2)
	var ns := main.net_sync
	check.call("en ligne : échange accepté par l'hôte", ns._args_ok("exchange", [o, [["r", 5], ["u", 3]], [["c", 2]]]) and ns._args_ok("exchange", [o, [["r", 5]], []]))
	check.call("en ligne : échange mal formé refusé", not ns._args_ok("exchange", [o, [["r", "5"]], []]) and not ns._args_ok("exchange", [o, [5], []]) and not ns._args_ok("exchange", [o, [["x", 5]], []]))
	check.call("en ligne : quêtes secrètes des autres retirées", NetSync.quests_for(qs, {"house": "ceste"}).size() == 3 and NetSync.quests_for(qs, {"mj": true}).size() == 4)


func _audit_choices(check: Callable) -> void:
	var g := Game.new()
	g.setup({}, 23)
	var pid: String = g.cur_pid()
	var o: String = "framee" if pid != "framee" else "ceste"
	g.players[pid].r = 10
	g.players[o].r = 10
	g._conquer(g.provinces[g.capital_of(o)].region, pid)
	check.call("échange : capitale demandée à la maison automatique refusée", g.exchange_reason(pid, o, [["r", 10]], [["c", g.capital_of(o)]]) != "")
	var s0: int = g.sympathy(o, pid)
	g.exchange(pid, o, [["r", 1]], [])
	check.call("cadeau de 1 R : sympathie inchangée", g.sympathy(o, pid) == s0)
	g.exchange(pid, o, [["r", 3]], [])
	check.call("cadeau de 3 R : +1 sympathie", g.sympathy(o, pid) == s0 + 1)
	var h: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid)[0]
	var att: Array = g.attached_to(h.id)
	check.call("départ : le héros commande des compagnies", not att.is_empty())
	var dest: int = g.hero_reach(h).keys()[0]
	var esc: Dictionary = g.hero_escort(h.id, dest)
	check.call("escorte : les compagnies mobiles suivent", esc.go.size() == att.size() and esc.stay.is_empty())
	g.unit(att[0].id)["moves"] = 2
	esc = g.hero_escort(h.id, dest)
	check.call("escorte : une compagnie sans déplacement reste", esc.stay.has(att[0].id))
	g.unit(att[0].id)["moves"] = 0
	var from: int = h.prov
	check.call("héros déplacé", g.hero_move(pid, h.id, dest))
	check.call("escorte : compagnies arrivées avec lui", att.all(func(u: Variant) -> bool: return g.unit(u.id).prov == dest and g.unit(u.id).get("hero", -1) == h.id))
	check.call("escorte : rien ne reste à l'ancien endroit", g.units_in(from).filter(func(u: Variant) -> bool: return u.get("hero", -1) == h.id).is_empty())
	var h2: Dictionary = g.heroes.filter(func(x: Variant) -> bool: return x.fac == pid and x.id != h.id)[0]
	for u: Dictionary in g.attached_to(h2.id):
		u.erase("hero")
	check.call("héros sans compagnie : pas de bonus", g.hero_bonus(pid, h2.prov).b == 0 or g.hero_bonus(pid, h2.prov).h.id != h2.id)
	var gu: Dictionary = g.units_in(h2.prov).filter(func(u: Variant) -> bool: return u.fac == pid)[0] if not g.units_in(h2.prov).filter(func(u: Variant) -> bool: return u.fac == pid).is_empty() else {}
	if not gu.is_empty():
		gu["garrison"] = true
		gu.erase("hero")
		check.call("héros avec garnison : bonus", g.hero_bonus(pid, h2.prov, h2.id).b > 0)
	var g2 := Game.new()
	g2.setup({}, 23)
	var p2: String = g2.cur_pid()
	var h3: Dictionary = g2.heroes.filter(func(x: Variant) -> bool: return x.fac == p2)[0]
	var gar: Dictionary = g2.attached_to(h3.id)[0]
	g2.garrison(p2, gar.id)
	check.call("garnison : quitte le commandement du héros", not gar.has("hero"))
	var gfrom: int = gar.prov
	g2.hero_move(p2, h3.id, g2.hero_reach(h3).keys()[0])
	check.call("escorte : la garnison reste dans sa capitale", g2.unit(gar.id).prov == gfrom)
