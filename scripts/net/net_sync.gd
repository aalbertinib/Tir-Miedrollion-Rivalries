class_name NetSync
extends RefCounted
## What the online game messages mean (transport and lobby are in
## Net). Host: sends each client the game state (complete the first time,
## then the new journal lines and the owners), validates and applies the
## orders received (NET_ACTS, house and turn of the peer), handles players who left and came back.
## Client: sends its orders and its lobby choices, applies the received state.

## Orders a client may ask the host for: accepted argument signatures (without the house).
const NET_ACTS := {
	"recruit": [[TYPE_INT, TYPE_STRING], [TYPE_INT, TYPE_STRING, TYPE_BOOL]], "exchange": [[TYPE_STRING, TYPE_ARRAY, TYPE_ARRAY]], "resupply": [[TYPE_INT], [TYPE_INT, TYPE_ARRAY]],
	"influence": [[TYPE_STRING], [TYPE_STRING, TYPE_INT]], "levy": [[TYPE_STRING]], "curie_dhuir": [[]],
	"hero_move": [[TYPE_INT, TYPE_INT]], "do_quest": [[TYPE_INT, TYPE_STRING]],
	"duel": [[TYPE_INT, TYPE_INT, TYPE_BOOL]], "ether": [[TYPE_INT, TYPE_STRING]],
	"battle": [[TYPE_INT, TYPE_ARRAY, TYPE_STRING], [TYPE_INT, TYPE_ARRAY, TYPE_STRING, TYPE_INT]], "move_units": [[TYPE_ARRAY, TYPE_INT]],
	"start_move": [[]], "close_orders": [[]], "end_turn": [[]], "rename_hero": [[TYPE_INT, TYPE_STRING]],
	"propose_truce": [[TYPE_STRING, TYPE_STRING]], "sell_company": [[TYPE_STRING, TYPE_INT]], "sell_province": [[TYPE_STRING, TYPE_INT]],
	"assign_company": [[TYPE_INT, TYPE_INT]], "detach_company": [[TYPE_INT]],
	"garrison": [[TYPE_INT]], "ungarrison": [[TYPE_INT]], "use_potion": [[TYPE_INT]], "give_item": [[TYPE_INT, TYPE_INT, TYPE_STRING]],
}

## The main screen.
var main: Main
var _last_sent := PackedByteArray()   # host: last state sent (without the messages)
var sent_count := 0                   # client: orders sent; the state says how many the host has processed
var _acks := {}                       # host: peer -> orders processed
var force_push := false               # host: the next push sends even without a change
var _logs_sent := {}                  # host: peer -> g.log_seq of the journal it has already received
var log_seq := -1                     # client: host's log_seq for the journal held here (-1: unknown)
var _resync := false                  # client: full journal requested, not received yet
var pick_sent := {}                  # last choice sent to the lobby
var waiting_host := false             # client: order sent, waiting for the host's state


## Host, new game: nothing sent yet to anyone.
func reset() -> void:
	_last_sent = PackedByteArray()
	_acks = {}
	_logs_sent = {}


func _init(m: Main) -> void:
	main = m


func send(method: String, args: Array) -> void:
	waiting_host = true
	sent_count += 1
	main.net.send_act(method, args)


func pick() -> Dictionary:
	return {"mj": main.setup.pick_mj, "name": main.player_name, "ready": main.setup.pick_ready, "house": main.setup.pick_house,
		"heroes": main.setup.pick_heroes.keys(), "set": main.setup.pick_set, "genders": main.setup.pick_gender.duplicate()}


func send_pick() -> void:
	var p := pick()
	if p == pick_sent:
		return
	pick_sent = p  # before sending: the host calls setup.check() back in return
	if not main.net.set_pick(p):
		pick_sent = {}


