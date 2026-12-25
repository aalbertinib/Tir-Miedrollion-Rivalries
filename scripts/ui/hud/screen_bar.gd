class_name ScreenBar
extends BoxContainer
## The screens of your house, one press away. Computer: a row at the bottom left. Phone: a
## column under the menu, with the news.

const SCREENS: Array[String] = ["armies", "inf", "embassy", "info"]
const PHONE_SCREENS: Array[String] = ["armies", "inf", "embassy"]   # RankPill opens the realm
const GAP := 12.0         # phone: from the menu above and the Actions below

var main: Main
var _by_key := {}


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vertical = main.hud.phone
	add_theme_constant_override("separation", UITheme.SP_2 if vertical else UITheme.SP_4)
	for key: String in PHONE_SCREENS if vertical else SCREENS:
		var s: Array = PauseScreen.SCREENS[key]
		var t := CommandTile.make(s[0], s[1], main.windows.open.bind(key), s[2], "", s[3])
		t.halo = true
		_by_key[key] = t
		add_child(t.sized(46.0))


## The tile that opens screen `key`.
func tile(key: String) -> CommandTile:
	return _by_key.get(key)


## Phone: the news close the column.
func take_news(news: CommandTile) -> void:
	news.halo = true
	add_child(news)


func fill() -> void:
	var hud := main.hud
	var busy := main.mode != "" or hud.hand.recruiting
	visible = not (hud.small and busy) and not (hud.phone and (hud.away() or hud.more.visible))


## Phone: under `menu`, its tiles as large as the room above `low` allows; the news leave
## first (they are in the menu too).
func stand(menu: Rect2, low: float, news: CommandTile) -> void:
	var top := menu.end.y + GAP
	for step: Array in [[true, 42.0], [true, 36.0], [false, 42.0], [false, 36.0], [false, 30.0]]:
		news.visible = step[0]
		for t: CommandTile in get_children():
			t.sized(step[1])
		if get_combined_minimum_size().y <= low - top - GAP:
			break
	reset_size()
	position = Vector2(menu.end.x + 8.0 - size.x, top)
