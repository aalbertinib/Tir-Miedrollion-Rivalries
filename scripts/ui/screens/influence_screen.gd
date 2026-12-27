class_name InfluenceScreen
extends GameScreen
## The favours of the realm: one row per neutral house, then the Curie. Your tier, those of
## the rivals, the next gain, and what can be done now, all on the same line.

## What each tier brings. The Curie has its own: it cannot be integrated.
const GAINS := {3: "une compagnie offerte", 5: "alliance, +3 Prestige", 10: "ses provinces"}
const CURIE_GAINS := {3: "droit de passage", 5: "ses Dhuirs à acheter", 10: "alliance, +3 Prestige"}
const TIP := "Palier 3 : une compagnie offerte. Palier 5 : alliance, 3 Prestige. Palier 10 : ses provinces sont à vous."
const CURIE_TIP := "Palier 3 : droit de passage. Paliers 5 à 9 : un Dhuir de la Curie par action, contre des Richesses. Palier 10 : alliance sacrée, 3 Prestige, vous commandez ses troupes et elle recrute à Demetras. Les autres maisons perdent alors ces avantages.\nLa Curie ne peut pas être intégrée : Demetras reste indépendante."
const CURIE_BRIEF := "Palier 3 : passage. 5 à 9 : ses Dhuirs. 10 : alliance, 3 Prestige, sans intégration."


## What the tiers bring with house f, for a bubble.
static func tip_of(f: String) -> String:
	return CURIE_TIP if f == "curie" else TIP


## Neutral houses, then the Curie, which stands apart.
func _houses() -> Array:
	var out: Array = main.game.alive.keys().filter(func(f: String) -> bool: return f != "curie")
	out.append("curie")
	return out


func fill() -> void:
	wipe()
	if phone():
		_fill_phone()
		return
	var v := page(56.0, 20.0, UITheme.SP_3)
	_head(v)
	var sheet := Vellum.make(0.0, 8.0 if compact() else 16.0)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.col.add_theme_constant_override("separation", 0)
	v.add_child(sheet)
	var houses := _houses()
	for i in houses.size():
		if i > 0 and houses[i] != "curie":
			rule(sheet.col)
		_row_of(sheet.col, houses[i])
	var f_row := row(v, UITheme.SP_4)
	f_row.add_child(back())
	f_row.add_child(CommandTile.make("letter", tr("Diplomatie"), main.windows.open.bind("embassy"), tr("Trêves, alliances et échanges avec les maisons rivales.")))
	f_row.add_child(rule_tile("Influence", "palier"))


## Title, whose counters are whose, your purse.
func _head(parent: Node) -> void:
	var g := main.game
	var h := row(parent, UITheme.SP_4)
	line(h, tr("Influence"), "ScreenLabel")
	spring(h)
	var yours := row(h, UITheme.SP_1)
	var cell := Panel.new()
	cell.add_theme_stylebox_override("panel", UITheme.box(UITheme.COIN, 4))
	cell.custom_minimum_size = Vector2(28, 20)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	yours.add_child(cell)
	line(yours, tr("Vous"), "StrongLabel")
	for pid: String in g.order:
		if pid != main.acting_house:
			var r := row(h, UITheme.SP_1)
			r.add_child(Mark.of_house(pid, 28.0))
			line(r, g.fname(pid), "MutedLabel")
	h.add_child(_purse(46.0))


func _purse(side: float) -> Mark:
	return Mark.coin(str(main.game.players[main.acting_house].r), side, tr("Vos Richesses\nGagner de l'Influence coûte %d Richesses.") % GameData.HERO_INFL_COST)


