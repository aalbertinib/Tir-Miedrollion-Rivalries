class_name Hud
extends RefCounted
## What lies on the map during a game: purse and herald at the top left, track of turns at
## the top, banners at the top right, sheet of the place chosen; on the map itself the hero
## chosen, the ring of orders above and the company cards below; line of heroes at the
## bottom, end-of-turn seal at the bottom right. Places everything for the window's size and tells the map which part stays free.

const EDGE := 24.0
const PHONE_EDGE := 16.0   # phone: from the side of the screen, and from its top
const PHONE_SIDE := 2.0    # phone: the capital and the heroes, against the side
const PHONE_TOP := 10.0
const PHONE_REACH := 0.58  # phone: scale of what lies round the hero
const TINY := 460.0        # phone: under this height of the canvas, very small
const CLEAR := 14.0        # phone: between the cards and what stands at the bottom
const MESSAGE := 84.0      # height kept for a short message above the line of heroes

## The main screen.
var main: Main
var layer: Control         # what H hides
var alone := false         # H: the map and nothing else
var small := false         # small window: fewer banners, smaller cards
var phone := false         # phone in landscape: smaller still
var purse: Purse
var track: TurnTrack
var banners: RankBanners
var herald: Herald
var sheet: PlaceSheet
var foes: FoeCards
var bench: HeroBench
var hand: CompanyHand
var ring: OrderRing
const CRAMPED := 120.0   # « Cachés » mode: room for the orders below this, in px, follows instead
const SLACK_PX := 160.0   # « Cachés » mode: the orders follow the hero this far past their place before they fade
var _cmd_frame := -1
var _cmd_alpha := 1.0
var _cmd_last := Vector3.ZERO
var _cmd_key := []
var _cmd_fresh := true   # just chosen: shown in place until the camera moves
var veil: HeroVeil
var stage: HeroStage
var turns: HeroTurns      # from one hero of the region to the next
var corner: TurnCorner
var halt: HaltNotice
var screens: ScreenBar
var in_row := false        # phone: the capital and the heroes lie in a row, else in a column
var pill: RankPill         # phone: Prestige and rank, instead of the banners
var peek: PeekLine         # phone: what is chosen, on one line
var shut: HeroTurns.Arrow  # phone: closes the open sheet, on its corner
var more: MoreOrders       # phone: the orders behind « Plus »
var sheet_open := false    # phone: the sheet of what is chosen is open
var _sheet_of := []        # phone: what it was opened on
var _cams: Array[Rect2] = []   # phone: cameras, in the layer
var _hidden: Button        # the only thing left when H hides the rest
var _was_hero := -1   # phone: the hero shown last and where
var _was_at := -1


func _init(m: Main) -> void:
	main = m


func build(parent: Control) -> void:
	alone = false
	layer = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	phone = GameScreen.is_phone(main.get_viewport_rect().size)
	small = phone or GameScreen.is_compact(main.get_viewport_rect().size)
	sheet_open = false
	layer.add_child(MapShade.new())
	veil = HeroVeil.new(main)
	stage = HeroStage.new(main)
	turns = HeroTurns.new(main)
	ring = OrderRing.new(main)
	hand = CompanyHand.new(main)
	purse = Purse.new(main)
	herald = Herald.new(main)
	track = TurnTrack.new(main)
	banners = RankBanners.new(main)
	sheet = PlaceSheet.new(main)
	foes = FoeCards.new(main)
	bench = HeroBench.new(main)
	corner = TurnCorner.new(main)
	halt = HaltNotice.new(main)
	screens = ScreenBar.new(main)
	for c: Control in [veil, stage, ring, hand, turns, foes, purse, herald, track, banners, bench, corner, screens, sheet, halt]:
		layer.add_child(c)
	if phone:
		_build_phone()
	for c: Control in [sheet, foes, herald, halt]:
		UITheme.keep_fitted(c, place)
	_hidden = Button.new()
	_hidden.theme_type_variation = "ChipButton"
	_hidden.icon = Icons.tex("hide", 20, Color.WHITE)
	_hidden.text = tr("%s : réafficher") % Keybinds.first_label("hide")
	_hidden.tooltip_text = tr("Carte seule\nL'interface est masquée. Cliquez pour la réafficher.")
	_hidden.focus_mode = Control.FOCUS_NONE
	_hidden.pressed.connect(show_all.bind(true))
	_hidden.visible = false
	parent.add_child(_hidden)
	parent.resized.connect(place)
	place()


