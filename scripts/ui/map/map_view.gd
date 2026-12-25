class_name MapView
extends Control
## Displays the board map, the province names (one Label each), the
## companies and the heroes, and returns the clicks. Zoom (wheel, +/−), drag
## to pan the map, arrows/ZQSD, F or double-click on empty space for the
## overview, Origine for the player's capital, C for the chosen province.
signal province_clicked(id: int)
signal hero_clicked(id: int)       # figure of a hero of ready_pid
signal hovered(id: int)            # hovered province (-1: none)
signal quest_clicked(prov: int)    # medallion of a quest
signal quest_hovered(prov: int)    # the mouse comes on a medallion (-1: leaves it)
signal cancel_requested           # right click without dragging
signal home_requested             # Origine or « Capitale » button
signal mode_changed(m: String)     # map mode key: main saves it

var game: Game
var selected := -1
var reach := {}        # reachable provinces
var reach_col := UITheme.SUCCESS
var reach_starts := [] # province of each moving piece (tints and paths)
var reach_fac := ""    # side that moves
var reach_solo := false   # a hero moves: troops do not stop them
var soft := false     # reach only shows where the chosen hero could go: figures still answer
var aimed := -1       # phone: destination touched, its march stays drawn (-1: none)
var marked: Array = []   # ids of the heroes ringed: chosen on the phone, or whose march is aimed (the start)
var limits := {}      # province -> what bars or limits the march aimed (game.move_limits, hero_limits)
var flash := {}        # province -> colour (what the computer has just touched)
var peek := -1         # province hovered in the log
var hover := -1
var hover_quest := -1  # province whose quest medallion is under the mouse (-1: none)
var orders_open := false   # a click answers an order being given: medallions do not take it
var _hov_k := {}      # province id -> fade (0..1) of its hover tint
var why := {}         # hovered province out of reach: game.march_refusal ({text, blockers}), set by main
var alt_i := 0        # which of the hovered province's equal marches is drawn (next_path key)
var chosen := {}      # Vector2i(from, to) -> march picked by the player, for travel
var emblems := true    # shape marker per house near the tokens (colour blindness)
var ready_pid := ""    # house now playing here: its figures are clickable, those who are done greyed ("": none)
var staged := -1:      # hero the Hud draws in large: not drawn here
	set(v):
		if v != staged:
			staged = v
			queue_redraw()
var facing := {}       # province -> 1 (faces right, as drawn) or -1: last march into it
var tokens: MapTokens
var viewer := ""       # house of the local player (Ether marker hidden once it has used it)
var anim := true       # animations (setting « Animations »)
var scope := {}        # learning game: provinces in play (others veiled, not clickable); {} = all
var travel_k := 1.0    # march figure duration factor (pace of the other houses)
## Map mode (CK3 map modes / Civ lenses): "" houses, "inf" your Influence on the neutrals,
## "threat" how likely a neighbour wins attacking your provinces. Seen from `viewer`.
var mode := ""
const MODES := ["", "inf", "threat"]
const MODE_HELP := {
	"inf": "Influence · Or : vos paliers auprès des maisons neutres. Rouge : une maison rivale vous devance ou est déjà alliée.",
	"threat": "Menaces · De l'ambre au rouge : risque qu'un voisin prenne votre province en attaquant avec toutes ses troupes proches, sans héros."}
const THREAT_LOW := UITheme.THREAT_LOW
const THREAT_HIGH := UITheme.THREAT_HIGH
var legend: PanelContainer
var legend_label: Label
var _mark_t := 0.0     # clock of the objectives (quests, Ether)
var _mark_wait := 0.0
## Offset (view pixels) of the point where focus() places the province: the left
## and right panels eat part of the map, main.gd recomputes it.
var view_offset := Vector2.ZERO

var BG: Color = UITheme.BG
const INK := UITheme.INK
const GOLD := UITheme.GOLD
var ETHER: Color = UITheme.ETHER
const MEDAL := 16.0    # radius of an objective's medallion, map pixels
const QUEST_R := 44.0  # radius of a quest's dashed circle
const SPRITE := 55.0   # sprite size, in map pixels
const BURST_QUEUE := 2.0   # maximum wait (s) of a burst behind the previous ones; beyond that, rays only
const ZOOM_MAX := 4.5
const ZOOM_MIN := 0.8   # a bit farther than « the whole map »: some air around
const PAN_PAD := 0.45   # margin around the map, as a share of the half-view: an edge province can be centred (even next to the right column)
## Margin in use per axis (main.sync_view_offset): only what panels and bars cover, so pinned columns leave no empty band.
var pan_pad := Vector2(PAN_PAD, PAN_PAD)
const PAN_EDGE_MOBILE_OFFSET := -0.3
const PAN_EDGE := 0.2   # past a map edge at the free area's centre, as a share of the half-view
const DRAG_PX := 6.0   # beyond this, a press becomes a drag
const KEY_PAN := 900.0 # screen pixels per second
const SEL_ZOOM := 1.7  # minimum zoom when choosing a province or a hero
const RECENTRE_MAX := 2.8  # nearest it comes for a place by the map's edge
const FOLLOW_FILL := 0.75  # share of the view the followed action may take

var board: Control      # frame of the source map (MapData.SIZE), scaled
var marks: Control      # tokens drawn under the names
var plates: Control     # plates of the capitals, under their names
var aims: Control       # objectives under the tokens: they move, the tokens are not redrawn for them
var flashes: Control    # effects over the tokens, redrawn each frame while they last
var signs: Control      # signs of the march aimed, over the names
var idx_img: Image
var pal_img: Image
var pal_tex: ImageTexture
var board_mat: ShaderMaterial   # look of the map image (set_look)
## Strengths of the map layers, « Carte » settings (Main.settings key -> shader uniform).
const LOOK := {"map_tint": "tint", "map_glow": "glow", "map_glow_sat": "glow_sat", "map_lines": "lines", "map_dim": "dim"}
## « Carte » presets (Paramètres › Carte): [name, tip, values]. The first is the default.
const LOOK_PRESETS := {
	"equilibre": ["Équilibré", "Couleurs nettes, frontières légèrement lumineuses (par défaut)",
		{"map_tint": 0.55, "map_glow": 0.75, "map_glow_sat": 0.7, "map_lines": 1.0, "map_dim": 0.9}],
	"franc": ["Couleurs vives", "Provinces très colorées, lueur discrète : chaque maison se repère d'un coup d'œil",
		{"map_tint": 0.7, "map_glow": 0.55, "map_glow_sat": 0.6, "map_lines": 1.0, "map_dim": 1.0}],
	"relief": ["Relief", "La carte peinte avant tout : couleurs légères, frontières vives",
		{"map_tint": 0.25, "map_glow": 1.0, "map_glow_sat": 1.0, "map_lines": 0.8, "map_dim": 0.5}],
	"lueurs": ["Lueurs", "Halo lumineux le long des frontières",
		{"map_tint": 0.45, "map_glow": 1.0, "map_glow_sat": 0.75, "map_lines": 1.0, "map_dim": 1.0}],
}
const LOOK_DEFAULT: Dictionary = LOOK_PRESETS.equilibre[2]
var by_idx := {}        # index of the map index -> province id
var small_labels: Array = []  # « 2 R »: hidden when the map is small
var name_labels := {}         # province -> [name Label, « 2 R » Label or null]
var _label_owner := {}        # province -> owner for which the colour is set
var banner: PanelContainer
var banner_label: Label
var banner_y := 10.0     # height of the banner (under main.gd's top bar)
var banner_bottom := 80.0   # order prompts: this far from the bottom (above the bottom bar)
const BANNER_MAX := 960.0   # wider texts wrap
var banner_right := 1600.0  # and left of this
var _banner_low := false

var zoom := 1.0
var center := MapData.SIZE / 2.0   # point of the map at the centre of the view
var _press_pos := Vector2.ZERO
var _press_btn := 0
var _dragging := false
var _glide_v := Vector2.ZERO   # phone: speed the map keeps when the finger leaves it, px/s
var _slid_ms := 0
var _fingers := {}           # touch index -> position
var _pinch := Vector3.ZERO   # last middle (x, y) and spread (z) of two fingers
var _dist := {}        # reachable province -> fewest steps from a start
var _trees := {}       # start -> game.march_tree
var _best := {}        # Vector2i(start, target) -> equal marches, shortest line first
var _tween: Tween
var _hi := {}          # province index -> [highlight set by _draw, pulse?]
var _lit := {}         # province index -> [highlight shown, share of the pulse], easing to _hi
var _easing := false
var _zone := {}        # provinces outlined together, and how much of the outline shows
var _zone_k := 1.0
var _pulse_t := 0.0
## The pulse redraws the map only PULSE_HZ times per second: otherwise a chosen
## province (almost always) makes every frame draw and cancels low_processor_mode.
const PULSE_HZ := 30.0
const PHONE_HZ := 12.0   # a phone: fewer whole-screen redraws, less heat and battery
var _hz := PULSE_HZ
var _pulse_wait := 0.0
var covered := false    # a screen lies over the map: its pulses rest
var _fx: Array = []    # effects in progress: {k, t, dur, …} (see _draw_fx)
var _shake := 0.0      # shake of the view (pixels), damped
var _shake_off := Vector2.ZERO
var _mark_font: Font   # digits of the boxes (vector, see _add_labels)


