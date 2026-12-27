class_name OrderList
extends RefCounted
## What can be ordered for the place or the hero chosen, read from the engine's
## *_reason(). Builds Order objects only: the ring, the camp and the embassies show them.

## The main screen.
var main: Main


func _init(m: Main) -> void:
	main = m


## Orders of the current selection; none while someone else plays or a march is being aimed.
func current() -> Array[Order]:
	var g := main.game
	if g.over or not main.my_turn() or main.turns.ai_running or main.mode != "":
		return []
	if main.sel_kind == "hero":
		var h := g.hero(main.sel_hero)
		if h.get("fac", "") == main.acting_house:
			return of_hero(h)
	elif main.sel_prov >= 0:
		return of_place(main.sel_prov)
	return []


## Plays method on the engine then refreshes the screen.
func _act(method: String, args: Array = []) -> Callable:
	return func() -> void:
		main.act(method, args)
		main.refresh()


# --- A place ---------------------------------------------------------------------------------

func of_place(p: int) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Order] = []
	var pr: Dictionary = g.provinces[p]
	var here: Array = main.sel_here()
	var own: bool = g.units_in(p).any(func(u: Dictionary) -> bool: return g.ctrl(u.fac) == me)
	var mine := main.hud.hand.own()
	if mine.size() > 1:
		var all := main.orders.all_selected(mine)
		out.append(Order.make("select_all", tr("Aucune") if all else tr("Toutes"), tr("%s vos %d compagnies présentes ici.") % [tr("Désélectionne") if all else tr("Sélectionne"), mine.size()], main.orders.select_all, "", "select_all"))
	out.append_array(_attacks(p, -1))
	if pr.owner == me:
		out.append_array(_of_own_place(pr, here, own))
	elif g.players.has(pr.owner):
		out.append(Order.make("letter", tr("Négocier"), tr("Trêve, alliance, échange ou vente avec %s.") % g.fname(pr.owner), main.windows.open.bind("embassy")))
	return out


## One attack per enemy house in province p, with the odds; hid: the hero who would command, -1 none.
func _attacks(p: int, hid: int) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Order] = []
	var foes := g.battle_targets(me, p)
	for t: String in foes:
		var od: Dictionary = g.battle_odds(me, p, main.sel_here(), t, hid)
		var nm := tr("Attaquer") if foes.size() == 1 else g.fname(t)   # several: which one
		var o := Order.make("attack", "%s%s%d %%" % [nm, " " if foes.size() == 1 else "\n", od.win * 10], tr("%s : %d %% de victoire. Vous pourrez préparer la bataille avant de lancer le dé.") % [g.fname(t), od.win * 10],
			main.orders.attack.bind(t, hid), g.battle_reason(me, p, t))
		o.odds = "%d %%" % (od.win * 10)
		o.short = nm
		out.append(o)
	return out


func _of_own_place(pr: Dictionary, here: Array, own: bool) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var p: int = pr.id
	var out: Array[Order] = []
	var whys: Array = g.recruitable_types().map(func(t: String) -> String: return g.recruit_reason(me, p, t))
	var can: bool = whys.has("")
	if pr.capital or can:
		out.append(Order.make("recruit", tr("Recruter"), tr("Recrute une compagnie ici. Elle arrive au prochain tour.\nCoût : 1 Action, plus le prix de la compagnie."),
			main.hud.open_recruit, "" if can else whys[0]))
	if own:
		if pr.capital:
			out.append(garrison(here))
		if not here.is_empty() and g.heroes_in(p).any(func(h: Dictionary) -> bool: return h.fac == me):   # only with companies chosen: the ring stays small
			out.append(entrust(here))
		out.append(Order.make("supply", tr("Ravitailler"), tr("Rend 1 de Cohésion à vos compagnies affaiblies (3 au plus hors d'une capitale) et 1 point de vie à vos héros sur place.\nCoût : 1 Action, plus 2 Richesses par compagnie."),
			_act("resupply", [p, here]), g.resupply_reason(me, p, here)))
	if not pr.capital:
		var rows := sales(p)
		var ok := rows.any(func(o: Order) -> bool: return o.allowed())
		if not rows.is_empty():
			out.append(Order.make("sell", tr("Vendre"), tr("Vend cette province à une maison de l'ordinateur."),
				main.ask.choose.bind("Vendre %s" % pr.name, tr("La province change de propriétaire. Aucune troupe ni aucun héros ne doit s'y trouver."), rows), "" if ok else rows[0].reason))
	return out


