class_name DiceTable
extends Control
## Start-of-game dice: the houses' banners hang from the rail, their two dice under them. The
## first die decides the turn order, the smaller second one breaks its ties; houses still
## tied roll again among themselves. Display only: each die is drawn by game.gd
## (Game.order_roll) when it is thrown, and the table shows the faces as they arrive in
## Game.start_rolls (read through the source given to open()).
## The dice of this screen's player wait for their click, the wax seal or Enter, with no time
## limit: « roll_requested » asks for them. The others roll when their faces arrive.
## Alone: Escape or « Passer » draws all the remaining dice (« skip_requested »); online, no
## « Passer ». Permanent; « closed » is emitted when the player opens the game.
signal closed(completed: bool)
signal roll_requested(pid: String)   # this screen's player rolls their die
signal skip_requested                # alone: « Passer », all remaining dice drawn at once
signal rule_requested                # « Règle »

const ESC_NOTE := "En ligne, la table ne se passe pas : elle se ferme quand toutes les maisons ont lancé."
const RANKS := ["Premier", "Deuxième", "Troisième", "Quatrième", "Cinquième"]

var fx: Fx
var sfx: Sfx
var busy: Callable             # -> bool: a sheet lies over the table, it takes the keys
var _houses: Array = []        # left to right
var _src: Callable             # -> {rounds: Game.start_rolls, wait: Game.dice_wait, order: Game.order}
var _mine := ""                # house of this screen's player ("": none)
var _manual := false           # their dice wait for their click
var _fname: Callable           # displayed name of a house
var _dice := {}                # house -> Die
var _banners := {}             # house -> HouseBanner
var _words := {}               # house -> Label under its dice (rank, « À vous de lancer »…)
var _home := {}                # house -> resting position of the dice
var _left := 0                 # dice of the current roll not yet landed
var _waiting := false          # the player's dice wait for their click
var _done := false             # result displayed
var _run_id := 0               # current roll; « Passer » and close invalidate it
var _rng := RandomNumberGenerator.new()   # animation only: tumbling faces, rotations
var _online := false
var _esc_note := false         # online: Escape was pressed before the end, its answer stays
var _round := -1               # current roll (index in start_rolls)
var _thrown := {}              # house -> true: dice of the current roll already thrown
var _base := ""                # first line of the text at the foot
var _rail: Panel
var _foot: VBoxContainer
var _status: Label
var _seal: WaxSeal
var _pass: CommandTile


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_rng.randomize()
	_rail = Panel.new()
	_rail.add_theme_stylebox_override("panel", UITheme.box(UITheme.RAISED, 7, Vector4.ZERO, UITheme.OUTLINE, 1))
	add_child(_rail)
	_foot = GameScreen.column(self, UITheme.SP_2)
	GameScreen.line(_foot, "Qui commence ?", "TitleLabel")
	_status = GameScreen.text(_foot, "", "MutedLabel")
	_status.custom_minimum_size = Vector2(470, 78)
	var tiles := GameScreen.row(_foot, UITheme.SP_4)
	_pass = CommandTile.make("next", "Passer", skip, "Montre tout de suite le résultat.\nRaccourci : Échap")
	tiles.add_child(_pass)
	tiles.add_child(CommandTile.make("rules", "Règle", rule_requested.emit, "Comment les dés donnent l'ordre du tour."))
	_seal = WaxSeal.make("Lancer les dés", _press)
	add_child(_seal)
	resized.connect(_layout)


func _draw() -> void:   # hides the map behind the table
	draw_rect(Rect2(Vector2.ZERO, size), UITheme.BG)


func _press() -> void:
	if _done:
		close(true)
	else:
		_throw_mine()


func is_open() -> bool:
	return visible


