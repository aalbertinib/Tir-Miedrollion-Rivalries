class_name AccountsPage
extends BookPage
## Statistics on one sheet. Courbes: the chosen statistics house by house, turn by turn;
## Toile: several statistics at once, 100 % being the first house; Tableau (phone): the
## houses at the turn; Combats: the tally of fights and the share of the realm. One cursor
## (StatView) moves every chart and the table; the house pointed at stays thick.

const VIEWS := [
	["curves", "chart", "Courbes", "Les statistiques choisies, maison par maison, tour par tour."],
	["radar", "target", "Toile", "Plusieurs statistiques d'un coup d'œil, au tour choisi."],
	["table", "table", "Tableau", "Toutes les maisons au tour choisi."],
	["fights", "attack", "Combats", "Batailles, duels, conquêtes et territoire."],
]
const MODES := [
	["val", "Valeurs", "Les chiffres eux-mêmes."],
	["gap", "Écart au premier", "Le retard sur la première maison : les courbes s'écartent."],
	["rank", "Rang", "La place de chaque maison, de 1ᵉʳ à dernière."],
]

var view := "curves"
var mode := "val"
var sel_c: Array = ["pr", "r", "force"]
var sel_r: Array = ["pr", "r", "inc", "prov", "units", "force"]
var v := StatView.new()
var playing := false
var _timer: Timer
var _crests := {}


## [keys of Game.TALLY, icon, header, explanation]
const TALLY := [
	[["bw", "bd", "bl"], "attack", "Batailles", "Gagnées, nulles, perdues"],
	[["dw", "dl"], "duel", "Duels", "Gagnés, perdus"],
	[["conq"], "home", "Conquêtes", "Régions conquises, avec leur capitale"],
	[["rec"], "recruit", "Recrutées", "Compagnies recrutées"],
	[["kill"], "flame", "Détruites", "Compagnies adverses détruites en bataille"],
	[["lost"], "warn", "Perdues", "Compagnies de cette maison détruites en bataille"],
]


func _init(m: Main) -> void:
	super(m, "stats")


func one_page() -> bool:
	return true


func build() -> void:
	super()
	_timer = Timer.new()
	_timer.wait_time = 0.45
	_timer.timeout.connect(_tick)
	root.add_child(_timer)


func closed() -> void:
	playing = false


func fill() -> void:
	main.clear_children(left)
	main.clear_children(right)
	_crests.clear()
	var g := main.game
	v.load_game(g, main.acting_house)
	if view == "table" and not phone():
		view = "curves"
	left.visible = true
	if phone():
		right.get_parent().visible = view != "curves"
		left.visible = view != "table" and view != "fights"
	heading(tr("Statistiques"))
	var host: VBoxContainer = left if left.visible else right
	var top := row(host, UITheme.SP_3)
	var specs: Array = VIEWS.filter(func(s: Array) -> bool: return phone() or s[0] != "table")
	tiles(top, specs, view, _pick_view).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if view == "radar" and phone():   # half a page: the crests go over the table
		_crest_row(row(right, UITheme.SP_3, BoxContainer.ALIGNMENT_END))
	elif view != "fights":
		_crest_row(top)
	match view:
		"curves":
			_curves(host)
		"radar":
			_radar(left)
			right.add_child(Side.new(v, sel_r.slice(0, 3) if phone() else sel_r, phone()))
		"table":
			_chips(host, sel_r, 3, 6)
			right.add_child(Side.new(v, sel_r, phone()))
		"fights":
			if phone():
				var r := scroll(right, UITheme.SP_3)
				_fights(r)
				_land(r)
			else:
				_fights(left)
				_land(right)
	if view != "fights":
		host.add_child(Transport.new(v, self))
	if view == "curves" and not phone():
		right.add_child(Side.new(v, _curve_stats()))


func _pick_view(k: String) -> void:
	view = k
	main.windows.refresh()