## The selected companies go in garrison.
func garrison(here: Array) -> Order:
	var g := main.game
	var me := main.acting_house
	var post := tr("Les compagnies défendent la capitale. Un héros sur place peut les reprendre.")
	if here.is_empty():
		return Order.make("garrison", tr("Mettre en\ngarnison"), post, func() -> void: pass, tr("Sélectionnez d'abord une compagnie."))
	var ids: Array = here.filter(func(id: int) -> bool: return g.garrison_reason(me, id) == "")
	var free := g.garrison_free(me, g.unit(here[0]).prov)
	var why := "" if not ids.is_empty() else tr("Déjà en garnison.") if here.all(func(id: int) -> bool: return g.unit(id).get("garrison", false)) else g.garrison_reason(me, here[0])
	return Order.make("garrison", tr("Mettre en\ngarnison"), tr("%s\nCoût : %s.") % [post, "gratuit" if free else "1 Action"], _each("garrison", ids, []), why)


## The selected companies pass under a hero standing in the same place.
func entrust(here: Array) -> Order:
	var g := main.game
	var me := main.acting_house
	var heroes: Array = g.heroes_in(main.sel_prov).filter(func(h: Dictionary) -> bool: return h.fac == me)
	var one := heroes.size() == 1
	var title := tr("Confier à\n%s") % String(heroes[0].name).get_slice(" de ", 0) if one else tr("Confier à\nun héros")
	if here.is_empty():
		return Order.make("helm", title, tr("La compagnie suit ce héros.\nCoût : gratuit."), func() -> void: pass, tr("Sélectionnez d'abord une compagnie."))
	var rows: Array[Order] = []
	for h: Dictionary in heroes:
		var ids: Array = here.filter(func(id: int) -> bool: return g.assign_reason(me, id, h.id) == "")
		var why := "" if not ids.is_empty() else g.assign_reason(me, here[0], h.id)
		rows.append(Order.make("helm", tr("Sous %s") % h.name, "", _each("assign_company", ids, [h.id]), why))
	var ok := rows.any(func(o: Order) -> bool: return o.allowed())
	var give: Callable = rows[0].play if one else main.ask.choose.bind(tr("Confier à un héros"), tr("Quel héros prend la compagnie ?"), rows)
	return Order.make("helm", title, tr("La compagnie suit ce héros.\nCoût : gratuit."), give, "" if ok else rows[0].reason)


## The same order for each of these companies, as far as the rules allow.
func _each(method: String, ids: Array, more: Array) -> Callable:
	return func() -> void:
		for id: int in ids.duplicate():
			if not main.act(method, [id] + more):
				break
		main.refresh()


## Sale of province p to each computer house.
func sales(p: int) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for o: String in g.order:
		if o != main.acting_house and not g.humans.get(o, false):
			out.append(Order.make("sell", "%s, %d Richesses" % [g.fname(o), g.sell_province_price(p)], "", _act("sell_province", [o, p]), g.sell_province_reason(main.acting_house, o, p)))
	return out


# --- A hero ----------------------------------------------------------------------------------

