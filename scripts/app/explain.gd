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
	var out := Brief.make(tr("Richesses"))
	out.lead("key", tr("+%d R au début de votre tour") % g.income(me), tr("Réserve : %d R, conservée d'un tour à l'autre.") % g.players[me].r, {"icon": "coin", "ink": UITheme.INK_RICHES},
		tr("Réserve : %d, conservée d'un tour à l'autre.\nRevenu : +%d au début de votre tour.") % [g.players[me].r, g.income(me)])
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
		var label := tr("%s à %d") % [Game.nb(by[key], "capitale" if key[0] else "province"), key[1]]
		var sum: int = by[key] * int(key[1])
		out.add("amount", "%s : %d" % [label, sum], {"label": label, "value": "+%d" % sum, "icon": "crown" if key[0] else "map"})
	if not blocked.is_empty():
		out.add("warn", tr("Sans revenu à cause d'un ennemi : ") + ", ".join(blocked))
	return out


## House pid at a glance: who plays it, its Prestige by source, its capitals.
func house(pid: String) -> String:
	return house_brief(pid).plain()


func house_brief(pid: String) -> Brief:
	var g := main.game
	var P: Dictionary = g.players[pid]
	var out := Brief.make(g.fname(pid))
	var who := tr("Jouée par %s.") % (main.seat_who(pid)[0] if pid != main.player_house else "vous")
	var holds := "%d Richesses, %s." % [P.r, Game.nb(g.capitals_for_victory(pid), "capitale")]
	out.lead("key", "%d Prestige" % P.pr, "%s\n%s" % [holds, who], {"house": pid, "ink": UITheme.INK_PRESTIGE}, "%s\n%d Prestige, %s" % [who, P.pr, holds])
	var known := 0
	var src: Dictionary = P.get("pr_src", {})
	for k: String in src:
		out.add("amount", "%s : %+d" % [k, src[k]], {"label": k, "value": "%+d" % src[k]})
		known += src[k]
	if P.pr != known:
		out.add("amount", tr("Autres (départ, maître du jeu) : %+d") % (P.pr - known), {"label": tr("Autres (départ, maître du jeu)"), "value": "%+d" % (P.pr - known)})
	return out.add("click", tr("Clic : voir sa capitale."))


## Capitals held against the number that wins the war.
func capitals() -> String:
	return capitals_brief().plain()


func capitals_brief() -> Brief:
	var g := main.game
	var goal := tr("Tenez-en %d sur 12 à la fin de votre tour pour gagner.") % GameData.CAPITAL_MAJORITY
	var out := Brief.make(tr("Capitales"))
	out.lead("key", "%s sur %d" % [Game.nb(g.capitals_for_victory(main.acting_house), "capitale"), GameData.CAPITAL_MAJORITY], goal, {"icon": "crown", "ink": UITheme.INK_GOLD}, goal)
	for pid: String in g.order:
		var n := g.capitals_for_victory(pid)
		out.add("amount", "%s : %d" % [g.fname(pid), n], {"label": g.fname(pid), "value": n, "house": pid})
	if capital_threat():
		out.add("warn", tr("Attention : il manque 2 capitales ou moins à une maison pour la victoire militaire."))
	return out.add("click", tr("Clic : voir votre capitale."))


## Another house is two capitals away from winning the war, or closer.
func capital_threat() -> bool:
	var g := main.game
	return g.order.any(func(pid: String) -> bool: return pid != main.acting_house and g.capitals_for_victory(pid) >= GameData.CAPITAL_MAJORITY - 2)


## What turn t brings, for the track of turns.
func turn(t: int) -> String:
	return turn_brief(t).plain()


