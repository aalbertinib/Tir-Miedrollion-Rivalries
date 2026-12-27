class_name ErrorWindow
extends RefCounted
## Sheet laid when a script or engine error is logged (CrashReport.watch): the details, to
## copy or to put in a report for the developer.

var main: Main
var _muted := false   # « Taire » until the next launch


func _init(m: Main) -> void:
	main = m


## Main polls this; opens once per new batch of errors.
func check() -> void:
	var w := CrashReport.watch
	if w == null or not w.fresh():
		return
	CrashReport.note(tr("erreur (%d au total)") % w.count())
	if _muted or DisplayServer.get_name() == "headless" or main.ask.is_open("error"):
		return
	lay()


func lay() -> void:
	var t := TextEdit.new()
	t.editable = false
	t.custom_minimum_size = Vector2(620, clampf(main.get_viewport_rect().size.y - 340.0, 90.0, 200.0))
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.text = details()
	main.ask.show("warn", tr("Une erreur est survenue"), tr("Vous pouvez continuer, mais la partie risque de mal fonctionner. Envoyez un rapport pour nous aider à corriger l'erreur."), [
		Order.make("mute", tr("Masquer"), tr("N'affiche plus les erreurs jusqu'au prochain lancement."), func() -> void: _muted = true),
		Order.make("copy", tr("Copier"), tr("Copie les détails de l'erreur."), func() -> void: main.copy_text(details(), tr("Erreur copiée."))),
		Order.make("save", tr("Rapport"), tr("Copie un rapport à coller dans un message au développeur.") if Platform.mobile() else tr("Crée un fichier à envoyer au développeur."), export_report),
		Order.make("close", tr("Fermer"), tr("Revient à la partie.\nRaccourci : Échap"), Callable())], Callable(), t, "error", 680.0)


func details() -> String:
	var r := CrashReport.watch.recent() if CrashReport.watch != null else PackedStringArray()
	r.reverse()   # newest first
	return "Version %s · %s %s\n\n%s" % [Version.current(), OS.get_name(), OS.get_version_alias(), "\n\n".join(r)]


func export_report() -> void:
	if Platform.mobile():
		main.copy_text(CrashReport.as_text(), tr("Rapport copié. Collez-le dans un message."))
		return
	var zip := CrashReport.export_now()
	if zip == "":
		main.snack(tr("Impossible de créer le rapport."), "warn")
		return
	main.snack(tr("Rapport créé : %s") % zip.get_file(), "ok")
	CrashReport.open_folder(zip)
