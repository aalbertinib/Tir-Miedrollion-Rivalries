class_name CreditsPage
extends BookPage
## Who made what, and the full licence texts (Licenses).

const PEOPLE := [["Maxime Gutierrez", "Carte, figurines, blasons, icône du jeu, voix"], ["Adrien Albertini", "Jeu, une voix"], ["kiravale, Pixabay", "Musique « Medieval Music »"],
	["Grenze, Alegreya", "Lettres, SIL Open Font License 1.1"], ["Lucide et Feather", "Une partie des icônes, licences ISC et MIT"], ["Godot", "Moteur du jeu, licence MIT"]]


func _init(m: Main) -> void:
	super(m, "settings")


func build() -> void:
	super()
	line(left, "Coulisses", "ScreenLabel")
	var list := scroll(left, 0)
	for p: Array in PEOPLE:
		words(entry(list, "%s\n%s" % p), p[0], p[1])
	var f := row(left, UITheme.SP_4)
	f.add_child(CommandTile.make("undo", "Réglages", main.windows.turn_to.bind("settings"), "Revient aux réglages."))
	line(right, "Licences", "HeadingLabel")
	var t := TextEdit.new()   # read-only: can be selected and copied
	t.editable = false
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.text = Licenses.text()
	right.add_child(t)