func turn_brief(t: int) -> Brief:
	var out := Brief.make("Tour %d%s" % [t, tr(" (en cours)") if t == main.game.turn else ""])
	if GameData.EVENTS.has(t):
		out.line(tr("Événement") + (" : %s." % GameData.EVENTS[t][0] if t <= main.game.turn else tr(" à découvrir.")), "ether")
	if t % 3 == 0:
		out.line(tr("Nouvelle quête."), "quest")
	if t == GameData.THIRD_HERO_TURN:
		out.line(tr("Chaque maison reçoit un troisième héros."), "heroes")
	if t == GameData.MAX_TURN:
		out.line(tr("Dernier tour : la maison la plus prestigieuse gagne."), "crown")
	return out.add("click", tr("Clic : lire les règles du tour."))


# --- Battle ----------------------------------------------------------------------------------

## Forces, gap and faces of the die for each outcome.
func battle(od: Dictionary) -> String:
	return battle_brief(od).plain()


func battle_brief(od: Dictionary, title := "") -> Brief:
	var r: Dictionary = od.get("rolls", {})
	var gap: int = od.A - od.Df
	var out := Brief.make(title)
	if od.get("att", []).is_empty():
		out.lead("key", tr("Aucune compagnie engagée"), tr("Choisissez les compagnies qui attaquent."), {"icon": "attack", "ink": UITheme.INK_GOLD})
	else:
		var top := _likely({"win": od.win, "draw": od.draw, "lose": od.lose})
		var even: bool = od.win == od.lose and top != "draw"
		out.lead("verdict", "%s : %d %%" % [tr("Chances égales") if even else WORDS[top], od[top] * 10], _needs(r.get("win", []), gap), {"key": "draw" if even else top})
	_side(out, tr("Attaque"), od.A, od.get("att", []), od.get("att_hero", []), {"icon": "card_attack", "ink": UITheme.INK_GOLD})
	_side(out, tr("Défense"), od.Df, od.get("def", []), od.get("def_hero", []), {"icon": "card_defence", "ink": UITheme.INK_PRESTIGE})
	out.add("die", tr("Résultat : un dé à 10 faces, plus l'écart des forces (%s), ramené entre 2 et 10.") % BriefView.signed(gap), {"gap": gap})
	for o: Array in [["lose", tr("2 à 4")], ["draw", "5 ou 6"], ["win", tr("7 à 10")]]:
		var faces: Array = r.get(o[0], [])
		out.add("odds", "%s (%s) : %s, soit %d %%." % [WORDS[o[0]], o[1], _faces(faces), od[o[0]] * 10], {"key": o[0], "word": WORDS[o[0]], "share": od[o[0]], "of": 10})
	if od.att_dis > 0:
		out.add("warn", tr("Compagnies à 1 de Cohésion, détruites quel que soit le résultat : %d.") % od.att_dis)
	return out


const WORDS := {"win": "Victoire", "draw": "Statu quo", "lose": "Défaite"}


## The outcome with the largest share.
static func _likely(share: Dictionary) -> String:
	var top := "win"
	for k: String in share:
		if share[k] > share[top]:
			top = k
	return top


## What the die must show to win, from the faces that do.
static func _needs(wins: Array, gap: int) -> String:
	if wins.is_empty():
		return Lang.t("Même avec un 10 au dé, le résultat est %d. Il faut 7 pour gagner.") % clampi(10 + gap, 2, 10)
	if wins[0] == 1:
		return Lang.t("Toutes les faces du dé gagnent.")
	return Lang.t("Il faut un 10 au dé pour gagner.") if wins[0] == 10 else Lang.t("Il faut %d ou plus au dé pour gagner.") % wins[0]


