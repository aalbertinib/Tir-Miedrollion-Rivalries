class_name AccountsPage
extends BookPage
## Accounts: one statistic of every house turn by turn (Game.hist), the tally of fights
## (Game.tally) and the share of the realm.

## [key of Game.STATS, name, explanation]
const STATS := [
	["pr", "Prestige", "À la fin du tour 20, la maison qui en a le plus monte sur le trône."],
	["r", "Richesses", "Total au début de chaque tour."],
	["inc", "Revenu", "Richesses gagnées par tour. Une province disputée ne rapporte rien."],
	["prov", "Provinces", "Provinces possédées."],
	["cap", "Capitales", "Vos capitales et celles de vos alliés. Sept donnent la victoire militaire."],
	["units", "Compagnies", "Les vôtres et celles de vos alliés."],
	["force", "Puissance", "Attaque et Défense de toutes vos compagnies, alliés compris."],
	["allies", "Alliances", "Maisons neutres et Curie alliées."],
	["inf", "Influence", "Total des paliers auprès des autres maisons."],
]
## [keys of Game.TALLY, icon, header, explanation]
const TALLY := [
	[["bw", "bd", "bl"], "attack", "Batailles", "Gagnées, nulles, perdues"],
	[["dw", "dl"], "duel", "Duels", "Gagnés, perdus"],
	[["conq"], "home", "Conquêtes", "Régions conquises, avec leur capitale"],
	[["rec"], "recruit", "Recrutées", "Compagnies recrutées"],
	[["kill"], "flame", "Détruites", "Compagnies adverses détruites en bataille"],
	[["lost"], "warn", "Perdues", "Vos compagnies détruites en bataille"],
]

var stat := "pr"
var hidden := {}     # house -> true: its curve is hidden


func _init(m: Main) -> void:
	super(m, "stats")