func _ready() -> void:
	_hz = PHONE_HZ if Platform.mobile() else PULSE_HZ
	tokens = MapTokens.new(self)
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	board = Control.new()
	board.size = MapData.SIZE
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)
	var board_rect := TextureRect.new()
	board_rect.texture = load("res://assets/map/carte.png")
	board_rect.size = MapData.SIZE
	board_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var idx_tex: Texture2D = load("res://assets/map/provinces.png")
	idx_img = idx_tex.get_image()
	pal_img = Image.create(64, 5, false, Image.FORMAT_RGBA8)
	pal_tex = ImageTexture.create_from_image(pal_img)
	board_mat = look_material(idx_tex, pal_tex)
	board_rect.material = board_mat
	board.add_child(board_rect)
	aims = _sheet(_draw_aims)
	marks = _sheet(_draw_marks)
	flashes = _sheet(_draw_fx)
	plates = _sheet(func() -> void: if game != null: tokens.draw_plates(plates))
	_add_labels()   # the names stay readable over the tokens
	signs = Control.new()
	signs.size = MapData.SIZE
	signs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	signs.draw.connect(_draw_limits)
	board.add_child(signs)
	_add_overlay()
	resized.connect(relayout)
	relayout()


## Material of the map image: house colours, edges and out of play (assets/map/carte.gdshader).
## Also used by the preview of the « Carte » settings.
static func look_material(idx_tex: Texture2D, pal: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/map/carte.gdshader")
	mat.set_shader_parameter("idx_tex", idx_tex)
	mat.set_shader_parameter("pal_tex", pal)
	mat.set_shader_parameter("corner_tex", load("res://assets/map/corners.png"))
	return mat


## Applies the layer strengths of the settings s (keys of LOOK) to the material mat.
static func set_look(mat: ShaderMaterial, s: Dictionary) -> void:
	for k: Variant in LOOK:
		if s.has(k):
			mat.set_shader_parameter(LOOK[k], float(s[k]))


## One Label per province, in place of the name erased from the image.
func _add_labels() -> void:
	# vector fonts (MSDF): the names stay sharp at every zoom
	var bold := UITheme.map_font()
	_mark_font = bold
	var labels := Control.new()
	labels.name = "Noms"
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(labels)
	for p: Dictionary in game.provinces:
		var info: Dictionary = MapData.PROV[p.name]
		by_idx[info.idx] = p.id
		var l := Label.new()
		l.name = p.name
		l.text = p.name
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", bold)
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", INK)
		l.add_theme_constant_override("outline_size", 5)
		l.size = Vector2(220, 28)
		l.position = info.label - l.size / 2.0
		l.pivot_offset = l.size / 2.0   # grows from its centre when the map is small (relayout)
		labels.add_child(l)
		name_labels[p.id] = [l, null]
		if p.inc == 2 and not p.capital:
			var r := Label.new()
			r.text = "2 R"
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			r.add_theme_font_override("font", bold)
			r.add_theme_font_size_override("font_size", 14)
			r.add_theme_color_override("font_color", INK)
			r.add_theme_constant_override("outline_size", 4)
			r.size = Vector2(60, 18)
			r.position = info.label + Vector2(-30, 12)
			labels.add_child(r)
			small_labels.append(r)
			name_labels[p.id][1] = r


## Province names: dark ink or ivory depending on the owner's colour,
## with an outline of the other shade (readable on every house).
func _update_label_colors() -> void:
	for p: Dictionary in game.provinces:
		if _label_owner.get(p.id, "") == p.owner:
			continue
		_label_owner[p.id] = p.owner
		var fg := UITheme.ink_on(Look.col(p.owner))
		var outline := Color(UITheme.IVORY, 0.8) if fg == UITheme.INK else Color(UITheme.INK, 0.9)   # firm: names stay readable over terrain and hatching
		for l: Variant in name_labels[p.id]:
			if l:
				l.add_theme_color_override("font_color", fg)
				l.add_theme_color_override("font_outline_color", outline)


## Status banner (move, computer's turn), centred under the top bar.
## The view buttons and the help are in the interface (main.gd).
func _add_overlay() -> void:
	banner = PanelContainer.new()
	banner.theme_type_variation = "Pill"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_label = Label.new()
	banner_label.add_theme_font_size_override("font_size", UITheme.FS_H3 - 1)
	banner.add_child(banner_label)
	banner.visible = false
	add_child(banner)
	UITheme.keep_fitted(banner, _place_banner)
	legend = PanelContainer.new()
	legend.theme_type_variation = "Pill"
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend_label = Label.new()
	legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend_label.custom_minimum_size.x = 640
	legend.add_child(legend_label)
	legend.visible = false
	add_child(legend)


## Next map mode (key « map_mode »; Paramètres › Carte sets it too).
func cycle_mode() -> void:
	set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])
	mode_changed.emit(mode)


func set_mode(m: String) -> void:
	mode = m
	if legend_label == null:
		return
	legend_label.text = MODE_HELP.get(m, "")
	legend.visible = m != ""
	_place_legend()
	queue_redraw()


## Under the banner (move orders) and the alert strip, in the middle of the free part of the map.
func _place_legend() -> void:
	if legend == null or not legend.visible:
		return
	legend.reset_size()
	legend.position = Vector2((size.x - legend.size.x) / 2.0 + view_offset.x, banner_y + 52.0)


## Highlight of province p when the map is read through lens m (pal_tex row 2).
func _mode_tint(p: Dictionary, m := mode) -> Color:
	var dim := Color(BG, 0.6)
	if not game.players.has(viewer):
		return Color(0, 0, 0, 0)
	if m == "inf":
		var f: String = p.owner
		if not game.allies.has(f) or not game.alive.get(f, false):
			return dim
		var ally: String = game.allies[f]
		if ally == viewer:
			return Color(GOLD, 0.7)
		if ally != "":
			return Color(THREAT_HIGH, 0.55)
		var mine: int = game.players[viewer].inf.get(f, 0)
		var rival := 0
		for pid: String in game.players:
			if pid != viewer:
				rival = maxi(rival, int(game.players[pid].inf.get(f, 0)))
		if rival > mine:
			return Color(THREAT_HIGH, 0.2 + 0.035 * rival)
		return Color(GOLD, 0.1 + 0.045 * mine)
	if m == "threat":
		if p.owner == "" or game.ctrl(p.owner) != viewer:
			return dim
		var w := threat(p.id)
		return Color(THREAT_LOW.lerp(THREAT_HIGH, w), 0.15 + 0.5 * w) if w > 0.0 else Color(0, 0, 0, 0)
	return Color(0, 0, 0, 0)


## Material of a small map read through lens m, whatever the lens of this one.
func lens_material(m: String) -> ShaderMaterial:
	var img := pal_img.duplicate() as Image
	for p: Dictionary in game.provinces:
		img.set_pixel(MapData.PROV[p.name].idx, 2, _mode_tint(p, m))
	var mat := board_mat.duplicate() as ShaderMaterial
	mat.set_shader_parameter("pal_tex", ImageTexture.create_from_image(img))
	return mat


## Best win chance (0..1) of one other side attacking province p with all its companies in the
## neighbouring provinces, against the viewer's companies in p. Same die as Game.battle_odds.
## shortcut: no hero bonus and only one step of march; use the engine when a threat rule exists.
func threat(p: int) -> float:
	var df: int = game.strength(game.units_in(p).filter(func(u: Variant) -> bool: return game.ctrl(u.fac) == viewer), "d")
	var att := {}
	for n: Variant in game.provinces[p].adj:
		for u: Variant in game.units_in(n):
			var c: String = game.ctrl(u.fac)
			if c != viewer:
				att[c] = att.get(c, 0) + game.stat_of(u, "a")
	var best := 0.0
	for c: Variant in att:
		var wins := 0
		for roll in range(1, 11):
			if clampi(roll + att[c] - df, 2, 10) >= 7:
				wins += 1
		best = maxf(best, wins / 10.0)
	return best


