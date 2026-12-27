class_name Notifications
extends RefCounted
## What the game tells the player: events (a sheet to read), notices at the bottom right
## (vellum strips that leave on their own) and the news, where every notice stays.

const MODAL_KINDS := ["event", "end"]
const WIDE := 380.0
const MOST := 3            # notices on screen at once
const PHONE_WIDE := 300.0  # phone (270 on a very small one): two short lines under the purse, two notices at most
const KEPT := 200
const ICONS := {"battle": "attack", "conquest": "flag_down", "duel": "duel", "quest": "quest", "influence": "influence", "event": "warn", "end": "crown"}

## The main screen.
var main: Main

var entries: Array = []    # most recent first: {t, title, text, kind, prov}
var fresh := 0             # how many came since the news were last read
var toasts: VBoxContainer
var _list: ShortList       # rows of the open news


## Width of a notice on a phone.
func phone_wide() -> float:
	return 270.0 if main.get_viewport_rect().size.y < 480.0 else PHONE_WIDE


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
	fresh = 0
	main.ask.close("news")
	if is_instance_valid(toasts):
		main.clear_children(toasts)


# --- Where they are --------------------------------------------------------------------------

## Phone: under the purse or at the right, lower where the orders come up; the first spot that
## covers nothing to press, the wider side first.
func _phone_spot() -> Vector2:
	var hud := main.hud
	var org := hud.layer.global_position
	var left := org + Vector2(Hud.PHONE_EDGE, hud.purse.get_rect().end.y + 8.0)
	var at := hud.spot() if main.orders.aim < 0 else main.map.to_screen(main.game.provinces[main.orders.aim].pos)
	if at == Vector2.INF:
		return left
	var end := hud.layer.size.x - Hud.PHONE_EDGE
	var right := Vector2(org.x + end - phone_wide(), left.y)
	var taken: Array[Rect2] = []
	for c: Control in hud.ring.tokens + hud.bench.get_children() + hud.hand.cards + [hud.ring.more, hud.peek, hud.stage.figure, hud.screens, hud.corner.coins, hud.corner.home]:
		if c != null and c.is_visible_in_tree():
			taken.append(c.get_global_rect())
	var sides: Array[Vector2] = [left, right]
	if at.x < (Hud.PHONE_EDGE + end) / 2.0:
		sides.reverse()
	for from: Vector2 in sides:
		for down: int in range(0, 91, 10):
			var r := Rect2(from + Vector2(0, down), toasts.size)
			if not taken.any(func(t: Rect2) -> bool: return t.intersects(r)):
				return r.position
	return sides[0]


## Computer: the room the newest notice takes above the seal, which the enemy cards leave it.
func newest_high() -> float:
	if main.hud.phone or not is_instance_valid(toasts) or toasts.get_child_count() == 0 or main.windows.is_open():
		return 0.0
	return (toasts.get_child(-1) as Control).get_combined_minimum_size().y + 12.0 + UITheme.SP_2


