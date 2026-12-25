class_name Explain
extends RefCounted
## The sentences behind a number: where the income, the Prestige, a battle's or a duel's
## chances come from, for bubbles and the « Calcul » sheets. Each `*_brief()` gives the blocks,
## the function of the same name their plain text.

## The main screen.
var main: Main


func _init(m: Main) -> void:
	main = m


## How the income is made: provinces by yield, capitals, and those an enemy blocks.
func income() -> String:
	return income_brief().plain()


func income_brief() -> Brief:
	var g := main.game
	var me := main.acting_house
	var out := Brief.make("Richesses")
	out.add("amount", "Réserve : %d, conservée d'un tour à l'autre." % g.players[me].r, {"label": "Réserve", "value": g.players[me].r})
	out.add("amount", "Revenu : +%d au début de votre tour." % g.income(me), {"label": "Revenu", "value": g.income(me)})
	var by := {}
	var blocked: Array[String] = []
	for p: Dictionary in g.provinces:
		if p.owner != me:
			continue
		if not g.hostile_in(p.id, me).is_empty():
			blocked.append(p.name)
			continue
		var key := [p.capital, p.inc]
		by[key] = by.get(key, 0) + 1
	for key: Array in by:
		var label := "%s à %d" % [Game.nb(by[key], "capitale" if key[0] else "province"), key[1]]
		var sum: int = by[key] * int(key[1])
		out.add("amount", "%s : %d" % [label, sum], {"label": label, "value": sum})
	if not blocked.is_empty():
		out.add("warn", "Sans revenu à cause d'un ennemi : " + ", ".join(blocked))
	return out


## House pid at a glance: who plays it, its Prestige by source, its capitals.
func house(pid: String) -> String:
	return house_brief(pid).plain()


func house_brief(pid: String) -> Brief:
	var g := main.game
	var P: Dictionary = g.players[pid]
	var out := Brief.make(g.fname(pid))
	out.line("Jouée par %s." % (main.seat_who(pid)[0] if pid != main.player_house else "vous"))
	out.line("%d Prestige, %d Richesses, %s." % [P.pr, P.r, Game.nb(g.capitals_for_victory(pid), "capitale")])
	var known := 0
	var src: Dictionary = P.get("pr_src", {})
	for k: String in src:
		out.add("amount", "%s : %+d" % [k, src[k]], {"label": k, "value": src[k]})
		known += src[k]
	if P.pr != known:
		out.add("amount", "Autres (départ, maître du jeu) : %+d" % (P.pr - known), {"label": "Autres (départ, maître du jeu)", "value": P.pr - known})
	return out.add("click", "Clic : voir sa capitale.")


## Capitals held against the number that wins the war.
func capitals() -> String:
	return capitals_brief().plain()


func capitals_brief() -> Brief:
	var g := main.game
	var out := Brief.make("Capitales").line("Tenez-en %d sur 12 à la fin de votre tour pour gagner." % GameData.CAPITAL_MAJORITY)
	for pid: String in g.order:
		var n := g.capitals_for_victory(pid)
		out.add("amount", "%s : %d" % [g.fname(pid), n], {"label": g.fname(pid), "value": n})
	return out.add("click", "Clic : voir votre capitale.")


## Another house is two capitals away from winning the war, or closer.
func capital_threat() -> bool:
	var g := main.game
	return g.order.any(func(pid: String) -> bool: return pid != main.acting_house and g.capitals_for_victory(pid) >= GameData.CAPITAL_MAJORITY - 2)


## What turn t brings, for the track of turns.
func turn(t: int) -> String:
	var lines := ["Tour %d%s" % [t, " (en cours)" if t == main.game.turn else ""]]
	if GameData.EVENTS.has(t):
		lines.append("Événement" + (" : %s." % GameData.EVENTS[t][0] if t <= main.game.turn else " à découvrir."))
	if t % 3 == 0:
		lines.append("Nouvelle quête.")
	if t == GameData.THIRD_HERO_TURN:
		lines.append("Chaque maison reçoit un troisième héros.")
	if t == GameData.MAX_TURN:
		lines.append("Dernier tour : la maison la plus prestigieuse gagne.")
	lines.append("Clic : lire les règles du tour.")
	return "\n".join(lines)


# --- Battle ----------------------------------------------------------------------------------

