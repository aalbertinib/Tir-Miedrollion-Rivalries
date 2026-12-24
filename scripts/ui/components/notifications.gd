class_name Notifications
extends RefCounted
## What the game tells the player: events (a sheet to read), notices at the bottom right
## (vellum strips that leave on their own) and the news, where every notice stays.

const MODAL_KINDS := ["event", "end"]
const WIDE := 380.0
const MOST := 3            # notices on screen at once
const KEPT := 200
const ICONS := {"battle": "attack", "conquest": "flag_down", "duel": "duel", "quest": "quest", "influence": "influence", "event": "warn", "end": "crown"}

## The main screen.
var main: Main

var entries: Array = []    # most recent first: {t, title, text, kind, prov}
var seen := 0              # how many had been seen when the news were last closed
var toasts: VBoxContainer
var _list: VBoxContainer   # rows of the open news
var _scroll: ScrollContainer


func _init(m: Main) -> void:
	main = m


## Colour of a kind of message, on slate; muted if it has none.
static func kind_color(kind: String) -> Color:
	match kind:
		"battle":
			return UITheme.DANGER_LINE
		"conquest", "duel", "quest":
			return UITheme.COIN
		"influence", "event":
			return UITheme.ETHER
	return UITheme.OUTLINE


## The column of notices, over the map.
func build(parent: Control) -> void:
	toasts = VBoxContainer.new()
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(toasts)
	UITheme.keep_fitted(toasts, place)


## The game is left: nothing of it stays.
func reset() -> void:
	entries = []
	seen = 0
	main.ask.close("news")
	if is_instance_valid(toasts):
		main.clear_children(toasts)


# --- Where they are --------------------------------------------------------------------------

## Notices end above the seal; short messages stay clear of the hand of cards.
func place() -> void:
	if is_instance_valid(toasts):
		var view := main.get_viewport_rect().size
		var low := main.hud.corner_top() - 12.0
		var strips := toasts.get_children()
		for s: Control in strips:
			s.visible = true
		for s: Control in strips.slice(0, -1):   # the older ones wait while they would cover the enemy cards
			if low - toasts.get_combined_minimum_size().y >= main.hud.foes_low():
				break
			s.visible = false
		toasts.size = toasts.get_combined_minimum_size()
		toasts.position = Vector2(view.x - WIDE - Hud.EDGE, low - toasts.size.y).round()
		toasts.visible = not main.windows.is_open()
	snack_spot()


func snack_spot() -> void:
	if main.snackbar == null:
		return
	var over_hand := main.game != null and is_instance_valid(main.hud.layer) and not main.windows.is_open() and not main.ask.is_open()
	main.snackbar.low = main.hud.message_low() if over_hand else 28.0
	var scr := main.windows.current()   # over a screen: at the top, never on its seal
	main.snackbar.top = scr.note_at.y if scr != null and not main.ask.is_open() else -1.0
	main.snackbar.middle = scr.note_at.x if scr != null else 0.5
	main.snackbar.clear_left = main.hud.sheet.get_rect().end.x if over_hand and main.hud.sheet.visible else 0.0
	main.snackbar.clear_right = WIDE + Hud.EDGE if over_hand and is_instance_valid(toasts) and toasts.get_child_count() > 0 else 0.0
	if over_hand:   # beside the tiles above the seal
		main.snackbar.clear_right = maxf(main.snackbar.clear_right, main.get_viewport_rect().size.x - main.hud.corner.position.x)
	main.snackbar.place()


# --- What the engine says --------------------------------------------------------------------