## Send the state to each client if it changed, with the messages that concern it.
func push(force := false) -> void:
	if main.net.role != "host" or not main.net.in_game or main.game == null:
		return
	force = force or force_push
	force_push = false
	var s: Dictionary = main.game.to_state()
	s.erase("popups")
	s["ai_running"] = main.turns.ai_running
	s["flash"] = main.map.flash if main.map else {}
	s["ctrl"] = main.house_control
	s["paused"] = main.paused
	s["waiting"] = main.waiting
	s["lead"] = main.lead_peer
	s["names"] = main.seat_names   # house -> player name: a client that rejoins finds them again
	s["mj_name"] = main.mj_name
	var raw := var_to_bytes(s)
	var out := {}
	for id: Variant in main.net.lobby:
		if id != 1:
			var e: Dictionary = main.net.lobby[id]
			var pid: String = e.get("house", "")
			var all: bool = e.get("mj", false)
			var lead: bool = id == main.lead_peer
			out[id] = main.game.popups.filter(func(p: Dictionary) -> Variant: return all or Game.popup_for(p, pid) or (lead and main.online.to_mj(p)))
	main.game.popups = main.game.popups.filter(main.online.popup_mine)
	var any_pop: bool = out.values().any(func(a: Variant) -> bool: return not a.is_empty())
	if not force and not any_pop and raw == _last_sent:
		return
	_last_sent = raw
	var all_logs: Array = s.logs
	var owners: Array = main.game.provinces.map(func(p: Dictionary) -> Variant: return p.owner)
	for id: Variant in out:
		var c := s.duplicate()   # shallow: only the keys specific to the client change
		c["popups"] = out[id]
		c["quests"] = quests_for(s.quests, main.net.lobby[id])
		c["ack"] = _acks.get(id, 0)
		# Client already served: the map changes only through its owners (regions, names,
		# positions, neighbours fixed by _build_map), and the journal (3/4 of the state) through its
		# new entries. Whole state the first time, after a "resync" or a big jump.
		var base: int = _logs_sent.get(id, -1)
		var add: int = main.game.log_seq - base
		if base >= 0:
			c.erase("provinces")
			c.erase("regions")
			c["owners"] = owners
		if base >= 0 and add >= 0 and add <= all_logs.size():
			c.erase("logs")
			c["logs_add"] = all_logs.slice(0, add)
			c["logs_from"] = base
		c["logs_seq"] = main.game.log_seq
		_logs_sent[id] = main.game.log_seq
		main.net.send_state(id, c)


## Quests a lobby seat may see: secret ones only for their house (the game master sees all).
static func quests_for(quests: Array, seat: Dictionary) -> Array:
	if seat.get("mj", false):
		return quests
	var pid: String = seat.get("house", "")
	return quests.filter(func(q: Variant) -> bool: return q.get("for", "") == "" or q["for"] == pid)


## Host: a client asks for an order (or a game master command). Refused if it is not
## its turn to play, if paused, or malformed; the state goes out in every case (the client expects it).
func on_act(peer: int, method: String, args: Array) -> void:
	if main.game == null:
		return
	if method == "resync":   # client's journal out of sync: the whole journal at the next send
		_logs_sent.erase(peer)
		push(true)
		return
	if method == "dice":   # dice table: only the player of a house rolls their die, drawn here, sent back to all through the state
		if args.size() == 1 and args[0] is String and main.net.lobby.get(peer, {}).get("house", "") == args[0] and main.game.order_roll_reason(args[0]) == "":
			main.game.order_roll(args[0])
			push()
		return
	if method == "dice_done":
		main.dice.done_peers[peer] = true
		return
	_acks[peer] = _acks.get(peer, 0) + 1
	var e: Dictionary = main.net.lobby.get(peer, {})
	var mj: bool = e.get("mj", false)
	if method == "lead_away":
		if peer == main.lead_peer:
			await main.online.lead_away(args)
	elif method.begins_with("mj_"):
		if mj:
			await main.mj_panel.apply(method, args)
	else:
		var pid: String = main.game.cur_pid()
		var c: String = main.house_control.get(pid, "")
		var mine: bool = (c == "player" and e.get("house", "") == pid) or (c == "mj" and peer == main.lead_peer)
		var ok: bool = mine and not main.game.over and not main.turns.ai_running and not main.online.halted() and _args_ok(method, args)
		if ok and method == "end_turn":
			main.game.end_turn()
			await main.turns.run_ai()
		elif ok and method == "close_orders":
			main.game.close_orders()
		elif ok:
			main.game.callv(method, [pid] + args)
	if main.game != null:
		force_push = true   # _refresh sends the state (a single byte conversion)
		main.refresh()