## low: an order prompt, above the bottom bar's hero hub; else under the top bar.
func set_banner(t: String, low := false) -> void:
	t = Platform.words(t)
	banner_label.text = t
	var widest := 0.0
	for line in t.split("\n"):
		widest = maxf(widest, banner_label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.FS_H3 - 1).x)
	var room := minf(BANNER_MAX, (banner_right if low else get_viewport_rect().size.x) - 80.0)
	banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if widest > room else TextServer.AUTOWRAP_OFF
	banner_label.custom_minimum_size.x = room if widest > room else 0.0
	banner.visible = t != ""
	_banner_low = low
	banner.reset_size()
	_place_banner()


func _place_banner() -> void:
	var y := size.y - banner_bottom - banner.size.y if _banner_low else banner_y
	var x := get_viewport_rect().size.x / 2.0 - global_position.x if _banner_low else size.x / 2.0 + view_offset.x   # low: over the hub, at the screen's centre
	if _banner_low:
		x = minf(x, banner_right - 8.0 - banner.size.x / 2.0)
	banner.position = Vector2(x - banner.size.x / 2.0, y)


# --- View: zoom and pan -------------------------------------------------------

func _fit() -> float:
	return min(size.x / MapData.SIZE.x, size.y / MapData.SIZE.y)


## Screen pixels per map pixel.
func view_scale() -> float:
	return _scale()


func _scale() -> float:
	return _fit() * zoom


## Phone: a map in the middle of the screen always covers it whole.
func zoom_min() -> float:
	if not Platform.mobile() or size.x <= 0.0:
		return ZOOM_MIN
	return maxf(ZOOM_MIN, maxf(size.x / MapData.SIZE.x, size.y / MapData.SIZE.y) / _fit())


func _clamp_center() -> void:
	zoom = maxf(zoom, zoom_min())
	var s := _scale()
	var half := size / (2.0 * s)
	var off := view_offset / s
	for ax in 2:
		var pad: float = half[ax] * pan_pad[ax]
		var lo: float = half[ax] - pad
		var hi: float = MapData.SIZE[ax] - half[ax] + pad
		if MapData.SIZE[ax] <= 2.0 * half[ax]:
			lo = MapData.SIZE[ax] / 2.0 - pad
			hi = MapData.SIZE[ax] / 2.0 + pad
		# any map edge can reach the centre of the free area, a little past it
		var edge: float = half[ax] * _pan_edge()
		center[ax] = clampf(center[ax], minf(lo, -off[ax] - edge), maxf(hi, MapData.SIZE[ax] - off[ax] + edge))


func relayout() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_clamp_center()
	var s := _scale()
	board.scale = Vector2(s, s)
	board.position = size / 2.0 - center * s + _shake_off
	if board_mat:
		board_mat.set_shader_parameter("reach_w", clampf(REACH_PX / s, 3.0, 10.0))
	for l: Variant in small_labels:
		l.visible = s >= 0.75
	# names: at least ~13 px on screen when the whole map shows (20 px font × scale), at most 1.6× their size
	var grow := clampf(13.0 / (20.0 * s), 1.0, 1.6)
	for pid: Variant in name_labels:
		name_labels[pid][0].scale = Vector2(grow, grow)
	lay_names()
	if marks:
		_redraw_marks()   # the box size follows the zoom
	if signs:
		signs.queue_redraw()
	if banner and banner.visible:
		_place_banner()
	_place_legend()


func _zoom_at(screen: Vector2, z: float) -> void:
	var m := _to_map(screen)
	zoom = clampf(z, zoom_min(), ZOOM_MAX)
	center = m - (screen - size / 2.0) / _scale()
	relayout()


func reset_view() -> void:
	_stop_tween()
	zoom = 1.0
	center = MapData.SIZE / 2.0
	relayout()


## Centres the view on a province (at the point offset by view_offset); zoom_to > zoom:
## also zooms in. Short glide (instant without animations).
func focus(p: int, zoom_to := 0.0) -> void:
	if game == null or p < 0 or size.x <= 0:
		return
	var z1 := clampf(maxf(zoom, zoom_to), zoom_min(), ZOOM_MAX)
	_glide(game.provinces[p].pos, z1, 0.45 if z1 > zoom + 0.01 else 0.35)


## What is chosen, clicked again: its place comes to the middle, at the zoom of a choice; nearer
## when the map's edge would keep it off the middle.
func recentre(p: int) -> void:
	if game == null or p < 0 or size.x <= 0:
		return
	_glide(game.provinces[p].pos, clampf(maxf(SEL_ZOOM, _middle_zoom(game.provinces[p].pos)), zoom_min(), RECENTRE_MAX), 0.4)


## Least zoom at which point m can stand in the middle of the free area (_clamp_center).
func _middle_zoom(m: Vector2) -> float:
	var short := -_pan_edge()
	if short <= 0.0:
		return 0.0
	var gap := m.min(MapData.SIZE - m).max(Vector2.ONE)
	return maxf(size.x / gap.x, size.y / gap.y) * short / (2.0 * _fit())


func _pan_edge() -> float:
	return PAN_EDGE_MOBILE_OFFSET if Platform.mobile() else PAN_EDGE


## Glides to the area of provinces ps (another house's action): zooms in up to zoom_to,
## out if they do not fit in FOLLOW_FILL of the view.
func follow(ps: Array, zoom_to: float, dur: float) -> void:
	if game == null or ps.is_empty() or size.x <= 0:
		return
	var box := Rect2(game.provinces[ps[0]].pos, Vector2.ZERO)
	for p: Variant in ps:
		box = box.expand(game.provinces[p].pos)
	box = box.grow(45.0)
	var fits: Vector2 = size * FOLLOW_FILL / (box.size * _fit())
	var z1 := clampf(minf(zoom_to, minf(fits.x, fits.y)), zoom_min(), ZOOM_MAX)
	_glide(box.get_center(), z1, dur)


func _glide(m: Vector2, z1: float, dur: float) -> void:
	_stop_tween()
	var z0 := zoom
	var c0 := center
	var target: Vector2 = m - view_offset / (_fit() * z1)
	var step := func(t: float) -> void:
		zoom = lerpf(z0, z1, t)
		center = c0.lerp(target, t)
		relayout()
	if not anim:
		step.call(1.0)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(step, 0.0, 1.0, dur)


## After a click on the map: zooms in if the view is too far, re-centres
## if the province is under a panel or at the edge (safe: free area of the view).
func ensure_visible(p: int, safe: Rect2) -> void:
	if game == null or p < 0:
		return
	if zoom < SEL_ZOOM - 0.01:
		focus(p, SEL_ZOOM)
	else:
		var edge := (safe.size * 0.25).min(Vector2(40.0, 40.0)).max(Vector2.ZERO)   # a narrow strip keeps its middle
		if not Rect2(safe.position, (safe.size - edge * 2.0).max(Vector2.ZERO)).has_point(to_screen(game.provinces[p].pos) - edge):
			focus(p)


## Map point -> view point.
func to_screen(m: Vector2) -> Vector2:
	return board.position + m * board.scale.x


## Name of province p as it stands on the screen (its words, not the label's whole width).
func name_rect(p: int) -> Rect2:
	if not name_labels.has(p):
		return Rect2()
	var plate := tokens.plate_rect(p)
	if plate.has_area():
		return Rect2(to_screen(plate.position), plate.size * board.scale.x)
	var l: Label = name_labels[p][0]
	var k := l.scale.x * board.scale.x
	var half := Vector2(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, 22.0) * k / 2.0
	return Rect2(to_screen(l.position + l.size / 2.0) - half, half * 2.0)


## Names sit under the heroes of their province, not across the places these lead; the plate of a
## capital also clears their heads when it lies above.
func lay_names() -> void:
	if game == null or name_labels.is_empty():
		return
	for p: Dictionary in game.provinces:
		var l: Label = name_labels[p.id][0]
		var home: Vector2 = MapData.PROV[p.name].label
		var shown := not tokens.staged_here(p.id)   # else named under the large hero
		l.visible = shown
		if name_labels[p.id][1]:
			name_labels[p.id][1].visible = shown
		var low := tokens.feet_low(p)
		var half := (MapTokens.PLATE_H / 2.0 + 1.0 if p.capital else 11.0) * l.scale.y
		if low > 0.0 and home.y > p.pos.y - 6.0 and home.y - half < low:
			home.y = low + half
		elif p.capital:
			home.y = minf(home.y, tokens.heads_top(p, home, l) - half)
		if p.capital:
			home.x += MapTokens.PLATE_SHIFT * l.scale.x   # the plate, sign included, stays centred
		if l.position != home - l.size / 2.0:
			l.position = home - l.size / 2.0
			if name_labels[p.id][1]:
				name_labels[p.id][1].position = home + Vector2(-30, 12)
	plates.queue_redraw()


