class_name Hud
extends RefCounted
## What lies on the map during a game: purse and herald at the top left, track of turns at
## the top, banners at the top right, sheet of the place chosen, ring of orders around it,
## heroes at the bottom left, company cards at the bottom, end-of-turn seal at the bottom
## right. Places everything for the window's size and tells the map which part stays free.

const EDGE := 24.0

## The main screen.
var main: Main
var layer: Control         # what H hides
var alone := false         # H: the map and nothing else
var small := false         # small window: fewer banners, smaller cards
var purse: Purse
var track: TurnTrack
var banners: RankBanners
var herald: Herald
var sheet: PlaceSheet
var foes: FoeCards
var bench: HeroBench
var hand: CompanyHand
var ring: OrderRing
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
	for c: Control in [ring, hand, foes, purse, herald, track, banners, bench, corner, sheet, halt]:
		layer.add_child(c)
	for c: Control in [sheet, hand, foes, herald, halt]:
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
	foes.fill()
	bench.fill()
	hand.fill()
	ring.fill()
	corner.fill()
	place()


## H: the map alone, or everything back.
func show_all(on: bool) -> void:
	alone = not on
	_hidden.visible = alone
	step_aside(main.windows.is_open())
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
	bench.reset_size()
	bench.position = Vector2(0, v.y - bench.size.y)
	corner.small = small
	corner.reset_size()
	corner.position = v - corner.size - Vector2(EDGE * (0.4 if small else 1.0), 10)
	sheet.reset_size()
	sheet.position = Vector2(12.0 if small else EDGE, herald.position.y + 40.0)
	hand.place(Rect2(bench.size.x + 12.0, 0, corner.position.x - bench.size.x - 24.0, v.y))
	foes.reset_size()
	foes.position = Vector2(v.x - foes.size.x - EDGE, banners.bottom() + 16.0)
	ring.refit()
	halt.reset_size()
	halt.position = Vector2(roundf((v.x - halt.size.x) / 2.0), 110.0)
	if main.map:
		main.map.banner_bottom = 190.0 if small else 240.0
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
	return Rect2(left, top, v.x - left - (120.0 if small else 200.0), v.y - top - low)


## « Recruter »: the hand of cards becomes the companies this place can raise.
func open_recruit() -> void:
	hand.recruiting = true
	main.refresh()


## Parts of the window taken by menus the messages must not cover.
func corner_top() -> float:
	return corner.position.y