func _args_ok(method: String, args: Array) -> bool:
	if not NET_ACTS.has(method):
		return false
	var fits := false
	for sig: Variant in NET_ACTS[method]:
		if sig.size() != args.size():
			continue
		fits = true
		for i: int in sig.size():
			if typeof(args[i]) != sig[i]:
				fits = false
			elif sig[i] == TYPE_ARRAY and not args[i].all(_swap_item if method == "exchange" else _whole):
				fits = false
		if fits:
			break
	if fits and method == "ether":
		fits = args[1] == "r" or (main.game.allies.has(args[1]) and main.game.kind(args[1]) == "neutral")
	return fits


static func _whole(x: Variant) -> bool:
	return typeof(x) == TYPE_INT


## One thing exchanged: ["r", amount], ["u", company id] or ["c", capital].
static func _swap_item(x: Variant) -> bool:
	return x is Array and x.size() == 2 and x[0] is String and x[0] in ["r", "u", "c"] and x[1] is int


## Client: the game starts, with the host's initial state.
func on_started(cfg: Dictionary) -> void:
	var e: Dictionary = cfg.get("you", main.net.lobby.get(main.net.my_id(), {}))
	main.reconnect.stop()
	main.net_msg = ""
	main.net.rejoin_key = ""
	main.is_mj = _typed(e, "mj", false)
	main.house_control = _typed(cfg, "ctrl", {})
	main.game_id = str(cfg.get("id", "")) if SaveStore.id_ok(cfg.get("id")) else ""
	main.paused = false
	Look.load_state(cfg)
	var st: Variant = cfg.get("state", {})
	if not (st is Dictionary and st.get("order") is Array and not st.order.is_empty() and Game.state_ok(st)):
		main.net.fail("Connexion interrompue : les données reçues de l'hôte sont invalides.")
		return
	main.game = Game.new()
	main.game.load_state(st)
	main.player_house = _typed(e, "house", "")
	main.acting_house = main.player_house if main.player_house != "" else main.game.order[0]
	main.lead_peer = _typed(cfg, "lead", 1)
	main.last_cur = ""
	main.waiting = {}
	waiting_host = false
	sent_count = 0
	log_seq = -1   # the host's first state brings the whole journal
	_resync = false
	main.build_game_ui()
	main.prefs.play_music()
	main.sel_prov = main.my_capital()
	main.refresh()
	if cfg.get("fresh", false) and not await main.dice.show():
		return
	if main.net.role == "client":
		main.net.send_act("dice_done", [])   # the host waits for each table to be closed before playing
	if main.game != null and main.game.turn <= 1:
		main.learn.offer()


