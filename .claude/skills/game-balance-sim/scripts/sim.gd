extends SceneTree

const BASE := ["equilibre", "conquerant", "diplomate", "prudent"]

func _init() -> void:
	var o := {"design": "random", "n": "100", "start": "1", "tune": "{}", "out": "res://out.jsonl"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			o[kv[0]] = kv[1]
	var tune = JSON.parse_string(o.tune)
	for k in tune:
		Game.T[k] = tune[k]
	var f := FileAccess.open(o.out, FileAccess.WRITE)
	var n := int(o.n)
	var st := int(o.start)
	for i in n:
		var sd := (st + i) * 7919
		var g := Game.new()
		g.setup({}, sd)
		var pick := RandomNumberGenerator.new()
		pick.seed = sd + 1
		var styles := {}
		var d: String = o.design
		for pid in g.order:
			styles[pid] = BASE[pick.randi_range(0, 3)]
		if d.begins_with("same:"):
			for pid in g.order:
				styles[pid] = d.split(":")[1]
		elif d.begins_with("spec:"):   # spec:<profile>:<field profile or random>; specialist seat rotates
			var parts := d.split(":")
			var hero_pid: String = GameData.PLAYERS[i % 5]
			for pid in g.order:
				styles[pid] = (parts[2] if parts[2] != "random" else styles[pid])
			styles[hero_pid] = parts[1]
		AI.assign(g, styles)
		var guard := 0
		while not g.over and guard < 200:
			guard += 1
			AI.play_turn(g, g.cur_pid())
			g.end_turn()
		var rec := {"seed": sd, "turn": g.turn, "winner": g.winner, "why": g.win_reason.split(" : ")[0].split(".")[0], "order": g.order, "houses": {}, "fallen": g.fallen, "capown": g.provinces.filter(func(x): return x.capital).map(func(x): return [x.name, x.owner])}
		for pid in g.order:
			var P: Dictionary = g.players[pid]
			var inf := 0
			for x in P.inf:
				inf += int(P.inf[x])
			rec.houses[pid] = {"ai": P.ai, "pr": P.pr, "src": P.get("pr_src", {}), "cap": g.capitals_for_victory(pid), "own_cap": g.owned_capitals(pid).size(), "prov": g.owned_provinces(pid).size(), "allies": g.allies_of(pid), "integ": P.get("integ", 0), "inf": inf, "r": P.r, "units": g.own_units(pid).size(), "pos": g.order.find(pid), "tally": g.tally.get(pid, {}), "home": g.provinces[g.capital_of(pid)].owner == pid}
		f.store_line(JSON.stringify(rec))
	f.close()
	quit()