## Phone: the hero, their orders and cards on the map, as on a computer; at the edges only the
## heroes, the purse, the rank and the seal; one sheet at a time.
func _build_phone() -> void:
	pill = RankPill.new(main)
	peek = PeekLine.new(main)
	more = MoreOrders.new(main)
	shut = HeroTurns.Arrow.new("close")
	shut.say(tr("Fermer"), tr("Ferme cette fiche."))
	shut.pressed.connect(open_sheet.bind(false))
	for c: Control in [pill, peek, more, corner.home, corner.menu, corner.undo, corner.coins, corner.fast]:
		layer.add_child(c)
	screens.take_news(corner.news)
	layer.move_child(more, -1)
	for c: Control in [foes, herald, track, banners]:
		c.visible = false
	layer.move_child(sheet, -1)
	layer.add_child(shut)
	layer.move_child(turns, -1)
	layer.move_child(halt, -1)


## The canvas crossed the phone's height (a folding screen opened): the Hud is built anew.
func _rebuild() -> void:
	if main.game == null or not is_instance_valid(layer) or not layer.is_inside_tree() or phone == GameScreen.is_phone(main.get_viewport_rect().size):
		return   # left meanwhile, or asked twice
	var parent := layer.get_parent() as Control
	parent.resized.disconnect(place)
	for c: Control in [layer, _hidden]:
		parent.remove_child(c)
		c.queue_free()
	build(parent)
	parent.move_child(layer, 0)
	main.refresh()
	if main.tutorial.running():   # its targets were those of the old Hud
		main.tutorial.set_steps(main.learn.steps())


## Phone: another house plays by itself, the screen is left to the map.
func away() -> bool:
	return main.turns.ai_running or not (main.my_turn() or main.game.over)


func open_sheet(on: bool) -> void:
	sheet_open = on
	if phone:   # « Plus » only exists there
		more.open = false
	main.sfx.play("select")
	main.refresh()


## Phone: « Plus »; the hero or place glides beside the list.
func open_more(on: bool) -> void:
	sheet_open = false
	more.open = on
	main.sfx.play("select")
	main.refresh()
	main.map.focus(place_chosen())


## What a player holding a phone sees of their Prestige.
func prestige_mark() -> Control:
	return pill if phone else banners.by_house.get(main.acting_house)


func _fill_phone() -> void:
	var now := [main.sel_kind, main.sel_hero if main.sel_kind == "hero" else main.sel_prov]
	if now != _sheet_of:
		_sheet_of = now
		sheet_open = false
		more.open = false
	purse.fill()
	pill.fill()
	sheet.fill()
	stage.fill()
	hand.fill()
	corner.fill()
	bench.fill()
	ring.fill()
	peek.fill()
	turns.fill()
	screens.fill()
	shut.visible = sheet.visible and not sheet.recap
	var quiet := main.turns.ai_running
	for c: Control in [purse, pill, bench]:
		c.visible = not quiet and not (c == bench and hand.recruiting) and not (c == purse and more.visible and small)
	corner.home.visible = corner.home.visible and bench.visible
	if hand.recruiting:
		corner.seal.visible = false
		corner.coins.visible = false
		corner.undo.visible = false
	elif main.mode != "":   # « Annuler » and « Voyager » take the seal's place
		corner.seal.visible = false
		corner.coins.visible = false
		corner.undo.visible = false
	place()