## Client: new state from the host. Received messages are added to those not yet shown.
func on_state(s: Dictionary) -> void:
	if main.game == null or main.net.role != "client" or not Game.state_ok(s, main.game.provinces.size()):
		return
	waiting_host = int(_typed(s, "ack", 0)) < sent_count
	var keep: Array = main.game.popups
	var add: Variant = s.get("logs_add")
	if add is Array:   # new journal entries, on top of the one already received
		if int(s.get("logs_from", -2)) == log_seq:
			main.game.logs = add + main.game.logs
			if main.game.logs.size() > Game.LOG_MAX:
				main.game.logs.resize(Game.LOG_MAX)
			log_seq = int(s.get("logs_seq", -1))
		elif not _resync:   # a missed send: ask for the whole journal
			_resync = true
			main.net.send_act("resync", [])
	elif s.get("logs") is Array:
		log_seq = int(s.get("logs_seq", -1))
		_resync = false
	var owners: Variant = s.get("owners")
	if owners is Array:   # map known: only the owners change
		if owners.size() == main.game.provinces.size() and owners.all(func(o: Variant) -> bool: return o is String):
			for i: int in owners.size():
				main.game.provinces[i].owner = owners[i]
		elif not _resync:
			_resync = true
			main.net.send_act("resync", [])
	main.game.load_state(s)
	main.game.popups = keep + _typed(s, "popups", [])
	main.turns.ai_running = _typed(s, "ai_running", false)
	main.house_control = _typed(s, "ctrl", main.house_control)
	main.paused = _typed(s, "paused", false)
	main.waiting = _typed(s, "waiting", {})
	main.lead_peer = _typed(s, "lead", main.lead_peer)
	main.seat_names = _typed(s, "names", main.seat_names)
	main.mj_name = _typed(s, "mj_name", main.mj_name)
	if main.map:
		main.map.flash = _typed(s, "flash", {})
	if main.game.over:
		main.reconnect.forget()
	if not main.my_turn() and main.mode != "mj_place":
		main.mode = ""
	main.refresh()


## d[k] when it has the type of def, else def: what the host sends never breaks a typed field.
static func _typed(d: Dictionary, k: String, def: Variant) -> Variant:
	var v: Variant = d.get(k, def)
	return v if typeof(v) == typeof(def) else def


## Host: a player (or the game master) left mid-game. Their house goes to
## the computer; if it was the game master, the host becomes the lead and keeps their "MJ" houses.
func on_peer_lost(peer: int, e: Dictionary) -> void:
	if main.game == null:
		return
	var who: String = e.get("name", "") if e.get("name", "") != "" else ("Le maître du jeu" if e.get("mj", false) else "Un joueur")
	var t := "%s : connexion perdue." % who
	if peer == main.lead_peer:
		main.lead_peer = 1
		main.paused = false
		main.last_cur = ""
		if main.house_control.values().has("mj"):
			t += " L'hôte prend ses maisons."
	var pid: String = e.get("house", "")
	if pid != "" and main.house_control.get(pid, "") == "player":
		main.away[pid] = true
		main.waiting[pid] = who
		t += " La partie est suspendue : %s peut attendre son retour ou confier la maison %s." % ["le maître du jeu" if main.net.mj_peer() != 0 else "l'hôte", main.game.fname(pid)]
	main.game.log_msg(t, "", -1, "mj")
	main.game.popup("Joueur déconnecté", t, "info")
	if not main.turns.ai_running and not main.online.halted():
		await main.turns.run_ai()
	main.refresh()


## Host: a player comes back with their key. They get their house back (even if given in the meantime
## to the computer, to the lead or left idle), the game resumes if it was waiting for them,
## and the game master becomes the lead again.
func on_peer_back(peer: int, e: Dictionary) -> void:
	if main.game == null:
		return
	var who: String = e.get("name", "") if e.get("name", "") != "" else ("Le maître du jeu" if e.get("mj", false) else "Un joueur")
	var t := "%s revient dans la partie." % who
	var pid: String = e.get("house", "")
	if pid != "" and main.away.has(pid):
		main.away.erase(pid)
		main.waiting.erase(pid)
		main.house_control[pid] = "player"
		main.game.humans[pid] = true
		t += " Il reprend la maison %s." % main.game.fname(pid)
	if e.get("mj", false):
		main.lead_peer = peer
		main.last_cur = ""
	main.game.log_msg(t, pid, -1, "mj")
	main.game.popup("Retour", t, "info")
	var st: Dictionary = main.game.to_state()
	st["quests"] = quests_for(st.quests, e)
	main.net.send_rejoin(peer, {"state": st, "ctrl": main.house_control,
		"id": main.game_id, "lead": main.lead_peer, "you": e}.merged(Look.to_state()))
	force_push = true
	main.refresh()
	if not main.turns.ai_running and not main.online.halted():
		await main.turns.run_ai()
		main.refresh()