func of_hero(h: Dictionary) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var hid: int = h.id
	var out: Array[Order] = []
	out.append(Order.make("move", tr("Voyager"), tr("3 provinces au plus, puis 2 s'il repart. Ses compagnies le suivent ; des troupes étrangères les arrêtent."),
		func() -> void:
			main.mode = "hero_move"
			main.mode_hero = hid
			main.refresh(), g.hero_move_reason(me, hid, -1)))
	out.append_array(_attacks(h.prov, hid))
	out.append(Order.make("quest", tr("Quête"), tr("Rapporte du Prestige, un bonus au héros et parfois un objet.\nCoût : 2 actions de héros."),
		main.windows.open.bind("quest", hid), g.quest_reason(me, hid)))
	out.append(influence(h))
	if g.ether_open(me):
		out.append(Order.make("ether", tr("Éther"), tr("Une fois par partie : 3 Richesses, ou 2 paliers auprès d'une maison neutre."), _ask_ether.bind(hid), g.ether_reason(me, hid)))
	out.append(_duel(h))
	if g.has_item(h, "potion"):
		out.append(Order.make("potion", tr("Potion"), tr("Rend 1 point de vie. Action gratuite."), _act("use_potion", [hid]), g.potion_reason(me, hid)))
	var gifts := give(h)
	if not gifts.is_empty():
		var ok := gifts.any(func(o: Order) -> bool: return o.allowed())
		out.append(Order.make("swap", tr("Donner"), tr("Donne un objet à un autre de vos héros sur place."), main.ask.choose.bind(tr("Donner un objet"), tr("Destinataire : un héros présent avec %s.") % h.name, gifts), "" if ok else gifts[0].reason))
	var chosen: Array = main.sel_units.keys().filter(func(id: int) -> bool: return g.unit(id).get("hero", -1) == hid)
	if main.hud.phone and not chosen.is_empty():   # the computer has the places beside the cards
		var away := garrison(chosen)
		if away.allowed():
			out.append(away)
		var others: Array = g.heroes_in(h.prov).filter(func(x: Dictionary) -> bool: return x.fac == me and x.id != hid)
		if not others.is_empty():
			var rows: Array[Order] = []
			for x: Dictionary in others:
				var to: Array = chosen.filter(func(id: int) -> bool: return g.assign_reason(me, id, x.id) == "")
				rows.append(Order.make("helm", tr("Sous %s") % x.name, "", _each("assign_company", to, [x.id]), "" if not to.is_empty() else g.assign_reason(me, chosen[0], x.id)))
			var open := rows.any(func(o: Order) -> bool: return o.allowed())
			var title := tr("Confier à\n%s") % String(others[0].name).get_slice(" de ", 0) if others.size() == 1 else tr("Confier à\nun héros")
			var pass_on: Callable = rows[0].play if rows.size() == 1 else main.ask.choose.bind(tr("Confier à un héros"), tr("Quel héros prend les compagnies ?") if chosen.size() > 1 else tr("Quel héros prend la compagnie ?"), rows)
			if open:
				out.append(Order.make("helm", title, (tr("Les compagnies choisies suivent ") if chosen.size() > 1 else tr("La compagnie choisie suit ")) + (tr("cet autre héros.") if others.size() == 1 else tr("un autre héros, à choisir.")) + tr("\nCoût : gratuit."), pass_on))
		var ids: Array = chosen.filter(func(id: int) -> bool: return g.detach_reason(me, id) == "")
		if not ids.is_empty():
			out.append(Order.make("hourglass", tr("Sans\nhéros"), (tr("Les compagnies choisies quittent ce héros et restent sur place.") if ids.size() > 1 else tr("La compagnie choisie quitte ce héros et reste sur place.")) + tr("\nCoût : gratuit."), _each("detach_company", ids, [])))
	out.append(Order.make("flag_down", tr("Armée"), tr("Répartit vos compagnies entre vos héros. Il commande %s sur %d.") % [Game.nb(g.attached_to(hid).size(), "compagnie"), g.hero_cmd(h)], main.windows.open.bind("armies")))
	if g.active_hero == hid and g.hap > 0:
		out.append(Order.make("check", tr("Terminer"), tr("Termine le tour de ce héros, même s'il lui reste une action."), _act("close_orders")))
	return out


## Influence where the hero stands: one more tier with that house, or why not.
func influence(h: Dictionary) -> Order:
	var g := main.game
	var me := main.acting_house
	var near := ""
	var dist := g.dist_map(h.prov)
	for f: String in g.alive:
		if g.alive[f] and g.capital_of(f) >= 0 and (near == "" or dist.get(g.capital_of(f), 99) < dist.get(g.capital_of(near), 99)):
			near = f
	if near == "":
		return Order.make("influence", tr("Influence"), tr("Gagne un palier auprès d'une maison neutre."), func() -> void: pass, tr("Il n'y a plus de maison neutre."))
	var here := g.capital_of(near) == int(h.prov)
	return Order.make("influence", tr("Influence") + ("\n%s" % g.fname(near) if here else ""), tr("Gagne %s auprès de %s.\nCoût : 1 action de héros et %d Richesses.") % [Game.nb(maxi(g.hero_infl_steps(h, near), 1), "palier"), g.the(near), GameData.HERO_INFL_COST],
		_act("influence", [near, h.id]), g.influence_reason(me, near, h.id))


func _duel(h: Dictionary) -> Order:
	var g := main.game
	var me := main.acting_house
	var foes := g.duel_targets(h)
	var body := tr("Chacun lance un dé et ajoute sa Combativité.")
	if foes.is_empty():
		return Order.make("duel", tr("Duel"), body, func() -> void: pass, g.duel_reason(me, h.id, -1, false))
	var why := g.duel_reason(me, h.id, foes[0].id, false)
	for o: Dictionary in foes:
		for free: bool in [false, true]:
			if (not free or h.type == "cha") and g.duel_reason(me, h.id, o.id, free) == "":
				why = ""
	return Order.make("duel", tr("Duel"), body, main.windows.open.bind("duel", int(h.id)), why)


