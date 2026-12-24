class_name Order
extends RefCounted
## One order the player can give now, whatever shows it (ring on the map, « Il vous reste
## à faire », a choice sheet): what it says, why it is refused, what it plays.

var icon := ""
var name := ""         # under the icon; two lines at most
var body := ""         # sentence of its bubble
var reason := ""       # why it is refused ("": allowed)
var play: Callable
var key := ""          # Keybinds action ("": none)
var odds := ""         # attack: chances, written on the counter where there is room for them only
var short := ""        # name to go with odds


static func make(icon_name: String, title: String, sentence: String, cb: Callable, why := "", shortcut := "") -> Order:
	var o := Order.new()
	o.icon = icon_name
	o.name = title
	o.body = sentence
	o.play = cb
	o.reason = why
	o.key = shortcut
	return o


## What its counter says when the odds are written on it.
func label() -> String:
	return short if short != "" else name


func allowed() -> bool:
	return reason == ""
