class_name LookScreen
extends GameScreen
## The whole map in large, the « Aspect » sliders beside it.

const MAP := preload("res://assets/map/carte.png")
const PROVINCES := preload("res://assets/map/provinces.png")

var _rows: SettingRows
var _side: Vellum
var _mat: ShaderMaterial


func _init(m: Main) -> void:
	super(m)
	veil = 1.0
	_rows = SettingRows.new(m)


func build() -> void:
	_rows.dragging = false
	var h := row(page(24.0, 24.0), UITheme.SP_5)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pic := TextureRect.new()
	pic.texture = MAP
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mat = MapView.look_material(PROVINCES, _owners())
	MapView.set_look(_mat, main.settings)
	pic.material = _mat
	h.add_child(pic)
	_side = Vellum.make(420.0, 26.0)
	_side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_side)


func fill() -> void:
	if _rows.dragging:
		return
	main.clear_children(_side.col)
	line(_side.col, "Aspect de la carte", "HeadingLabel")
	_rows.map_look(_side.col, [_mat])
	MapView.set_look(_mat, main.settings)
	_side.col.add_child(CommandTile.make("undo", "Retour", main.windows.close, "Revient aux réglages.\nRaccourci : Échap"))


## Colours of the current owners, or those of the start when no game runs.
func _owners() -> Texture2D:
	if main.map and main.map.pal_tex:
		return main.map.pal_tex
	var img := Image.create(64, 4, false, Image.FORMAT_RGBA8)
	for n: String in MapData.PROV:
		img.set_pixel(MapData.PROV[n].idx, 1, Look.map_col(MapData.PROV[n].fac))
	return ImageTexture.create_from_image(img)