func fill() -> void:
	main.clear_children(left)
	main.clear_children(right)
	var g := main.game
	heading("Statistiques")
	if not phone():
		line(left, "Évolution", "SectionLabel")
	var pick := row(left, UITheme.SP_4)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(180 if phone() else 250, 46)
	for i in STATS.size():
		ob.add_item(STATS[i][1])
		if STATS[i][0] == stat:
			ob.select(i)
			ob.tooltip_text = "%s\n%s" % [STATS[i][1], STATS[i][2]]
	ob.item_selected.connect(func(i: int) -> void:
		stat = STATS[i][0]
		main.windows.refresh())
	pick.add_child(ob)
	text(pick, _rank_words(), "StrongLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ch := LineChart.new()
	ch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ch.over = g.over
	ch.title = STATS.filter(func(s: Array) -> bool: return s[0] == stat)[0][1]
	for f: String in g.order:
		if not hidden.has(f):
			ch.series.append({"v": _values(f), "col": UITheme.readable(Look.col(f), UITheme.VELLUM, 3.0), "me": f == main.acting_house, "name": g.fname(f)})
	if phone():
		ch.custom_minimum_size.y = 150.0
	left.add_child(ch)
	var legend := row(left, UITheme.SP_2)
	for f: String in g.order:
		var m := Mark.of_house(f, 40.0, "%s\nClic : %s sa courbe." % [g.fname(f), "montrer" if hidden.has(f) else "cacher"]).linked(func() -> void:
			if not hidden.erase(f):
				hidden[f] = true
			main.windows.refresh())
		m.modulate.a = 0.35 if hidden.has(f) else 1.0
		legend.add_child(m)
	if not phone():
		line(legend, "Cliquez sur un emblème pour cacher sa courbe.", "MutedLabel")
	var r := scroll(right, UITheme.SP_3) if phone() else right
	_fights(r)
	_land(r)


## Your rank on the curve shown, and how far from the first.
func _rank_words() -> String:
	var g := main.game
	var mine := g.stat_now(main.acting_house, stat)
	var best := mine
	var rank := 1
	for f: String in g.order:
		var n := g.stat_now(f, stat)
		best = maxi(best, n)
		rank += 1 if n > mine else 0
	return "Vous êtes en tête" if rank == 1 else "Vous êtes %dᵉ, à %d du premier" % [rank, best - mine]


## Readings at the start of each turn, then now.
func _values(f: String) -> Array:
	var v: Array = Dictionary(main.game.hist.get(stat, {})).get(f, []).duplicate()
	if not main.game.over:
		v.append(main.game.stat_now(f, stat))
	return v


func _fights(into: VBoxContainer) -> void:
	var g := main.game
	line(into, "Combats", "HeadingLabel")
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
		line(head, c[2], "SmallLabel")
	for f: String in g.order:
		var t: Dictionary = g.tally.get(f, {})
		var who := row(grid, UITheme.SP_2)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(Mark.of_house(f, 32.0))
		if not phone():   # the crest alone names the house
			line(who, g.fname(f), "StrongLabel", Widgets.color_if(f == main.acting_house, UITheme.INK_GOLD))
		for c: Array in TALLY:
			var l := line(grid, "/".join(c[0].map(func(k: String) -> String: return str(int(t.get(k, 0))))), "BodyLabel")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.tooltip_text = "%s de %s\n%s." % [c[2], g.fname(f), c[3]]
			l.mouse_filter = Control.MOUSE_FILTER_PASS


func _land(into: VBoxContainer) -> void:
	var g := main.game
	line(into, "Territoire", "HeadingLabel")
	var bar := ShareBar.new()
	var rest: int = g.provinces.size()
	for f: String in g.order:
		var n := g.owned_provinces(f).size()
		rest -= n
		bar.parts.append({"n": n, "col": Look.col(f), "ink": UITheme.ink_on(Look.col(f)), "name": g.fname(f)})
	bar.parts.append({"n": rest, "col": UITheme.VELLUM_HI, "ink": UITheme.INK, "name": "neutres"})
	bar.custom_minimum_size.y = 46.0
	bar.tooltip_text = "Provinces\n" + "\n".join(bar.parts.map(func(q: Dictionary) -> String: return "%s : %d" % [q.name, q.n]))
	into.add_child(bar)
	spring(into)


## Curves, one per house, its name at the end; yours thicker, dotted at each turn. The
## turn under the mouse is marked and its bubble gives every value.
class LineChart extends Control:
	const PAD := Vector2(40, 12)

	var series: Array[Dictionary] = []   # {v: values, col, me, name}
	var over := false
	var title := ""
	var _hover := -1

	func _init() -> void:
		custom_minimum_size.y = 220.0
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_exited.connect(func() -> void: _aim(-1))

	func _count() -> int:
		return series.reduce(func(n: int, s: Dictionary) -> int: return maxi(n, s.v.size()), 0)

	func _area() -> Rect2:
		return Rect2(PAD.x, PAD.y, size.x - PAD.x - 150.0, size.y - PAD.y - 30.0)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			var a := _area()
			var n := _count()
			_aim(clampi(roundi((ev.position.x - a.position.x) / maxf(a.size.x, 1.0) * (n - 1)), 0, n - 1) if n > 1 else -1)

	func _aim(i: int) -> void:
		if i == _hover:
			return
		_hover = i
		var lines: Array[String] = [title if i < 0 else "%s, %s" % [title, ("fin de la partie" if over else "maintenant") if i == _count() - 1 else "début du tour %d" % (i + 1)]]
		if i >= 0:
			var at := series.filter(func(s: Dictionary) -> bool: return i < s.v.size())
			at.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.v[i] > b.v[i])
			for s: Dictionary in at:
				lines.append("%s : %d" % [s.name, int(s.v[i])])
		tooltip_text = "\n".join(lines)
		queue_redraw()

	func _draw() -> void:
		var n := _count()
		if n < 1:
			return
		var a := _area()
		var top := 1
		var low := 0
		for s in series:
			for x: Variant in s.v:
				top = maxi(top, int(x))
				low = mini(low, int(x))
		var tick := _tick((top - low) / 4.0)
		low = floori(low / float(tick)) * tick
		top = maxi(low + tick, ceili(top / float(tick)) * tick)
		var px := func(i: int) -> float: return a.position.x + a.size.x * i / maxf(n - 1, 1.0)
		var py := func(v: float) -> float: return a.end.y - a.size.y * (v - low) / float(top - low)
		for val in range(low, top + 1, tick):
			var y: float = py.call(val)
			draw_line(Vector2(a.position.x, y), Vector2(a.end.x, y), UITheme.INK_LINE, 1.0)
			Paint.text(self, Vector2(0, y - 11.0), str(val), UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT, PAD.x - 10.0, HORIZONTAL_ALIGNMENT_RIGHT)
		for i in n:
			if i % maxi(1, ceili(n / 10.0)) == 0 or i == n - 1:
				Paint.text(self, Vector2(px.call(i) - 24.0, a.end.y + 6.0), str(i + 1) if i < n - 1 or n == 1 else ("fin" if over else str(i + 1)), UITheme.sans, UITheme.FS_SMALL, UITheme.INK_SOFT, 48.0, HORIZONTAL_ALIGNMENT_CENTER)
		if _hover >= 0:
			draw_line(Vector2(px.call(_hover), a.position.y), Vector2(px.call(_hover), a.end.y), UITheme.INK_SOFT, 1.5)
		var ends: Array = []   # [y, series]
		for s in series:
			var pts := PackedVector2Array()
			for i: int in s.v.size():
				pts.append(Vector2(px.call(i), py.call(float(s.v[i]))))
			if pts.size() >= 2:
				draw_polyline(pts, s.col, 5.0 if s.me else 3.0, true)
			for i in pts.size():
				if s.me or i == _hover or pts.size() == 1:
					draw_circle(pts[i], 5.0, s.col, true, -1.0, true)
			if not pts.is_empty():
				ends.append([pts[-1].y, s])
		_names(ends, a.end.x + 10.0)

	## House names at the end of their curve, pushed apart when they meet.
	func _names(ends: Array, x: float) -> void:
		ends.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var y := -INF
		var over_by := 0.0
		for e: Array in ends:
			e[0] = maxf(e[0], y + 22.0)
			y = e[0]
		over_by = maxf(0.0, y - (size.y - 14.0))
		for e: Array in ends:
			var s: Dictionary = e[1]
			Paint.text(self, Vector2(x, e[0] - 12.0 - over_by), "%s %d" % [s.name, int(s.v[-1])], UITheme.sans_bold, UITheme.FS_SMALL, UITheme.readable(s.col, UITheme.VELLUM))

	## Round step (1, 2 or 5 × 10^k) at least as large as raw.
	static func _tick(raw: float) -> int:
		var t := 1
		while t * 5 <= raw:
			t *= 10
		return t if t >= raw else (t * 2 if t * 2 >= raw else t * 5)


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