## Objects hero h can hand to a mate standing with them.
func give(h: Dictionary) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for mate: Dictionary in g.heroes_in(h.prov):
		if mate.fac != main.acting_house or mate.id == h.id:
			continue
		for it: String in h.get("items", []):
			out.append(Order.make(Icons.ITEMS.get(it, "quest"), tr("%s à %s") % [tr(GameData.ITEMS[it].n), mate.name], tr(GameData.ITEMS[it].d), _act("give_item", [h.id, mate.id, it]), g.give_item_reason(main.acting_house, h.id, mate.id, it)))
	return out


func _ask_ether(hid: int) -> void:
	var g := main.game
	var me := main.acting_house
	var rows: Array[Order] = [Order.make("coin", "3 Richesses", "", _act("ether", [hid, "r"]), g.ether_reason(me, hid))]
	for f: String in g.alive:
		if g.ether_reason(me, hid, f) == "" and g.players[me].inf[f] < 10:
			rows.append(Order.make("influence", tr("2 paliers auprès de %s") % g.the(f), "", _act("ether", [hid, f])))
	main.ask.choose(tr("L'émanation d'Éther"), tr("Une seule fois par partie. Que choisissez-vous ?"), rows)


# --- Another house ---------------------------------------------------------------------------

## Diplomacy with house o: truce, alliance, exchange, sale of the raised card.
func diplomacy(o: String) -> Array[Order]:
	var g := main.game
	var me := main.acting_house
	var turn := "" if main.my_turn() else tr("Ce n'est pas votre tour : %s joue.") % g.fname(g.cur_pid())
	var out: Array[Order] = [
		Order.make("treaty", tr("Trêve"), tr("Aucune attaque entre vous pendant %d tours.\nCoût : 1 Action et %d Richesses.") % [g.TRUCE_TURNS, g.truce_price(me, o, "truce")], _act("propose_truce", [o, "truce"]), g.diplo_reason(me, o, "truce")),
		Order.make("banner", tr("Alliance"), tr("Une trêve de %d tours, avec droit de passage. Demande une sympathie d'au moins 2.\nCoût : 1 Action et %d Richesses.") % [g.PACT_TURNS, g.truce_price(me, o, "pact")], _act("propose_truce", [o, "pact"]), g.diplo_reason(me, o, "pact")),
		Order.make("swap", tr("Échange"), tr("Échange des Richesses et des compagnies ; vous pouvez aussi céder une capitale. La maison accepte si elle n'y perd pas."), main.windows.open.bind("exch", o),
			tr("Un joueur dirige cette maison : négociez directement avec lui.") if g.humans.get(o, false) else ("" if g.players[me].acts > 0 else tr("Plus aucune Action d'Autorité.")))]
	var here: Array = main.sel_here()
	if here.is_empty() and main.hud.phone:   # nothing is raised on a phone: chosen in a list
		var mine := g.units.filter(func(u: Dictionary) -> bool: return u.fac == me)
		var rows: Array[Order] = []
		for u: Dictionary in mine:
			rows.append(Order.make("sell", tr("%s, à %s, contre %d Richesses") % [tr(GameData.UNITS[u.type].n), g.provinces[u.prov].name, g.sell_company_price(u.id)], "", _act("sell_company", [o, u.id]), g.sell_company_reason(me, o, u.id)))
		var able := rows.filter(func(x: Order) -> bool: return x.allowed())
		out.append(Order.make("sell", tr("Vendre"), tr("Vend une de vos compagnies."), main.ask.choose.bind(tr("Vendre à %s") % g.fname(o), "", able.slice(0, 6)),
			"" if not able.is_empty() else tr("Vous n'avez aucune compagnie.") if rows.is_empty() else rows[0].reason))
	elif here.is_empty():
		out.append(Order.make("sell", tr("Vendre"), tr("Vend la compagnie sélectionnée."), func() -> void: pass, tr("Sélectionnez d'abord une compagnie sur la carte du royaume.")))
	else:
		out.append(Order.make("sell", tr("Vendre"), "%s contre %d Richesses." % [tr(GameData.UNITS[g.unit(here[0]).type].n), g.sell_company_price(here[0])], _act("sell_company", [o, here[0]]), g.sell_company_reason(me, o, here[0])))
	if turn != "":
		for x in out:
			x.reason = turn
	return out
