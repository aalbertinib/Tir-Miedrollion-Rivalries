class_name CreditsPage
extends BookPage
## Who made what, and the full licence texts (Licenses).

const PEOPLE := [["Maxime Gutierrez", "Carte, figurines, blasons, icônes, voix"], ["Adrien Albertini", "Jeu, une voix"], ["kiravale, Pixabay", "Musique « Medieval Music »"],
	["Grenze, Alegreya", "Polices, SIL Open Font License 1.1"], ["Lucide et Feather", "Une partie des icônes, licences ISC et MIT"], ["Godot", "Moteur du jeu, licence MIT"]]

const CHUNK := 120   # lines per frame


func _init(m: Main) -> void:
	super(m, "settings")


func build() -> void:
	super()
	heading(tr("Crédits"))
	var list := scroll(left, 0)
	for p: Array in PEOPLE:
		words(entry(list, "%s\n%s" % p), p[0], p[1])
	var f := flat(row(left, UITheme.SP_4))
	f.add_child(CommandTile.make("undo", tr("Réglages"), main.windows.turn_to.bind("settings"), tr("Revient aux réglages.")))
	line(right, tr("Licences"), "HeadingLabel")
	var t := TextEdit.new()   # read-only: can be selected and copied
	t.editable = false
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(t)
	_load_text(t, Licenses.text().split("\n"), 0)


## Lines of the licences, a few hundred a frame: the page opens at once, the wrapping is spread over frames.
func _load_text(box: Variant, lines: PackedStringArray, from: int) -> void:
	if not is_instance_valid(box) or not (box as Node).is_inside_tree():   # the page left meanwhile
		return
	var t: TextEdit = box
	var to := mini(from + CHUNK, lines.size())
	var part := "\n".join(lines.slice(from, to))
	if from == 0:
		t.text = part
	else:
		var last := t.get_line_count() - 1
		t.insert_text("\n" + part, last, t.get_line(last).length())
	if to < lines.size():
		t.get_tree().process_frame.connect(_load_text.bind(t, lines, to), CONNECT_ONE_SHOT)
