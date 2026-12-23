class_name ExchangeWindow
extends RefCounted
## Diplomatic exchange with a computer house: Richesses, companies, capitals (Game.exchange).
## Centre window "exch"; the choice lives here, so a refresh rebuilds it unchanged.

var main: Main
var box: VBoxContainer
var other := ""
var _give := {}   # "r" -> Richesses, "u<id>" / "c<province>" -> true
var _ask := {}
var _status: Label
var _send_btn: Button


func _init(m: Main) -> void:
	main = m


func open(o: String) -> void:
	other = o
	_give = {}
	_ask = {}
	main.windows.open_center("exch")


func fill() -> void:
	main.clear_children(box)
	var g: Game = main.game
	if other == "" or not g.players.has(other):
		return
	var me: String = main.acting_house
	box.add_child(Widgets.label("%s accepte si ce que vous donnez vaut au moins ce que vous demandez. Sympathie de %s : %+d." % [g.fname(other), g.fname(other), g.sympathy(other, me)], "MutedLabel"))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", UITheme.SP_4)
	box.add_child(cols)
	_column(cols, "Vous donnez", me, other, _give)
	_column(cols, "Vous demandez", other, me, _ask)
	_status = Widgets.label("", "BodyLabel")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", UITheme.SP_2)
	row.add_child(Widgets.btn("Annuler", main.windows.close_center, "", "", "FlatButton"))
	_send_btn = Widgets.btn("Proposer (1 action)", _send, "", "", "PrimaryButton")
	row.add_child(_send_btn)
	box.add_child(row)
	_update()


func _column(parent: Control, title: String, who: String, to: String, pick: Dictionary) -> void:
	var g: Game = main.game
	var col := Widgets.card(parent)
	col.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Widgets.label("%s · %s" % [title, g.fname(who)], "HeadingLabel"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UITheme.SP_2)
	row.add_child(Widgets.nowrap(Widgets.label("Richesses (sur %d)" % g.players[who].r, "BodyLabel")))
	var sp := SpinBox.new()
	sp.custom_minimum_size = Vector2(110, 0)
	sp.max_value = g.players[who].r
	sp.value = pick.get("r", 0)
	sp.value_changed.connect(func(v: float) -> void:
		pick["r"] = int(v)
		_update())
	row.add_child(sp)
	col.add_child(row)
	var units: Array = g.units.filter(func(u: Variant) -> bool: return u.fac == who)
	if not units.is_empty():
		Widgets.section(col, "Compagnies")
	for u: Variant in units:
		var why: String = g.cede_reason(who, to, [["u", u.id]])
		var lead: String = g.hero(u.hero).get("name", "") if u.has("hero") else ""
		var t := "%s · %s · Cohésion %d%s" % [GameData.UNITS[u.type].s, g.provinces[u.prov].name, g.coh_of(u), " · sous " + lead if lead != "" else ""]
		col.add_child(_line(t, "u%d" % u.id, g.exchange_value([["u", u.id]]), why, pick))
	var caps: Array = g.owned_capitals(who).filter(func(c: Variant) -> bool: return g.humans.get(who, false) and g.cede_reason(who, to, [["c", c]]) == "")
	if not caps.is_empty():
		Widgets.section(col, "Capitales (toute la région)")
	for c: Variant in caps:
		col.add_child(_line(g.provinces[c].name, "c%d" % c, g.exchange_value([["c", c]]), "", pick))


## A ticked line with its value on the right; greyed with the reason if it cannot be traded.
func _line(t: String, key: String, value: int, why: String, pick: Dictionary) -> Control:
	var row := HBoxContainer.new()
	var cb := CheckBox.new()
	cb.text = t if why == "" else "%s\n%s" % [t, why]
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb.button_pressed = pick.has(key)
	cb.disabled = why != ""
	cb.tooltip_text = why
	cb.toggled.connect(func(on: bool) -> void:
		if on:
			pick[key] = true
		else:
			pick.erase(key)
		_update())
	row.add_child(cb)
	row.add_child(Widgets.nowrap(Widgets.label("valeur %d" % value, "MutedLabel")))
	return row


func _items(pick: Dictionary) -> Array:
	var out := []
	if int(pick.get("r", 0)) > 0:
		out.append(["r", int(pick.r)])
	for k: Variant in pick:
		if k != "r":
			out.append([k.substr(0, 1), int(k.substr(1))])
	return out


func _update() -> void:
	if not is_instance_valid(_status) or not is_instance_valid(_send_btn):
		return
	var g: Game = main.game
	var offer := _items(_give)
	var ask := _items(_ask)
	var why: String = g.exchange_reason(main.acting_house, other, offer, ask)
	_status.text = "Vous donnez %d, vous demandez %d. %s" % [g.exchange_value(offer), g.exchange_value(ask), why if why != "" else "%s accepte." % g.fname(other)]
	_send_btn.disabled = why != ""
	_send_btn.tooltip_text = why


func _send() -> void:
	if main.act("exchange", [other, _items(_give), _items(_ask)]):
		main.windows.close_center()
	main.refresh()
