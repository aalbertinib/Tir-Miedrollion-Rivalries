class_name TurnFeedback
extends RefCounted
## Visual and sound feedback of what changed in the game: marching figures, bursts,
## floating resource numbers, the camera following other houses, turn voices, the ribbons
## that say whose turn it is, and the breathing seal.

## Voice (assets/sounds) at the start of a house's turn: one at random, or none; never
## the same twice in a row, at most one every VOICE_GAP house turns (all houses
## together). Draw derived from the game id and the turn rank:
## online, every screen hears the same voice at the same moment, with no network message.
const VOICE_FILES := [
	"res://assets/sounds/voix_1.wav", "res://assets/sounds/voix_2.wav", "res://assets/sounds/voix_3.wav",
	"res://assets/sounds/abattez_citadelle.wav",
]
const VOICE_GAP := 2
const FOLLOW_ZOOM := 2.4   # the camera follows another house's action (follow) at least this close

## The main screen.
var main: Main

var seen := {}           # last state seen by update: positions, owners, resources
var followed := false    # follow moved the camera since the caller last cleared it
var cue_top: Variant = null       # most recent journal entry already handled by log_cues
var voices: Array = []   # VOICE_FILES, loaded on first use
var voice_n := -1        # last house turn already handled
var glow: Tween          # the seal breathing (turn_glow)
var _short: Ribbon       # announces something, then leaves
var _playing: Ribbon     # « X joue », as long as X plays
var _float_at := 0       # ms of the last floating number
var _floats := 0         # numbers floating one under the other


func _init(m: Main) -> void:
	main = m


## Compares the game with what was shown at the last refresh: marching figures,
## bursts for conquests and losses, floating resource numbers.
## Works for everything that changes the game (its orders, the computer, the online host).
func update() -> void:
	var P: Dictionary = main.game.players[main.acting_house]
	var now := {"u": {}, "h": {}, "own": [], "r": P.r, "pr": P.pr, "me": main.acting_house, "cur": "" if main.game.over else main.game.cur_pid()}
	for u: Dictionary in main.game.units:
		now.u[u.id] = [u.prov, u.fac, u.type]
	for h: Dictionary in main.game.heroes:
		now.h[h.id] = h.prov
	for p: Dictionary in main.game.provinces:
		now.own.append(p.owner)
	var old := seen
	seen = now
	if old.is_empty() or old.me != main.acting_house or main.turns.ai_fast or main.map == null or old.own.size() != now.own.size():
		return
	var others: bool = old.get("cur", "") != main.acting_house
	var quiet: bool = others and main.settings.ai_pause <= 0.0
	main.map.travel_k = pace_k() if others else 1.0
	main.map.anim = main.settings.anim and not quiet
	var moves := 0
	var spots := {}   # provinces where something happened
	for id: Variant in now.u:
		if not old.u.has(id):
			spots[now.u[id][0]] = true
		elif old.u[id][0] != now.u[id][0]:
			spots[old.u[id][0]] = true
			spots[now.u[id][0]] = true
			if moves < 16:
				main.map.travel(old.u[id][0], now.u[id][0], Look.unit_tex(now.u[id][1], now.u[id][2]), Look.col(now.u[id][1]), false, main.game.ctrl(now.u[id][1]))
				moves += 1
	for id: Variant in now.h:
		if old.h.has(id) and old.h[id] != now.h[id]:
			var h: Dictionary = main.game.hero(id)
			main.map.travel(old.h[id], now.h[id], Look.hero_tex(h), Look.col(h.fac), true)
			spots[old.h[id]] = true
			spots[now.h[id]] = true
			moves += 1
	main.map.chosen = {}
	if moves > 0 and not quiet:
		main.sfx.play("march")
	var lost: Array = old.u.keys().filter(func(id: Variant) -> bool: return not now.u.has(id))
	for id: Variant in lost:
		spots[old.u[id][0]] = true
	for id: Variant in lost.slice(0, 8):
		main.map.burst(old.u[id][0], UITheme.DANGER)
	var taken := false
	for i: int in now.own.size():
		if old.own[i] != now.own[i]:
			main.map.burst(i, Look.col(now.own[i]) if now.own[i] != "" else UITheme.GOLD, true)
			spots[i] = true
			taken = true
	main.map.anim = main.settings.anim
	if others and not quiet:
		follow(spots)
	if taken and not quiet:
		main.sfx.play("conquest")
	stat_delta("r", now.r - old.r, "")
	stat_delta("pr", now.pr - old.pr, " Prestige")


