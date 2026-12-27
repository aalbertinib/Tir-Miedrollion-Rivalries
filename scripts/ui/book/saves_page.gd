class_name SavesPage
extends BookPage
## Saved games of this computer: in progress, finished, unreadable. A click on a line tells
## it on the right page, with what resumes it; boxes (Shift: a range, Ctrl+A: all) choose
## what to delete.

const FILTERS := [["all", "folder", "Toutes", "Toutes les parties enregistrées sur cet ordinateur."], ["live", "play", "En cours", "Parties que vous pouvez reprendre."], ["over", "crown", "Terminées", "Parties déjà gagnées ou perdues."]]
const ASK_WIDTH := 600.0   # sheet that asks before deleting
const ASK_AROUND := 290.0  # that sheet without its list, on a phone

var filter := "all"
var rows: Array = []       # SaveStore.rows()
var ticked := {}           # file -> true
var picked := ""           # file told on the right
var _anchor := ""          # last box ticked without Shift (start of a range)


func _init(m: Main) -> void:
	super(m, "saves")


func build() -> void:
	super()
	ticked = {}
	_anchor = ""
	root.add_child(Keys.new(self))


func fill() -> void:
	rows = main.save_store.rows()
	main.clear_children(left)
	main.clear_children(right)
	main.clear_children(acts)
	var shown := visible_rows()
	if not shown.any(func(r: Dictionary) -> bool: return r.file == picked):
		picked = shown[0].file if not shown.is_empty() else ""
	heading(tr("Sauvegardes"))
	var f := tiles(left, FILTERS, filter, func(k: String) -> void:
		filter = k
		main.windows.refresh())
	var n := ticked_files().size()
	f.add_child(CommandTile.make("check", tr("Tout cocher"), tick_all, tr("Coche ou décoche toutes les parties affichées.\nRaccourci : Ctrl+A"),
		tr("Rien à cocher.") if shown.is_empty() else "").sized(44.0).toggled_on(n > 0 and n == shown.size()))
	var list := scroll(left, 0)
	for r: Dictionary in shown:
		_save_row(list, r)
	if shown.is_empty():
		text(list, tr("Aucune partie. La sauvegarde est automatique à chaque tour ; en ligne, chaque joueur en reçoit une copie."), "MutedLabel")
	var bar := flat(row(left, UITheme.SP_4))
	line(bar, tr_n("%d partie cochée", tr("%d parties cochées"), n) % n if n > 0 else "", "StrongLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(CommandTile.make("trash", tr("Supprimer"), ask_delete, tr("Supprime les parties cochées de cet ordinateur.\nRaccourci : Suppr"), tr("Cochez d'abord les parties à supprimer.") if n == 0 else "").red())
	_tell()


func visible_rows() -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return filter == "all" or (r.over if filter == "over" else not r.over and not r.bad))


## Ticked files among those shown.
func ticked_files() -> Array:
	return visible_rows().map(func(r: Dictionary) -> String: return r.file).filter(func(file: String) -> bool: return ticked.has(file))


func _save_row(parent: Node, r: Dictionary) -> void:
	var h := entry(parent, "%s\n%s" % [r.title, r.sub], r.file == picked, func() -> void:
		picked = r.file
		main.windows.refresh())
	var cb := CheckBox.new()
	cb.set_pressed_no_signal(ticked.has(r.file))
	cb.tooltip_text = tr("Cocher\nMaj + clic : cocher plusieurs lignes à la suite.")
	cb.pressed.connect(func() -> void: tick(r.file, Input.is_key_pressed(KEY_SHIFT)))
	h.add_child(cb)
	_save_words(h, r)


## Crest, title and date of a save.
func _save_words(h: Node, r: Dictionary) -> void:
	h.add_child(Mark.of_house(r.house, 40.0) if r.house != "" else Mark.sign("warn", 30.0, "", UITheme.INK_DANGER))
	words(h, r.title, r.sub, Widgets.color_if(r.bad, UITheme.INK_DANGER))
	if r.over:
		h.add_child(Mark.sign("crown", 22.0, tr("Terminée")))


