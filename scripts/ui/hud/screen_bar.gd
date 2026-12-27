class_name ScreenBar
extends BoxContainer
## The screens of your house, one press away: a row at the bottom, left on a computer, beside
## the seal on a phone, with the news.

const SCREENS: Array[String] = ["armies", "inf", "embassy", "info"]
const PHONE_SCREENS: Array[String] = ["armies", "inf", "embassy"]   # RankPill opens the realm
const GAP := 10.0         # phone: from the seal

var main: Main
var _by_key := {}


func _init(m: Main) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var phone := main.hud.phone
	add_theme_constant_override("separation", UITheme.SP_2 if phone else UITheme.SP_4)
	for key: String in PHONE_SCREENS if phone else SCREENS:
		var s: Array = PauseScreen.SCREENS[key]
		var t := CommandTile.make(s[0], s[1], main.windows.open.bind(key), s[2], "", s[3])
		t.halo = true
		t.caption = ""
		_by_key[key] = t
		add_child(t.sized(46.0))


## The tile that opens screen `key`.
func tile(key: String) -> CommandTile:
	return _by_key.get(key)


## Phone: the news close the row.
func take_news(news: CommandTile) -> void:
	news.halo = true
	add_child(news)


func fill() -> void:
	var hud := main.hud
	for t: CommandTile in _by_key.values():
		t.keycap = "" if hud.phone else Keybinds.first_label(String(t.get_meta("key", "")))
		t.update_minimum_size()
	if hud.phone:
		visible = not hud.hand.recruiting and not hud.away()
	else:
		visible = not (hud.small and (main.mode != "" or hud.hand.recruiting))


## Phone: ends at `at` (bottom right corner), `room` wide at most; the news leave first (they are
## in the menu too).
func stand(at: Vector2, room: float, news: CommandTile) -> void:
	for with_news: bool in [true, false]:
		news.visible = with_news
		if get_combined_minimum_size().x <= room:
			break
	reset_size()
	position = at - size