## Another house acted (computer, other player): the camera glides to where it happened.
func follow(spots: Dictionary) -> void:
	if spots.is_empty() or not main.settings.follow_others:
		return
	main.sync_view_offset()
	main.map.follow(spots.keys(), FOLLOW_ZOOM, pace_glide())
	followed = true


## Pace of the other houses (settings.ai_pause, « Lent » … « Instantané »): camera glide (s), march speed factor.
func pace_glide() -> float:
	return clampf(main.settings.ai_pause, 0.35, 1.0)


## March speed factor for the other houses' turns.
func pace_k() -> float:
	return clampf(main.settings.ai_pause / 0.7, 0.5, 1.5)


## New combats in the journal (the same on every screen: the host sends it to all): sound
## and burst on the map for everyone, not only the houses involved.
func log_cues() -> void:
	var top: Variant = main.game.logs[0] if not main.game.logs.is_empty() else null
	var old: Variant = cue_top
	cue_top = top
	if old == null or top == null or old == top or main.turns.ai_fast or main.map == null or (main.turns.ai_running and main.settings.ai_pause <= 0.0):
		return
	var fresh := []
	for l: Dictionary in main.game.logs:
		if l == old:
			break
		fresh.append(l)
		if fresh.size() > 40:
			return   # journal sent back in full (resume): nothing to replay
	var loud := false
	for l: Variant in fresh:
		if l.k in ["battle", "duel"] and l.p >= 0:
			main.map.burst(l.p, UITheme.DANGER, l.k == "battle")
			loud = true
	if loud:
		main.sfx.play("battle")


## A resource changed: the coin or the banner pulses and the difference floats beside it.
func stat_delta(key: String, d: int, suffix: String) -> void:
	var c: Control = main.hud.purse.coin if key == "r" else main.hud.prestige_mark()
	if d == 0 or c == null or c.size.x < 2.0 or not c.is_visible_in_tree():
		return
	var col := UITheme.SUCCESS if d > 0 else UITheme.DANGER
	var r := c.get_global_rect()
	var at := Vector2(r.get_center().x, r.end.y + 14.0)
	if key == "r" and not main.hud.phone:   # beside the last news, not on it
		at = Vector2(main.hud.herald.get_global_rect().end.x + 44.0, r.end.y + 10.0)
	var now := Time.get_ticks_msec()
	_floats = _floats + 1 if now - _float_at < 900 else 0   # income and upkeep together: one under the other
	_float_at = now
	at.y += 28.0 * _floats
	main.fx.pulse(c, 1.12)
	var res := "R" if key == "r" else tr("Prestige")
	main.fx.float_text(at, "%+d%s" % [d, suffix], col, UITheme.FS_H3, Icons.tex(Icons.RES[res][0], 20, Icons.res_col(res)), 26.0)
	if key == "r":
		main.sfx.play("coin", 1.0 if d < 0 else 1.12)


## Voice drawn for house turn n (-1: none), replaying the draw from turn 0 so every screen agrees.
func voice_at(n: int) -> int:
	var last := -1
	var last_n := -VOICE_GAP
	var v := -1
	for i in n + 1:
		v = -1
		if i - last_n >= VOICE_GAP:
			var r := RandomNumberGenerator.new()
			r.seed = hash("%s/%d" % [main.game_id, i])
			var opts := [-1]
			for k in VOICE_FILES.size():
				if k != last:
					opts.append(k)
			v = opts[r.randi_range(0, opts.size() - 1)]
			if v >= 0:
				last = v
				last_n = i
	return v