## Notices end above the seal; short messages stay clear of the hand of cards.
func place() -> void:
	if is_instance_valid(toasts):
		if main.hud.phone:
			toasts.size = toasts.get_combined_minimum_size()
			toasts.position = _phone_spot() - (toasts.get_parent() as Control).global_position
			toasts.visible = not main.windows.is_open() and not main.hud.sheet.visible and not main.hud.hand.recruiting
			snack_spot()
			return
		var view := (toasts.get_parent() as Control).size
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
	var under := main.get_viewport_rect().size - main.hud.layer.get_global_rect().end if over_hand else Vector2.ZERO   # a phone's gesture bar
	main.snackbar.low = main.hud.message_low() + under.y if over_hand else 28.0
	var scr := main.windows.current()   # over a screen: at the top, never on its seal
	main.snackbar.top = scr.note_at.y if scr != null and not main.ask.is_open() else -1.0
	main.snackbar.middle = scr.note_at.x if scr != null else 0.5
	if over_hand and main.hud.phone and not main.hud.hand.recruiting:   # between the purse and the rank, clear of the hero
		main.snackbar.top = main.hud.layer.global_position.y + Hud.PHONE_TOP + (0.0 if main.my_turn() else 52.0)   # under whose turn it is
		if main.hud.spot() != Vector2.INF and main.orders.aim < 0 and is_instance_valid(toasts) and not main.hud.sheet.visible:   # orders are out: with the notices, beside them
			var box := toasts.get_global_rect()
			main.snackbar.middle = (box.position.x + phone_wide() / 2.0) / main.get_viewport_rect().size.x
			main.snackbar.top = box.position.y + (box.size.y + 8.0 if toasts.visible and toasts.get_child_count() > 0 else 0.0)
		if main.hud.halt.visible:   # nor on what waits for an answer
			main.snackbar.top = main.hud.layer.global_position.y + main.hud.halt.get_rect().end.y + 8.0
	main.snackbar.clear_left = main.hud.sheet.get_global_rect().end.x if over_hand and main.hud.sheet.visible else 0.0
	main.snackbar.clear_right = WIDE + Hud.EDGE + under.x if over_hand and not main.hud.phone and is_instance_valid(toasts) and toasts.get_child_count() > 0 else 0.0
	if over_hand:   # beside the tiles above the seal
		main.snackbar.clear_right = maxf(main.snackbar.clear_right, main.get_viewport_rect().size.x - main.hud.corner.get_global_rect().position.x)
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
		answers.append(Order.make("target", tr("Voir"), tr("Affiche %s sur la carte.") % main.game.provinces[at].name, func() -> void:
			main.select_province(at, true)
			after.call()))
	answers.append(Order.make("check", tr("Fermer"), tr("Ferme ce message. Il reste dans les nouvelles."), after))
	_keep(p)
	fresh -= 1   # read on its sheet
	main.ask.show(ICONS.get(p.kind, "letter"), str(p.title), "", answers, after, null, "event", 540.0, main.explain.message(p))
	main.sfx.play("notify")


## The last turn is over: the ribbon first, then the crowning.
func _crown(why: String) -> void:
	var g := main.game
	main.end_screen.reason = why
	var won := g.winner == main.acting_house
	main.feedback.ribbon(g.winner, tr("Victoire") if won else tr("Fin de la partie"), tr("%s monte sur le trône d'Almyr") % g.fname(g.winner), "victory" if won else "defeat")
	main.get_tree().create_timer(main.END_BANNER_S).timeout.connect(func() -> void:
		if main.game == g:
			main.windows.open("end"))


## Adds a message to the news; the oldest leave beyond KEPT.
func _keep(p: Dictionary) -> void:
	entries.push_front({"t": main.game.turn, "title": str(p.title), "text": str(p.text), "kind": p.kind, "prov": p.prov})
	fresh += 1
	if entries.size() > KEPT:
		entries.resize(KEPT)


## One notice at the bottom right, also kept in the news. A click shows the place.
func toast(p: Dictionary) -> void:
	_keep(p)
	if is_open():
		fresh = 0
		_fill()
	if not is_instance_valid(toasts):
		return
	while toasts.get_child_count() >= (2 if main.hud.phone else MOST):
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var strip: Control = _pill(p) if main.hud.phone else _strip(p)
	toasts.add_child(strip)
	if main.game != null and not main.hud.phone:
		main.hud.place()   # the enemy cards leave it room
	else:
		place()
	main.fx.fade_in(strip, UITheme.T_SHEET)
	if not p.kind in ["battle", "duel", "conquest"]:   # those have their own sound (TurnFeedback)
		main.sfx.play("notify")
	if main.turns.ai_running and p.prov >= 0:
		main.map.focus(p.prov)