func _curve_stats() -> Array:
	return sel_c.slice(0, 2 if phone() else 3)


# --- Left part: charts ------------------------------------------------------------------------

func _curves(into: VBoxContainer) -> void:
	var f := _chips(into, sel_c, 1, 2 if phone() else 3)
	var gap := Control.new()
	gap.custom_minimum_size.x = UITheme.SP_4
	f.add_child(gap)
	for m: Array in MODES:
		var b := Widgets.btn(m[1], _pick_mode.bind(m[0]), "", "%s\n%s" % [m[1], m[2]], "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(m[0] == mode)
		f.add_child(b)
	for k: String in _curve_stats():
		var c := StatChart.new(v, k, mode)
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		into.add_child(c)


func _radar(into: VBoxContainer) -> void:
	_chips(into, sel_r, 3, 6)
	var r := StatRadar.new(v, sel_r)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	into.add_child(r)


func _pick_mode(m: String) -> void:
	mode = m
	main.windows.refresh()


## Statistics to show: chips; at least `least`, at most `most` (the oldest choice leaves).
## Phone: one line slid by the finger, to leave the height to the charts.
func _chips(into: VBoxContainer, sel: Array, least: int, most: int) -> Container:
	var f: Container
	if phone():
		var sc := ScrollContainer.new()
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		into.add_child(sc)
		f = row(sc, UITheme.SP_1)
	else:
		f = flow(into, UITheme.SP_1)
	for s: Array in StatView.STATS:
		var b := Widgets.btn(s[1], _toggle_stat.bind(sel, s[0], least, most), "", "%s\n%s" % [s[1], s[2]], "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(sel.has(s[0]))
		f.add_child(b)
	return f


func _toggle_stat(sel: Array, k: String, least: int, most: int) -> void:
	if sel.has(k):
		if sel.size() > least:
			sel.erase(k)
	else:
		sel.append(k)
		while sel.size() > most:
			sel.pop_front()
	main.windows.refresh()


func _crest_row(into: Container) -> void:
	var h := row(into, UITheme.SP_2)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for f: String in v.order:
		var m := Mark.of_house(f, 38.0, tr("%s\nClic : afficher ou cacher cette maison. Survol : la mettre en avant.") % v.nm(f)).linked(v.toggle_house.bind(f))
		m.mouse_entered.connect(v.set_focus.bind(f))
		m.mouse_exited.connect(v.set_focus.bind(""))
		h.add_child(m)
		_crests[f] = m
	var all := Widgets.btn(tr("Toutes"), v.show_all, "", tr("Toutes les maisons\nAffiche toutes les maisons."), "ChipButton")
	h.add_child(all)
	if not v.focus_changed.is_connected(_dim):
		v.focus_changed.connect(_dim)
	_dim()


func _dim() -> void:
	for f: String in _crests:
		if is_instance_valid(_crests[f]):
			(_crests[f] as Mark).modulate.a = 1.0 if v.on(f) else 0.3


func _toggle_play() -> void:
	playing = not playing
	if playing:
		if v.cur >= v.count() - 1:
			v.set_cursor(0)
		_timer.start()
	else:
		_timer.stop()


func _stop() -> void:
	playing = false
	_timer.stop()


func _tick() -> void:
	if not playing or v.cur >= v.count() - 1:
		_stop()
		main.windows.refresh()
		return
	v.set_cursor(v.cur + 1)


func _fights(into: VBoxContainer) -> void:
	var g := main.game
	line(into, tr("Combats"), "HeadingLabel")
	var grid := GridContainer.new()
	grid.columns = TALLY.size() + 1
	grid.add_theme_constant_override("h_separation", 8 if compact() else 18)
	grid.add_theme_constant_override("v_separation", UITheme.SP_2)
	into.add_child(grid)
	grid.add_child(Control.new())
	for c: Array in TALLY:
		var head := column(grid, 0)
		var ic := Mark.sign(c[1], 22.0, "%s\n%s." % [c[2], c[3]])
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		head.add_child(ic)
		line(head, c[2], "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for f: String in g.order:
		var t: Dictionary = g.tally.get(f, {})
		var who := row(grid, UITheme.SP_2)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not phone() else Control.SIZE_SHRINK_BEGIN
		who.add_child(Mark.of_house(f, 32.0))
		if not phone():   # the crest alone names the house
			line(who, g.fname(f), "StrongLabel", Widgets.color_if(f == main.acting_house, UITheme.INK_GOLD))
		for c: Array in TALLY:
			var l := line(grid, "/".join(c[0].map(func(k: String) -> String: return str(int(t.get(k, 0))))), "BodyLabel")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.tooltip_text = tr("%s de %s\n%s.") % [tr(c[2]), g.fname(f), tr(c[3])]
			l.mouse_filter = Control.MOUSE_FILTER_PASS


func _land(into: VBoxContainer) -> void:
	var g := main.game
	line(into, tr("Territoire"), "HeadingLabel")
	var bar := ShareBar.new()
	var rest: int = g.provinces.size()
	for f: String in g.order:
		var n := g.owned_provinces(f).size()
		rest -= n
		bar.parts.append({"fac": f, "n": n, "col": Look.col(f), "ink": UITheme.ink_on(Look.col(f)), "name": g.fname(f)})
	bar.parts.append({"fac": "", "n": rest, "col": UITheme.VELLUM_HI, "ink": UITheme.INK, "name": tr("neutres")})
	bar.custom_minimum_size.y = 46.0
	bar.tooltip_text = tr("Provinces") + "\n" + "\n".join(bar.parts.map(func(q: Dictionary) -> String: return "%s : %d" % [q.name, q.n]))
	into.add_child(bar)
	if not phone():   # a bar per house: the names always fit, the page is full
		var most := 1
		for q: Dictionary in bar.parts:
			most = maxi(most, int(q.n))
		for q: Dictionary in bar.parts:
			var r := row(into, UITheme.SP_2)
			r.add_child(Mark.of_house(q.fac, 30.0) if q.fac != "" else Mark.sign("flag_down", 28.0))
			var nm := line(r, q.name, "StrongLabel" if q.fac != "" else "BodyLabel", Widgets.color_if(q.fac == main.acting_house, UITheme.INK_GOLD))
			nm.custom_minimum_size.x = 120.0
			var fill := LandFill.new(float(q.n) / float(most), q.col)
			fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(fill)
			line(r, str(q.n), "StrongLabel").custom_minimum_size.x = 34.0
	else:
		var key := flow(into, UITheme.SP_4)   # the bar drops the names of narrow parts: crest and count below
		for q: Dictionary in bar.parts:
			var item := row(key, UITheme.SP_1)
			item.add_child(Mark.of_house(q.fac, 28.0) if q.fac != "" else Mark.sign("flag_down", 24.0))
			line(item, "%s %d" % [q.name, q.n] if q.fac == "" else str(q.n), "BodyLabel")
	spring(into)


## One house's bar in the territory list: `share` of the longest.
class LandFill extends Control:
	var share := 0.0
	var col := Color.WHITE

	func _init(sh: float, c: Color) -> void:
		share = sh
		col = c
		custom_minimum_size = Vector2(40, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 3, maxf(share * size.x, 3.0), size.y - 6.0), col)


## Share of each house in the provinces.
class ShareBar extends Control:
	var parts: Array[Dictionary] = []   # {n, col, ink, name}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var total: int = parts.reduce(func(t: int, q: Dictionary) -> int: return t + int(q.n), 0)
		var x := 0.0
		for q in parts:
			var w := size.x * float(q.n) / maxf(total, 1.0)
			draw_rect(Rect2(x, 0, w, size.y), q.col)
			var t := "%s %d" % [q.name, q.n]
			if Paint.width(t, UITheme.sans_bold, UITheme.FS_SMALL) > w - 10.0:
				t = str(q.n)
			if w > 18.0:
				Paint.text(self, Vector2(x, size.y / 2.0 - 11.0), t, UITheme.sans_bold, UITheme.FS_SMALL, q.ink, w, HORIZONTAL_ALIGNMENT_CENTER)
			x += w
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.INK, false, 2.0)


## The table of the turn with its title and the sentence that reads it.
class Side extends VBoxContainer:
	var v: StatView
	var keys: Array
	var _title: Label
	var _read: Label

	func _init(view: StatView, k: Array, phone := false) -> void:
		v = view
		keys = k
		add_theme_constant_override("separation", UITheme.SP_1 if phone else UITheme.SP_3)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		_title = GameScreen.line(self, "", "StrongLabel" if phone else "HeadingLabel")
		add_child(TurnTable.new(v, keys, phone))
		_read = GameScreen.text(self, "", "BodyLabel")
		_read.visible = not phone   # the row in front already says it, the turn is under the table
		_title.visible = not phone
		GameScreen.spring(self)
		v.cursor_moved.connect(update)
		v.focus_changed.connect(update)
		update()

	func update() -> void:
		_title.text = tr("À la fin") if v.cur == v.count() - 1 and v.over else (tr("Maintenant") if v.cur == v.count() - 1 else tr("Au %s") % v.short_when(v.cur))
		var f := v.shown()
		var parts: Array[String] = []
		for k: String in keys.slice(0, 3):
			var r := v.rank(k, f, v.cur)
			parts.append("%s %d (%s)" % [StatView.name_of(k), v.value(k, f, v.cur), tr("en tête") if r == 1 else tr("%s, à %d du premier") % [StatView.ord(r), v.lead(k, v.cur) - v.value(k, f, v.cur)]])
		_read.text = "%s : %s." % [v.nm(f), " ; ".join(parts)]


## Previous, play, next, slider and the turn shown.
class Transport extends HBoxContainer:
	var v: StatView
	var page: AccountsPage
	var _slider: HSlider
	var _when: Label

	func _init(view: StatView, p: AccountsPage) -> void:
		v = view
		page = p
		add_theme_constant_override("separation", UITheme.SP_2)
		var prev := CommandTile.make("prev", "", _step.bind(-1)).sized(44.0)
		prev.say(tr("Tour précédent"), tr("Raccourci : flèche gauche"))
		var nxt := CommandTile.make("next", "", _step.bind(1)).sized(44.0)
		nxt.say(tr("Tour suivant"), tr("Raccourci : flèche droite"))
		var play := CommandTile.make("play", "", p._toggle_play).sized(44.0).toggled_on(p.playing)
		play.say(tr("Rejouer la partie"), tr("Avance d'un tour toutes les demi-secondes. Clic : arrêter."))
		for t: CommandTile in [prev, play, nxt]:
			add_child(t)
		_slider = HSlider.new()
		_slider.min_value = 0
		_slider.max_value = maxi(1, v.count() - 1)
		_slider.step = 1
		_slider.set_value_no_signal(v.cur)
		_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_slider.custom_minimum_size.y = 34.0
		_slider.tooltip_text = tr("Tour affiché\nGlissez, ou faites glisser un graphique.")
		_slider.value_changed.connect(_slid)
		add_child(_slider)
		_when = GameScreen.line(self, "", "StrongLabel")
		_when.custom_minimum_size.x = 150.0
		_when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.cursor_moved.connect(update)
		update()

	func _step(by: int) -> void:
		page._stop()
		v.set_cursor(v.cur + by)

	func _slid(x: float) -> void:
		page._stop()
		v.set_cursor(roundi(x))

	func update() -> void:
		_slider.set_value_no_signal(v.cur)
		_when.text = v.short_when(v.cur)
