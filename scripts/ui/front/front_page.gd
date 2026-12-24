class_name FrontPage
extends GameScreen
## A screen shown before the game, straight on the slate: no map behind, no veil.
## SetupScreen and TitleMenu mount one at a time in the main node.

const RAIL_H := 16.0        # where the banners start under the rail, which they hide a little


func mount(host: Control) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(root)
	Platform.keep_safe(root)
	build()
	fill()


## Height of the window, in canvas pixels: banners take a share of it.
func tall() -> float:
	return main.get_viewport_rect().size.y


## Iron rail across the top, its banners hanging from it.
func rail(parent: Node) -> HBoxContainer:
	var v := column(parent, int(RAIL_H - RailBar.TALL))
	v.add_child(RailBar.new())
	return row(v, 28, BoxContainer.ALIGNMENT_CENTER)


## A line of advice or trouble; icon: "info", "warn", "lock"…
static func notice(parent: Node, icon: String, words: String, trouble := true) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = "Pill"
	parent.add_child(pc)
	var h := row(pc)
	h.add_child(Mark.sign(icon, 22.0, "", UITheme.DANGER if trouble else UITheme.MUTED))
	var l := text(h, words, "SmallLabel", UITheme.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 200.0
	return pc


## Label over a control.
static func field(parent: Node, name: String, c: Control) -> void:
	var v := column(parent, 2)
	v.size_flags_horizontal = c.size_flags_horizontal
	line(v, name, "SmallLabel")
	v.add_child(c)
