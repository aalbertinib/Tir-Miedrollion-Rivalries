class_name HeroPick
extends KitButton
## A hero to raise: figure in the chosen dye, name, talent, Combativité.

const TELLS := {"dip": "Gagne l'Influence deux fois plus vite.", "str": "+3 en bataille au lieu de +2.", "cha": "Un duel gratuit par tour. Gagne de l'Influence sans armée."}

var profile := ""
var chosen := false
var tex: Texture2D
var figure := 150.0
var card := false      # phone: on a card, the figure at the left, the words beside it
var _words: Label


static func make(k: String, on: bool, t: Texture2D, side: float) -> HeroPick:
	var h := HeroPick.new()
	var d: Dictionary = GameData.HERO_TYPES[k]
	h.profile = k
	h.chosen = on
	h.tex = t
	h.figure = side
	h.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.say(d.n, "%s. Combativité %d, 3 Points de Vie.\nClic : %s." % [d.tal, d.c, "le retirer" if on else "le choisir"])
	h._words = Widgets.label(TELLS[k], "MutedLabel")
	h._words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(h._words)
	h.resized.connect(h._place)
	return h


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return Vector2(270, figure + 12.0) if card else Vector2(230, figure + 118.0)


func _place() -> void:
	if card:
		_words.text = str(TELLS[profile]).replace("Gagne de l'Influence sans", "Influence sans")   # two lines
		_words.position = Vector2(figure - 2.0, 50.0)
		_words.size = Vector2(size.x - figure - 8.0, size.y - 54.0)
		return
	_words.position = Vector2(0, figure + 36.0)
	_words.size = Vector2(size.x - 12.0, 50.0)


func _paint(off: Vector2) -> void:
	if card:
		_paint_card(off)
		return
	var a := 1.0 if chosen else 0.5 + 0.3 * maxf(_lift, 0.0)
	var px := figure * (1.0 if chosen else 0.82)
	draw_texture_rect(tex, Rect2(Vector2(20, figure - px) + off, Vector2(px, px)), false, Color(1, 1, 1, a))
	var d: Dictionary = GameData.HERO_TYPES[profile]
	var y := figure + 2.0
	Paint.text(self, Vector2(0, y), d.n, UITheme.title_font, UITheme.FS_H2, UITheme.TEXT if chosen else UITheme.MUTED)
	Paint.text(self, Vector2(Paint.width(d.n, UITheme.title_font, UITheme.FS_H2) + 12.0, y + 9.0), "choisi" if chosen else "à choisir", UITheme.sans_bold, UITheme.FS_SMALL, UITheme.GOLD if chosen else UITheme.MUTED)
	for i in 3:
		Paint.icon(self, Vector2(10.0 + i * 24.0, size.y - 14.0), "attack", 18, UITheme.GOLD if i < d.c else Color(UITheme.MUTED, 0.45))
	Paint.text(self, Vector2(80, size.y - 26.0), "Combativité", UITheme.sans, UITheme.FS_SMALL, UITheme.MUTED)
	if has_focus(true):
		draw_rect(Rect2(Vector2.ZERO, size).grow(4.0), UITheme.GOLD_HI, false, 3.0)


func _paint_card(off: Vector2) -> void:
	draw_style_box(UITheme.box(UITheme.CARD if chosen else UITheme.SURFACE, UITheme.R_CARD, Vector4.ZERO, UITheme.GOLD if chosen else UITheme.BORDER, 3 if chosen else 1), Rect2(Vector2.ZERO, size))
	draw_texture_rect(tex, Rect2(Vector2(0, size.y - figure - 4.0) + off, Vector2(figure, figure)), false, Color(1, 1, 1, 1.0 if chosen else 0.65))
	var d: Dictionary = GameData.HERO_TYPES[profile]
	Paint.text(self, Vector2(figure - 2.0, 12.0), d.n, UITheme.title_font, UITheme.FS_H2, UITheme.GOLD_HI if chosen else UITheme.TEXT)
	for i in 3:
		Paint.icon(self, Vector2(figure + 18.0 + Paint.width(d.n, UITheme.title_font, UITheme.FS_H2) + i * 20.0, 32.0), "attack", 18, UITheme.GOLD if i < d.c else Color(UITheme.MUTED, 0.45))
	if chosen:
		Paint.badge(self, Vector2(size.x - 8.0, 8.0), "check", UITheme.GOLD, UITheme.INK, 14.0)