## Forces, gap and faces of the die for each outcome.
func battle(od: Dictionary) -> String:
	return battle_brief(od).plain()


func battle_brief(od: Dictionary) -> Brief:
	var r: Dictionary = od.get("rolls", {})
	var gap: int = od.A - od.Df
	var out := Brief.make()
	_side(out, "Attaque", od.A, od.get("att", []), od.get("att_hero", ["", "", 0]))
	_side(out, "Défense", od.Df, od.get("def", []), od.get("def_hero", ["", "", 0]))
	out.add("die", "Résultat : un dé à 10 faces, plus l'écart des forces (%+d), ramené entre 2 et 10." % gap, {"gap": gap})
	for o: Array in [["win", "Victoire (7 à 10)"], ["draw", "Statu quo (5 ou 6)"], ["lose", "Défaite (2 à 4)"]]:
		var faces: Array = r.get(o[0], [])
		out.add("odds", "%s : %s, soit %d %%." % [o[1], _faces(faces), od[o[0]] * 10], {"key": o[0], "share": od[o[0]], "of": 10, "faces": faces})
	if od.att_dis > 0:
		out.add("warn", "Compagnies à 1 de Cohésion, détruites quel que soit le résultat : %d." % od.att_dis)
	return out


## Force of a side: its companies by kind, then the hero in command.
func _side(out: Brief, label: String, value: int, list: Array, hero: Array) -> void:
	var by := {}   # kind -> row
	for u: Array in list:
		var row: Dictionary = by.get_or_add(u[0], {"key": u[0], "name": GameData.UNITS[u[0]].s, "n": 0, "value": 0, "hero": false})
		row.n += 1
		row.value += u[1]
	var rows := by.values()
	if hero[2] > 0:
		rows.append({"key": hero[1], "name": hero[0], "n": 1, "value": hero[2], "hero": true})
	var parts := rows.map(func(w: Dictionary) -> String:
		return "%s%s %s%d" % ["%d " % w.n if w.n > 1 else "", w.name, "+" if w.hero else "", w.value])
	out.add("total", "%s %d : %s" % [label, value, " + ".join(parts) if not parts.is_empty() else "aucune compagnie"],
		{"label": label, "value": value, "rows": rows})


func _faces(rolls: Array) -> String:
	if rolls.is_empty():
		return "aucune face"
	return "face %d" % rolls[0] if rolls.size() == 1 else "faces %d à %d" % [rolls[0], rolls[-1]]


# --- Duel ------------------------------------------------------------------------------------

## The 36 pairs of dice, sorted by outcome.
func duel(hid: int, tid: int) -> String:
	return duel_brief(hid, tid).plain()


func duel_brief(hid: int, tid: int) -> Brief:
	var g := main.game
	var od := g.duel_odds(hid, tid)
	var out := Brief.make()
	for w: Array in [[g.hero(hid), "arme", "Arme"], [g.hero(tid), "armure", "Armure"]]:
		var h: Dictionary = w[0]
		var rows := [{"key": "comb", "name": "Combativité", "n": 1, "value": g.comb(h), "hero": true}]
		var said := "%s : Combativité %d" % [h.name, g.comb(h)]
		if g.has_item(h, w[1]):
			rows.append({"key": w[1], "name": w[2], "n": 1, "value": 1, "hero": false})
			said += ", %s +1" % w[2]
		out.add("total", said, {"label": h.name, "value": g.duel_force(h, w[1]), "rows": rows})
	out.line("Chacun ajoute un dé à 6 faces, soit 36 combinaisons.")
	var win: int = od.win1 + od.win2
	var lose: int = od.lose1 + od.lose2
	out.add("odds", "Vous gagnez de 4 ou plus : %d sur 36. L'adversaire perd 1 point de vie ; à partir de 7, il en perd 2 et recule." % win, {"key": "win", "share": win, "of": 36, "faces": []})
	out.add("odds", "Écart de 3 ou moins : %d sur 36. Chacun perd 1 point de vie." % od.both, {"key": "draw", "share": od.both, "of": 36, "faces": []})
	return out.add("odds", "Vous perdez de 4 ou plus : %d sur 36. Votre héros perd 1 point de vie ; à partir de 7, il en perd 2 et recule." % lose, {"key": "lose", "share": lose, "of": 36, "faces": []})
