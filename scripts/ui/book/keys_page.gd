class_name KeysPage
extends BookPage
## Keys and mouse buttons of each action: click a key then press the new one; a right click
## removes it. The bindings live in Keybinds (InputMap) and are saved with the settings.

var capturing := ""        # action waiting for its key ("": none)
var _slot := -1            # binding being replaced (-1: added)
var _mod := 0              # modifier held alone during the capture


func _init(m: Main) -> void:
	super(m, "settings")


func closed() -> void:
	capturing = ""


func fill() -> void:
	main.clear_children(left)
	main.clear_children(right)
	heading(tr("Touches"))
	main.settings_win.section_tiles(self, "keys")
	var l := scroll(left, 0)
	var head := row(l)
	spring(head)
	for t: String in [tr("Principale"), tr("Secondaire")]:
		line(head, t, "SmallLabel").custom_minimum_size.x = 120.0
	_group(l, "Partie")
	_group(l, "Écrans")
	var r := scroll(right, 0)
	_group(r, tr("Carte"))
	text(r, tr("Cliquez sur une touche, puis appuyez sur la nouvelle. Clic droit pour la retirer. Échap (menu) et Alt (noms) ne changent pas."), "SmallLabel")
	var f := foot_tiles(r)
	f.add_child(CommandTile.make("undo", tr("Par défaut"), func() -> void:
		main.ask.confirm("undo", tr("Rétablir les touches par défaut ?"), tr("Toutes vos modifications seront perdues."), tr("Rétablir"), _reset_all, tr("Annuler")),
		tr("Rétablit toutes les touches par défaut."), tr("Vous n'avez changé aucune touche.") if Keybinds.changed().is_empty() else "").red())


func _group(parent: Node, group: String) -> void:
	line(parent, tr(group), "SectionLabel")
	for a: Array in Keybinds.ACTIONS:
		if a[2] == group:
			_action(parent, a[0], tr(a[1]))


func _action(parent: Node, id: String, name: String) -> void:
	var h := entry(parent, "%s\n%s" % [name, tr(Keybinds.HINTS.get(id, ""))] if Keybinds.HINTS.has(id) else name)
	words(h, name, "", Widgets.color_if(capturing == id, UITheme.INK_GOLD))
	if not Keybinds.is_default(id):
		var by_default := ", ".join(Keybinds.defaults(id).map(Keybinds.label))
		var b := Widgets.btn("", _reset.bind(id), "", tr("Par défaut\nRétablit %s.") % by_default, "RowButton")
		b.icon = Icons.tex("undo", 20, Color.WHITE)
		h.add_child(b)
	var sp := Keybinds.specs(id)
	for slot in Keybinds.MAX_BINDS:
		var free := slot >= sp.size()
		var busy := capturing == id and (_slot == slot or (free and _slot >= sp.size()))
		var b := KeySlot.new()
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.words = tr("Appuyez…") if busy else ("libre" if free else Keybinds.label(sp[slot]))
		b.free = free or busy
		b.say(name, tr("Ajouter une touche.") if free else tr("Clic : changer. Clic droit : retirer."))
		b.set_meta("own_right_click", true)
		b.pressed.connect(_start_capture.bind(id, slot))
		b.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_remove(id, slot))
		h.add_child(b)


## A key as it is written on the keyboard; dashed when free.
class KeySlot extends KitButton:
	var words := ""
	var free := false

	func _get_minimum_size() -> Vector2:
		return Vector2(116, 38)

	func _paint(_off: Vector2) -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-1.5)
		if free:
			Paint.dashed_box(self, r, 6.0, UITheme.INK_SOFT, 2.0)
		else:
			draw_style_box(UITheme.box(UITheme.VELLUM_HI, 6, Vector4.ZERO, UITheme.INK, 2), r)
		if is_hovered():
			draw_rect(r.grow(-3.0), Color(UITheme.VELLUM_MARK, 0.6))
		var fs := UITheme.FS_SMALL
		var room := size.x - 10.0
		var t := words
		while t.length() > 3 and Paint.width(t, UITheme.sans_bold, fs) > room:
			t = t.trim_suffix("…").left(-1) + "…"
		Paint.text(self, Vector2(0, size.y / 2.0 - 12.0), t, UITheme.sans_bold, fs, UITheme.INK_SOFT if free else UITheme.INK, size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if has_focus(true):
			draw_rect(Rect2(Vector2.ZERO, size), UITheme.INK_FOCUS, false, 3.0)


# --- Capture --------------------------------------------------------------------------------

func _start_capture(id: String, slot: int) -> void:
	capturing = id
	_slot = slot
	_mod = 0
	main.windows.refresh()


func _end_capture() -> void:
	capturing = ""
	main.windows.refresh()


## During the capture, every press is for it (nothing else receives it).
func capture_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		return
	main.get_viewport().set_input_as_handled()
	if ev is InputEventKey:
		if ev.echo:
			return
		var code: Key = ev.keycode
		if ev.pressed:
			if code == KEY_ESCAPE:
				_end_capture()
			elif code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
				_mod = code   # combined with the next key, or alone if released
			else:
				_mod = 0
				_bind(Keybinds.spec_of(ev))
		elif _mod != 0 and code == _mod:
			_bind({"k": int(code)})
	elif ev is InputEventMouseButton and ev.pressed:
		var s := Keybinds.spec_of(ev)
		if s.get("b", 0) == MOUSE_BUTTON_LEFT and s.size() == 1:
			main.snack(tr("Le clic gauche seul ne peut pas servir de raccourci. Échap : annuler."), "warn")
			return
		_bind(s)


## Binds s to the action being captured; already taken by another one: we ask.
func _bind(s: Dictionary) -> void:
	if s.is_empty():
		return
	var id := capturing
	var slot := _slot
	_end_capture()
	if Keybinds.specs(id).has(s):
		main.snack(tr("%s est déjà utilisé ici.") % Keybinds.label(s), "info")
		return
	var other := Keybinds.owner_of(s, id)
	if other != "":
		main.ask.confirm("swap", tr("%s est déjà utilisé") % Keybinds.label(s), tr("Ce raccourci sert à « %s ». L'attribuer à « %s » ?") % [Keybinds.title(other), Keybinds.title(id)], tr("Remplacer"), _apply.bind(id, slot, s), tr("Annuler"))
		return
	_apply(id, slot, s)


func _apply(id: String, slot: int, s: Dictionary) -> void:
	_take(s, id)
	var sp := Keybinds.specs(id)
	if slot >= 0 and slot < sp.size():
		sp[slot] = s
	else:
		sp.append(s)
	Keybinds.set_specs(id, sp)
	_changed()


## Another action loses binding s.
func _take(s: Dictionary, id: String) -> void:
	var other := Keybinds.owner_of(s, id)
	if other != "":
		var sp := Keybinds.specs(other)
		sp.erase(s)
		Keybinds.set_specs(other, sp)


func _remove(id: String, i: int) -> void:
	var sp := Keybinds.specs(id)
	if i < sp.size():
		sp.remove_at(i)
		Keybinds.set_specs(id, sp)
		_changed()


func _reset(id: String) -> void:
	for s: Dictionary in Keybinds.defaults(id):
		_take(s, id)
	Keybinds.set_specs(id, Keybinds.defaults(id))
	_changed()


func _reset_all() -> void:
	Keybinds.install({})
	_changed()


## Saved, and every key written on the screen up to date.
func _changed() -> void:
	main.prefs.save_file()
	main.windows.refresh()
	main.refresh()
