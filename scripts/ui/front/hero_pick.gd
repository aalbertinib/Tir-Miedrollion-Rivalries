class_name HeroPick
extends KitButton
## A hero to raise: figure in the chosen dye, name, talent, Combativité.

const TELLS := {"dip": "Gagne l'Influence deux fois plus vite, jusqu'au palier 5.", "str": "+3 en bataille au lieu de +2.", "cha": "Un duel gratuit par tour. Gagne de l'Influence sans armée."}

var profile := ""
var chosen := false
var tex: Texture2D
var figure := 150.0
var card := false      # phone: on a card, the figure at the left, the words beside it
var _words: Label
var _on := 1.0            # 0 put back, 1 chosen
var _hop := 0.0           # px off the ground
var _ring := 1.0          # 0..1, gold ring spreading at the feet (1: none)
var _feet := 0.5          # where they stand in the picture, share of its width
var _old: Texture2D       # former look, fading out
var _fresh := 1.0


static func make(k: String, on: bool, t: Texture2D, side: float) -> HeroPick:
	var h := HeroPick.new()
	var d: Dictionary = GameData.HERO_TYPES[k]
	h.profile = k
	h.chosen = on
	h._on = float(on)
	h.tex = t
	h.figure = side
	h.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.say(d.n, Lang.t("%s. Combativité %d, 3 Points de Vie.\nClic : %s.") % [d.tal, d.c, Lang.t("le retirer") if on else Lang.t("le choisir")])
	h._words = Widgets.label(TELLS[k], "MutedLabel")
	h._words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(h._words)
	h.resized.connect(h._place)
	return h


## Chosen: steps forward with a hop; put back: steps back.
func step_up(gone := 0.0) -> void:
	if chosen and animate:
		var img := tex.get_image()
		var low := img.get_height() * 7 / 8
		var feet := img.get_region(Rect2i(0, low, img.get_width(), img.get_height() - low)).get_used_rect()
		if feet.has_area():
			_feet = float(feet.get_center().x) / img.get_width()
	play(func(t: float) -> void:
		var k := 1.0 - pow(1.0 - t, 3.0)
		_on = k if chosen else 1.0 - k
		_hop = 16.0 * sin(PI * minf(t * 1.5, 1.0)) if chosen else 0.0
		_ring = clampf(t * 2.0 - 1.0, 0.0, 1.0) if chosen else 1.0
		queue_redraw(), 0.42 if chosen else 0.22, gone)


## New colours or appearance: the former figure melts into this one.
func change_from(t: Texture2D, late: float, gone := 0.0) -> void:
	_old = t
	play(func(v: float) -> void:
		_fresh = v
		queue_redraw(), 0.24, gone, late)


func _figure(r: Rect2, a: float) -> void:
	if _ring > 0.0 and _ring < 1.0:
		draw_set_transform(Vector2(r.position.x + r.size.x * _feet, r.end.y + _hop - 4.0), 0.0, Vector2(1.0, 0.28))
		draw_arc(Vector2.ZERO, r.size.x * lerpf(0.22, 0.5, _ring), 0.0, TAU, 40, Color(UITheme.GOLD_HI, 0.9 * (1.0 - _ring)), 5.0, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if _old and _fresh < 1.0:
		draw_texture_rect(_old, r, false, Color(1, 1, 1, a * (1.0 - _fresh * _fresh)))
	draw_texture_rect(tex, r, false, Color(1, 1, 1, a * (1.0 if _old == null else sqrt(_fresh))))


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(270, figure + 12.0) if card else Vector2(230, figure + 118.0)


func _place() -> void:
	if card:
		_words.text = str(TELLS[profile]).replace("Gagne de l'Influence sans", tr("Influence sans"))   # two lines
		_words.position = Vector2(figure - 2.0, 50.0)
		_words.size = Vector2(size.x - figure - 8.0, size.y - 54.0)
		return
	_words.position = Vector2(0, figure + 36.0)
	_words.size = Vector2(size.x - 12.0, 50.0)


func _paint(off: Vector2) -> void:
	if card:
		_paint_card(off)
		return
	var px := figure * lerpf(0.82, 1.0, _on)
	_figure(Rect2(Vector2(20, figure - px - _hop) + off, Vector2(px, px)), lerpf(0.5 + 0.3 * maxf(_lift, 0.0), 1.0, _on))
	var d: Dictionary = GameData.HERO_TYPES[profile]
	var y := figure + 2.0
	Paint.text(self, Vector2(0, y), d.n, UITheme.title_font, UITheme.FS_H2, UITheme.TEXT if chosen else UITheme.MUTED)
	Paint.text(self, Vector2(Paint.width(d.n, UITheme.title_font, UITheme.FS_H2) + 12.0, y + 9.0), "choisi" if chosen else tr("à choisir"), UITheme.sans_bold, UITheme.FS_SMALL, UITheme.GOLD if chosen else UITheme.MUTED)
	for i in 3:
		Paint.icon(self, Vector2(10.0 + i * 24.0, size.y - 14.0), "attack", 18, UITheme.GOLD if i < d.c else Color(UITheme.MUTED, 0.45))
	Paint.text(self, Vector2(80, size.y - 26.0), tr("Combativité"), UITheme.sans, UITheme.FS_SMALL, UITheme.MUTED)
	if has_focus(true):
		draw_rect(Rect2(Vector2.ZERO, size).grow(4.0), UITheme.GOLD_HI, false, 3.0)


func _paint_card(off: Vector2) -> void:
	draw_style_box(UITheme.box(UITheme.CARD if chosen else UITheme.SURFACE, UITheme.R_CARD, Vector4.ZERO, UITheme.GOLD if chosen else UITheme.BORDER, 3 if chosen else 1), Rect2(Vector2.ZERO, size))
	_figure(Rect2(Vector2(0, size.y - figure - 4.0 - _hop) + off, Vector2(figure, figure)), lerpf(0.65, 1.0, _on))
	var d: Dictionary = GameData.HERO_TYPES[profile]
	Paint.text(self, Vector2(figure - 2.0, 12.0), d.n, UITheme.title_font, UITheme.FS_H2, UITheme.GOLD_HI if chosen else UITheme.TEXT)
	for i in 3:
		Paint.icon(self, Vector2(figure + 18.0 + Paint.width(d.n, UITheme.title_font, UITheme.FS_H2) + i * 20.0, 32.0), "attack", 18, UITheme.GOLD if i < d.c else Color(UITheme.MUTED, 0.45))
	if chosen and _on > 0.0:
		draw_set_transform(Vector2(size.x - 8.0, 8.0), 0.0, Vector2(_on, _on))
		Paint.badge(self, Vector2.ZERO, "check", UITheme.GOLD, UITheme.INK, 14.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