## Phone: left edge of what must stay clear of a camera on the left.
func clear_x() -> float:
	var x := PHONE_EDGE
	for c in _cams:
		if c.position.x < layer.size.x / 2.0:
			x = maxf(x, c.end.x + 8.0)
	return x


func _place_phone(v: Vector2) -> void:
	_cams.clear()
	for c in Platform.cutouts(main.get_viewport()):
		_cams.append(Rect2(c.position - layer.global_position, c.size))
	var e := PHONE_EDGE
	purse.reset_size()
	purse.position = Vector2(e, PHONE_TOP)
	corner.menu.size = corner.menu.get_combined_minimum_size()
	corner.menu.position = Vector2(v.x - e - corner.menu.size.x, PHONE_TOP)
	pill.reset_size()
	pill.position = Vector2(corner.menu.position.x - 10.0 - pill.size.x, PHONE_TOP)
	corner.size = corner.get_combined_minimum_size()
	corner.position = v - corner.size - Vector2(e, 6.0)
	corner.coins.reset_size()
	corner.coins.position = Vector2(v.x - e - 10.0 - corner.coins.size.x, corner.position.y - 10.0 - corner.coins.size.y)
	corner.undo.size = corner.undo.get_combined_minimum_size()
	corner.undo.position = Vector2(corner.coins.position.x - 24.0 - corner.undo.size.x, corner.coins.get_rect().get_center().y - corner.undo.size.y / 2.0)
	corner.fast.size = corner.fast.get_combined_minimum_size()
	corner.fast.position = v - corner.fast.size - Vector2(e, 6.0)
	var seal := corner.seal.get_combined_minimum_size().x   # hidden or not: the row never moves
	var right := v.x - e - seal - ScreenBar.GAP
	screens.stand(Vector2(right, v.y - 8.0), right - e - HeroBench.TILE - 2.0 * CLEAR - 2.0 * (OrderRing.WIDE_FULL + 30.0), corner.news)
	corner.count_news()
	_stand_heroes(v.y - 8.0)
	hand.place(Rect2(Vector2.ZERO, v))
	more.reset_size()
	more.position = Vector2(v.x - e - more.size.x, maxf(corner.menu.get_rect().end.y + 6.0, corner.position.y - 8.0 - more.size.y))
	sheet.reset_size()
	var top := purse.position.y + Purse.PILL + 10.0
	var k := clampf((sheet_low() - top) / maxf(sheet.size.y, 1.0), 0.55, 1.0)
	sheet.scale = Vector2.ONE * k
	sheet.position = Vector2(clear_x() if in_row else maxf(e + HeroBench.TILE + 18.0, corner.home.get_rect().end.x + 6.0), top)   # column: past the name of the capital
	shut.position = (sheet.position + Vector2(sheet.size.x * k, 0.0) - shut.size * Vector2(0.6, 0.4)).round()
	halt.reset_size()
	halt.position = Vector2(roundf((v.x - halt.size.x) / 2.0), 64.0)
	ring.refit()
	peek.follow()
	main.sync_view_offset()
	main.notifs.place()


## Phone: the capital, then the heroes, on the line of the row of screens, without their names
## where the cards leave less room; on a very small phone the heroes stand above the capital.
func _stand_heroes(low: float) -> void:
	var home := corner.home
	var side := -layer.global_position.x if not _cams.is_empty() else 0.0   # beside a known camera the edge itself is free
	var x := side
	for cam in _cams:   # in that corner: the row starts past it
		if cam.position.x < side + 80.0 and cam.end.y > low - home.get_combined_minimum_size().y - 4.0:
			x = cam.end.x + 4.0
	var from := x + (home.get_combined_minimum_size().x if home.visible else 0.0)
	var room := screens.position.x - from - 2.0 * CLEAR
	in_row = layer.get_viewport_rect().size.y >= TINY and HeroBench.GAP + bench.name_all(false) + CompanyHand.LEAST <= room
	home.lean = not in_row
	home.queue_redraw()
	if in_row:
		home.size = home.get_combined_minimum_size()
		home.position = Vector2(x, low - home.size.y).round()
		bench.lie(from + HeroBench.GAP, home.position.y + home.side, HeroBench.GAP)   # faces alone, level with the tile of the capital
		return
	bench.name_all(false)
	x = side + PHONE_SIDE
	home.size = home.get_combined_minimum_size()
	home.position = Vector2(x, low - home.size.y).round()
	var gap := HeroBench.GAP
	while gap > HeroBench.GAP_LEAST and _camera_on(x, gap) != Rect2():
		gap -= 1.0
	var cam := _camera_on(x, gap)
	if cam != Rect2():   # no room below it: the whole column goes beside it, evenly spaced
		gap = HeroBench.GAP
		x = roundf(cam.end.x + 4.0)
		home.position.x = x
	bench.stand(x, _heroes_low(gap), gap)