## Empties the engine's messages: events one at a time, the others as notices.
func show_popups() -> void:
	if main.game == null:
		return   # deferred: the game may be left meanwhile
	main.game.popups = main.game.popups.filter(main.online.popup_mine)
	while not main.game.popups.is_empty() and not MODAL_KINDS.has(main.game.popups[0].kind):
		toast(main.game.popups.pop_front())
	if main.ask.is_open("event") or main.game.popups.is_empty():
		return
	var p: Dictionary = main.game.popups.pop_front()
	if p.kind == "end":
		_crown(p.text)
		show_popups.call_deferred()
		return
	var after := show_popups.call_deferred
	var answers: Array[Order] = []
	if p.prov >= 0:
		var at: int = p.prov
		main.map.focus(at)
		main.map.burst(at, UITheme.ETHER)
		answers.append(Order.make("target", "Voir", "Affiche %s sur la carte." % main.game.provinces[at].name, func() -> void:
			main.select_province(at, true)
			after.call()))
	answers.append(Order.make("check", "Fermer", "Ferme ce message. Il reste dans les nouvelles.", after))
	entries.push_front({"t": main.game.turn, "title": str(p.title), "text": str(p.text), "kind": p.kind, "prov": p.prov})
	seen += 1
	main.ask.show(ICONS.get(p.kind, "letter"), str(p.title), str(p.text), answers, after, null, "event", 540.0)
	main.sfx.play("notify")


## The last turn is over: the ribbon first, then the crowning.
func _crown(why: String) -> void:
	var g := main.game
	main.end_screen.reason = why
	var won := g.winner == main.acting_house
	main.feedback.ribbon(g.winner, "Victoire" if won else "Fin de la partie", "%s monte sur le trône d'Almyr" % g.fname(g.winner), "victory" if won else "defeat")
	main.get_tree().create_timer(main.END_BANNER_S).timeout.connect(func() -> void:
		if main.game == g:
			main.windows.open("end"))


## One notice at the bottom right, also kept in the news. A click shows the place.
func toast(p: Dictionary) -> void:
	entries.push_front({"t": main.game.turn, "title": str(p.title), "text": str(p.text), "kind": p.kind, "prov": p.prov})
	if entries.size() > KEPT:
		entries.resize(KEPT)
	if is_open():
		seen = entries.size()
		_fill()
	if not is_instance_valid(toasts):
		return
	while toasts.get_child_count() >= MOST:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var strip := _strip(p)
	toasts.add_child(strip)
	place()
	main.fx.fade_in(strip, UITheme.T_SHEET)
	if not p.kind in ["battle", "duel", "conquest"]:   # those have their own sound (TurnFeedback)
		main.sfx.play("notify")
	if main.turns.ai_running and p.prov >= 0:
		main.map.focus(p.prov)


func _strip(p: Dictionary) -> Vellum:
	var s := Vellum.make(WIDE, 10.0)
	var sb := UITheme.sheet_box(10.0)
	sb.border_width_left = 7
	sb.border_color = kind_color(p.kind)
	sb.content_margin_left = 16.0
	s.add_theme_stylebox_override("panel", sb)
	s.set_meta("own_right_click", true)
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ref: WeakRef = weakref(s)   # it may be gone before its time is up
	var leave := func() -> void:
		var n := ref.get_ref() as Node
		if n and not n.is_queued_for_deletion():
			main.fx.fade_free(n, 0.2)
	var head := GameScreen.row(s.col, UITheme.SP_2)
	head.add_child(Mark.sign(ICONS.get(p.kind, "info"), 22.0))
	var t := GameScreen.text(head, str(p.title), "StrongLabel")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size.x = WIDE - 130.0
	var x := Button.new()
	x.theme_type_variation = "BareButton"
	x.icon = Icons.tex("close", 20, Color.WHITE)
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(UITheme.HIT, 32)
	x.tooltip_text = "Fermer\nLa notification reste dans les nouvelles."
	x.pressed.connect(leave)
	head.add_child(x)
	var on_link: Array[bool] = [false]   # a rule word took the click: the strip stays
	var txt := main.hints.rich(main.hints.link_terms(Icons.rich(Widgets.lore(str(p.text).replace("[", "[lb]")), 17, true)))
	txt.theme_type_variation = "NoteRich"
	txt.custom_minimum_size.x = WIDE - 34.0
	txt.mouse_filter = Control.MOUSE_FILTER_PASS
	txt.meta_clicked.connect(func(_m: Variant) -> void: on_link[0] = true)
	s.col.add_child(txt)
	s.tooltip_text = "%s\n%s Clic droit : fermer." % [p.title, "Clic : voir le lieu." if p.prov >= 0 else "Clic : fermer."]
	var prov: int = p.prov
	var press := func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb == null:
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			leave.call()
		elif not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if on_link[0]:
				on_link[0] = false
				return
			if prov >= 0:
				main.select_province(prov, true)
			leave.call()
	s.gui_input.connect(press)
	var mine: bool = p.kind in ["battle", "duel"] and main.game.fname(main.acting_house) in (str(p.title) + " " + str(p.text))
	if not mine:   # my own fights stay until I close them
		var tm := Timer.new()
		tm.one_shot = true
		tm.autostart = true
		tm.wait_time = main.settings.toast
		tm.timeout.connect(leave)
		s.add_child(tm)
		s.mouse_entered.connect(func() -> void: tm.paused = true)
		s.mouse_exited.connect(func() -> void: tm.paused = false)
	return s