## Rectangle around a province in global (viewport) coordinates, as the tutorial frames it.
func screen_rect(p: int) -> Rect2:
	if game == null or p < 0:
		return Rect2()
	var half := Vector2(85, 70) * board.scale.x
	return Rect2(global_position + to_screen(game.provinces[p].pos) - half, half * 2.0)


# --- Effects: pulse, ripples, marches, shakes ---------------------------------

## Ripple at map point m (click).
func ripple(m: Vector2, col: Color) -> void:
	if anim:
		_fx.append({"k": "ring", "m": m, "t": 0.0, "dur": 0.45, "col": col, "r0": 8.0, "r1": 46.0, "w": 4.0})


## Burst on a province: successive ripples and rays (battle, conquest).
func burst(p: int, col: Color, strong := false) -> void:
	if not anim or game == null or p < 0:
		return
	var m: Vector2 = game.provinces[p].pos
	# one burst at a time: this one waits for the previous ones to finish (the eye follows each
	# event); beyond BURST_QUEUE seconds of waiting, only the rays remain
	var wait := 0.0
	for e: Variant in _fx:
		if e.get("burst", false):
			wait = maxf(wait, e.dur - e.t)
	if wait > BURST_QUEUE:
		_fx.append({"k": "rays", "m": m, "t": 0.0, "dur": 0.5, "col": col, "r": 90.0 if strong else 60.0})
		return
	for i in (3 if strong else 2):
		_fx.append({"k": "ring", "m": m, "t": -wait - 0.12 * i, "dur": 0.7, "col": col, "r0": 20.0, "r1": 120.0 if strong else 80.0, "w": 7.0, "burst": true})
	_fx.append({"k": "rays", "m": m, "t": -wait, "dur": 0.5, "col": col, "r": 90.0 if strong else 60.0})
	if strong:
		shake(7.0)


## A figurine marches from province a to province b, border by border (move seen on the map).
## c: side that moved ("" = ignore troops, heroes).
func travel(a: int, b: int, tex: Texture2D, col: Color, hero := false, c := "") -> void:
	if game == null or a < 0 or b < 0 or a == b:
		return
	var path: Array = chosen.get(Vector2i(a, b), [])
	if path.is_empty():
		path = best_path(a, b, c, 4)
	if path.is_empty():
		path = best_path(a, b, "", 4)
	if path.is_empty():
		path = [a, b]
	if not hero:   # the companies now face the way they marched
		facing[b] = -1.0 if game.provinces[b].pos.x < game.provinces[path[path.size() - 2]].pos.x else 1.0
	if not anim:
		return
	var off := Vector2(0, -8.0 if hero else 6.0)
	var line := Curve2D.new()
	for pt: Variant in route(path, off).line:
		line.add_point(pt)
	_fx.append({"k": "travel", "line": line, "t": 0.0, "dur": (0.4 + 0.3 * (path.size() - 1)) * travel_k,
		"tex": tex, "col": col, "s": SPRITE * (1.3 if hero else 0.8)})


func shake(amount: float) -> void:
	if anim:
		_shake = maxf(_shake, amount)


## Hover tint of a province eases in (0.12 s) and out (0.16 s).
func _fade_hover(delta: float) -> void:
	if not anim:
		_hov_k.clear()
		return
	if hover >= 0 and not _hov_k.has(hover):
		_hov_k[hover] = 0.0
	var moving := false
	for id: Variant in _hov_k.keys():
		var k: float = _hov_k[id]
		if id == hover:
			k = minf(1.0, k + delta / 0.12)
		else:
			k -= delta / 0.16
		if k <= 0.0 and id != hover:
			_hov_k.erase(id)
		else:
			_hov_k[id] = k
		moving = moving or k < 1.0 or id != hover
	if moving:
		queue_redraw()


## The highlights ease to those of _draw: another hero or an order never makes the map blink.
func _ease_lit(delta: float) -> void:
	var q := 1.0 - exp(-delta / 0.05) if anim else 1.0
	_easing = false
	for i: int in _hi:
		var to: Color = _hi[i][0]
		var beat := float(_hi[i][1] and anim)
		var had: Array = _lit.get(i, [to, beat])
		var c: Color = had[0]
		if c.a == 0.0:
			c = Color(to, 0.0)
		c = c.lerp(to if to.a > 0.0 else Color(c, 0.0), q)
		var b := lerpf(had[1], beat, q)
		if absf(c.a - to.a) < 0.004 and absf(b - beat) < 0.01 and (to.a == 0.0 or Vector3(c.r - to.r, c.g - to.g, c.b - to.b).length() < 0.01):
			c = to
			b = beat
		else:
			_easing = true
		_lit[i] = [c, b]
	_zone_k = move_toward(_zone_k, 1.0, delta / UITheme.T_SHEET) if anim else 1.0
	_easing = _easing or _zone_k < 1.0


## Highlights and outline at the current beat of the pulse, into the palette.
func _show_lit() -> void:
	var k := 0.72 + 0.28 * sin(_pulse_t * 3.4) if anim else 1.0
	board_mat.set_shader_parameter("ring", Color(REACH_LINE, (0.4 + 0.6 * k) * _zone_k))   # never dull
	for i: int in _lit:
		var c: Color = _lit[i][0]
		pal_img.set_pixel(i, 2, Color(c, c.a * lerpf(1.0, k, _lit[i][1])))


func _animate(delta: float) -> void:
	if _easing:
		_ease_lit(delta)
		_show_lit()
		pal_tex.update(pal_img)
		plates.queue_redraw()
	# pulse of the chosen province and of the reachable provinces
	if anim and not covered and not _hi.is_empty() and (selected >= 0 or not reach.is_empty()):
		_pulse_t += delta
		_pulse_wait -= delta
		if _pulse_wait <= 0.0:
			_pulse_wait = 1.0 / _hz
			_show_lit()
			pal_tex.update(pal_img)
	_fade_hover(delta)
	if _shake > 0.05:
		_shake = lerpf(_shake, 0.0, minf(1.0, delta * 9.0))
		_shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		relayout()
	elif _shake_off != Vector2.ZERO:
		_shake = 0.0
		_shake_off = Vector2.ZERO
		relayout()
	# objectives (quests, Ether): they rotate and float, redrawn at ~30 frames/s
	if anim and not covered and game != null and (game.ether_open(viewer) or game.quests.any(quest_shown)):
		_mark_t += delta
		_mark_wait -= delta
		if _mark_wait <= 0.0:
			_mark_wait = 1.0 / _hz
			aims.queue_redraw()
	if not _fx.is_empty():
		for e: Variant in _fx:
			e.t += delta
		_fx = _fx.filter(func(e: Variant) -> bool: return e.t < e.dur)
		flashes.queue_redraw()