## Ticks or unticks a file; range: every line since the last one ticked takes its state.
func tick(file: String, range_too := false) -> void:
	var files := visible_rows().map(func(r: Dictionary) -> String: return r.file)
	var on := not ticked.has(file)
	var from := files.find(_anchor) if range_too else -1
	var to := files.find(file)
	if from < 0:
		from = to
		_anchor = file
	for i in range(mini(from, to), maxi(from, to) + 1):
		_set_tick(files[i], on)
	main.windows.refresh()


func tick_all() -> void:
	var shown := visible_rows()
	var on := ticked_files().size() < shown.size()
	for r: Dictionary in shown:
		_set_tick(r.file, on)
	main.windows.refresh()


func _set_tick(file: String, on: bool) -> void:
	if on:
		ticked[file] = true
	else:
		ticked.erase(file)


## The save chosen: its houses, its facts, how to resume it.
func _tell() -> void:
	var i := rows.find_custom(func(s: Dictionary) -> bool: return s.file == picked)
	if i < 0:
		return
	var r: Dictionary = rows[i]
	text(right, r.title, "HeadingLabel")
	if r.bad:
		text(right, r.sub)
		spring(right)
		return
	var body := scroll(right, 0)
	for h: Dictionary in r.details.houses:
		var e := entry(body, "%s, %s\nPrestige : %s\nCapitales : %s\nRichesses : %s" % [h.name, h.who, h.pr, h.caps, h.r], false)
		e.add_child(Mark.of_house(h.house, 32.0))
		words(e, h.name, "", Widgets.color_if(h.human, UITheme.INK_GOLD))
		words(e, h.who).size_flags_stretch_ratio = 1.4
		e.add_child(Mark.sign("prestige", 20.0))
		line(e, h.pr, "StrongLabel").custom_minimum_size.x = 34.0
	for fact: Array in r.details.facts:
		text(body, ("%s : %s" % fact) if fact[0] != "" else fact[1], "SmallLabel")
	if r.over:
		return
	var f := acts
	f.add_child(CommandTile.make("play", tr("Reprendre"), main.save_store.load_from_menu.bind(r.d, "solo"), tr("Reprend en solo : l'ordinateur joue les autres maisons."), r.solo_reason))
	f.add_child(CommandTile.make("link", tr("Héberger"), main.save_store.load_from_menu.bind(r.d, "host"), tr("Reprend en ligne : chaque joueur retrouve sa maison."), r.host_reason))


func ask_delete() -> void:
	var files := ticked_files()
	if files.is_empty():
		return
	var gone := rows.filter(func(r: Dictionary) -> bool: return r.file in files)
	var note := tr("La suppression est définitive, sur cet %s seulement : les autres joueurs gardent leurs copies.") % ("appareil" if Platform.mobile() else "ordinateur")
	if gone.any(func(r: Dictionary) -> bool: return r.current):
		note += tr("\nLa partie en cours sera réenregistrée au prochain tour.")
	var width := minf(ASK_WIDTH, main.get_viewport_rect().size.x - 40.0)
	var body := column(null, UITheme.SP_3)
	var list := ShortList.make(0.4, 0, 0.0, ASK_AROUND)
	body.add_child(list)
	for r: Dictionary in gone:
		_save_words(entry(list.col, "%s\n%s" % [r.title, r.sub]), r)
	body.add_child(BriefView.make(Brief.read(note), width - 56.0, 26.0, main.hints.told))
	main.ask.confirm("trash", tr("Supprimer %s ?") % (tr("cette partie") if files.size() == 1 else tr_n("%d partie", "%d parties", files.size()) % files.size()), "", tr("Supprimer"), main.save_store.delete_files.bind(files), tr("Annuler"), Callable(), body, width)


## Del and Ctrl+A while the page is open.
class Keys extends Node:
	var page: SavesPage

	func _init(p: SavesPage) -> void:
		page = p

	func _unhandled_key_input(ev: InputEvent) -> void:
		var k := ev as InputEventKey
		if not k.pressed or k.echo or page.main.ask.is_open():
			return
		if k.keycode in [KEY_DELETE, KEY_BACKSPACE]:
			page.ask_delete()
		elif k.keycode == KEY_A and k.is_command_or_control_pressed():
			page.tick_all()
		else:
			return
		get_viewport().set_input_as_handled()
