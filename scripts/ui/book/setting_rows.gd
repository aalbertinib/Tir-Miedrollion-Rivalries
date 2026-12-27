class_name SettingRows
extends RefCounted
## Lines of the settings pages: a name, its explanation on hover, and the control that
## changes main.settings through SettingsController.set_value.

const CHIPS := 4   # more choices than that: a drop-down list

var main: Main
var dragging := false   # a slider is held: the page must not be rebuilt under it


func _init(m: Main) -> void:
	main = m


## Name (second line of tip shown under it when under is given), then room for a control.
func line(parent: Node, name: String, tip: String, under := "") -> HBoxContainer:
	var h := BookPage.entry(parent, name + "\n" + tip)
	BookPage.words(h, name, under)
	return h


func check(parent: Node, k: String, name: String, tip: String, under := "", why := "") -> CheckBox:
	var h := line(parent, name, tip, under)
	var c := CheckBox.new()
	c.set_pressed_no_signal(main.settings[k])
	c.tooltip_text = "%s\n%s" % [name, tip]
	Widgets.refuse(c, why)
	c.toggled.connect(func(on: bool) -> void: _change(k, on))
	h.add_child(c)
	return c


## One of SettingsController.OPT[k]; the closest value is chosen. why: refused, and why.
func option(parent: Node, k: String, name: String, tip: String, under := "", why := "") -> void:
	var opts: Array = SettingsController.OPT[k]
	var now: Variant = main.settings[k]
	var best := 0
	for i in opts.size():
		if (now is String and opts[i][0] == now) or (not now is String and absf(float(opts[i][0]) - float(now)) < absf(float(opts[best][0]) - float(now))):
			best = i
	pick(line(parent, name, tip, under), opts.map(func(o: Array) -> String: return tr(o[1])), best,
		func(i: int) -> void: _change(k, type_convert(opts[i][0], typeof(now))), name + "\n" + tip, why)


