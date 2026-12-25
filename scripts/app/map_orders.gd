class_name MapOrders
extends RefCounted
## Orders given on the map: province clicks, march and hero-move modes, the attack
## dialog, hover odds, cancelling, and stepping through provinces with the keyboard.

## The main screen.
var main: Main

var banner_base := ""   # move banner without the hovered province's line
var aim := -1           # phone: destination touched, waiting for its confirmation (-1: none)


func _init(m: Main) -> void:
	main = m


## « Déplacer »: opens the move order (one Action) and the march mode.
func begin_move(ids: Array = []) -> void:
	if not main.act("start_move"):
		return
	for id: int in ids:
		main.sel_units[id] = true
	aim = -1
	main.mode = "move"
	main.refresh()


## Companies of the chosen place that can march now, 3 at most.
func marchers() -> Array:
	var g := main.game
	var out: Array = []
	for u: Dictionary in main.hud.hand.own():
		if out.size() < 3 and g.move_reason(main.acting_house, [u.id], -1) == "":
			out.append(u.id)
	return out


## Opens the battle against house t in the place chosen: cards, hero hid (-1: none yet) and odds, then the seal.
func attack(t: String, hid := -1) -> void:
	main.windows.open("battle", {"prov": main.sel_prov, "foe": t, "hero": hid})


## Plays the battle with the chosen companies and hero, then clears the ticks.
func do_attack(p: int, ids: Array, t: String, hid := -1) -> void:
	main.act("battle", [p, ids, t, hid])
	main.sel_units.clear()
	main.refresh()


## Click on a province: GM placement, march or hero-move destination, else selection.
func on_province(id: int) -> void:
	if main.net_sync.waiting_host:
		return  # client: the host's state has not come back yet
	if main.mode == "mj_place":
		main.mode = ""
		main.sel_prov = id
		main.mj_panel.send("mj_edit", ["move_unit" if main.mj_panel.placing.kind == "unit" else "move_hero", [main.mj_panel.placing.id, id]])
		main.windows.open("mj")
		return
	if main.learning:
		main.learn.seen["prov_%d" % id] = true
	if main.hud.phone and _aim_at(id):
		return
	_go(id)


## Phone: a lit province touched is aimed at (its march is drawn, « Voyager » or a second touch confirms); a dark one
## is left to _go. True when the touch is dealt with.
func _aim_at(id: int) -> bool:
	if main.map.reach.has(id):
		if id == aim:   # touched again: go
			confirm_aim()
			return true
		if main.mode == "":   # journey of the hero chosen
			main.mode = "hero_move"
			main.mode_hero = main.sel_hero
		aim = id
		main.sfx.play("select")
		main.refresh()
		return true
	return false


## Phone: plays the march aimed at.
func confirm_aim() -> void:
	var id := aim
	if id >= 0 and main.map.reach.has(id):
		aim = -1
		_go(id)


## The march to id, or why not (the order stays open until cancelled); without a march being aimed, chooses id.
func _go(id: int) -> void:
	if main.mode == "move" and main.map.reach.has(id):
		var ids := main.sel_units.keys()
		main.map.commit_path(id)
		if main.act("move_units", [ids, id]):
			main.mode = ""
			main.sel_prov = id
			main.sel_units.clear()
			for u: Variant in ids:
				main.sel_units[u] = true
		main.refresh()
		return
	if main.mode == "hero_move" and main.map.reach.has(id):
		var left: Array = main.game.hero_escort(main.mode_hero, id).stay
		if not left.is_empty():
			_confirm_hero_move(id, left.size())
			return
		_do_hero_move(id)
		return
	if main.mode == "hero_move" and id == main.game.hero(main.mode_hero).prov:
		main.sfx.play("error")
		main.snack("%s est déjà à %s. Choisissez une province éclairée." % [main.game.hero(main.mode_hero).name, main.game.provinces[id].name], "warn")
		return
	if main.mode in ["move", "hero_move"] and id != main.sel_prov and id >= 0:
		# out of range: we say so, the order stays open
		main.sfx.play("error")
		var why: String = main.game.move_reason(main.acting_house, main.sel_units.keys(), id) if main.mode == "move" else main.game.hero_move_reason(main.acting_house, main.mode_hero, id)
		main.snack("%s Choisissez une province éclairée." % (why if why != "" else "%s est hors de portée." % main.game.provinces[id].name), "warn")
		return
	main.select_province(id, false)