func _row_of(parent: Node, f: String) -> void:
	var g := main.game
	var small := compact()
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.box(UITheme.VELLUM_MARK if f == "curie" else Color(0, 0, 0, 0), 6, Vector4(4, 0, 10, 0)))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var r := row(box, UITheme.SP_4)
	_name_of(r, f, 200.0 if small else 240.0)
	if not g.alive[f]:
		return
	var n := line(r, str(g.players[main.acting_house].inf[f]), "ValueLabel")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.custom_minimum_size.x = 26.0
	var t := _track(f, 28.0 if small else 38.0)
	t.centred = true
	t.tooltip_text = tr("Les paliers\n%s\n%s") % [tip_of(f), _standing(f)]
	t.explain(_disc_tips(f))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_FILL
	r.add_child(t)
	line(_cell(r, 275.0 if small else 310.0), _goal(f), "MutedLabel" if small else "BodyLabel")
	_buttons(_cell(r, 250.0 if small else 400.0), f)


func _cell(parent: Node, w: float) -> HBoxContainer:
	var c := row(parent, UITheme.SP_2)
	c.custom_minimum_size.x = w
	return c


## Crest, name and state of house f; a click shows its capital.
func _name_of(parent: Node, f: String, w: float) -> void:
	var g := main.game
	var b := Widgets.btn("", show_place.bind(g.capital_of(f)), "", "%s\n%s" % [g.fname(f), tr("Montre sa capitale, %s, sur la carte.") % g.provinces[g.capital_of(f)].name], "RowButton")
	b.custom_minimum_size = Vector2(w, 50.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	var r := row(b, UITheme.SP_3)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 6.0
	r.add_child(Mark.of_house(f, 32.0 if compact() else 40.0))
	var c := column(r, 0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := line(c, g.fname(f), "NameLabel")
	if compact():
		name.add_theme_font_size_override("font_size", UITheme.FS_NOTE)
	line(c, _state(f), "SmallLabel")
	if not compact():
		var foot := Control.new()   # the name's font sits low: brings both lines back to the middle
		foot.custom_minimum_size.y = 7.0
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(foot)
	b.custom_minimum_size.y = maxf(50.0, r.get_combined_minimum_size().y + (6.0 if compact() else 2.0))
	if not g.alive[f]:
		r.modulate.a = 0.75


func _track(f: String, cell: float) -> FavourTrack:
	var g := main.game
	var t := FavourTrack.new()
	t.house = f
	t.me = main.acting_house
	t.cell = cell
	for pid: String in g.order:
		t.tiers[pid] = g.players[pid].inf[f]
	for o in _offers_of(f):
		if o.what == "influence" and o.why == "":
			t.next = mini(t.tiers[t.me] + o.steps, FavourTrack.TIERS)
	return t


# --- What is said of a house ------------------------------------------------------------------

func _state(f: String) -> String:
	var g := main.game
	var ally: String = g.allies.get(f, "")
	if not g.alive[f]:
		var by: String = g.fallen.get(f, "")
		return tr("Prise par %s") % g.fname(by) if by != "" else tr("Tombée")
	if ally != "":
		return tr("Votre alliée") if ally == main.acting_house else tr("Alliée de %s") % g.fname(ally)
	return tr("Ne s'intègre pas") if f == "curie" else tr("Libre")


## Another house is its ally: tiers bring nothing from 5 on (from 3 for the Curie).
func _taken(f: String, tier: int) -> bool:
	return main.game.allies.get(f, "") not in ["", main.acting_house] and tier >= (3 if f == "curie" else 5)


## The next gain, and how far it is.
func _goal(f: String) -> String:
	var n: int = main.game.players[main.acting_house].inf[f]
	var gains: Dictionary = CURIE_GAINS if f == "curie" else GAINS
	for t: int in gains:
		if n < t:
			return tr("Rien de plus tant qu'elle a un allié") if _taken(f, t) else "Dans %s : %s" % [Game.nb(t - n, "palier"), gains[t]]
	return tr("Rien de plus tant qu'elle a un allié") if _taken(f, 10) else tr("Palier maximal")


## Tier of every house that has one.
func _standing(f: String) -> String:
	var g := main.game
	var out: Array[String] = []
	for pid: String in g.order:
		var n: int = g.players[pid].inf[f]
		if n > 0:
			out.append("%s : palier %d." % [tr("Vous") if pid == main.acting_house else g.fname(pid), n])
	if out.is_empty():
		return tr("Aucune maison n'y a d'Influence.")
	if not _rivals(f).is_empty():
		out.append(tr("Les disques marquent les maisons rivales."))
	return " ".join(out)


## The same in fewer words, for the phone's sheet: your tier, then whose the discs are.
func _standing_brief(f: String) -> String:
	var g := main.game
	var list := _rivals(f).map(func(pid: String) -> String: return "%s %d" % [g.fname(pid), g.players[pid].inf[f]])
	if list.is_empty():
		return _standing(f)
	return tr("Vous : palier %d. Disques des maisons rivales : %s.") % [g.players[main.acting_house].inf[f], ", ".join(list)]


## Rivals with a tier at house f: their counter lies on its track.
func _rivals(f: String) -> Array:
	return main.game.order.filter(func(pid: String) -> bool: return pid != main.acting_house and main.game.players[pid].inf[f] > 0)


## What the counter of each rival says under the mouse.
func _disc_tips(f: String) -> Dictionary:
	var g := main.game
	var out := {}
	for pid: String in _rivals(f):
		out[pid] = tr("%s : palier %d\nCe disque marque l'Influence de cette maison rivale auprès de %s.") % [g.fname(pid), g.players[pid].inf[f], g.the(f)]
	return out


## Who to send, and where: "" when a hero is there, or when more tiers bring nothing.
func _errand(f: String) -> String:
	var g := main.game
	var n: int = g.players[main.acting_house].inf[f]
	if not g.alive[f] or n >= 10 or (n >= 3 and _taken(f, 5)) or _taken(f, 3) or _offers_of(f).any(func(o: Dictionary) -> bool: return o.what == "influence"):
		return ""
	return tr("Envoyez un héros à %s") % g.provinces[g.capital_of(f)].name


# --- What can be done now --------------------------------------------------------------------

## Hero to win tiers with f: one who can now, else one who stands there but has to wait; -1.
func _envoy(f: String) -> int:
	var g := main.game
	var me := main.acting_house
	var ready := g.influence_hero(me, f)
	if ready >= 0 or g.players[me].inf[f] >= 10:
		return ready
	for h: Dictionary in g.heroes:
		if h.fac == me and h.prov == g.capital_of(f) and g.hero_infl_steps(h, f) > 0:
			return h.id
	return -1


## What house f offers now: {what: order of Game, args, cost: in Richesses, why: refusal, steps}.
func _offers_of(f: String) -> Array[Dictionary]:
	var g := main.game
	var me := main.acting_house
	var out: Array[Dictionary] = []
	if not g.alive[f]:
		return out
	var hid := _envoy(f)
	if hid >= 0:
		out.append({"what": "influence", "args": [f, hid], "cost": GameData.HERO_INFL_COST, "why": g.influence_reason(me, f, hid), "steps": maxi(1, g.hero_infl_steps(g.hero(hid), f))})
	if g.allies.get(f, "") == me:
		out.append({"what": "levy", "args": [f], "cost": g.infl_cost(me, f), "why": g.levy_reason(me, f)})
	if f == "curie" and g.allies.curie == "" and g.players[me].inf[f] >= 5 and g.players[me].inf[f] < 10:
		out.append({"what": "curie_dhuir", "args": [], "cost": 3 * g.infl_cost(me, "curie"), "why": g.curie_reason(me)})
	return out


func _buttons(parent: Node, f: String) -> void:
	var g := main.game
	var list := _offers_of(f)
	var brief := compact() and list.size() > 1
	for o in list:
		var words := tr("Recruter un Dhuir")
		var tip := tr("%s recrute pour vous un Clan Dhuir dans sa capitale.") % g.fname(f) if o.what == "levy" else tr("Un Dhuir de la Curie rejoint votre capitale.")
		if o.what == "levy" and f == "curie":
			tip = tr("Un Dhuir de la Curie est recruté à Demetras. Il reste à elle, vous le commandez.")
		tip += tr("\nCoût : 1 Action et %d Richesses.") % o.cost
		if o.what == "influence":
			words = "Gagner %s" % Game.nb(o.steps, "palier")
			tip = tr("%s gagne %s auprès de %s.\nCoût : 1 action de héros et %d Richesses.") % [g.hero(o.args[1]).name, Game.nb(o.steps, "palier"), g.the(f), o.cost]
		var b := Widgets.btn(_short(o) if brief else "%s · %d R" % [words, o.cost], _do.bind(o.what, o.args), o.why, words + "\n" + tip, "StrongButton" if o.what == "influence" else "ChipButton")
		b.add_theme_font_size_override("font_size", UITheme.FS_NOTE)
		b.custom_minimum_size.y = UITheme.HIT
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		parent.add_child(b)
	var send := _errand(f)
	if send != "" and list.is_empty():
		var l := line(parent, send, "MutedLabel")
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.tooltip_text = tr("Gagner de l'Influence\nIl faut un Diplomate, ou un Champion sans armée, dans sa capitale.")


static func _short(o: Dictionary) -> String:
	return "%s · %d R" % ["+%s" % Game.nb(o.steps, "palier") if o.what == "influence" else Lang.t("Dhuir"), o.cost]


func _do(method: String, args: Array) -> void:
	main.act(method, args)
	main.refresh()


# --- Phone -----------------------------------------------------------------------------------

func hugs() -> bool:
	return true


func _fill_phone() -> void:
	var g := main.game
	var v := phone_page(tr("Influence"), LOW, UITheme.SP_2)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for s: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(s, UITheme.SP_2)
	v.add_child(grid)
	for f: String in _houses():
		var c := FavourRow.new()
		c.house = f
		c.name_of = g.fname(f)
		c.tight = tight()
		c.fallen = not g.alive[f]
		if c.fallen:
			c.goal = _state(f)
			c.brief = c.goal
		else:
			c.tier = g.players[main.acting_house].inf[f]
			c.goal = _goal(f)
			c.brief = c.goal.replace(" paliers", "").replace(" palier", "")
			c.extra = _state(f).left(1).to_lower() + _state(f).substr(1)
			var now := _offers_of(f).filter(func(o: Dictionary) -> bool: return o.why == "")
			c.act = _short(now[0]) if not now.is_empty() else ""
			c.hold(_track(f, 16.0))
		c.say(g.fname(f), tr("Touchez : ce que vous pouvez faire."))
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.pressed.connect(_ask.bind(f))
		grid.add_child(c)
	phone_tile("letter", tr("Diplomatie"), main.windows.open.bind("embassy"), tr("Trêves, alliances et échanges avec les maisons rivales."))
	phone_rule("Influence", "palier")
	_foot.add_child(_purse(42.0))


## Phone: where things stand with house f, and what can be done.
func _ask(f: String) -> void:
	var g := main.game
	var rows := _acts(f)
	rows.append(Order.make("target", tr("Voir sa capitale"), "", show_place.bind(g.capital_of(f))))
	var words := _state(f) + "."
	if g.alive[f]:
		words = "%s\n%s" % [_standing_brief(f), CURIE_BRIEF if f == "curie" else TIP]
		if _errand(f) != "":
			words += tr("\n%s : Diplomate, ou Champion sans armée.") % _errand(f)
	main.ask.choose(g.fname(f), words, rows)


## What can be done now with house f.
func _acts(f: String) -> Array[Order]:
	var g := main.game
	var out: Array[Order] = []
	for o in _offers_of(f):
		var words := tr("Recruter un %s (%d Richesses)") % [tr("Dhuir à Demetras") if f == "curie" else tr("Clan Dhuir"), o.cost]
		if o.what == "influence":
			words = tr("Gagner %s avec %s") % [Game.nb(o.steps, "palier"), HeroFigure.short_name(g, g.hero(o.args[1]))]
		elif o.what == "curie_dhuir":
			words = tr("Appeler un Dhuir (%d Richesses)") % o.cost
		out.append(Order.make("influence" if o.what == "influence" else "recruit", words, "", _do.bind(o.what, o.args), o.why))
	return out
