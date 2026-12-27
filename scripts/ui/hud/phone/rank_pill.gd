class_name RankPill
extends KitButton
## Phone, top right: your emblem, your Prestige and your rank. A touch opens the ranking.

var main: Main
var _pr := ""
var _rank := ""


func _init(m: Main) -> void:
	super()
	main = m
	pressed.connect(main.windows.open.bind("info"))
	touch = 4.0


func fill() -> void:
	var g := main.game
	var at := g.ranked().find(main.acting_house) + 1
	_pr = str(g.players[main.acting_house].pr)
	_rank = "1er" if at == 1 else "%de" % at
	say(tr("Prestige : %s, %s sur %d") % [_pr, _rank, g.order.size()], main.explain.house(main.acting_house).get_slice("\n", 1) + tr("\nClic : classement des maisons."))
	custom_minimum_size = Vector2(60.0 + Paint.width(_pr, UITheme.sans_bold, UITheme.FS_BODY) + Paint.width(_rank, UITheme.sans, UITheme.FS_SMALL), Purse.PILL)
	queue_redraw()


func _paint(_off: Vector2) -> void:
	draw_style_box(UITheme.box(UITheme.PLATE, int(size.y / 2.0), Vector4.ZERO, UITheme.GOLD if has_focus(true) else UITheme.PLATE, 2), Rect2(Vector2.ZERO, size))
	var y := size.y / 2.0
	Paint.house_disc(self, Vector2(23, y), main.acting_house, 15.0)
	var fb := UITheme.sans_bold
	Paint.text(self, Vector2(44, y - fb.get_height(UITheme.FS_BODY) / 2.0), _pr, fb, UITheme.FS_BODY, UITheme.TEXT)
	Paint.text(self, Vector2(50.0 + Paint.width(_pr, fb, UITheme.FS_BODY), y - UITheme.sans.get_height(UITheme.FS_SMALL) / 2.0), _rank, UITheme.sans, UITheme.FS_SMALL, UITheme.MUTED)