## Chips side by side, or a drop-down list beyond CHIPS choices.
func pick(parent: Node, names: Array, now: int, cb: Callable, tip: String, why := "") -> void:
	if names.size() > CHIPS:
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(170, UITheme.HIT)
		ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for n: String in names:
			ob.add_item(n)
		ob.select(now)
		ob.tooltip_text = tip
		Widgets.refuse(ob, why)
		ob.item_selected.connect(cb)
		parent.add_child(ob)
		return
	var h := GameScreen.row(parent, UITheme.SP_1)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in names.size():
		var b := Widgets.btn(names[i], cb.bind(i), why, "%s\n%s" % [names[i], tip.get_slice("\n", 1)], "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(i == now)
		h.add_child(b)


## Slider 0–100 %: applied while it is dragged (live), saved when released.
func slider(parent: Node, k: String, name: String, tip: String, live := Callable()) -> HSlider:
	var v := GameScreen.column(parent, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := GameScreen.row(v)
	GameScreen.line(h, name, "StrongLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur := GameScreen.line(h, "", "BodyLabel")
	var sl := HSlider.new()
	sl.custom_minimum_size = Vector2(120, 34)
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(main.settings[k])
	sl.tooltip_text = "%s\n%s" % [name, tip]
	v.add_child(sl)
	var told := func(x: float) -> void: cur.text = "%d %%" % roundi(x * 100.0)
	told.call(sl.value)
	sl.set_meta("value", cur)
	sl.value_changed.connect(told)
	sl.drag_started.connect(func() -> void: dragging = true)
	sl.drag_ended.connect(func(_changed: bool) -> void:
		dragging = false
		main.prefs.set_value(k, sl.value))
	sl.value_changed.connect(func(x: float) -> void:
		if live.is_valid():
			live.call(x)
		elif dragging:
			main.sfx.set(k, x)
		if not dragging:
			main.prefs.set_value(k, x))
	return sl


## Volume slider, then the button that mutes it; the volume is kept. icons: on, off; key: Keybinds action.
func volume(parent: Node, k: String, name: String, tip: String, off: bool, off_word: String, icons: Array[String], toggle: Callable, key: String) -> void:
	var h := GameScreen.row(parent, UITheme.SP_4)
	var sl := slider(h, k, name, tip)
	if off:
		(sl.get_meta("value") as Label).text = off_word
	var t := CommandTile.make(icons[1] if off else icons[0], tr("Rétablir") if off else tr("Couper"), toggle, "", "", key).laid_flat()
	t.say("%s : %s" % [name, tr("rétablir") if off else "couper"], tr("Revient au volume choisi.") if off else tr("Le volume choisi est gardé."))
	t.custom_minimum_size.x = 118.0   # same width for both names: the slider stays still
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)


## − value +, by the steps of SettingsController.OPT[k].
func stepper(parent: Node, k: String, name: String, tip: String, under := "") -> void:
	var opts: Array = SettingsController.OPT[k]
	var at := 0
	for i in opts.size():
		if absf(opts[i][0] - main.settings[k]) < absf(opts[at][0] - main.settings[k]):
			at = i
	var h := line(parent, name, tip, under)
	h.add_child(CommandTile.make("minus", tr("Moins"), func() -> void: _change(k, opts[at - 1][0]), tr("Plus petit."), tr("C'est le plus petit.") if at == 0 else "").sized(36.0))
	var l := GameScreen.line(h, tr(opts[at][1]), "NameLabel")
	l.custom_minimum_size.x = 84.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(CommandTile.make("plus", tr("Plus"), func() -> void: _change(k, opts[at + 1][0]), tr("Plus grand."), tr("C'est le plus grand.") if at == opts.size() - 1 else "").sized(36.0))


## Aspect of the map: a preset, then its five sliders. looks: materials that follow live.
func map_look(parent: Node, looks: Array[ShaderMaterial]) -> void:
	var presets := MapView.LOOK_PRESETS.values()
	var now := presets.find_custom(func(p: Array) -> bool:
		return p[2].keys().all(func(k: String) -> bool: return is_equal_approx(p[2][k], main.settings[k])))
	var h := line(parent, tr("Aspect"), tr("Réglages tout prêts pour les cinq curseurs."))
	var names := presets.map(func(p: Array) -> String: return p[0])
	names.append(tr("Personnalisé"))
	pick(h, names, now if now >= 0 else presets.size(), func(i: int) -> void:
		if i < presets.size():
			for k: String in presets[i][2]:
				main.settings[k] = presets[i][2][k]
			_change("map_dim", presets[i][2].map_dim), "Aspect\n" + "\n".join(presets.map(func(p: Array) -> String: return "%s : %s." % [p[0], p[1]])))
	GameScreen.column(parent).custom_minimum_size.y = UITheme.SP_3
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UITheme.SP_5)
	grid.add_theme_constant_override("v_separation", UITheme.SP_2)
	parent.add_child(grid)
	for s: Array in [["map_tint", tr("Couleur des maisons"), tr("Force de la couleur sur chaque province.")], ["map_glow", tr("Lueur des frontières"), tr("Halo lumineux au bord de chaque maison.")],
			["map_glow_sat", tr("Saturation de la lueur"), tr("De presque grise à la couleur vive de la maison.")], ["map_lines", tr("Limites des provinces"), tr("Ligne sombre entre les provinces d'une même maison.")],
			["map_dim", tr("Assombrir le décor"), tr("Mer et terres hors du royaume, plus sombres et plus grises.")]]:
		slider(grid, s[0], s[1], s[2], func(x: float) -> void:
			main.settings[s[0]] = x
			for mat in looks:
				MapView.set_look(mat, main.settings)
			if main.map:
				MapView.set_look(main.map.board_mat, main.settings))


func _change(k: String, v: Variant) -> void:
	main.prefs.set_value(k, v)