## Plays the voice of the current house turn, once.
func maybe_voice() -> void:
	if main.game == null or main.game.over or not main.settings.voices:
		return
	var n: int = (main.game.turn - 1) * main.game.order.size() + main.game.cur
	if n <= voice_n:
		return
	voice_n = n
	var v := voice_at(n)
	if v < 0:
		return
	if voices.is_empty():
		for f: Variant in VOICE_FILES:
			voices.append(load(f))
	main.sfx.play_voice(voices[v])


# --- Ribbons and seal ------------------------------------------------------------------------

## My turn starts.
func turn_cue() -> void:
	if main.hud.phone and main.hud.sheet.recap:   # the summary says it
		main.sfx.play("turn")
		return
	ribbon(main.acting_house, tr("À vous de jouer"), tr("Tour %d sur %d") % [main.game.turn, GameData.MAX_TURN])


## A cloth in the colours of house f crosses the top of the screen, then leaves.
func ribbon(f: String, words: String, under := "", sound := "turn") -> void:
	if is_instance_valid(_short):
		_short.queue_free()
	_short = Ribbon.make(f, words, under)
	_short.brief = true
	_hang(_short)
	main.sfx.play(sound)
	var r := _short
	if not main.settings.anim:
		main.get_tree().create_timer(1.6).timeout.connect(r.queue_free)
		return
	var y := r.position.y
	r.modulate.a = 0.0
	r.position.y = y - 24.0
	var tw := r.create_tween()
	tw.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 1.0, 0.25)
	tw.tween_property(r, "position:y", y, 0.35)
	tw.chain().tween_interval(1.3)
	tw.chain().tween_property(r, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(r.queue_free)


func _hang(r: Ribbon) -> void:
	main.overlay_root.add_child(r)
	main.overlay_root.move_child(r, 0)   # under the screens and the sheets
	r.size = r.get_combined_minimum_size()
	r.position = Vector2(roundf((main.get_viewport_rect().size.x - r.size.x) / 2.0), 10.0 if r.slim else 64.0 if main.hud.phone else 96.0)


## « X joue » stays while another house plays, gone when it is mine again.
func fill_ribbon() -> void:
	var g := main.game
	var on := not g.over and not main.online.halted() and (main.turns.ai_running or not main.my_turn())
	var f := g.cur_pid() if on else ""
	if is_instance_valid(_playing):
		if _playing.house == f:
			return
		_playing.queue_free()
		_playing = null
	if not on:
		return
	var ai: bool = main.house_control.get(f, "ai") == "ai"
	_playing = Ribbon.make(f, tr("%s joue") % g.fname(f), (tr("%s : accélérer") % tr("Échap")) if ai else main.seat_name(f))
	if main.hud.phone:
		_playing.slim = true
		_playing.sub = "%d sur %d" % [g.order.find(f) + 1, g.order.size()]
	_hang(_playing)


## No ribbon over an open screen.
func step_aside(on: bool) -> void:
	if is_instance_valid(_short):
		_short.visible = not on
	if is_instance_valid(_playing):
		_playing.visible = not on


## The screen changes: no ribbon or floating number stays.
func reset() -> void:
	main.get_tree().call_group("float_text", "queue_free")
	if is_instance_valid(_short):   # not in a loop: a freed ribbon does not go into a list
		_short.queue_free()
	if is_instance_valid(_playing):
		_playing.queue_free()
	_short = null
	_playing = null


## The seal warms up when nothing is left to play.
func turn_glow(on: bool) -> void:
	var seal := main.hud.corner.seal
	if on and main.settings.anim:
		if glow and glow.is_valid():
			return
		glow = seal.create_tween().set_loops()
		glow.tween_property(seal, "glow", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		glow.tween_property(seal, "glow", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	else:
		if glow and glow.is_valid():
			glow.kill()
		glow = null
		seal.glow = 0.0
