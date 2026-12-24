class_name Explain
extends RefCounted
## The sentences behind a number: where the income, the Prestige, a battle's or a duel's
## chances come from. Text only, for bubbles and the « Calcul » sheets.

## The main screen.
var main: Main


func _init(m: Main) -> void:
	main = m


## How the income is made: provinces by yield, capitals, and those an enemy blocks.
func income() -> String:
	var g := main.game
	var me := main.acting_house
	var lines := ["Richesses", "Réserve : %d, conservée d'un tour à l'autre." % g.players[me].r, "Revenu : +%d au début de votre tour." % g.income(me)]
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
		lines.append("%s à %d : %d" % [Game.nb(by[key], "capitale" if key[0] else "province"), key[1], by[key] * int(key[1])])
	if not blocked.is_empty():
		lines.append("Sans revenu à cause d'un ennemi : " + ", ".join(blocked))
	return "\n".join(lines)


## House pid at a glance: who plays it, its Prestige by source, its capitals.
func house(pid: String) -> String:
	var g := main.game
	var P: Dictionary = g.players[pid]
	var lines := [g.fname(pid), "Jouée par %s." % (main.seat_who(pid)[0] if pid != main.player_house else "vous"),
		"%d Prestige, %d Richesses, %s." % [P.pr, P.r, Game.nb(g.capitals_for_victory(pid), "capitale")]]
	var known := 0
	var src: Dictionary = P.get("pr_src", {})
	for k: String in src:
		lines.append("%s : %+d" % [k, src[k]])
		known += src[k]
	if P.pr != known:
		lines.append("Autres (départ, maître du jeu) : %+d" % (P.pr - known))
	lines.append("Clic : voir sa capitale.")
	return "\n".join(lines)


## Capitals held against the number that wins the war.
func capitals() -> String:
	var g := main.game
	var lines := ["Capitales", "Tenez-en %d sur 12 à la fin de votre tour pour gagner." % GameData.CAPITAL_MAJORITY]
	for pid: String in g.order:
		lines.append("%s : %d" % [g.fname(pid), g.capitals_for_victory(pid)])
	lines.append("Clic : voir votre capitale.")
	return "\n".join(lines)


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
	var side := func(list: Array, hero: Array) -> String:
		var by := {}
		var sum := {}
		for u: Array in list:
			by[u[0]] = by.get(u[0], 0) + 1
			sum[u[0]] = sum.get(u[0], 0) + u[1]
		var parts: Array[String] = []
		for t: String in by:
			parts.append("%s%s %d" % ["%d " % by[t] if by[t] > 1 else "", GameData.UNITS[t].s, sum[t]])
		if hero[2] > 0:
			parts.append("%s +%d" % [hero[0], hero[2]])
		return " + ".join(parts) if not parts.is_empty() else "aucune compagnie"
	var faces := func(rolls: Array) -> String:
		if rolls.is_empty():
			return "aucune face"
		return "face %d" % rolls[0] if rolls.size() == 1 else "faces %d à %d" % [rolls[0], rolls[-1]]
	var gap: int = od.A - od.Df
	var r: Dictionary = od.get("rolls", {})
	var lines := [
		"Attaque %d : %s" % [od.A, side.call(od.get("att", []), od.get("att_hero", ["", "", 0]))],
		"Défense %d : %s" % [od.Df, side.call(od.get("def", []), od.get("def_hero", ["", "", 0]))],
		"Résultat : un dé à 10 faces, plus l'écart des forces (%+d), ramené entre 2 et 10." % gap,
		"Victoire (7 à 10) : %s, soit %d %%." % [faces.call(r.get("win", [])), od.win * 10],
		"Statu quo (5 ou 6) : %s, soit %d %%." % [faces.call(r.get("draw", [])), od.draw * 10],
		"Défaite (2 à 4) : %s, soit %d %%." % [faces.call(r.get("lose", [])), od.lose * 10]]
	if od.att_dis > 0:
		lines.append("Compagnies à 1 de Cohésion, détruites quel que soit le résultat : %d." % od.att_dis)
	return "\n".join(lines)


# --- Duel ------------------------------------------------------------------------------------

## The 36 pairs of dice, sorted by outcome.
func duel(hid: int, tid: int) -> String:
	var g := main.game
	var od := g.duel_odds(hid, tid)
	var who := func(h: Dictionary, item: String, why: String) -> String:
		return "%s : Combativité %d%s" % [h.name, g.comb(h), ", %s +1" % why if g.has_item(h, item) else ""]
	return "\n".join([
		who.call(g.hero(hid), "arme", "Arme"), who.call(g.hero(tid), "armure", "Armure"),
		"Chacun ajoute un dé à 6 faces, soit 36 combinaisons.",
		"Vous gagnez de 4 ou plus : %d sur 36. L'adversaire perd 1 point de vie ; à partir de 7, il en perd 2 et recule." % (od.win1 + od.win2),
		"Écart de 3 ou moins : %d sur 36. Chacun perd 1 point de vie." % od.both,
		"Vous perdez de 4 ou plus : %d sur 36. Votre héros perd 1 point de vie ; à partir de 7, il en perd 2 et recule." % (od.lose1 + od.lose2)])
