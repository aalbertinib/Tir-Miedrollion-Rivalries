class_name Hud
extends RefCounted
## What lies on the map during a game: purse and herald at the top left, track of turns at
## the top, banners at the top right, sheet of the place chosen; on the map itself the hero
## chosen, the ring of orders above and the company cards below; line of heroes at the
## bottom, end-of-turn seal at the bottom right. Places everything for the window's size and tells the map which part stays free.

const EDGE := 24.0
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
const SLACK_PX := 160.0   # « Cachés » mode: the orders follow the hero this far past their place before they fade
var _cmd_frame := -1
var _cmd_alpha := 1.0
var _cmd_last := Vector3.ZERO
var _cmd_key := []
var _cmd_fresh := true   # just chosen: shown in place until the camera moves
var stage: HeroStage
var corner: TurnCorner
var halt: HaltNotice
var _hidden: Button        # the only thing left when H hides the rest


func _init(m: Main) -> void:
	main = m


func build(parent: Control) -> void:
	alone = false
	layer = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	layer.add_child(MapShade.new())
	stage = HeroStage.new(main)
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
	for c: Control in [stage, ring, hand, foes, purse, herald, track, banners, bench, corner, sheet, halt]:
		layer.add_child(c)
	for c: Control in [sheet, foes, herald, halt]:
		UITheme.keep_fitted(c, place)
	_hidden = Button.new()
	_hidden.theme_type_variation = "ChipButton"
	_hidden.icon = Icons.tex("hide", 20, Color.WHITE)
	_hidden.text = "%s : réafficher" % Keybinds.first_label("hide")
	_hidden.tooltip_text = "Carte seule\nL'interface est masquée. Cliquez pour la réafficher."
	_hidden.focus_mode = Control.FOCUS_NONE
	_hidden.pressed.connect(show_all.bind(true))
	_hidden.visible = false
	parent.add_child(_hidden)
	parent.resized.connect(place)
	place()


## Every part follows the game and the selection.
func fill() -> void:
	purse.fill()
	herald.fill()
	track.fill()
	banners.fill()
	sheet.fill()
	if phone and hand.recruiting:
		sheet.visible = false   # the hand takes the whole width there is
	foes.fill()
	stage.fill()
	hand.fill()
	ring.fill()
	corner.fill()
	bench.fill()
	place()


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
	phone = GameScreen.is_phone(v)
	CompanyHand.small_k = 0.58 if phone else 0.7
	_hidden.reset_size()
	_hidden.position = v - _hidden.size - Vector2(EDGE, EDGE)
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
	bench.fit(corner.position.x - 24.0 - left)
	bench.position = Vector2(bench.seat(v.x, corner.position.x - 24.0, left), v.y - bench.size.y - (8.0 if small else 14.0))
	sheet.reset_size()
	sheet.position = Vector2(12.0 if small else EDGE, herald.position.y + 40.0)
	hand.place(Rect2(12.0, 0, corner.position.x - 24.0, bench.position.y))
	foes.reset_size()
	var top := banners.bottom() + 16.0
	var k := clampf((corner.position.y - 6.0 - top) / maxf(foes.size.y, 1.0), 0.5, 1.0) if phone else 1.0
	foes.scale = Vector2.ONE * k
	foes.position = Vector2(v.x - foes.size.x * k - EDGE, top)
	ring.refit()
	halt.reset_size()
	halt.position = Vector2(roundf((v.x - halt.size.x) / 2.0), 110.0)
	if main.map:
		seat_banner()
	main.sync_view_offset()
	main.notifs.place()


## Part of the window where the map shows: what is chosen is centred there.
func free_rect() -> Rect2:
	var v := layer.size if is_instance_valid(layer) and layer.size.x > 0.0 else main.get_viewport_rect().size
	if not is_instance_valid(layer) or alone:
		return Rect2(Vector2.ZERO, v)
	var left := (sheet.get_minimum_size().x if sheet.visible else 0.0) + EDGE
	var top := track.size.y + 12.0
	var low := (150.0 if small else 200.0)
	if ring.docked():   # what is chosen sits high enough for its cards over the counters
		low = v.y - ring.dock_top() + HeroStage.CARDS_Y * reach() + UnitCard.FULL.y * CompanyHand.zoom(small) - 40.0
	return Rect2(left, top, v.x - left - (120.0 if small else 200.0), v.y - top - low)


## Scale of what lies around the place chosen.
func reach() -> float:
	return 0.6 if phone else 0.72 if small else 1.0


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
		if not Rect2(Vector2.ZERO, layer.size).has_point(at) or _pushed():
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
	if main.settings.cmd_follow == "fade" and not _pushed():
		return spot()   # a little past their place: still on the hero, unshifted
	return _held_point(p)


## « Cachés » mode: true when the hero's spot lies where the orders and cards cannot follow it. Towards the
## notices and the line of heroes (right, low) they never go; away from them (left, top) they go SLACK_PX on.
func _pushed() -> bool:
	var b := _room(place_chosen())
	var at := spot()
	var over := Vector2(maxf(at.x - b.end.x, 0.0), maxf(at.y - b.end.y, 0.0))
	var under := Vector2(maxf(b.position.x - at.x, 0.0), maxf(b.position.y - at.y, 0.0))
	return over.length() > 6.0 or under.length() > SLACK_PX


## The place chosen kept far enough from the edges for the orders and cards.
func _held_point(p: int) -> Vector2:
	var b := _room(p)
	return main.map.to_screen(main.game.provinces[p].pos).clamp(b.position, b.end)


## Where the orders and cards may lie around a point (p: place chosen).
func _room(p: int) -> Rect2:
	var k := reach()
	var left := (sheet.position.x + sheet.size.x if sheet.visible else 0.0) + ring.radius() + 55.0
	var right := minf(corner.position.x - 190.0 * k, layer.size.x - EDGE - Notifications.WIDE - hand.wide() / 2.0 - 8.0)   # cards clear of the notices
	if foes.visible:   # no order under their cards
		right = minf(right, foes.position.x - ring.radius() - 45.0)
	right = maxf(left, right)
	var top := track.size.y + ring.radius() + OrderRing.side(small) / 2.0 + 8.0 - 15.0 * k
	var floor_y := ring.dock_top() - 6.0 if ring.docked() else bench.position.y - MESSAGE
	var low := maxf(top, floor_y - HeroStage.CARDS_Y * k - UnitCard.FULL.y * CompanyHand.zoom(small) - CompanyHand.LIFT)
	return Rect2(left, top, right - left, low - top)


## « Recruter »: the hand of cards becomes the companies this place can raise.
func open_recruit() -> void:
	hand.recruiting = true
	main.refresh()


## Where the map writes its prompt: above the seal while aiming, else in the room kept
## under the cards, beside the seal.
func seat_banner() -> void:
	var v := layer.size
	var aiming := main.mode != ""
	main.map.banner_bottom = v.y - (minf(bench.position.y, corner.position.y) if aiming else bench.position.y) + (12.0 if aiming else 8.0)
	main.map.banner_right = v.x if aiming else corner.position.x


## Room a short message leaves at the bottom: the line of heroes, or the recruiting hand.
func message_low() -> float:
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
	return foes.position.y + foes.size.y * foes.scale.y if foes.visible else 0.0


## Parts of the window taken by menus the messages must not cover.
func corner_top() -> float:
	return corner.position.y
