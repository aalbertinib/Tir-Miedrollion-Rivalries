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
	var parts: Array[String] = []
	for q: Dictionary in known:
		var head: String = "« %s »\n" % q.title if known.size() > 1 and q.get("title", "") != "" else ""
		parts.append(head + _words(q))
	var answers: Array[Order] = [
		Order.make("close", "Fermer", "Revient à la carte.\nRaccourci : Échap", Callable()),
		Order.make("target", "Voir le lieu", "Sélectionne %s." % place, main.select_province.bind(p, true))]
	var here := _hero_here(p)
	if here >= 0:
		answers.append(Order.make("quest", "Quête", "%s peut accomplir cette quête.\nCoût : 2 actions de héros." % g.hero(here).name, main.windows.open.bind("quest", here), g.quest_reason(main.acting_house, here)))
	main.ask.show("quest", title if title != "" else "Quête à %s" % place, "\n\n".join(parts), answers, Callable(), null, "quest", 540.0)


func _words(q: Dictionary) -> String:
	var g := main.game
	var me := main.acting_house
	var out: Array[String] = []
	if q.get("text", "") != "":
		out.append(str(q.text) + "\n")
	var secret: bool = q.get("for", "") != ""
	out.append("%s à %s, jusqu'au tour %d.%s" % ["Quête secrète" if secret else "Quête", g.provinces[q.prov].name, Game.quest_end(q), " Vous seul la connaissez." if secret else ""])
	out.append("Envoyez %s sur place et dépensez 2 actions de héros." % g.quest_who(q.req))
	var done: Array = q.done
	if done.has(me):
		out.append("Votre maison l'a déjà accomplie.")
		return "\n".join(out)
	var gain := "3 Prestige" if done.is_empty() else "2 Prestige (%s a déjà réussi)" % g.fname(done[0])
	if done.is_empty() and not secret:
		gain += " pour la première maison, 2 pour la deuxième"
	out.append("Récompense : %s, un bonus au choix pour le héros, et un objet s'il peut le porter." % gain)
	var fit: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me and g.quest_fits(q, h))
	if fit.is_empty():
		out.append("Aucun de vos héros ne convient.")
	else:
		out.append("Vos héros qui conviennent : %s." % ", ".join(fit.map(func(h: Dictionary) -> String: return "%s (%s)" % [h.name, "sur place" if h.prov == q.prov else g.provinces[h.prov].name])))
	return "\n".join(out)


## Your hero in province p who fits its quest, one who can leave now first (-1: none).
func _hero_here(p: int) -> int:
	var g := main.game
	var me := main.acting_house
	var fit: Array = g.heroes.filter(func(h: Dictionary) -> bool: return h.fac == me and h.prov == p and not g.quest_here(h).is_empty())
	if fit.is_empty():
		return -1
	var ready: Array = fit.filter(func(h: Dictionary) -> bool: return g.quest_reason(me, h.id) == "")
	return (fit if ready.is_empty() else ready)[0].id