## Phone: what happened, in two short lines; a finger held on it reads the rest, a slide to the left
## drops it, a touch shows the place.
func _pill(p: Dictionary) -> KitButton:
	var b := NoticePill.make(ICONS.get(p.kind, "info"), kind_color(p.kind), str(p.title), str(p.text))
	b.custom_minimum_size.x = phone_wide()
	var gone := func() -> void:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			main.fx.fade_free(b, 0.2)
	b.pressed.connect(func() -> void:
		if p.prov >= 0:
			main.select_province(p.prov, true)
		gone.call())
	Swipe.over(b, [Vector2.LEFT], func(_way: Vector2) -> void: gone.call())
	var tm := Timer.new()
	tm.one_shot = true
	tm.autostart = true
	tm.wait_time = minf(main.settings.toast, 6.0)
	tm.timeout.connect(gone)
	b.add_child(tm)
	return b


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
	var brief := main.explain.message(p, true)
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
	x.tooltip_text = tr("Fermer\nLa notification reste dans les nouvelles.")
	x.pressed.connect(leave)
	head.add_child(x)
	var on_link: Array[bool] = [false]   # a rule word took the click: the strip stays
	var txt := BriefView.make(brief, WIDE - 20.0, 8.0, func(bb: String) -> RichTextLabel:
		var l := main.hints.told(bb)
		l.meta_clicked.connect(func(_m: Variant) -> void: on_link[0] = true)
		return l)
	s.col.add_child(txt)
	if BriefView.leads(brief):   # the result stands for the title
		x.reparent(txt.head)
		head.queue_free()
	s.tooltip_text = tr("%s\n%s Clic droit : fermer.") % [p.title, tr("Clic : voir le lieu.") if p.prov >= 0 else "Clic : fermer."]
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
	GameScreen.text(sheet.col, tr("Nouvelles"), "TitleLabel")
	_list = ShortList.make(0.6, 0, 60.0)
	sheet.col.add_child(_list)
	var foot := GameScreen.row(sheet.col, UITheme.SP_4, BoxContainer.ALIGNMENT_END)
	foot.add_child(CommandTile.make("check", tr("Vider"), func() -> void:
		entries.clear()
		fresh = 0
		_fill()
		main.hud.corner.fill(), tr("Efface cette liste. La chronique, elle, garde tout.")))
	foot.add_child(CommandTile.make("journal", tr("Chronique"), func() -> void:
		close()
		main.windows.open("journal"), tr("Tout ce qui s'est passé depuis le premier tour."), "", "p_journal"))
	foot.add_child(CommandTile.make("close", tr("Fermer"), main.ask.cancel, tr("Revient à la carte.\nRaccourci : Échap")))
	main.ask.lay(sheet, Callable(), "news")
	_fill()
	fresh = 0
	main.hud.corner.fill()


func _fill() -> void:
	if not is_instance_valid(_list):
		return
	main.clear_children(_list.col)
	if entries.is_empty():
		GameScreen.text(_list.col, tr("Aucune nouvelle pour l'instant."), "MutedLabel")
	for i in entries.size():
		_row(entries[i], i < fresh)
	_list.fit()


func _row(n: Dictionary, is_new: bool) -> void:
	if _list.col.get_child_count() > 0:
		GameScreen.rule(_list.col)
	var b := PanelContainer.new()
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.col.add_child(b)
	var h := GameScreen.row(b)
	h.add_child(Mark.sign(ICONS.get(n.kind, "info"), 24.0))
	var v := GameScreen.column(h, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameScreen.text(v, n.title, "StrongLabel")
	var txt := main.hints.told(Icons.rich(Widgets.lore(str(n.text).replace("[", "[lb]").replace("\n", " ")), 17, true))
	txt.theme_type_variation = "NoteRich"
	v.add_child(txt)
	var side := GameScreen.column(h, 0)
	GameScreen.line(side, "Tour %d" % n.t, "SmallLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if is_new:
		GameScreen.line(side, "nouveau", "SectionLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if n.prov >= 0:
		var at: int = n.prov
		var see := Mark.sign("target", 24.0, tr("Voir\n%s sur la carte.") % main.game.provinces[at].name).linked(func() -> void:
			close()
			main.select_province(at, true))
		h.add_child(see)
