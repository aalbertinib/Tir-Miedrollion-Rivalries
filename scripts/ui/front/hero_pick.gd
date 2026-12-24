class_name HeroPick
extends KitButton
## A hero to raise: figure in the chosen dye, name, talent, Combativité.

const TELLS := {"dip": "Gagne l'Influence deux fois plus vite.", "str": "+3 en bataille au lieu de +2.", "cha": "Un duel gratuit par tour. Gagne de l'Influence sans armée."}

var profile := ""
var chosen := false
var tex: Texture2D
var figure := 150.0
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
	return Vector2(230, figure + 118.0)


func _place() -> void:
	_words.position = Vector2(0, figure + 36.0)
	_words.size = Vector2(size.x - 12.0, 50.0)


func _paint(off: Vector2) -> void:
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
