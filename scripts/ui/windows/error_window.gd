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
	CrashReport.note("erreur (%d au total)" % w.count())
	if _muted or DisplayServer.get_name() == "headless" or main.ask.is_open("error"):
		return
	lay()


func lay() -> void:
	var t := TextEdit.new()
	t.editable = false
	t.custom_minimum_size = Vector2(620, 200)
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.text = details()
	main.ask.show("warn", "Quelque chose a cassé", "Vous pouvez continuer, mais la partie peut se comporter bizarrement. Un rapport aide à réparer.", [
		Order.make("mute", "Taire", "Ne plus montrer les erreurs jusqu'au prochain lancement.", func() -> void: _muted = true),
		Order.make("copy", "Copier", "Copie les détails.", func() -> void: main.copy_text(details(), "Erreur copiée.")),
		Order.make("save", "Rapport", "Prépare un fichier à envoyer au développeur.", export_report),
		Order.make("close", "Fermer", "Continue la partie.\nRaccourci : Échap", Callable())], Callable(), t, "error", 680.0)


func details() -> String:
	var r := CrashReport.watch.recent() if CrashReport.watch != null else PackedStringArray()
	r.reverse()   # newest first
	return "Version %s · %s %s\n\n%s" % [Version.current(), OS.get_name(), OS.get_version_alias(), "\n\n".join(r)]


func export_report() -> void:
	var zip := CrashReport.export_now()
	if zip == "":
		main.snack("Rapport impossible à écrire.", "warn")
		return
	main.snack("Rapport prêt : %s" % zip.get_file(), "ok")
	CrashReport.open_folder(zip)
