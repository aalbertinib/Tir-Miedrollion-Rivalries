class_name ShortList
extends ScrollContainer
## A column as tall as its content, up to a share of the window: beyond that it scrolls.

const AROUND := 262.0   # title and commands of its sheet, on a phone

var col: VBoxContainer
var _share := 0.5
var _least := 0.0
var _around := AROUND


static func make(share: float, gap := 0, least := 0.0, around := AROUND) -> ShortList:
	var s := ShortList.new()
	s._share = share
	s._least = least
	s._around = around
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.col = VBoxContainer.new()
	s.col.add_theme_constant_override("separation", gap)
	s.col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(s.col)
	s.col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.col.minimum_size_changed.connect(s.fit)
	return s


## Takes the height of the content now (it follows by itself one layout later). No bar while
## everything fits: a bar that comes and goes narrows the text, which changes its height, forever.
func fit() -> void:
	if is_inside_tree():
		var h := col.get_combined_minimum_size().y
		var most := maxf(_least, minf(get_viewport_rect().size.y * _share, get_viewport_rect().size.y - _around))
		var bar := ScrollContainer.SCROLL_MODE_AUTO if h > most else ScrollContainer.SCROLL_MODE_SHOW_NEVER
		if vertical_scroll_mode != bar:
			vertical_scroll_mode = bar
		custom_minimum_size.y = clampf(h, _least, most)