func _heroes_low(gap: float) -> float:
	return corner.home.position.y - gap if corner.home.visible else corner.home.position.y + corner.home.side


## Phone: the camera that a column at x, its heroes `gap` apart, would lie on (empty: none).
## A few px of its box are let go: the lens is round.
func _camera_on(x: float, gap: float) -> Rect2:
	var top := _heroes_low(gap) - bench.tall(gap)
	var box := Rect2(x, top, HeroBench.TILE, corner.home.position.y + corner.home.side - top)
	for cam in _cams:
		if cam.grow(-4.0).intersects(box):
			return cam
	return Rect2()


## Phone: right end of what stands at the bottom left.
func left_end() -> float:
	return bench.get_rect().end.x if in_row else maxf(PHONE_EDGE, corner.home.position.x + 4.0) + HeroBench.TILE


## Phone: how low an open sheet goes.
func sheet_low() -> float:
	return (corner.home.position.y if in_row else layer.size.y) - 8.0


## Every part follows the game and the selection.
func fill() -> void:
	if phone:
		_fill_phone()
		_follow()
		return
	purse.fill()
	herald.fill()
	track.fill()
	banners.fill()
	sheet.fill()
	foes.fill()
	stage.fill()
	hand.fill()
	ring.fill()
	corner.fill()
	bench.fill()
	turns.fill()
	screens.fill()
	place()


## Phone: a hero sent elsewhere (journey, lost duel) stays in view, with their orders.
func _follow() -> void:
	var at := place_chosen() if main.sel_kind == "hero" else -1
	if at >= 0 and main.sel_hero == _was_hero and at != _was_at and main.map != null and not main.turns.ai_running:
		main.map.focus(at)
	_was_hero = main.sel_hero if at >= 0 else -1
	_was_at = at


## H: the map alone, or everything back.
func show_all(on: bool) -> void:
	alone = not on
	_hidden.visible = alone
	step_aside(main.windows.is_open())
	stage.fill()   # the hero chosen goes back among the figures of the map
	place()


## An open screen takes the whole table.
func step_aside(on: bool) -> void:
	if is_instance_valid(layer):
		layer.visible = not alone and not on
	main.feedback.step_aside(on)