## Click on one of your heroes' figures: chooses them.
func on_hero(id: int) -> void:
	if main.net_sync.waiting_host:
		return
	if main.mode != "":
		on_province(main.game.hero(id).prov)
		return
	if main.learning:
		main.learn.seen["prov_%d" % main.game.hero(id).prov] = true
	main.sel_units.clear()
	main.show_hero(id)


## Bubble of the province under the mouse: who holds it, what it brings, who stands there,
## what can be done there, and the odds if a battle is possible.
func on_map_hover(id: int) -> void:
	if main.game != null and main.mode in ["move", "hero_move"]:
		main.map.tooltip_text = ""
		move_banner()
		return
	main.map.tooltip_text = "" if main.game == null or id < 0 or main.mode != "" else _bubble(id)


## Bubble of the quest medallion under the mouse (-1: back to the province's).
func on_quest_hover(p: int) -> void:
	if p < 0:
		on_map_hover(main.map.hover)
		return
	main.map.tooltip_text = "Quête à %s\nCliquez pour la lire." % main.game.provinces[p].name


func _bubble(id: int) -> String:
	var g := main.game
	var me := main.acting_house
	var p: Dictionary = g.provinces[id]
	var lines := [p.name, "%s, %d par tour%s." % ["À vous" if p.owner == me else g.house_name(p.owner), p.inc, ", capitale" if p.capital else ""]]
	var by := {}   # house -> companies standing there
	for u: Dictionary in g.units_in(id):
		by[u.fac] = by.get(u.fac, 0) + 1
	if not by.is_empty():
		lines.append("Troupes : " + ", ".join(by.keys().map(func(f: String) -> String: return "%s %s" % [Game.nb(by[f], "compagnie"), "à vous" if f == me else g.fname(f)])) + ".")
	if main.my_turn():
		for why: String in g.still_here(me, id):
			lines.append(why.left(1).to_upper() + why.substr(1) + ".")
	for q: Dictionary in g.quests:
		if q.kind == "prov" and not q.closed and q.prov == id and g.quest_seen(q, me):
			lines.append("Quête%s pour %s." % [" « %s »" % q.title if q.get("title", "") != "" else "", g.quest_who(q.req)])
	if g.ether_prov == id and g.ether_open(me):
		lines.append("Émanation d'Éther : envoyez un héros y puiser.")
	var ids: Array = main.sel_here() if id == main.sel_prov else []
	for t: String in g.battle_targets(me, id):
		var od: Dictionary = g.battle_odds(me, id, ids, t, -1)
		lines.append("Attaquer %s : %d %% de victoire." % [g.the(t), od.win * 10])
	return "\n".join(lines)


## Move banner plus what the hovered province says (MapView.hint: why out of reach, other marches).
func move_banner() -> void:
	var id: int = main.map.hover
	var w: Dictionary = main.map.limits.get(id, {})
	main.map.why = w if not w.get("ok", true) else {}
	if main.hud.phone:   # said on the line at the bottom
		main.map.set_banner("", true)
		return
	var h: String = main.map.hint() if main.map.hover >= 0 else ""
	main.map.set_banner(banner_base + ("\n" + h if h != "" else ""), true)


## Leaves move mode (the Action is given back if nothing moved).
func cancel_mode() -> void:
	if main.mode == "move":
		main.act("close_orders")
	main.mode = ""
	aim = -1


