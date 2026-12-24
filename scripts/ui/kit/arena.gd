class_name Arena
extends Control
## Ground of a fight on a phone: each house's colour on its side, a slanted seam between.
## Goes past the safe area, to the edges of the glass.

const SLANT := 46.0
const PAST := 160.0

var ours := Color.WHITE
var theirs := Color.WHITE


static func make(us: String, them: String) -> Arena:
	var a := Arena.new()
	a.ours = Look.col(us)
	a.theirs = Look.col(them)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(-PAST))
	return a


func _draw() -> void:
	var mid := size.x / 2.0
	var up := Vector2(mid + SLANT, 0)
	var down := Vector2(mid - SLANT, size.y)
	_side(PackedVector2Array([Vector2.ZERO, up, down, Vector2(0, size.y)]), ours)
	_side(PackedVector2Array([Vector2(size.x, 0), up, down, size]), theirs)


func _side(at: PackedVector2Array, col: Color) -> void:
	var edge := Color(col, 0.46)
	var near := Color(col, 0.08)
	draw_polygon(at, PackedColorArray([edge, near, near, edge]))
