class_name ExchangeWindow
extends RefCounted
## Diplomatic exchange with a computer house: Richesses, companies, capitals (Game.exchange).

var main: Main
var dlg: AcceptDialog
var other := ""
var _r_give: SpinBox
var _r_ask: SpinBox
var _units_give: Dictionary = {}
var _units_ask: Dictionary = {}
var _caps_give: Dictionary = {}
var _caps_ask: Dictionary = {}
var _status: Label


func _init(m: Main) -> void:
	main = m


func open(o: String) -> void:
	other = o
	if dlg != null and is_instance_valid(dlg):
		dlg.queue_free()
	dlg = AcceptDialog.new()
	dlg.title = "Échange diplomatique · %s" % main.game.fname(o)
	dlg.ok_button_text = "Proposer"
	dlg.get_ok_button().theme_type_variation = "PrimaryButton"
	dlg.add_cancel_button("Annuler")
	dlg.confirmed.connect(_send)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UITheme.SP_2)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", UITheme.SP_4)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 380)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(cols)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(sc)
	_units_give = {}
	_units_ask = {}
	_caps_give = {}
	_caps_ask = {}
	_r_give = _column(cols, "Vous donnez", main.acting_house, _units_give, _caps_give)
	_r_ask = _column(cols, "Vous demandez", o, _units_ask, _caps_ask)
	_status = Widgets.label("", "BodyLabel")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 520
	box.add_child(_status)
	dlg.add_child(box)
	main.overlay_root.add_child(dlg)
	_update()
	dlg.popup_centered(Vector2i(560, 0))


func _column(parent: Control, title: String, who: String, units: Dictionary, caps: Dictionary) -> SpinBox:
	var g: Game = main.game
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", UITheme.SP_1)
	parent.add_child(col)
	col.add_child(Widgets.label("%s (%s)" % [title, g.fname(who)], "HeadingLabel"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UITheme.SP_2)
	row.add_child(Widgets.nowrap(Widgets.label("Richesses", "BodyLabel")))
	var sp := SpinBox.new()
	sp.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sp.custom_minimum_size = Vector2(110, 0)
	sp.min_value = 0
	sp.max_value = g.players[who].r
	sp.value_changed.connect(func(_v: float) -> void: _update())
	row.add_child(sp)
	col.add_child(row)
	for u: Variant in g.units:
		if u.fac == who:
			var cb := CheckBox.new()
			cb.text = "%s · %s" % [GameData.UNITS[u.type].s, g.provinces[u.prov].name]
			cb.toggled.connect(func(_b: bool) -> void: _update())
			col.add_child(cb)
			units[u.id] = cb
	for c: Variant in g.owned_capitals(who):
		var cb := CheckBox.new()
		cb.text = "Capitale %s" % g.provinces[c].name
		cb.toggled.connect(func(_b: bool) -> void: _update())
		col.add_child(cb)
		caps[c] = cb
	return sp


func _items(sp: SpinBox, units: Dictionary, caps: Dictionary) -> Array:
	var out := []
	if int(sp.value) > 0:
		out.append(["r", int(sp.value)])
	for id: Variant in units:
		if units[id].button_pressed:
			out.append(["u", id])
	for c: Variant in caps:
		if caps[c].button_pressed:
			out.append(["c", c])
	return out


func _update() -> void:
	if dlg == null or _status == null:
		return
	var g: Game = main.game
	var offer := _items(_r_give, _units_give, _caps_give)
	var ask := _items(_r_ask, _units_ask, _caps_ask)
	var why: String = g.exchange_reason(main.acting_house, other, offer, ask)
	_status.text = "Vous donnez %d, vous demandez %d. %s" % [g.exchange_value(offer), g.exchange_value(ask), why if why != "" else "%s accepte." % g.fname(other)]
	dlg.get_ok_button().disabled = why != ""


func _send() -> void:
	main.act("exchange", [other, _items(_r_give, _units_give, _caps_give), _items(_r_ask, _units_ask, _caps_ask)])
	main.refresh()