## Force of a side: its companies by kind, then the hero in command.
func _side(out: Brief, label: String, value: int, list: Array, hero: Array, data: Dictionary) -> void:
	var by := {}   # kind -> row
	for u: Array in list:
		var row: Dictionary = by.get_or_add(u[0], {"key": u[0], "name": tr(GameData.UNITS[u[0]].s), "n": 0, "value": 0, "hero": false, "tex": Look.unit_tex(u[2], u[0])})
		row.n += 1
		row.value += u[1]
	var rows := by.values()
	if hero.size() > 3 and hero[2] > 0:
		var h := main.game.hero(hero[3])
		rows.append({"key": hero[1], "name": hero[0], "n": 1, "value": hero[2], "hero": true, "tex": Look.hero_tex(h) if not h.is_empty() else null})
	var parts := rows.map(func(w: Dictionary) -> String:
		return "%s%s %s%d" % ["%d " % w.n if w.n > 1 else "", w.name, "+" if w.hero else "", w.value])
	data.merge({"label": label, "value": value, "rows": rows})
	out.add("total", "%s %d : %s" % [label, value, " + ".join(parts) if not parts.is_empty() else tr("aucune compagnie")], data)


func _faces(rolls: Array) -> String:
	if rolls.is_empty():
		return tr("aucune face")
	return "face %d" % rolls[0] if rolls.size() == 1 else tr("faces %d à %d") % [rolls[0], rolls[-1]]


# --- Duel ------------------------------------------------------------------------------------

## The 36 pairs of dice, sorted by outcome.
func duel(hid: int, tid: int) -> String:
	return duel_brief(hid, tid).plain()


func duel_brief(hid: int, tid: int, title := "") -> Brief:
	var g := main.game
	var od := g.duel_odds(hid, tid)
	var share := {"win": od.win1 + od.win2, "draw": od.both, "lose": od.lose1 + od.lose2}
	var words := {"win": tr("Victoire"), "draw": tr("Égalité"), "lose": tr("Défaite")}
	var top := _likely(share)
	var out := Brief.make(title)
	out.lead("verdict", "%s : %d %%" % [words[top], roundi(share[top] * 100.0 / 36.0)], tr("Chacun ajoute un dé à 6 faces. Il faut 4 de plus que l'adversaire pour gagner."), {"key": top})
	for w: Array in [[g.hero(hid), "arme", tr("Arme")], [g.hero(tid), "armure", tr("Armure")]]:
		var h: Dictionary = w[0]
		var rows := [{"key": "comb", "name": tr("Combativité"), "n": 1, "value": g.comb(h), "hero": false, "icon": "helm"}]
		var said := tr("%s : Combativité %d") % [h.name, g.comb(h)]
		if g.has_item(h, w[1]):
			rows.append({"key": w[1], "name": w[2], "n": 1, "value": 1, "hero": true, "icon": Icons.ITEMS[w[1]]})
			said += ", %s +1" % w[2]
		out.add("total", said, {"label": HeroFigure.short_name(g, h), "house": h.fac, "value": g.duel_force(h, w[1]), "rows": rows})
	for k: String in ["lose", "draw", "win"]:
		out.add("odds", "%s : %d sur 36." % [words[k], share[k]], {"key": k, "word": words[k], "share": share[k], "of": 36})
	out.line(tr("Écart de 3 ou moins : chacun perd 1 point de vie."), "minus")
	out.line(tr("Écart de 4 à 6 : le perdant perd 1 point de vie."), "heart")
	return out.line(tr("Écart de 7 ou plus : il perd 2 points de vie et recule."), "heart")


## What quest q brings to the house that succeeds now.
func quest_gain(q: Dictionary) -> Brief:
	var first: bool = q.done.is_empty()
	var rank := "" if q.get("for", "") != "" else (tr("Première maison ; la deuxième en gagne 2. ") if first else tr("%s a déjà réussi. ") % main.game.fname(q.done[0]))
	return Brief.make().lead("key", "+%d Prestige" % (3 if first else 2), rank + tr("Un objet en plus, si le héros peut le porter."), {"icon": "prestige", "ink": UITheme.INK_PRESTIGE})


# --- What happened ---------------------------------------------------------------------------