## Right click on the map, or Escape while aiming: speeds up the computer, else cancels
## the march being aimed, else drops the selection.
func cancel() -> void:
	if main.turns.ai_running:
		main.turns.ai_fast = true
		return
	if main.mode != "":
		cancel_mode()
		main.refresh()
	elif main.sel_prov >= 0 or main.sel_kind == "hero":
		main.sel_prov = -1
		main.sel_kind = "prov"
		main.sel_units.clear()
		main.hud.sheet.recap = false
		main.refresh()


## Page down / up: chooses the next / previous province where you have something
## (your provinces and those where your companies or heroes are); Shift: all provinces.
## The map centres on it: the map is played with the keyboard.
func step_province(dir: int, everything: bool) -> void:
	if main.game == null or main.mode != "":
		return
	var ids := []
	for p: Dictionary in main.game.provinces:
		if everything or p.owner == main.acting_house or not main.game.units_in(p.id).filter(func(u: Variant) -> bool: return main.game.ctrl(u.fac) == main.acting_house).is_empty() \
				or main.game.heroes_in(p.id).any(func(h: Variant) -> bool: return h.fac == main.acting_house):
			ids.append(p.id)
	if ids.is_empty():
		return
	ids.sort()
	var i := ids.find(main.sel_prov)
	var nxt: int = ids[0] if i < 0 and dir > 0 else (ids[-1] if i < 0 else ids[posmod(i + dir, ids.size())])
	main.select_province(nxt, true)


## Next hero of mine after the one chosen (dir -1: the one before).
func next_hero(dir := 1) -> void:
	var mine: Array = main.game.heroes.filter(func(h: Dictionary) -> bool: return h.fac == main.acting_house).map(func(h: Dictionary) -> int: return h.id)
	if mine.is_empty():
		return
	var i := mine.find(main.sel_hero) if main.sel_kind == "hero" else -1
	main.show_hero(mine[posmod(i + dir, mine.size()) if i >= 0 else 0])


## Every company of the chosen place raised, or all put down if they already were.
func select_all() -> void:
	if not main.my_turn() or main.turns.ai_running or main.mode != "" or main.sel_kind == "hero":
		return
	var here := main.hud.hand.own()
	if here.is_empty():
		return
	var all := all_selected(here)
	for u: Dictionary in here:
		if all:
			main.sel_units.erase(u.id)
		else:
			main.sel_units[u.id] = true
	main.sfx.play("select")
	main.refresh()


func all_selected(here: Array) -> bool:
	return here.all(func(u: Dictionary) -> bool: return main.sel_units.has(u.id))


## N: next province (after the chosen one) where one of my companies can still march.
func next_ready() -> void:
	if not main.my_turn() or main.turns.ai_running or main.mode != "":
		return
	var ps := {}
	for u: Dictionary in main.game.units:
		if main.game.ctrl(u.fac) == main.acting_house and main.game.move_reason(main.acting_house, [u.id], -1) == "":
			ps[u.prov] = true
	if ps.is_empty():
		main.snack("Plus aucune compagnie ne peut marcher ce tour.", "info")
		return
	var ids: Array = ps.keys()
	ids.sort()
	var nxt: int = ids[0]
	for p: Variant in ids:
		if p > main.sel_prov:
			nxt = p
			break
	main.select_province(nxt, true)


func _do_hero_move(id: int) -> void:
	main.map.commit_path(id)
	main.act("hero_move", [main.mode_hero, id])
	main.mode = ""
	aim = -1
	main.sel_prov = id
	main.refresh()  # the hero's card stays open: they may have an action left


## The hero leaves n attached companies behind: ask before.
func _confirm_hero_move(id: int, n: int) -> void:
	main.ask.confirm("move", "Partir sans son armée ?", ("%d compagnies ne peuvent pas suivre le héros jusqu'à %s et resteront sur place, sans commandement." % [n, main.game.provinces[id].name]) if n > 1 else ("Une compagnie ne peut pas suivre le héros jusqu'à %s et restera sur place, sans commandement." % main.game.provinces[id].name),
		"Partir seul", _do_hero_move.bind(id))