# --- The news --------------------------------------------------------------------------------

func unread() -> int:
	return entries.size() - seen


func is_open() -> bool:
	return main.ask.is_open("news")


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func close() -> void:
	main.ask.close("news")


func open() -> void:
	if main.game == null:
		return
	var view := main.get_viewport_rect().size
	var wide := minf(720.0, view.x - 80.0)
	var sheet := Vellum.make(wide, 28.0)
	GameScreen.text(sheet.col, "Nouvelles", "TitleLabel")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.col.add_child(_scroll)
	_list = GameScreen.column(_scroll, 0.0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.minimum_size_changed.connect(_fit)
	var foot := GameScreen.row(sheet.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	foot.add_child(CommandTile.make("check", "Vider", func() -> void:
		entries.clear()
		seen = 0
		_fill()
		main.hud.corner.fill(), "Efface cette liste. La chronique, elle, garde tout."))
	foot.add_child(CommandTile.make("journal", "Chronique", func() -> void:
		close()
		main.windows.open("journal"), "Tout ce qui s'est passé depuis le premier tour.", "", "p_journal"))
	foot.add_child(CommandTile.make("close", "Fermer", main.ask.cancel, "Revient à la carte.\nRaccourci : Échap"))
	main.ask.lay(sheet, Callable(), "news")
	_fill()
	seen = entries.size()
	main.hud.corner.fill()


func _fit() -> void:
	if is_instance_valid(_scroll) and is_instance_valid(_list):
		_scroll.custom_minimum_size.y = clampf(_list.get_combined_minimum_size().y, 60.0, main.get_viewport_rect().size.y * 0.6)


func _fill() -> void:
	if not is_instance_valid(_list):
		return
	main.clear_children(_list)
	if entries.is_empty():
		GameScreen.text(_list, "Aucune nouvelle pour l'instant.", "MutedLabel")
	for i in entries.size():
		_row(entries[i], i < unread())
	_fit()


func _row(n: Dictionary, fresh: bool) -> void:
	if _list.get_child_count() > 0:
		GameScreen.rule(_list)
	var b := PanelContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(b)
	var h := GameScreen.row(b)
	h.add_child(Mark.sign(ICONS.get(n.kind, "info"), 24.0))
	var v := GameScreen.column(h, 0.0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.text(v, n.title, "StrongLabel")
	var txt := main.hints.rich(main.hints.link_terms(Icons.rich(Widgets.lore(str(n.text).replace("[", "[lb]").replace("\n", " ")), 17, true)))
	txt.theme_type_variation = "NoteRich"
	v.add_child(txt)
	var side := GameScreen.column(h, 0.0)
	GameScreen.line(side, "Tour %d" % n.t, "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if fresh:
		GameScreen.line(side, "nouveau", "SectionLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if n.prov >= 0:
		var at: int = n.prov
		var see := Mark.sign("target", 24.0, "Voir\n%s sur la carte." % main.game.provinces[at].name).linked(func() -> void:
			close()
			main.select_province(at, true))
		h.add_child(see)