## Positions for the window's size.
func place() -> void:
	if not is_instance_valid(layer) or not layer.is_inside_tree():
		return
	var v := layer.size
	small = GameScreen.is_compact(v)
	CompanyHand.small_k = 0.56 if phone else 0.7
	_hidden.reset_size()
	_hidden.position = v - _hidden.size - Vector2(EDGE, EDGE)
	if phone != GameScreen.is_phone(main.get_viewport_rect().size) and main.game != null:
		_rebuild.call_deferred()
		return
	if phone:
		_place_phone(v)
		return
	purse.reset_size()
	purse.position = Vector2(12, 8) if small else Vector2(EDGE, 14)
	herald.reset_size()
	herald.position = Vector2(purse.position.x + 4.0, purse.position.y + purse.size.y + 8.0)
	track.small = small
	track.size = track.get_combined_minimum_size()
	track.position = Vector2(roundf((v.x - track.size.x) / 2.0) if small else 385.0 + (v.x - 1600.0) / 2.0, 0)
	banners.place(v, small)
	corner.small = small
	corner.reset_size()
	corner.position = v - corner.size - Vector2(EDGE * (0.4 if small else 1.0), 10)
	var left := 12.0 if small else EDGE
	screens.vertical = small   # a small window: a column on the left edge, the heroes beside it
	screens.reset_size()
	left += screens.size.x + UITheme.SP_4
	bench.fit(corner.position.x - 24.0 - left)
	bench.position = Vector2(bench.seat(v.x, corner.position.x - 24.0, left), v.y - bench.size.y - (8.0 if small else 14.0))
	screens.position = Vector2(12.0 if small else EDGE, v.y - (8.0 if small else 14.0) - screens.size.y)
	sheet.reset_size()
	sheet.position = Vector2(12.0 if small else EDGE, herald.position.y + 40.0)
	hand.place(Rect2(12.0, 0, corner.position.x - 24.0, bench.position.y))
	foes.reset_size()
	var top := banners.bottom() + 16.0
	var floor_y := corner.position.y - 8.0 - main.notifs.newest_high()
	while foes.visible and top + foes.size.y > floor_y and foes.tighten():
		foes.reset_size()
	foes.position = Vector2(v.x - foes.size.x - EDGE, top)
	ring.refit()
	halt.reset_size()
	halt.position = Vector2(roundf((v.x - halt.size.x) / 2.0), 110.0)
	if main.map:
		seat_banner()
	main.sync_view_offset()
	main.notifs.place()


## Part of the window where the map shows: what is chosen is centred there. Never negative.
func free_rect() -> Rect2:
	var v := layer.size if is_instance_valid(layer) and layer.size.x > 0.0 else main.get_viewport_rect().size
	if not is_instance_valid(layer) or alone:
		return Rect2(Vector2.ZERO, v)
	if phone:
		var from := sheet.position.x + sheet.size.x * sheet.scale.x if sheet.visible else clear_x()
		if hand.recruiting or main.mode != "":
			return _between(Vector2(from, 64.0), v - Vector2(20.0, hand.tall() + 8.0 if hand.recruiting else 96.0))
		if not in_row:
			from = maxf(from, left_end())
		var till := v.x - more.position.x + 4.0 if more.visible else 90.0
		if not sheet.visible and _beside_row():   # centred where the most cards clear the row of screens: the same whatever is chosen
			till = maxf(till, v.x - 2.0 * _cards_till(hand.widest()) + from)
		return _between(Vector2(from, 10.0), v - Vector2(till, 39.0))   # orders above, cards below: the place a little high
	var left := (sheet.get_minimum_size().x if sheet.visible else 0.0) + EDGE
	var top := track.size.y + 12.0
	var low := (150.0 if small else 200.0)
	return _between(Vector2(left, top), v - Vector2(120.0 if small else 200.0, low))


## Rectangle between two corners, 1 px at least where they cross (panels larger than the canvas).
func _between(from: Vector2, to: Vector2) -> Rect2:
	var end := to.max(Vector2.ONE)
	var at := from.min(end - Vector2.ONE)
	return Rect2(at, end - at)


## Scale of what lies around the place chosen.
func reach() -> float:
	return PHONE_REACH if phone else 0.72 if small else 1.0


## Scale of the hero's figure and base: follows the map's zoom (1 at the zoom a choice brings the map to), within readable limits.
func stage_k() -> float:
	if main.map == null:
		return reach()
	return reach() * clampf(main.map.zoom / MapView.SEL_ZOOM, 0.6, 1.3)


## Province chosen, or the chosen hero's (-1: none).
func place_chosen() -> int:
	if main.sel_kind == "hero":
		return main.game.hero(main.sel_hero).get("prov", -1)
	return main.sel_prov