## houses: left to right; src: the source of the rolls (see _src), re-read every frame;
## mine: this screen's house; manual: its dice wait for the click; who(house) -> [name, …]
## of its player.
func open(houses: Array, src: Callable, mine: String, manual: bool, fname: Callable, online := false, who := Callable()) -> void:
	for n: Control in _dice.values() + _banners.values() + _words.values():
		n.queue_free()
	_dice = {}
	_banners = {}
	_words = {}
	_houses = houses
	_src = src
	_mine = mine if mine in houses else ""
	_online = online
	_manual = manual and _mine != ""
	_round = -1
	_thrown = {}
	_base = ""
	_esc_note = false
	_fname = fname
	_done = false
	_waiting = false
	for pid: String in houses:
		var b := HouseBanner.make(pid)
		b.name_under = fname.call(pid)
		b.name_px = UITheme.FS_H1
		b.mine = pid == _mine
		b.notes = ["Vous" if pid == _mine else (str(who.call(pid)[0]) if who.is_valid() else "")]
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		b.say(b.name_under, "Jouée par : %s." % b.notes[0])
		add_child(b)
		_banners[pid] = b
		var d := Die.new()
		d.rim = Look.col(pid)
		d.clicked.connect(_throw_mine)
		add_child(d)
		_dice[pid] = d
		var l := Widgets.nowrap(Widgets.label("", "StrongLabel"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		_words[pid] = l
	_seal.house = _mine
	_pass.visible = not _online
	_set_seal()
	visible = true
	_layout()
	if fx:
		fx.fade_in(self)
	_run()


## The wax seal follows the moment: throw, wait, open the game.
func _set_seal() -> void:
	if _done:
		_seal.words("Commencer")
		_seal.say("Commencer", "Ouvre la partie.\nRaccourci : Entrée")
		_seal.refuse("")
	else:
		_seal.words("Lancer les dés")
		_seal.say("Lancer les dés", "Lance vos deux dés.\nRaccourci : Entrée")
		_seal.refuse("" if _waiting else "Les dés roulent.")


## Escape or « Passer » (alone): the remaining dice drawn at once, each die on its
## last face, then the result.
func skip() -> void:
	if not visible or _done or _online:
		return
	_run_id += 1
	skip_requested.emit()
	for pid: Variant in _dice:
		var d: Die = _dice[pid]
		if d.has_meta("tw") and d.get_meta("tw") is Tween and d.get_meta("tw").is_valid():
			d.get_meta("tw").kill()
		d.set_value(_last_face(pid))
		d.rotation = 0.0
		d.scale = Vector2.ONE
		d.position = _home[pid]
		d.hot = false
	_left = 0
	_show_result()


## completed false: game left during the draw (main.gd does not chain on).
func close(completed: bool) -> void:
	if not visible:
		return
	_run_id += 1
	visible = false
	closed.emit(completed)


func _input(ev: InputEvent) -> void:
	if not visible or (busy.is_valid() and busy.call()):
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and _done:
		get_viewport().set_input_as_handled()
		close(true)
		return
	var k := ev as InputEventKey
	if k == null:
		return
	get_viewport().set_input_as_handled()   # no game shortcut under the table
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _done:
				close(true)
			elif _waiting:
				_throw_mine()
		KEY_ESCAPE:
			if _done:
				close(true)
			elif not _online:
				skip()
			elif not _esc_note:
				_esc_note = true
				_status.text += "\n" + ESC_NOTE
				_layout()


func _layout() -> void:
	if not is_inside_tree():
		return
	var n := maxi(_houses.size(), 1)
	var gap := 32.0
	var w := minf(240.0, (size.x - 160.0) / n - gap)
	var long := size.y * 0.34
	var x0 := (size.x - (w + gap) * n + gap) / 2.0
	_rail.position = Vector2(56, 0)
	_rail.size = Vector2(size.x - 112.0, FrontPage.RAIL_H)
	for i in _houses.size():
		var pid: String = _houses[i]
		var b: HouseBanner = _banners[pid]
		b.breadth = w
		b.length = long * (1.12 if pid == _mine else 1.0)
		b.crest_px = minf(w * 0.5, long * 0.36)
		b.top_pad = long * 0.08
		b.position = Vector2(x0 + i * (w + gap), FrontPage.RAIL_H)
		b.size = Vector2(w, b.length)
		b.queue_redraw()
		var c := b.position.x + w / 2.0
		var d: Die = _dice[pid]
		_home[pid] = Vector2(c - d.size.x / 2.0, long * 1.12 + 34.0)
		if not (d.has_meta("tw") and d.get_meta("tw") is Tween and d.get_meta("tw").is_running()):
			d.position = _home[pid]
		var l: Label = _words[pid]
		l.size = Vector2(w + gap, 30)
		l.position = Vector2(c - l.size.x / 2.0, _home[pid].y + d.size.y + 14.0)
	_seal.sized(112.0 if GameScreen.is_compact(size) else 140.0)
	_seal.size = _seal.get_combined_minimum_size()
	_seal.position = Vector2((size.x - _seal.size.x) / 2.0, size.y - _seal.size.y - 26.0).round()
	_foot.reset_size()
	_foot.position = Vector2(56, size.y - _foot.size.y - 26.0).round()
	queue_redraw()


## Word under the dice of a house.
func _tell(pid: String, t: String, gold := false) -> void:
	var l: Label = _words[pid]
	l.text = t
	l.add_theme_color_override("font_color", UITheme.GOLD if gold else UITheme.MUTED)


func _pause(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _anim() -> bool:
	return fx == null or fx.anim


## The rolls, one after the other: everyone, then each group of tied houses. Each
## die is thrown when its face arrives in the source (drawn by game.gd when it is rolled).
func _run() -> void:
	_run_id += 1
	var id := _run_id
	var r := 0
	var S: Dictionary = _src.call()
	while true:
		S = _src.call()
		var rounds: Array = S.rounds
		if rounds.size() <= r:
			if not S.wait:
				break   # order settled: no more rerolls
			await get_tree().process_frame   # online: the reroll arrives with the host's state
			if id != _run_id or not is_inside_tree():
				return
			continue
		var group: Array = rounds[r].group
		if r > 0:
			for pid: Variant in _dice:
				_dice[pid].mark = group.has(pid)
				if group.has(pid):
					_tell(pid, "Égalité : relance")
			_base = "Égalité : %s ont fait %s. Ils relancent." % [_list(group), " puis ".join(_dice[group[0]].faces.map(func(f: Variant) -> String: return str(f)))]
			_status.text = _base
			if sfx:
				sfx.play("notify")
			await _pause(1.6 if _anim() else 0.6)
			if id != _run_id:
				return
		else:
			_base = "Deux dés chacun. Le plus haut joue en premier, les égalités relancent."
		for pid: Variant in _dice:
			var d: Die = _dice[pid]
			d.mark = false
			d.dim = not group.has(pid)
			if group.has(pid):
				d.faces = [0, 0]
				_tell(pid, "À vous de lancer" if pid == _mine and _manual else "", true)
			d.queue_redraw()
		_left = group.size()
		_round = r
		_thrown = {}
		_waiting = _manual and group.has(_mine)
		if _waiting:
			_dice[_mine].hot = true
		_set_seal()
		_show_pending(group, {})
		while id == _run_id and is_inside_tree():
			S = _src.call()
			if S.rounds.size() > r:
				var rolls: Dictionary = S.rounds[r].rolls
				var dice: Dictionary = S.rounds[r].get("dice", {})
				var k := 0
				for pid: Variant in _houses:
					if group.has(pid) and rolls.has(pid) and not _thrown.has(pid):
						if pid == _mine and _waiting:   # drawn without their click (the house changed hands)
							_waiting = false
							_dice[_mine].hot = false
							_set_seal()
						_throw_die(pid, dice.get(pid, rolls[pid]), 0.28 * k)
						k += 1
				_show_pending(group, rolls)
			if _left <= 0 and _thrown.size() >= group.size():
				break
			await get_tree().process_frame
		if id != _run_id:
			return
		await _pause(0.7 if _anim() else 0.2)
		if id != _run_id:
			return
		r += 1
	_show_result()


## Click on one's die (or Enter): main.gd has it drawn; it rolls when its face arrives.
func _throw_mine() -> void:
	if not _waiting:
		return
	_waiting = false
	_dice[_mine].hot = false
	_set_seal()
	roll_requested.emit(_mine)


## Under the table: whose turn it is to roll (your die, then the dice others must roll).
func _show_pending(group: Array, rolls: Dictionary) -> void:
	if _done:
		return
	var lines := [_base]
	if _waiting:
		lines.append("À vous de lancer.")
	var others: Array = group.filter(func(p: Variant) -> bool: return not rolls.has(p) and not (p == _mine and _waiting))
	for pid: Variant in _dice:
		var d: Die = _dice[pid]
		var m: bool = others.has(pid) and pid != _mine
		if d.mark != m and _round >= 0:
			d.mark = m
			d.queue_redraw()
	others = others.filter(func(p: Variant) -> bool: return p != _mine)
	if not others.is_empty():
		lines.append("En attente des dés de %s…" % _list(others))
	if _esc_note:
		lines.append(ESC_NOTE)
	var t := "\n".join(lines)
	if t != _status.text:
		_status.text = t
		_layout()


func _throw_die(pid: String, value: Variant, delay: float) -> void:
	_thrown[pid] = true
	_dice[pid].mark = false
	var d: Die = _dice[pid]
	var home: Vector2 = _home[pid]
	var dur := 0.95 if _anim() else 0.25
	var spin := _rng.randf_range(1.5, 2.5) * TAU * (1.0 if _rng.randf() < 0.5 else -1.0)
	var tilt := deg_to_rad(_rng.randf_range(-14.0, 14.0))
	var back := Vector2(_rng.randf_range(-40.0, 40.0), 90.0)   # rolls up from the hand
	var last := [-1.0]
	var tw := d.create_tween()
	d.set_meta("tw", tw)
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if sfx:
			sfx.play("dice", _rng.randf_range(0.9, 1.1)))
	tw.tween_method(func(t: float) -> void:
		var e := 1.0 - pow(1.0 - t, 2.2)
		d.rotation = spin * (1.0 - e) + tilt * e
		d.position = home + back * (1.0 - e) + Vector2(0, -42.0 * sin(PI * minf(1.0, t * 1.5)) * (1.0 - t))
		d.scale = Vector2.ONE * (1.0 + 0.25 * sin(PI * t))
		if t - last[0] > 0.05 + 0.14 * t and t < 0.9:
			last[0] = t
			d.faces = d.faces.map(func(_f: Variant) -> int: return _rng.randi_range(1, 6))
			d.queue_redraw(), 0.0, 1.0, dur)
	tw.tween_callback(func() -> void: _land(pid, value))


func _land(pid: String, value: Variant) -> void:
	var d: Die = _dice[pid]
	d.set_value(value)
	d.position = _home[pid]
	d.queue_redraw()
	_tell(pid, "")
	if sfx:
		sfx.play("dice_land", _rng.randf_range(0.95, 1.05))
	if _anim():
		var tw := d.create_tween()
		d.set_meta("tw", tw)
		d.scale = Vector2.ONE * 1.22
		tw.tween_property(d, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		d.scale = Vector2.ONE
	_left = maxi(0, _left - 1)


func _show_result() -> void:
	_done = true
	_waiting = false
	_pass.visible = false
	_set_seal()
	for pid: Variant in _dice:
		var d: Die = _dice[pid]
		d.hot = false
		d.mark = false
		d.dim = false
		if not d.thrown():
			d.set_value(_last_face(pid))
		d.queue_redraw()
	var order: Array = _src.call().order
	for i in order.size():
		if _words.has(order[i]):
			_tell(order[i], RANKS[i], i == 0)
	_status.text = "%s joue en premier." % _fname.call(order[0]) if not order.is_empty() else ""
	_layout()
	if sfx:
		sfx.play("confirm")


## Last dice drawn for this house (its last roll): [d6, d6], or the total alone (old save).
func _last_face(pid: String) -> Variant:
	var v: Variant = [0, 0]
	for R: Variant in _src.call().rounds:
		if R.rolls.has(pid):
			v = R.get("dice", {}).get(pid, R.rolls[pid])
	return v


func _list(group: Array) -> String:
	var names := group.map(func(p: Variant) -> Variant: return _fname.call(p))
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " et " + names[-1]