## A journal entry told: a battle or a duel with its result and its figures, else its text.
## small: a notice, its figures on one line.
func report(l: Dictionary, small := false) -> Brief:
	var r: Dictionary = l.get("roll", {})
	var told: String = l.d if l.d != "" else l.m
	if not (l.k in ["battle", "duel"] and r.has_all(["dice", "a", "b", "fa", "fb", "win"])):
		return Brief.read(told)
	var g := main.game
	var me := main.acting_house
	var duel_log: bool = l.k == "duel"
	var out := Brief.make()
	var place := tr(" à %s") % g.provinces[l.p].name if l.p >= 0 else ""
	var lines := told.split("\n", false)
	var under := lines[0] if not duel_log else "%s contre %s." % [r.get("na", ""), r.get("nb", "")]
	var tie := {"key": "draw"}
	var word := tr("Égalité") if duel_log else tr("Statu quo")
	var kind := "verdict"
	if r.win == 0:
		out.lead(kind if me in [r.a, r.b] else "key", word + place, under, tie.merged({"icon": "minus", "ink": UITheme.INK_GOLD}))
	elif me in [r.a, r.b]:
		var won: bool = (r.win > 0) == (r.a == me)
		out.lead(kind, (tr("Victoire") if won else tr("Défaite")) + place, under, {"key": "win" if won else "lose"})
	else:
		var victor: String = r.a if r.win > 0 else r.b
		out.lead("key", (tr("Victoire de %s%s") % [g.the(victor), place]).replace("de les ", "des "), under, {"house": victor, "ink": UITheme.INK_GOLD})
	var dice: Array = r.dice
	var gap: int = r.fa - r.fb
	if small:
		out.line("%d + %d contre %d + %d." % [r.fa, dice[0], r.fb, dice[1]] if duel_log else tr("Attaque %d contre Défense %d, dé : %d.") % [r.fa, r.fb, dice[0]], "dice")
	elif duel_log:
		for s: Array in [["na", r.a, r.fa, dice[0]], ["nb", r.b, r.fb, dice[1]]]:
			out.add("total", "", {"label": r.get(s[0], ""), "house": s[1], "value": s[2] + s[3], "rows": [
				{"key": "comb", "name": tr("Force"), "n": 1, "value": s[2], "hero": false, "icon": "helm"}, {"key": "die", "name": tr("Dé"), "n": 1, "value": s[3], "hero": true, "icon": "dice"}]})
	else:
		out.add("total", "", {"label": tr("Attaque"), "house": r.a, "value": r.fa})
		out.add("total", "", {"label": tr("Défense"), "house": r.b, "value": r.fb})
		out.add("die", tr("Dé : %d, écart : %s, résultat : %d. %s.") % [dice[0], BriefView.signed(gap), clampi(dice[0] + gap, 2, 10), r.get("out", word)], {"gap": gap})
	for i in range(1 if duel_log else 2, lines.size()):
		out.blocks.append_array(Brief.read(lines[i]).blocks)
	return out


## A message of the engine: the entry it comes from told as such, an event by its blocks.
func message(p: Dictionary, small := false) -> Brief:
	var text := str(p.text)
	for l: Dictionary in main.game.logs.slice(0, 40) if p.kind in ["battle", "duel"] else []:
		if l.d != "" and text.begins_with(l.d):
			var out := report(l, small)
			out.blocks.append_array(Brief.read(text.trim_prefix(l.d)).blocks)
			return out
	if p.kind == "event":
		for t: int in GameData.EVENTS:
			if text.begins_with(GameData.EVENTS[t][1]):
				return event(t, text.trim_prefix(GameData.EVENTS[t][1]))
	return Brief.read(text)


## The event of turn t by its blocks (GameData.EVENTS), then what the game adds to it.
func event(t: int, more := "") -> Brief:
	var out := Brief.make()
	for b: Array in GameData.EVENTS[t][2]:
		match b[0]:
			"key":
				out.lead("key", b[2], b[3], {"icon": b[1]})
			"lore":
				out.add("lore", b[1])
			_:
				out.add(b[0], b[2], {"icon": b[1]})
	out.blocks.append_array(Brief.read(more).blocks)
	return out