## Opacity of the orders and cards (« Cachés pendant le mouvement » only): they follow the hero
## while they keep their place around it. Once a camera move would push them off it (edge, bars,
## notices) they fade out and stay out, even when the camera stops, until a pan or zoom lets them
## fit there again. Choosing a place or a hero shows them (in place) until the camera moves.
func commands_alpha() -> float:
	var now := Engine.get_process_frames()
	if now == _cmd_frame or main.map == null:
		return _cmd_alpha
	_cmd_frame = now
	var dt := main.map.get_process_delta_time()
	var board := main.map.board
	var cam := Vector3(board.position.x, board.position.y, board.scale.x * 400.0)
	var key := [main.sel_kind, main.sel_hero, place_chosen()]
	if key != _cmd_key:
		_cmd_key = key
		_cmd_fresh = true
	if cam.distance_to(_cmd_last) > 0.5:
		_cmd_fresh = false
	_cmd_last = cam
	var target := 1.0
	if main.settings.cmd_follow == "fade" and main.mode == "" and not hand.recruiting and place_chosen() >= 0 and not _cmd_fresh:
		var at := spot()
		if not Rect2(Vector2.ZERO, layer.size).has_point(at) or (_pushed() and not _cramped()):
			target = 0.0
	if stage.ghost != Vector2.INF:   # the hero is carried: the map alone
		target = 0.0
	_cmd_alpha = target if not main.settings.anim else move_toward(_cmd_alpha, target, dt / 0.18)
	return _cmd_alpha


## Screen point of the place chosen, exactly where the map puts it (Vector2.INF: none).
func spot() -> Vector2:
	var p := place_chosen()
	if p < 0 or main.map == null:
		return Vector2.INF
	return main.map.to_screen(main.game.provinces[p].pos)


## Screen point the orders and cards lie around: the place chosen, kept far enough
## from the edges for all of them.
func focus_point() -> Vector2:
	var p := place_chosen()
	if p < 0 or main.map == null:
		return Vector2.INF
	if main.settings.cmd_follow == "stuck":
		return spot()   # orders and cards leave the screen with the hero
	if main.settings.cmd_follow == "fade" and not _pushed() and not (phone and _cmd_fresh):
		return _in_view(spot())   # a little past their place: still on the hero, unshifted
	return _in_view(_held_point(p))


## A ring wider than the room above (many foes to attack): its top orders stay on screen.
func _in_view(at: Vector2) -> Vector2:
	if phone or at == Vector2.INF:
		return at
	var spot_y := at.y
	at.y = maxf(at.y, ring.radius() + OrderRing.side(small) / 2.0 + 4.0)
	return at if at.y - spot_y < SLACK_PX else Vector2(at.x, spot_y)


## « Cachés » mode: true when the hero's spot lies where the orders and cards cannot follow it. Towards the
## notices and the line of heroes (right, low) they never go; away from them (left, top) they go SLACK_PX on.
func _pushed() -> bool:
	var b := room_for(place_chosen())
	var at := spot()
	var over := Vector2(maxf(at.x - b.end.x, 0.0), maxf(at.y - b.end.y, 0.0))
	var under := Vector2(maxf(b.position.x - at.x, 0.0), maxf(b.position.y - at.y, 0.0))
	return over.length() > 6.0 or under.length() > (10.0 if phone else SLACK_PX)


## A small window: the room for the orders is too short for the hero to move in it, so they
## keep to its edge (as when following) and fade only once the hero leaves the screen.
func _cramped() -> bool:
	var b := room_for(place_chosen())
	return b.size.y < CRAMPED or b.size.x < CRAMPED


## The place chosen kept far enough from the edges for the orders and cards.
func _held_point(p: int) -> Vector2:
	var b := room_for(p)
	return main.map.to_screen(main.game.provinces[p].pos).clamp(b.position, b.end)


## Phone: how far right the middle of cards `wide` across goes, clear of the row of screens.
func _cards_till(wide: float) -> float:
	return screens.position.x - CLEAR - wide / 2.0


## Phone: the cards lie left of the row of screens; a narrow, tall screen has them above it.
func _beside_row() -> bool:
	return _cards_till(hand.widest()) >= (PHONE_SIDE if in_row else left_end()) + OrderRing.WIDE_FULL + 30.0