func _draw_fx() -> void:
	for e: Variant in _fx:
		if e.t < 0.0:
			continue
		var u: float = clampf(e.t / e.dur, 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 3.0)
		match e.k:
			"ring":
				var r: float = lerpf(e.r0, e.r1, ease_u)
				flashes.draw_arc(e.m, r, 0, TAU, 48, Color(e.col, 0.9 * (1.0 - u)), e.w * (1.0 - u * 0.6), true)
			"rays":
				for i in 10:
					var dir := Vector2.RIGHT.rotated(TAU * i / 10.0 + 0.3)
					var r0: float = e.r * (0.3 + 0.5 * ease_u)
					var r1: float = e.r * (0.55 + 0.6 * ease_u)
					flashes.draw_line(e.m + dir * r0, e.m + dir * r1, Color(e.col, 1.0 - u), 4.0, true)
			"travel":
				var q := 0.5 - 0.5 * cos(u * PI)
				var line: Curve2D = e.line
				var n := line.get_baked_length()
				var pos: Vector2 = line.sample_baked(q * n)
				pos.y -= absf(sin(u * PI * 3.0)) * 8.0   # marching steps
				for j in 4:   # trail
					var back: Vector2 = line.sample_baked(maxf(0.0, q - 0.06 * (j + 1)) * n)
					flashes.draw_circle(back, 6.0 - j, Color(e.col, 0.45 - 0.1 * j))
				var s: float = e.s
				flashes.draw_circle(pos + Vector2(0, s * 0.42), s * 0.28, Color(UITheme.BG, 0.35))
				if e.tex:
					flashes.draw_texture_rect(e.tex, Rect2(pos - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color(1, 1, 1, 0.95))


## Phone, a hero carried by the finger: the march to p, or none (the next refresh restores the rest).
func show_way(p: int) -> void:
	soft = false
	hover = p if reach.has(p) else -1
	alt_i = 0
	queue_redraw()


func _stop_tween() -> void:
	_glide_v = Vector2.ZERO
	if _tween and _tween.is_valid():
		_tween.kill()


func _to_map(pos: Vector2) -> Vector2:
	return (pos - board.position) / board.scale.x


func _pick(pos: Vector2) -> int:
	if game == null:
		return -1
	var m := _to_map(pos)
	if m.x < 0 or m.y < 0 or m.x >= MapData.SIZE.x or m.y >= MapData.SIZE.y:
		return -1
	var p: int = by_idx.get(idx_img.get_pixel(int(m.x), int(m.y)).r8, -1)
	return p if scope.is_empty() or scope.has(p) else -1


func _process(delta: float) -> void:
	if game == null or not is_visible_in_tree():
		return
	_animate(delta)
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
		return  # Ctrl+Z (undo) does not scroll the map
	var d := Vector2.ZERO   # reassignable keys (scripts/app/keybinds.gd)
	if Keybinds.held("pan_left"):
		d.x -= 1
	if Keybinds.held("pan_right"):
		d.x += 1
	if Keybinds.held("pan_up"):
		d.y -= 1
	if Keybinds.held("pan_down"):
		d.y += 1
	if _glide_v != Vector2.ZERO and not _dragging:
		center -= _glide_v * delta / _scale()
		_glide_v = _glide_v * exp(-delta * 5.0) if _glide_v.length() > 40.0 else Vector2.ZERO
		relayout()
	if d != Vector2.ZERO:
		_stop_tween()
		center += d.normalized() * KEY_PAN * delta / _scale()
		relayout()


## Map shortcut (main.gd dispatches them); false if id is not one.
func key_action(id: String) -> bool:
	if game == null or not is_visible_in_tree():
		return false
	match id:
		"home":
			home_requested.emit()
		"view_all":
			reset_view()
		"recenter":
			focus(selected)
		"zoom_in":
			_zoom_at(size / 2.0, zoom * 1.25)
		"zoom_out":
			_zoom_at(size / 2.0, zoom / 1.25)
		"map_mode":
			cycle_mode()
		"next_path":
			if _alt_count() < 2:
				return false
			alt_i += 1
			queue_redraw()
		_:
			return false
	return true


## Another app comes in front: a finger lifted there is never told.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_fingers.clear()
		_pinch = Vector3.ZERO
		_press_btn = 0
		_dragging = false


## Two fingers: pinch to zoom, both moving to pan; the press of the first finger is dropped.
func _touch(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_fingers[t.index] = t.position
		else:
			_fingers.erase(t.index)
		if _fingers.size() >= 2:
			_stop_tween()
			_press_btn = 0
			_dragging = false
			_pinch = _pinch_now()
		elif _fingers.is_empty():
			_pinch = Vector3.ZERO
		return _fingers.size() >= 2 or not t.pressed and _pinch != Vector3.ZERO
	if ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if not _fingers.has(d.index):
			return false
		_fingers[d.index] = d.position
		if _fingers.size() < 2:
			return false
		var now := _pinch_now()
		if _pinch.z > 1.0:
			_zoom_at(Vector2(now.x, now.y), zoom * now.z / _pinch.z)
			center -= (Vector2(now.x, now.y) - Vector2(_pinch.x, _pinch.y)) / _scale()
			relayout()
		_pinch = now
		return true
	return false


## Middle of the first two fingers (x, y) and their distance (z).
func _pinch_now() -> Vector3:
	var p: Array = _fingers.values()
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	var m := (a + b) / 2.0
	return Vector3(m.x, m.y, a.distance_to(b))


func _gui_input(ev: InputEvent) -> void:
	if _touch(ev):
		accept_event()
		return
	if _fingers.size() >= 2 and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
		return   # the first finger's mouse copy, while pinching
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if ev.pressed:
					_stop_tween()
					_zoom_at(ev.position, zoom * 1.15)
				return
			MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					_stop_tween()
					_zoom_at(ev.position, zoom / 1.15)
				return
		if ev.pressed:
			if ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT and tokens.tag_at(_to_map(ev.position), _pick(ev.position)) < 0:
				reset_view()
				return
			_glide_v = Vector2.ZERO
			_press_pos = ev.position
			_press_btn = ev.button_index
			_dragging = false
		elif ev.button_index == _press_btn:
			_press_btn = 0
			if _dragging:
				_dragging = false
				if not anim or Time.get_ticks_msec() - _slid_ms > 60:
					_glide_v = Vector2.ZERO   # the finger had stopped
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover >= 0 else Control.CURSOR_ARROW
				return
			if ev.button_index == MOUSE_BUTTON_LEFT:
				var id := _pick(ev.position)
				var who := tokens.hero_at(_to_map(ev.position), id, ready_pid) if ready_pid != "" and (reach.is_empty() or soft) else -1
				var quest := _quest_under(ev.position)
				if who < 0 and (reach.is_empty() or soft):
					id = tokens.tag_at(_to_map(ev.position), id)
				if who >= 0:
					hero_clicked.emit(who)
				elif quest >= 0:
					quest_clicked.emit(quest)
				elif id >= 0:
					ripple(_to_map(ev.position), UITheme.GOLD_HI)
					province_clicked.emit(id)
				elif Platform.mobile():   # the sea: lets go of what is chosen
					cancel_requested.emit()
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				cancel_requested.emit()
	elif ev is InputEventMouseMotion:
		if _press_btn != 0 and (_dragging or ev.position.distance_to(_press_pos) > DRAG_PX):
			if not _dragging:
				_dragging = true
				_stop_tween()
				mouse_default_cursor_shape = Control.CURSOR_DRAG
			center -= ev.relative / _scale()
			relayout()
			if Platform.mobile():
				var ms := maxi(1, Time.get_ticks_msec() - _slid_ms)
				_slid_ms += ms
				_glide_v = _glide_v.lerp(ev.relative * 1000.0 / ms, 0.4) if ms < 100 else Vector2.ZERO
				_glide_v = _glide_v.limit_length(2600.0)
		var id := _pick(ev.position)
		if id != hover and aimed < 0:
			hover = id
			alt_i = 0
			why = {}
			hovered.emit(id)
			if not _dragging:
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id >= 0 else Control.CURSOR_ARROW
			queue_redraw()
		_hover_quest(-1 if _dragging or Platform.mobile() else _quest_under(ev.position))
	elif ev is InputEventMagnifyGesture:
		_zoom_at(ev.position, zoom * ev.factor)
	elif ev is InputEventPanGesture:
		center += ev.delta * 20.0 / _scale()
		relayout()


## Quest whose medallion is under view point pos (its province, -1: none). Pieces drawn there come first.
func _quest_under(pos: Vector2) -> int:
	if game == null or orders_open:
		return -1
	var m := _to_map(pos)
	if tokens.tag_at(m, -1) >= 0 or ready_pid != "" and tokens.hero_at(m, _pick(pos), ready_pid) >= 0:
		return -1
	var best := -1
	var near := MEDAL   # the icon alone: around it, the province answers
	for q: Dictionary in game.quests:
		if quest_shown(q) and (scope.is_empty() or scope.has(q.prov)):
			var d := m.distance_to(medal_at(q.prov, QUEST_R))
			if d <= near:
				near = d
				best = q.prov
	return best


func _hover_quest(p: int) -> void:
	if p == hover_quest:
		return
	hover_quest = p
	if not _dragging:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if p >= 0 or hover >= 0 else Control.CURSOR_ARROW
	quest_hovered.emit(p)
	aims.queue_redraw()


# --- Reach and path -----------------------------------------------------------

## Distances and shortest marches from each start (game.march_tree: enemy troops stop them).
func _compute_paths() -> void:
	_dist = {}
	_trees = {}
	_best = {}
	if reach.is_empty():
		return
	for st: Variant in reach_starts:
		var t: Dictionary = game.march_tree(st, 4, reach_fac, reach_solo)
		_trees[st] = t
		for p: Variant in t.dist:
			if p == st or reach.has(p):
				_dist[p] = mini(_dist.get(p, 99), t.dist[p])


func _path_to(st: int, p: int) -> Array:
	var all := _paths_to(st, p)
	return all[alt_i % all.size()] if not all.is_empty() else []


## Every shortest march from st to p, shortest line first (at most 6).
func _paths_to(st: int, p: int) -> Array:
	if not _trees.has(st):
		return []
	var key := Vector2i(st, p)
	if not _best.has(key):
		_best[key] = _sorted_paths(st, p, _trees[st], "" if reach_solo else reach_fac)
	return _best[key]


func _alt_count() -> int:
	var n := 0
	if reach.has(hover):
		for st: Variant in reach_starts:
			n = maxi(n, _paths_to(st, hover).size())
	return n


## Among the shortest marches of a tree (game.march_tree), the one with the shortest line on the map.
func _pick_path(st: int, p: int, tree: Dictionary, c: String) -> Array:
	var all := _sorted_paths(st, p, tree, c)
	return all[0] if not all.is_empty() else []


func _sorted_paths(st: int, p: int, tree: Dictionary, c: String) -> Array:
	if not tree.dist.has(p) or p == st:
		return []
	var paths := [[p]]
	while paths[0][0] != st:
		var next := []
		for path: Variant in paths:
			var head: int = path[0]
			for n: Variant in game.provinces[head].adj:
				if tree.dist.get(n, -1) == tree.dist[head] - 1 and (n == st or c == "" or not game.blocks(n, c)):
					next.append([n] + path)
		paths = next
	var out := []
	for path: Variant in paths.slice(0, 6):
		var line: PackedVector2Array = route(path).line
		var n := 0.0
		for i in line.size() - 1:
			n += line[i].distance_to(line[i + 1])
		out.append([n, path])
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
	return out.map(func(e: Variant) -> Variant: return e[1])


## Banner line for the hovered province while a march is chosen: why it is out of reach,
## or its other marches.
func hint() -> String:
	if not why.is_empty():
		return "%s hors de portée : %s." % [game.provinces[hover].name, why.text]
	_compute_paths()
	var note: String = "%s : %s." % [game.provinces[hover].name, limits[hover].text] if limits.has(hover) else ""
	var n := _alt_count()
	if n < 2:
		return note
	var vias := []
	for st: Variant in reach_starts:
		for path: Variant in _paths_to(st, hover):
			var via: String = " puis ".join(path.slice(1, path.size() - 1).map(func(q: Variant) -> Variant: return game.provinces[q].name))
			if not vias.has(via):
				vias.append(via)
	return ("" if note == "" else note + "\n") + "%d trajets vers %s : par %s · %s : trajet suivant (%d/%d)" % [n, game.provinces[hover].name, " ou par ".join(vias), Keybinds.first_label("next_path"), alt_i % n + 1, n]


## The marches drawn to p become those the figurines walk (travel) when the move is played.
func commit_path(p: int) -> void:
	chosen = {}
	for st: Variant in reach_starts:
		var path := _path_to(st, p)
		if path.size() >= 2:
			chosen[Vector2i(st, p)] = path


## Best march from a to b for side c ("" = ignore troops), [] if out of reach.
func best_path(a: int, b: int, c: String, rng_: int) -> Array:
	return _pick_path(a, b, game.march_tree(a, rng_, c, c == ""), c)


## March drawn on the map: {"line": points from token to token, "stops": the deepest point of each
## province crossed}. The line keeps to the land of the march's provinces, province after province,
## never on a mountain (relief.png, ranges between provinces) unless no way round exists (climbs);
## straight where it can, corners rounded, no loop.
func route(path: Array, off := Vector2.ZERO) -> Dictionary:
	var key := str(path)
	if not _routes.has(key):
		_routes[key] = _find_route(path)
	var r: Dictionary = _routes[key]
	var line := PackedVector2Array()
	for pt: Vector2 in r.line:
		line.append(pt + off)
	return {"line": line, "stops": r.stops}


const GRID := 4   # map pixels per cell of the route grid
const COLS := int(MapData.SIZE.x / GRID)
const ROWS := int(MapData.SIZE.y / GRID)
var _cells := PackedByteArray()   # cell -> R of provinces.png (province index + 1, 255 mountain)
var _edge := PackedByteArray()    # cell -> B (distance to the province edge, 1/8 px)
var _relief := PackedByteArray()  # cell -> 255 on a mountain range drawn inside a province
var _boxes := {}                  # R value -> Rect2i of its cells
var _routes := {}                 # str(path) -> {"line", "stops"}


func _find_route(path: Array) -> Dictionary:
	var w := COLS
	if _cells.is_empty():
		var img: Image = idx_img.duplicate()
		img.convert(Image.FORMAT_RGB8)
		img.resize(w, ROWS, Image.INTERPOLATE_NEAREST)
		var data := img.get_data()
		_cells.resize(data.size() / 3)
		_edge.resize(data.size() / 3)
		var rel: Image = (load("res://assets/map/relief.png") as Texture2D).get_image()
		rel.convert(Image.FORMAT_L8)
		rel.resize(w, ROWS, Image.INTERPOLATE_NEAREST)
		_relief = rel.get_data()
		for c in _cells.size():
			_cells[c] = data[c * 3]
			_edge[c] = data[c * 3 + 2]
			var cell := Vector2i(c % w, c / w)
			_boxes[_cells[c]] = _boxes[_cells[c]].expand(cell) if _boxes.has(_cells[c]) else Rect2i(cell, Vector2i.ONE)
	var order := {}
	for k in path.size():
		order[MapData.PROV[game.provinces[path[k]].name].idx] = k
	var raw := PackedVector2Array([game.provinces[path[0]].pos])
	var ks := [0]
	var climb := {}   # cell -> true: over a mountain where the grid path had to; false: near the grid path
	if _relief[_cell(raw[0])]:
		climb[_cell(raw[0])] = true
	for k in range(1, path.size()):
		var last := k == path.size() - 1
		var b: int = MapData.PROV[game.provinces[path[k]].name].idx
		var leg := _leg(raw[raw.size() - 1], game.provinces[path[k]].pos, MapData.PROV[game.provinces[path[k - 1]].name].idx, b)
		if not last:   # an intermediate province: stop once well inside it, go on from there
			var cut := leg.size() - 1
			for n in leg.size():
				var c := _cell(leg[n])
				if _cells[c] == b and _edge[c] >= 12 * 8 and not _relief[c]:
					cut = n
					break
			leg = leg.slice(0, cut + 1)
		for n in range(1, leg.size()):
			var c := _cell(leg[n])
			if _relief[c] or not order.has(_cells[c]):
				climb[c] = true
			raw.append(leg[n])
			ks.append(maxi(ks[ks.size() - 1], order.get(_cells[c], 0) if not _relief[c] else ks[ks.size() - 1]))
		ks[ks.size() - 1] = k
	if not climb.is_empty():
		climbs[str(path)] = true
	var w2 := COLS
	for pt in raw:   # the grid path's border crossings stay open to the straightened line
		var c0 := _cell(pt)
		for d: Variant in [0, 1, -1, w2, -w2, w2 + 1, w2 - 1, -w2 + 1, -w2 - 1]:
			if c0 + d >= 0 and c0 + d < _cells.size() and not climb.has(c0 + d):
				climb[c0 + d] = false
	var line := _round(_pull(raw, ks, order, climb), order, climb)
	var stops := []
	for k in range(1, path.size() - 1):   # a dot where the line is deepest in each province crossed
		var best := line[0]
		var depth := -1
		for i in line.size() - 1:
			for t in 4:
				var pt := line[i].lerp(line[i + 1], t / 4.0)
				var c := _cell(pt)
				if order.get(_cells[c], -1) == k and not _relief[c] and _edge[c] > depth:
					depth = _edge[c]
					best = pt
		stops.append(best)
	return {"line": line, "stops": stops}


var climbs := {}   # str(path) -> true: no way round a mountain, the line climbs it
const MARGIN := 12 * 8   # straight stretches keep 12 px off province edges (edge unit: 1/8 px)


func _cell(pt: Vector2) -> int:
	return clampi(int(pt.y / GRID), 0, ROWS - 1) * COLS + clampi(int(pt.x / GRID), 0, COLS - 1)


## Province step reached going straight from a (at step k) to b, -1 if it leaves the march's land,
## goes on a mountain, skips a province or hugs an edge away from the grid path.
func _sight(a: Vector2, b: Vector2, k: int, order: Dictionary, climb: Dictionary) -> int:
	var n := int(a.distance_to(b)) + 1
	for i in n + 1:
		var c := _cell(a.lerp(b, float(i) / n))
		if climb.get(c, false):
			continue
		if _relief[c] or not order.has(_cells[c]) or (_edge[c] < MARGIN and not climb.has(c)):
			return -1
		var s: int = order[_cells[c]]
		if s < k or s > k + 1:
			return -1
		k = s
	return k


## String pulling: from each corner, straight to the farthest point still in sight.
func _pull(raw: PackedVector2Array, ks: Array, order: Dictionary, climb: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array([raw[0]])
	var i := 0
	while i < raw.size() - 1:
		var j := i + 1
		for t in range(raw.size() - 1, i + 1, -1):
			if _sight(raw[i], raw[t], ks[i], order, climb) == ks[t]:
				j = t
				break
		out.append(raw[j])
		i = j
	return out


## Corners rounded by a quadratic curve, as wide as the land allows (never wider than half a side).
func _round(pts: PackedVector2Array, order: Dictionary, climb: Dictionary) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var r := minf(60.0, minf(p.distance_to(pts[i - 1]), p.distance_to(pts[i + 1])) * 0.48)
		var arc := PackedVector2Array([p])
		while r >= 4.0:
			var p1 := p.move_toward(pts[i - 1], r)
			var p2 := p.move_toward(pts[i + 1], r)
			arc = PackedVector2Array()
			for t in 9:
				var f := t / 8.0
				arc.append(p1.lerp(p, f).lerp(p.lerp(p2, f), f))
			var ok := true
			for t in 8:
				if _sight(arc[t], arc[t + 1], 0, _any(order), climb) < 0:
					ok = false
					break
			if ok:
				break
			arc = PackedVector2Array([p])
			r *= 0.5
		out.append_array(arc)
	out.append(pts[pts.size() - 1])
	return out


func _any(order: Dictionary) -> Dictionary:   # every province of the march at step 0: no order check
	var o := {}
	for idx: Variant in order:
		o[idx] = 0
	return o


## Grid path from pa to pb through the provinces of R values ra and rb, off the mountains; over one
## (cheapest crossing) only when there is no way round. Straight line if none.
func _leg(pa: Vector2, pb: Vector2, ra: int, rb: int) -> PackedVector2Array:
	var w := COLS
	var box: Rect2i = _boxes.get(ra, Rect2i(Vector2i(pa / GRID), Vector2i.ONE)).merge(_boxes.get(rb, Rect2i(Vector2i(pb / GRID), Vector2i.ONE)))
	box = box.grow(2).intersection(Rect2i(0, 0, w, _cells.size() / w))
	var from := Vector2i(pa / GRID)
	var to := Vector2i(pb / GRID)
	for climb: Variant in [false, true]:
		var astar := AStarGrid2D.new()
		astar.region = box
		astar.cell_size = Vector2(GRID, GRID)
		astar.offset = Vector2(GRID, GRID) / 2.0
		astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		astar.update()
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var c := y * w + x
				var own := _cells[c] == ra or _cells[c] == rb
				if own and not _relief[c]:
					astar.set_point_weight_scale(Vector2i(x, y), 1.0 + 24.0 / (2.0 + _edge[c] / 8.0))   # off the edges
				elif climb and (own or _cells[c] == 255):
					astar.set_point_weight_scale(Vector2i(x, y), 8.0)
				else:
					astar.set_point_solid(Vector2i(x, y))
		if not box.has_point(from) or not box.has_point(to):
			break
		astar.set_point_solid(from, false)
		astar.set_point_solid(to, false)
		var found := astar.get_point_path(from, to)
		if found.size() >= 2:
			found[0] = pa
			found[found.size() - 1] = pb
			return found
	return PackedVector2Array([pa, pb])


# --- Drawing ------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if game == null or pal_img == null:
		return
	_compute_paths()
	_update_label_colors()
	lay_names()
	var sides := {}   # province -> {controlling house: true} of the troops there
	for u: Dictionary in game.units:
		sides.get_or_add(u.prov, {})[game.ctrl(u.fac)] = true
	# province colours: owner and highlight
	var zone := {}   # names of the provinces outlined together
	for p: Dictionary in game.provinces:
		var info: Dictionary = MapData.PROV[p.name]
		var hi := Color(0, 0, 0, 0)
		if flash.has(p.id):
			hi = Color(flash[p.id], 0.55)
		if reach.has(p.id):
			hi = Color(1, 1, 1, 0.34 if _dist.get(p.id, 1) <= 1 else 0.22)   # lit, the house colour stays
		elif not limits.is_empty() and not reach_starts.has(p.id):
			hi = Color(BG, 0.58)   # out of reach: darker, readable without colours
		if why.get("blockers", []).has(p.id):
			hi = Color(UITheme.DANGER, 0.3)
		var hk: float = 1.0 if (p.id == hover and not anim) else _hov_k.get(p.id, 0.0)
		if hk > 0.0:
			var hc := Color(UITheme.DANGER, 0.4) if not why.is_empty() else Color(1, 1, 1, 0.25)
			hi = Color(hc, hc.a * hk) if hi.a == 0.0 else hi.lerp(hc, hk)
		if p.id == selected:
			hi = Color(1, 1, 1, 0.45 if limits.is_empty() else 0.1)
		if p.id == peek:
			hi = Color(GOLD, 0.7)
		if hi.a == 0.0 and mode != "":
			hi = _mode_tint(p)
		if not scope.is_empty() and not scope.has(p.id):
			hi = Color(BG, 0.8)
		pal_img.set_pixel(info.idx, 0, info.base)
		pal_img.set_pixel(info.idx, 1, Look.map_col(p.owner))
		# one outline round the start and where the march can go
		var ringed: bool = not reach.is_empty() and (reach.has(p.id) or reach_starts.has(p.id)) and (scope.is_empty() or scope.has(p.id))
		_hi[info.idx] = [hi, p.id == selected or reach.has(p.id)]
		pal_img.set_pixel(info.idx, 4, REACH_LINE if ringed else Color(0, 0, 0, 0))
		if ringed:
			zone[p.name] = true
		# hatching: the owner has enemies on the spot (contested province)
		var oc := game.ctrl(p.owner) if p.owner != "" else ""
		var contested: bool = p.owner != "" and sides.get(p.id, {}).keys().any(func(c: Variant) -> bool: return c != oc)
		if not limits.is_empty():
			var w: Dictionary = limits.get(p.id, {})
			var shut: bool = not w.get("ok", true) and w.near and (scope.is_empty() or scope.has(p.id))
			pal_img.set_pixel(info.idx, 3, Color(UITheme.DANGER_LINE, 0.55) if shut else Color(0, 0, 0, 0))   # in range but barred
			continue
		pal_img.set_pixel(info.idx, 3, Color(INK, 0.3) if contested else Color(0, 0, 0, 0))   # lighter: the stripes no longer outshout names and pieces
	for i in MapData.GAPS.size():   # a mountain gap the zone encloses gets no outline
		var inside: bool = MapData.GAPS[i].all(func(n: String) -> bool: return zone.has(n))
		pal_img.set_pixel(MapData.GAP + i, 4, REACH_LINE if inside else Color(0, 0, 0, 0))
	if zone != _zone:
		_zone = zone
		_zone_k = 0.0
	_ease_lit(0.0)   # what is shown stays; the next frames ease it
	_show_lit()
	pal_tex.update(pal_img)
	board_mat.set_shader_parameter("zone", not zone.is_empty())
	_redraw_marks()
	signs.queue_redraw()


## How dark province p is shown now (0..1): out of reach of the march aimed, or out of play.
func veiled(p: Dictionary) -> float:
	var c: Color = _lit.get(MapData.PROV[p.name].idx, [Color(0, 0, 0, 0)])[0]
	return c.a if c.v < 0.3 else 0.0


## A layer of the board the size of the map, drawn by paint.
func _sheet(paint: Callable) -> Control:
	var c := Control.new()
	c.size = MapData.SIZE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(paint)
	board.add_child(c)
	return c


func _redraw_marks() -> void:
	aims.queue_redraw()
	marks.queue_redraw()
	flashes.queue_redraw()


## A province quest the viewer may know of, still open.
func quest_shown(q: Dictionary) -> bool:
	return q.kind == "prov" and not q.closed and game.quest_seen(q, viewer)


func _draw_aims() -> void:
	if game == null:
		return
	for q: Dictionary in game.quests:
		if quest_shown(q):
			_draw_objective(q.prov, GOLD, "quest", QUEST_R, 0.0, q.prov == hover_quest)
	if game.ether_open(viewer):
		_draw_objective(game.ether_prov, ETHER, "ether", 52.0, 1.7)


func _draw_marks() -> void:
	if game == null:
		return
	var font: Font = _mark_font if _mark_font else ThemeDB.fallback_font
	for p: Dictionary in game.provinces:
		tokens.draw(marks, p, font)
	_draw_path()


## Middle of the medallion of an objective in province p, whose circle has radius r: on the
## circle, top right, or beside the heroes standing there.
func medal_at(p: int, r: float) -> Vector2:
	return game.provinces[p].pos + Vector2(maxf(r * 0.71, tokens.heroes_right(p) + MEDAL), -r * 0.71)


## Objective on the map (province quest, Ether Emanation): dashed circle that
## rotates slowly, and above it a medallion with its icon, which floats. Nothing moves
## without animations. lit: under the mouse. phase: offsets neighbouring objectives so they do not beat together.
func _draw_objective(p: int, col: Color, icon: String, r: float, phase: float, lit := false) -> void:
	var c: Vector2 = game.provinces[p].pos
	var t := _mark_t + phase
	var spin := t * 0.35 if anim else 0.0
	var dashes := 14
	for i in dashes:
		var a0 := spin + TAU * i / dashes
		aims.draw_arc(c, r, a0, a0 + TAU / dashes * 0.55, 6, Color(col, 0.95), 4.0, true)
	var bob := sin(t * 2.2) * 2.0 if anim else 0.0
	var b := medal_at(p, r) + Vector2(0, bob)
	var k := 1.2 if lit else 1.0
	if lit:
		aims.draw_circle(b, 26.0, Color(col, 0.35))
	elif anim:   # halo that breathes around the medallion
		aims.draw_circle(b, 21.0 + 3.0 * sin(t * 2.2), Color(col, 0.18))
	aims.draw_circle(b, MEDAL * k, BG)
	aims.draw_arc(b, MEDAL * k, 0, TAU, 32, col, 3.0, true)
	var tx: Texture2D = Icons.tex(icon, 20, col)
	aims.draw_texture_rect(tx, Rect2(b - Vector2(10, 10) * k, Vector2(20, 20) * k), false)


## Ghost path from each starting province to the hovered province, border by border:
## the other equal marches faint; out of reach, the march barred in red and a cross on each blocker.
func _draw_path() -> void:
	if soft:
		return
	if not why.is_empty():
		for st: Variant in reach_starts:
			var w: Array = why.blockers
			if w.is_empty():
				break
			var path := best_path(st, hover, "", 4)
			if path.size() >= 2 and path.any(func(q: Variant) -> bool: return w.has(q)):
				var r := route(path)
				_draw_arrow(r.line, r.stops, UITheme.DANGER, 0.6)
				for i in range(1, path.size() - 1):
					if w.has(path[i]):   # the way is cut here
						_cross(marks, r.stops[i - 1], 15.0 / _scale())
						break
		return
	if not reach.has(hover):
		return
	for st: Variant in reach_starts:
		var all := _paths_to(st, hover)
		for i in all.size():
			if i != alt_i % all.size() and all[i].size() >= 2:
				var r := route(all[i])
				_draw_arrow(r.line, r.stops, reach_col, 0.55, 0.7)
	for st: Variant in reach_starts:
		var path := _path_to(st, hover)
		if path.size() >= 2:
			var r := route(path)
			_draw_arrow(r.line, r.stops)


## Signs of the march being aimed (limits): kind -> icon, colour. "cut" shows as a bare red cross, "stop" on a red disc.
const SIGNS := {"stop": ["duel", UITheme.IVORY], "leave": ["flag_down", UITheme.GOLD], "cut": ["close", UITheme.DANGER],
	"truce": ["treaty", UITheme.DANGER], "far": ["boots", UITheme.MUTED], "spent": ["hourglass", UITheme.MUTED],
	"here": ["dot", UITheme.MUTED], "none": ["close", UITheme.MUTED]}
const SIGN_UP := 34.0   # above the province's token, map pixels
const REACH_PX := 6.5   # outline of where a march can go, on screen
const REACH_LINE := Color("#fff6d6")   # lighter than any house colour


## One sign per province in range that the march cannot reach, cross or keep whole; words under the
## mouse and on what bars the hovered province, on all of them when the map is close enough.
func _draw_limits() -> void:
	var words := {}
	for p: int in limits:
		var w: Dictionary = limits[p]
		if not scope.is_empty() and not scope.has(p):
			continue
		if p == hover or why.get("blockers", []).has(p):
			words[p] = true
		elif w.near:
			_draw_sign(p, w, _scale() > 1.1 and w.kind != "cut")
	for p: int in why.get("blockers", []):
		words[p] = true
	for p: int in words:   # last: over the others
		if limits.has(p):
			_draw_sign(p, limits[p], true)


## Dark pill with the icon of the limit w, and its short words. Same size on screen at every zoom;
## goes above the province's name rather than over it. A cross goes with the flag of companies enemies hold back.
func _draw_sign(p: int, w: Dictionary, with_words: bool) -> void:
	var look: Array = SIGNS[w.kind]
	var k := 1.0 / _scale()
	var font := UITheme.sans_bold
	var fs := UITheme.FS_SMALL
	var wide := font.get_string_size(w.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0 if with_words else 0.0
	var held: bool = w.kind == "leave" and w.get("cut", false)
	if held:
		wide += 24.0
	var box := Rect2(-(30.0 + wide) / 2.0, -15.0, 30.0 + wide, 30.0)
	var at: Vector2 = game.provinces[p].pos + Vector2(0, -SIGN_UP - 15.0 * k)
	var l: Label = name_labels[p][0]
	var half := Vector2(l.get_minimum_size().x / 2.0, 11.0) * l.scale
	var name_box := Rect2(l.position + l.pivot_offset - half, half * 2.0)
	if game.provinces[p].capital:
		name_box = tokens.plate_rect(p)
	if name_box.intersects(Rect2(at + box.position * k, box.size * k)):
		at.y = name_box.position.y - 16.0 * k
	signs.draw_set_transform(at, 0.0, Vector2(k, k))
	if w.kind == "cut" and not with_words:
		signs.draw_set_transform(Vector2.ZERO)
		_cross(signs, at, 13.0 * k)
		return
	signs.draw_style_box(UITheme.box(UITheme.WAX if w.kind == "stop" else BG, 15, Vector4.ZERO, UITheme.DANGER_LINE if held else look[1], 2), box)
	signs.draw_texture_rect(Icons.tex(look[0], 18, look[1]), Rect2(box.position + Vector2(6, 6), Vector2(18, 18)), false)
	if held:
		signs.draw_set_transform(at + Vector2(box.position.x + 38.0, 0) * k)
		_cross(signs, Vector2.ZERO, 7.0 * k)
		signs.draw_set_transform(at, 0.0, Vector2(k, k))
	if with_words:
		signs.draw_string(font, Vector2(box.position.x + (52.0 if held else 28.0), 6.0), w.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.TEXT)
	signs.draw_set_transform(Vector2.ZERO)


## Red cross, light then dark round it: shows on any house colour. r: half its side, map pixels.
func _cross(on: Control, c: Vector2, r: float) -> void:
	for layer: Array in [[UITheme.BG, 1.15], [UITheme.IVORY, 0.85], [UITheme.DANGER_LINE, 0.5]]:
		var over: float = r * 0.12 * (3.0 * float(layer[1]) - 1.5)   # each layer peeps out at the ends too
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			on.draw_line(c - d * (r + over), c + d * (r + over), layer[0], r * float(layer[1]), true)


## Arrow along a march: ring at the start, a dot on each province crossed, head on the target.
func _draw_arrow(pts: PackedVector2Array, stops: Array, tint := Color(0, 0, 0, 0), alpha := 1.0, w := 1.0) -> void:
	w /= clampf(zoom, 0.7, 2.2)   # stroke keeps about the same size on screen at every zoom
	var col := Color(reach_col if tint.a == 0.0 else tint, 0.95 * alpha)
	var ink := Color(BG, 0.85 * alpha)
	var head := 26.0 * w
	var tip := pts[pts.size() - 1]
	var k := pts.size() - 2   # the head points along the last straight stretch, not a chord of the final bend
	while k > 0 and pts[k].distance_to(tip) < head * 1.4:
		k -= 1
	var dir := (tip - pts[k]).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var body := pts.slice(0, k + 1)
	body.append(tip - dir * head * 0.6)
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([tip, tip - dir * head + side * head * 0.55, tip - dir * head - side * head * 0.55])
	marks.draw_polyline(body, ink, 13.0 * w, true)
	marks.draw_colored_polygon(PackedVector2Array([tip + dir * 4, tri[1] - dir * 3 + side * 4, tri[2] - dir * 3 - side * 4]), ink)
	marks.draw_arc(pts[0], 11.0 * w, 0, TAU, 32, ink, 9.0 * w, true)
	for st: Variant in stops:
		marks.draw_circle(st, 9.0 * w, ink)
	marks.draw_polyline(body, col, 7.0 * w, true)
	marks.draw_colored_polygon(tri, col)
	marks.draw_arc(pts[0], 11.0 * w, 0, TAU, 32, col, 5.0 * w, true)
	for st: Variant in stops:
		marks.draw_circle(st, 5.5 * w, col)
		marks.draw_circle(st, 2.5 * w, ink)
