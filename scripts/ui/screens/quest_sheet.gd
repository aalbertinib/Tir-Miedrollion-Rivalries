class_name QuestSheet
extends RefCounted
## What a quest of the map asks and brings, opened by its medallion. Your hero there who can
## take it leaves from here (QuestScreen).

## The main screen.
var main: Main


func _init(m: Main) -> void:
	main = m


## Quests known to the house shown in province p; an order being given keeps the click.
func open(p: int) -> void:
	if main.mode != "" or main.ask.is_open():
		return
	var g := main.game
	var known: Array = g.quests.filter(func(q: Dictionary) -> bool: return q.prov == p and main.map.quest_shown(q))
	if known.is_empty():
		return
	var place: String = g.provinces[p].name
	var title: String = known[0].get("title", "")
	var told := Brief.make()
	for q: Dictionary in known:
		if known.size() > 1 and q.get("title", "") != "":
			told.line(tr("« %s »") % q.title)
		_tell(told, q)
	var answers: Array[Order] = [
		Order.make("close", tr("Fermer"), tr("Revient à la carte.\nRaccourci : Échap"), Callable()),
		Order.make("target", tr("Voir le lieu"), tr("Sélectionne %s.") % place, main.select_province.bind(p, true))]
	var here := _hero_here(p)
	if here >= 0:
		answers.append(Order.make("quest", tr("Quête"), tr("%s peut accomplir cette quête.\nCoût : 2 actions de héros.") % g.hero(here).name, main.windows.open.bind("quest", here), g.quest_reason(main.acting_house, here)))
	main.ask.show("quest", title if title != "" else tr("Quête à %s") % place, "", answers, Callable(), null, "quest", 760.0 if main.hud.small else 540.0, told)


## What q brings, then what it asks and who can go.
func _tell(told: Brief, q: Dictionary) -> void:
	var g := main.game
	var me := main.acting_house
	var secret: bool = q.get("for", "") != ""
	var over: bool = q.done.has(me)
	if over:
		told.lead("key", tr("Votre maison l'a déjà accomplie."), "", {"icon": "check"})
	else:
		told.blocks.append_array(main.explain.quest_gain(q).blocks)
	if q.get("text", "") != "":
		told.add("lore", q.text)
	if not over:
		told.line(tr("Envoyez %s sur place et dépensez 2 actions de héros. Le héros gagne un bonus au choix.") % g.quest_who(q.req), "quest")
	told.line(tr("%s à %s, jusqu'au tour %d.") % [tr("Quête secrète") if secret else tr("Quête"), g.provinces[q.prov].name, Game.quest_end(q)], "hourglass")
	if secret:
		told.line(tr("Vous seul la connaissez."), "lock")
	if over:
		return
	var fit: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me and g.quest_fits(q, h))
	if fit.is_empty():
		told.add("warn", tr("Aucun de vos héros ne convient."))
	else:
		told.line(tr("Vos héros qui conviennent : %s.") % ", ".join(fit.map(func(h: Dictionary) -> String: return "%s (%s)" % [h.name, tr("sur place") if h.prov == q.prov else g.provinces[h.prov].name])), "check")


## Your hero in province p who fits its quest, one who can leave now first (-1: none).
func _hero_here(p: int) -> int:
	var g := main.game
	var me := main.acting_house
	var fit: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me and h.prov == p and not g.quest_here(h).is_empty())
	if fit.is_empty():
		return -1
	var ready: Array = fit.filter(func(h: Dictionary) -> bool: return g.quest_reason(me, h.id) == "")
	return (fit if ready.is_empty() else ready)[0].id