## Where the orders and cards may lie around a point (p: place chosen).
func room_for(p: int) -> Rect2:
	var k := reach()
	if phone:
		var side := ring.reach_x() + 30.0
		var from := (sheet.position.x + sheet.size.x * sheet.scale.x if sheet.visible else PHONE_SIDE if in_row else left_end()) + side
		if in_row and not sheet.visible:   # cards clear of the heroes
			from = maxf(from, left_end() + CLEAR + hand.wide() / 2.0)
		var high := ring.radius() + 24.0
		var under := HeroStage.CARDS_Y * k + CompanyHand.LIFT + UnitCard.FULL.y * CompanyHand.zoom(true) + 4.0
		var till := (more.position.x if more.visible else layer.size.x - PHONE_EDGE) - side
		if more.visible:   # cards and the arrows beside the name clear of « Plus »
			till = minf(till, more.position.x - 10.0 - hand.wide() / 2.0 - 40.0)
		else:   # cards clear of the Actions left
			till = minf(till, corner.coins.position.x - 18.0 - hand.wide() / 2.0)
			till = minf(till, pill.position.x - (150.0 if ring.full() else 128.0))
			if _beside_row():
				till = minf(till, _cards_till(hand.wide()))
			else:
				under += layer.size.y - screens.position.y
		from = maxf(from, minf(purse.get_rect().end.x + (150.0 if ring.full() else 118.0), till))   # the counters at the top clear the purse
		return Rect2(from, high, maxf(0.0, till - from), maxf(0.0, layer.size.y - under - high))
	var left := (sheet.position.x + sheet.size.x if sheet.visible else 0.0) + ring.radius() + 55.0
	var right := minf(corner.position.x - 190.0 * k, layer.size.x - EDGE - Notifications.WIDE - hand.wide() / 2.0 - 8.0)   # cards clear of the notices
	if foes.visible:   # no order under their cards
		right = minf(right, foes.position.x - ring.radius() - 45.0)
	right = maxf(left, right)
	var top := track.size.y + ring.radius() + OrderRing.side(small) / 2.0 + 8.0 - 15.0 * k
	var floor_y := bench.position.y - MESSAGE
	var low := maxf(top, floor_y - HeroStage.CARDS_Y * k - UnitCard.FULL.y * CompanyHand.zoom(small) - CompanyHand.LIFT)
	return Rect2(left, top, right - left, low - top)


## « Recruter »: the hand of cards becomes the companies this place can raise.
func open_recruit() -> void:
	sheet_open = false
	hand.recruiting = true
	main.refresh()


## Where the map writes its prompt: above the seal while aiming, else in the room kept
## under the cards, beside the seal.
func seat_banner() -> void:
	var v := layer.size
	if phone:
		main.map.banner_bottom = 100.0
		main.map.banner_right = v.x
		return
	var aiming := main.mode != ""
	main.map.banner_bottom = v.y - (minf(bench.position.y, corner.position.y) if aiming else bench.position.y) + (12.0 if aiming else 8.0)
	main.map.banner_right = v.x if aiming else corner.position.x


## Room a short message leaves at the bottom: the line of heroes, or the recruiting hand.
func message_low() -> float:
	if phone:
		return hand.tall() + 8.0 if hand.recruiting else 70.0 if main.mode != "" else 24.0
	if ring.stop.visible:   # over the prompt of the march aimed
		return layer.size.y - ring.stop.position.y + 10.0
	var top := bench.position.y
	if hand.recruiting:
		top -= hand.tall()
	elif main.map.banner.visible:
		top = main.map.banner.position.y
	return layer.size.y - top + 8.0


## Bottom of the enemy cards, 0 without any.
func foes_low() -> float:
	return foes.position.y + foes.size.y if foes.visible else 0.0


## Parts of the window taken by menus the messages must not cover.
func corner_top() -> float:
	if phone:
		return corner.coins.position.y - 6.0
	return corner.position.y
