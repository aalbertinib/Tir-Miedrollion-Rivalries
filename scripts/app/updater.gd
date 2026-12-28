class_name Updater
extends Node
## Updates from the versions published on GitHub (repo: tir_miedrollion/update/repo in
## project.godot). Only in an exported game: never from the editor.
## It never downgrades: a version is offered only if it is newer.
## Install: downloads the archive for this system, checks its digest (sha256 given by
## GitHub) and its signature (RSA over its sha256, public key UpdateKey.PEM): a hidden line
## `<!-- tm-sig <archive> <base64> -->` in the release notes, else the asset <archive>.sig (0.8.0),
## replaces the game files next to the executable, then relaunches the game. Unsigned or badly
## signed: nothing is installed, the release page opens.
## Protected folder (Program Files…) or unknown system: opens the release page.
## Android: the .apk of the release goes to the system downloader (the user taps its notice, then Install;
## Android itself refuses an .apk not signed with the installed key). Other phones: the release page (page_only).
signal changed

const API := "https://api.github.com/repos/%s/releases/%s"
const LIST := "https://api.github.com/repos/%s/releases?per_page=30"
const RECHECK_S := 30 * 60   # new check as long as the game stays open…
const STALL_S := 30.0       # Android: a download without a new byte for this long is given up
const SILENT_WAIT_S := 25.0  # Android: a silent update ends the game within this time, else it is dropped
const RESUME_CHECK_S := 300  # back in front after this long: new check
const RETRY_S := 90          # … or much sooner after a failure (network, GitHub limit, archives not there yet)
const UA := "Tir-Miedrollion-updater"
const DIR := "user://update/"
const CLEANUP := DIR + "cleanup.txt"   # old files (.old) to delete at the next launch
const JOURNAL := DIR + "unpack.txt"    # files being replaced: an unpack cut short is rolled back at launch
const MAX_ZIP := 512 << 20
const MAX_SIG := 4096

## Offered version: {"v", "zip" (archive URL), "digest", "sig_b64" (signature from the notes),
## "sig" (signature file URL), "page", "why"}; {}: none.
var offer := {}
var state := ""      # "", "checking", "downloading", "installing", "error"
var message := ""    # last error or step, for the setup screen
var _busy := false
var _timer: Timer
var _why_auto := ""   # reason for the last hand-started check (kept for the following ones)
var beta := false     # setting « beta »: pre-releases (RC) offered too
var failed := false   # last check got no answer (network, GitHub limit)
var checked := false  # at least one check answered
var _asked_allow := false  # Android: the Settings page « installer des applis inconnues » was opened once
var _last_check := 0  # Time.get_ticks_msec() of the last answered check


func _ready() -> void:
	_recover()
	_cleanup()
	_linux_entry()
	_timer = Timer.new()   # main.gd starts the first check; the following ones come from here
	_timer.one_shot = true
	_timer.timeout.connect(func() -> void: check_latest(_why_auto))
	add_child(_timer)


## A phone keeps the game in memory for days and pauses its timers in the background: back in front, look again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and Platform.mobile() and not _busy and is_inside_tree() \
			and (_last_check == 0 or Time.get_ticks_msec() - _last_check > RESUME_CHECK_S * 1000):
		check_latest(_why_auto)


## One line on the last check, for the title screen and settings.
func status() -> String:
	if state == "checking":
		return tr("Recherche de mises à jour…")
	if failed and not page_only():
		return tr("Vérification impossible (réseau ou limite GitHub). Nouvel essai automatique.")
	if not offer.is_empty():
		return tr("Nouvelle version %s disponible.") % offer.v
	return tr("Le jeu est à jour.") if checked else ""


func repo() -> String:
	return str(ProjectSettings.get_setting("tir_miedrollion/update/repo", ""))


## True in an exported game (Windows, Linux, macOS, or a phone for the notice), with a repo set.
func enabled() -> bool:
	return OS.has_feature("template") and repo() != "" and (_os_suffix() != "" or page_only())


## Phone without a system downloader we can drive: a newer version only opens its page in the browser.
static func page_only() -> bool:
	return Platform.mobile() and not apk_install()


## Android: the .apk of the release is handed to the system downloader (DownloadManager).
static func apk_install() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func _os_suffix() -> String:
	match OS.get_name():
		"Windows":
			return "windows"
		"Linux":
			return "linux"
		"macOS":
			return "macos"
		"Android":
			return "android"
	return ""


## Is the most recent published version (not a draft; a pre-release only on the beta channel) newer
## than this game? Fills offer if so. We read the list of releases and keep the
## highest by version number, not the one GitHub marks "Latest" (a mark that may stay
## on an older one); among them, the highest that already has this system's verified
## archive (right after a release, the archives arrive a minute later).
## Restarts by itself every RECHECK_S seconds, or RETRY_S after a failure.
func check_latest(why := "") -> void:
	if not enabled():
		return
	if why != "":
		_why_auto = why
	if _busy:   # a check in progress: the next one will come from the timer
		_schedule(RETRY_S)
		return
	_busy = true
	state = "checking"
	changed.emit()
	var r: Variant = await _get_json(_list_url())
	_busy = false
	state = ""
	failed = not r is Array
	if failed:
		changed.emit()
		_schedule(RECHECK_S if page_only() else RETRY_S)
		return
	checked = true
	_last_check = Time.get_ticks_msec()
	var best := pick(r, Version.current(), _os_suffix(), _base(), beta_on())
	if not best.is_empty() and (offer.is_empty() or Version.compare(str(best.v), str(offer.v)) >= 0):
		best["why"] = why if why != "" else str(offer.get("why", ""))
		offer = best
		message = ""
	changed.emit()
	# archive not yet published for the highest: we come back for it soon
	var wait_zip: bool = not page_only() and ((not best.is_empty() and best.zip == "") or best.get("newer_pending", false))
	_schedule(RETRY_S if wait_zip else RECHECK_S)


## Beta channel: the setting, or this game is itself a pre-release (a tester gets the next RC).
func beta_on() -> bool:
	return beta or str(Version.parse(Version.current())[3]) != ""


## Channel switched: forget the offer and look again.
func set_beta(on: bool) -> void:
	beta = on
	offer = {}
	message = ""
	changed.emit()
	check_latest()


func _schedule(s: float) -> void:
	if _timer and is_inside_tree():
		_timer.start(s)


## Pick from GitHub's list: the highest published version, newer than
## current, that has its archive for this system (suffix) with a sha256 digest and an
## address of this repo (base); failing that, the highest without an archive (page only).
## {}: nothing newer. "newer_pending": a higher one is still waiting for its archive.
static func pick(releases: Array, current: String, suffix: String, base: String, pre := false) -> Dictionary:
	var with_zip := {}
	var any := {}
	for r: Variant in releases:
		if not r is Dictionary or r.get("draft", false) or (r.get("prerelease", false) and not pre):
			continue
		var tag := str(r.get("tag_name", ""))
		if not Version.valid(tag):
			continue
		var v := tag.strip_edges().trim_prefix("v").trim_prefix("V")
		if Version.compare(v, current) <= 0:
			continue
		var e := _entry(r, v, suffix, base)
		if any.is_empty() or Version.compare(v, str(any.v)) > 0:
			any = e
		if e.zip != "" and (with_zip.is_empty() or Version.compare(v, str(with_zip.v)) > 0):
			with_zip = e
	if with_zip.is_empty():
		return any
	if not any.is_empty() and Version.compare(str(any.v), str(with_zip.v)) > 0:
		with_zip["newer_pending"] = true
	return with_zip


## {"v", "zip", "digest", "page"} of a version in the list or of a tag.
static func _entry(r: Dictionary, v: String, suffix: String, base: String) -> Dictionary:
	var zip := ""
	var digest := ""
	var zip_name := ""
	var sigs := {}
	var assets: Variant = r.get("assets", [])
	var from := (_root(base)).to_lower()
	for a: Variant in (assets if assets is Array else []):
		if not a is Dictionary:
			continue
		var n := str(a.get("name", ""))
		var url := str(a.get("browser_download_url", ""))
		if not url.to_lower().begins_with(from):
			continue   # only files of this repo: otherwise manual install
		if n.ends_with(".zip.sig") or n.ends_with(".apk.sig"):
			sigs[n] = url
		elif n.ends_with("-%s.%s" % [suffix, "apk" if suffix == "android" else "zip"]):
			var dg := str(a.get("digest", "")) if a.get("digest") != null else ""
			if _digest_ok(dg):
				zip = url
				digest = dg
				zip_name = n
	var page := str(r.get("html_url", ""))
	return {"v": v, "zip": zip, "digest": digest, "sig": str(sigs.get(zip_name + ".sig", "")) if zip != "" else "",
		"sig_b64": note_sig(str(r.get("body", "")) if r.get("body") is String else "", zip_name) if zip != "" else "",
		"page": page if page.to_lower().begins_with(base.to_lower()) else ""}


## A specific version (the host's); failing that the latest, if it is at least as
## recent. Never older than this game.
func want(v: String, why: String) -> void:
	if not Version.valid(v) or Version.compare(v, Version.current()) <= 0:
		return
	while _busy and is_inside_tree():   # the launch check is in progress: wait for it, do not abandon it
		await get_tree().process_frame
	if not offer.is_empty() and Version.compare(str(offer.v), v) >= 0:
		return   # already offered (or newer)
	for tag: Variant in ["tags/v" + v.trim_prefix("v"), "tags/" + v.trim_prefix("v")]:
		if await _find(tag, why):
			return
	await check_latest(why)   # the highest published is necessarily at least as recent, if it exists


## Look for a specific version (tags/…); true if it is kept in offer.
func _find(which: String, why: String, at_least := "") -> bool:
	if not enabled() or _busy:
		return false
	_busy = true
	state = "checking"
	changed.emit()
	var r: Variant = await _get_json(API % [repo(), which])
	_busy = false
	state = ""
	if not r is Dictionary or r.get("draft", false):
		changed.emit()
		return false
	var v := str(r.get("tag_name", "")).strip_edges().trim_prefix("v").trim_prefix("V")
	if not Version.valid(v) or Version.compare(v, Version.current()) <= 0 \
			or (at_least != "" and Version.compare(v, at_least) < 0):
		changed.emit()
		return false
	if not offer.is_empty() and Version.compare(str(offer.v), v) > 0:
		changed.emit()
		return true   # a newer version is already offered
	offer = _entry(r, v, _os_suffix(), _base())
	offer["why"] = why
	message = ""
	changed.emit()
	return true


## Address of the repo's pages and archives: nothing else is downloaded or opened.
func _base() -> String:
	var t := test_base()
	return t if t != "" else "https://github.com/%s/" % repo()


## Test builds only (a debug export carrying `tir_miedrollion/update/test_base`, never committed): a folder served
## by a computer holds `releases.json` (same shape as GitHub's list) and the files it names.
static func test_base() -> String:
	return str(ProjectSettings.get_setting("tir_miedrollion/update/test_base", "")) if OS.is_debug_build() else ""


## Where the files of a release must lie: under the repo's download folder (a test folder is its own root).
static func _root(base: String) -> String:
	return base if test_base() != "" else base + "releases/download/"


func _list_url() -> String:
	var t := test_base()
	return t + "releases.json" if t != "" else LIST % repo()


## "sha256:" and 64 hexadecimal digits (digest given by GitHub for each file).
static func _digest_ok(d: String) -> bool:
	return d.begins_with("sha256:") and d.length() == 71 and d.substr(7).is_valid_hex_number()


func _get_json(url: String) -> Variant:
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	if h.request(url, ["User-Agent: " + UA, "Accept: application/vnd.github+json"]) != OK:
		h.queue_free()
		return null
	var res: Array = await h.request_completed
	h.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return null
	return CrashReport.json((res[3] as PackedByteArray).get_string_from_utf8())


## Downloads and installs offer, then relaunches the game. On failure: message, and the
## release page opens for a manual install.
func install() -> void:
	if offer.is_empty() or _busy:
		return
	if page_only():
		open_page()
		return
	if offer.zip == "" and enabled():
		# offered right after its release: its archives arrive about a minute
		# later. We re-read the version before giving up.
		var v := str(offer.v)
		var why := str(offer.get("why", ""))
		await _find("tags/v" + v, why)
		if offer.get("zip", "") == "":
			await _find("tags/" + v, why)
	if offer.is_empty():   # channel changed while we looked
		return
	if offer.zip == "" or not enabled():
		_busy = false
		state = "error"
		message = tr("L'archive de la version %s pour ce système n'est pas encore en ligne (comptez environ une minute après la publication). Réessayez dans un instant.") % offer.v
		_schedule(RETRY_S)
		changed.emit()
		return
	if apk_install():
		_install_apk(offer.duplicate())
		return
	var root := install_root()
	if root == "" or not writable(root):
		_by_hand(tr("Le dossier du jeu est protégé en écriture : installez la nouvelle version manuellement."))
		return
	var o := offer.duplicate()   # offer can be reset while downloading (channel changed)
	_busy = true
	state = "downloading"
	message = tr("Téléchargement de la version %s…") % o.v
	changed.emit()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var file := ProjectSettings.globalize_path(DIR + "tir-miedrollion-%s.zip" % o.v)
	var h := HTTPRequest.new()
	h.download_file = file
	h.body_size_limit = MAX_ZIP
	h.timeout = 600.0
	add_child(h)
	var res: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0]
	if h.request(o.zip, ["User-Agent: " + UA]) == OK:
		res = await h.request_completed
	h.queue_free()
	_busy = false
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		DirAccess.remove_absolute(file)
		_by_hand(tr("Téléchargement impossible (code %d).") % res[1])
		return
	if not _digest_ok(o.digest) or FileAccess.get_sha256(file) != o.digest.substr(7).to_lower():
		DirAccess.remove_absolute(file)
		_by_hand(tr("Le fichier téléchargé est abîmé : rien n'a été modifié."))
		return
	var b64 := str(o.get("sig_b64", ""))
	var sig := Marshalls.base64_to_raw(b64)
	if b64 == "":
		sig = await _get_sig(str(o.get("sig", "")))
	if not sig_ok(file, sig, UpdateKey.PEM):
		DirAccess.remove_absolute(file)
		_by_hand(tr("La version %s n'a pas la signature du jeu : rien n'a été modifié. Installez-la à la main depuis sa page.") % o.v)
		return
	state = "installing"
	message = tr("Installation de la version %s…") % o.v
	changed.emit()
	var fail := _unpack(file, root)
	DirAccess.remove_absolute(file)
	if fail != "":
		_by_hand(fail)
		return
	_refresh_icons(root)
	message = tr("Version %s installée : le jeu redémarre.") % o.v
	changed.emit()
	await get_tree().create_timer(0.8).timeout
	if OS.get_name() == "macOS":
		OS.create_process("open", ["-n", root])
	else:
		OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()


## Android. First the signature of the announced sha256 (the game's key, like the PC archives): without a valid
## one nothing is downloaded, installed or opened. Then Android's installer, silent when it allows it
## (ApkInstaller), else the system downloader and its notice (the user taps, then Install). Never a web page.
## Android itself also refuses an update that does not carry the installed key.
func _install_apk(o: Dictionary) -> void:
	var url := str(o.get("zip", ""))
	var file := url.get_file()
	var digest := str(o.get("digest", ""))
	if not _digest_ok(digest) or not file.ends_with(".apk") or not file.is_valid_filename():
		_refuse(tr("Le fichier de la version %s n'est pas vérifiable : rien n'a été modifié.") % o.v)
		return
	_busy = true
	var b64 := str(o.get("sig_b64", ""))
	var sig := Marshalls.base64_to_raw(b64) if b64 != "" else await _get_sig(str(o.get("sig", "")))
	_busy = false
	if not hash_sig_ok(digest.substr(7), sig, UpdateKey.PEM):
		_refuse(tr("La version %s n'a pas la signature du jeu : rien n'a été installé.") % o.v)
		return
	var silent := ApkInstaller.sdk() >= ApkInstaller.SDK_SILENT
	if silent and not ApkInstaller.allowed() and not _asked_allow:
		_asked_allow = true
		if ApkInstaller.ask_permission():
			_refuse(tr("Autorisez ce jeu à installer des applications, revenez, puis touchez Réessayer : les prochaines mises à jour se feront presque seules."))
			return
	if silent and ApkInstaller.allowed():
		await _install_silent(o, url, file)
	else:
		_install_by_downloader(url, file)


## Download, check of the file, PackageInstaller session. A successful update ends this process; still running
## after the wait, the session is dropped and the system downloader takes over.
func _install_silent(o: Dictionary, url: String, file: String) -> void:
	var path := ProjectSettings.globalize_path(DIR + "update.apk")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_busy = true
	state = "downloading"
	message = tr("Téléchargement de la version %s…") % o.v
	changed.emit()
	var fail := await _fetch(url, path, STALL_S)
	if fail == "" and FileAccess.get_sha256(path) != str(o.digest).substr(7).to_lower():
		fail = tr("Le fichier téléchargé est abîmé : rien n'a été modifié.")
	if fail != "":
		DirAccess.remove_absolute(path)
		_refuse(fail)
		return
	state = "installing"
	message = tr("Installation de la version %s… Le jeu va se fermer : rouvrez-le ensuite.") % o.v
	changed.emit()
	await get_tree().create_timer(1.0).timeout   # let the message show: writing the session blocks
	if ApkInstaller.session_install(path):
		await get_tree().create_timer(SILENT_WAIT_S).timeout
		ApkInstaller.abandon()
	DirAccess.remove_absolute(path)
	_busy = false
	_install_by_downloader(url, file)


## Downloads url to path, message following the progress; "" when done, else why not. Gives up after
## stall seconds without a new byte: some networks open the connection and send nothing.
func _fetch(url: String, path: String, stall: float) -> String:
	var h := HTTPRequest.new()
	h.download_file = path
	h.body_size_limit = MAX_ZIP
	add_child(h)
	var res := []
	h.request_completed.connect(func(r: int, code: int, _hd: PackedStringArray, _b: PackedByteArray) -> void: res.append_array([r, code]))
	if h.request(url, ["User-Agent: " + UA]) != OK:
		h.queue_free()
		return tr("Téléchargement impossible.")
	var got := 0
	var shown := -1
	var last := Time.get_ticks_msec()
	while res.is_empty():
		await get_tree().create_timer(0.25).timeout
		var n := h.get_downloaded_bytes()
		if n > got:
			got = n
			last = Time.get_ticks_msec()
		var total := h.get_body_size()
		var pc := int(100.0 * got / total) if total > 0 else 0
		if pc / 5 != shown / 5 or shown < 0:
			shown = pc
			message = tr("Téléchargement : %d %%. Gardez le jeu ouvert.") % pc
			changed.emit()
		if res.is_empty() and Time.get_ticks_msec() - last > stall * 1000.0:
			h.cancel_request()
			h.queue_free()
			return tr("Le téléchargement est bloqué à %d %% : plus rien n'arrive. Essayez un autre réseau (Wi-Fi ou données mobiles), sans VPN ni bloqueur, puis réessayez.") % pc
	h.queue_free()
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return tr("Téléchargement interrompu (code %d). Vérifiez votre connexion, puis réessayez.") % res[1]
	return ""


## Nothing installed, nothing opened: only says why.
func _refuse(why: String) -> void:
	_busy = false
	state = "error"
	message = why
	changed.emit()


## System downloader (public Download folder, notice when done). Any failure: the .apk address in the
## browser, which downloads it the same way.
func _install_by_downloader(url: String, file: String) -> void:
	if ApkInstaller.download(url, file):
		state = "downloading"
		message = tr("Le téléchargement a commencé. Quand il est fini, touchez la notification d'Android pour installer.")
		changed.emit()
		await get_tree().create_timer(20.0).timeout
		if state == "downloading" and is_inside_tree():
			state = ""
			changed.emit()
		return
	if OS.shell_open(url) != OK:
		_refuse(tr("Téléchargement impossible."))
		return
	state = "downloading"
	message = tr("Le téléchargement a commencé dans le navigateur. Quand il est fini, ouvrez le fichier pour installer.")
	changed.emit()


## The signature of archive name hidden in release notes ("" if none): `<!-- tm-sig <name> <base64> -->`.
static func note_sig(body: String, name: String) -> String:
	var re := RegEx.create_from_string("<!--\\s*tm-sig\\s+(\\S+)\\s+([A-Za-z0-9+/=]{16,1024})\\s*-->")
	for m in re.search_all(body):
		if m.get_string(1) == name:
			return m.get_string(2)
	return ""


## The signature file (a few hundred bytes) of an archive of this repo; empty if none.
func _get_sig(url: String) -> PackedByteArray:
	if url == "" or not url.to_lower().begins_with((_root(_base())).to_lower()):
		return PackedByteArray()
	var h := HTTPRequest.new()
	h.timeout = 30.0
	h.body_size_limit = MAX_SIG
	add_child(h)
	var res: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if h.request(url, ["User-Agent: " + UA]) == OK:
		res = await h.request_completed
	h.queue_free()
	return res[3] if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200 else PackedByteArray()


## Is sig the RSA signature (SHA-256, PKCS#1 v1.5, as `openssl dgst -sha256 -sign`) of the file by key pem?
static func sig_ok(path: String, sig: PackedByteArray, pem: String) -> bool:
	return FileAccess.file_exists(path) and hash_sig_ok(FileAccess.get_sha256(path), sig, pem)


## The same for a sha256 already known (64 hexadecimal digits).
static func hash_sig_ok(sha: String, sig: PackedByteArray, pem: String) -> bool:
	if sig.is_empty() or sig.size() > MAX_SIG or pem == "":
		return false
	var key := CryptoKey.new()
	if key.load_from_string(pem, true) != OK:
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, sha.hex_decode(), sig, key)


## The release page of the offered version, in the browser; only an address of this repo.
func open_page() -> void:
	var page := str(offer.get("page", ""))
	if page != "" and page.to_lower().begins_with(_base().to_lower()):
		OS.shell_open(page)


func _by_hand(why: String) -> void:
	_busy = false
	state = "error"
	message = why
	changed.emit()
	if not offer.is_empty() and offer.page.to_lower().begins_with(_base().to_lower()):
		OS.shell_open(offer.page)


## What the archive replaces: the executable's folder (Windows, Linux), the .app bundle (macOS).
static func install_root() -> String:
	var exe := OS.get_executable_path()
	if OS.get_name() == "macOS":
		var app := exe.get_base_dir().get_base_dir().get_base_dir()   # …/Tir-Miedrollion.app/Contents/MacOS/Tir-Miedrollion
		return app if app.ends_with(".app") else ""
	return exe.get_base_dir()


static func writable(root: String) -> bool:
	var probe := root.path_join(".tir-miedrollion-write-test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## Replaces the files of root with those of the archive; "" if done. Each file
## is written alongside then renamed (a running executable can be renamed, not
## overwritten); old one becomes .old, deleted at next launch. Any failure rolls back.
func _unpack(zip_path: String, root: String) -> String:
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return tr("Archive illisible.")
	var plan := []   # [path in the archive, destination]
	for f in z.get_files():
		if f.ends_with("/"):
			continue
		var rel := f
		if OS.get_name() == "macOS":
			var cut := f.find(".app/")
			if cut < 0:
				continue
			rel = f.substr(cut + 5)
		if rel == "" or rel.begins_with("/") or rel.contains("..") or rel.contains(":") or rel.contains("\\"):
			z.close()
			return tr("Archive suspecte (chemin %s) : rien n'a été modifié.") % f
		plan.append([f, root.path_join(rel)])
	if plan.is_empty():
		z.close()
		return tr("Archive vide pour ce système.")
	var j := FileAccess.open(JOURNAL, FileAccess.WRITE)
	if j == null:
		z.close()
		return tr("Impossible d'écrire dans le dossier de mise à jour : rien n'a été modifié.")
	j.store_string("\n".join(plan.map(func(p: Variant) -> String: return "%s\t%d" % [p[1], int(FileAccess.file_exists(p[1]))])))
	j.close()
	var done := []   # [destination, old file moved aside or ""]
	var fail := ""
	for p: Variant in plan:
		var dest: String = p[1]
		DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
		var tmp := dest + ".new"
		var w := FileAccess.open(tmp, FileAccess.WRITE)
		if w == null:
			fail = tr("Écriture impossible : %s.") % dest.get_file()
			break
		w.store_buffer(z.read_file(p[0]))
		w.close()
		var old := ""
		var perm := 0
		if FileAccess.file_exists(dest):
			perm = FileAccess.get_unix_permissions(dest)
			old = dest + ".old"
			if FileAccess.file_exists(old):
				DirAccess.remove_absolute(old)
			if DirAccess.rename_absolute(dest, old) != OK:
				DirAccess.remove_absolute(tmp)
				fail = tr("Fichier verrouillé : %s.") % dest.get_file()
				break
		if DirAccess.rename_absolute(tmp, dest) != OK:
			if old != "":
				DirAccess.rename_absolute(old, dest)
			fail = tr("Remplacement impossible : %s.") % dest.get_file()
			break
		if OS.get_name() != "Windows":
			var x: bool = dest.contains("/Contents/MacOS/") or dest.get_extension() in ["x86_64", "sh", "arm64"]
			FileAccess.set_unix_permissions(dest, perm if perm != 0 else (0x1ED if x else 0x1A4))   # 755, 644
		done.append([dest, old])
	z.close()
	if fail != "":
		for d: Variant in done:   # roll back
			if d[1] != "":
				DirAccess.remove_absolute(d[0])
				DirAccess.rename_absolute(d[1], d[0])
			else:
				DirAccess.remove_absolute(d[0])
		DirAccess.remove_absolute(JOURNAL)
		return fail + tr(" Rien n'a été modifié.")
	var olds := done.filter(func(d: Variant) -> bool: return d[1] != "").map(func(d: Variant) -> Variant: return d[1])
	var c := FileAccess.open(CLEANUP, FileAccess.WRITE)
	if c != null:
		c.store_string("\n".join(olds))
		c.close()
	DirAccess.remove_absolute(JOURNAL)
	return ""


## An unpack cut short (game killed, power cut) left old and new files mixed: puts the old ones back.
## Its journal lists each destination and whether it existed before (1) or came with the update (0).
func _recover() -> void:
	if not FileAccess.file_exists(JOURNAL):
		return
	if not FileAccess.file_exists(CLEANUP):   # the cleanup list is written last: without it, the unpack did not finish
		for line in FileAccess.get_file_as_string(JOURNAL).split("\n", false):
			var parts := line.split("\t")
			if parts.size() != 2:
				continue
			var dest := parts[0]
			DirAccess.remove_absolute(dest + ".new")
			if FileAccess.file_exists(dest + ".old"):
				DirAccess.remove_absolute(dest)
				DirAccess.rename_absolute(dest + ".old", dest)
			elif parts[1] == "0" and FileAccess.file_exists(dest):
				DirAccess.remove_absolute(dest)
	DirAccess.remove_absolute(JOURNAL)


## Same path, new icon: shell caches keep the old one until told.
static func _refresh_icons(root: String) -> void:
	match OS.get_name():
		"Windows":
			OS.create_process("ie4uinit.exe", ["-show"])
		"macOS":
			OS.create_process("touch", [root])


## Exported Linux build: menu entry + icon, pointing at this executable (rewritten each launch).
static func _linux_entry() -> void:
	if OS.get_name() != "Linux" or not OS.has_feature("template"):
		return
	var data := OS.get_environment("XDG_DATA_HOME")
	if data == "":
		data = OS.get_environment("HOME").path_join(".local/share")
	var exe := OS.get_executable_path()
	if not data.begins_with("/") or exe.contains("\"") or exe.contains("\\") or exe.contains("$") or exe.contains("`"):
		return
	var tex := load("res://icon.png") as Texture2D
	var icon := data.path_join("icons/tir-miedrollion.png")
	DirAccess.make_dir_recursive_absolute(icon.get_base_dir())
	if tex == null or tex.get_image().save_png(icon) != OK:
		return
	var apps := data.path_join("applications")
	DirAccess.remove_absolute(apps.path_join("caringie.desktop"))
	DirAccess.remove_absolute(data.path_join("icons/caringie.png"))
	DirAccess.make_dir_recursive_absolute(apps)
	var f := FileAccess.open(apps.path_join("tir-miedrollion.desktop"), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(Lang.t("[Desktop Entry]\nType=Application\nName=%s\nExec=\"%s\"\nIcon=%s\nTerminal=false\nCategories=Game;StrategyGame;\n") % [
		ProjectSettings.get_setting("application/config/name"), exe, icon])
	f.close()


## Deletes the old files left by the last update.
func _cleanup() -> void:
	if not FileAccess.file_exists(CLEANUP):
		return
	for p in FileAccess.get_file_as_string(CLEANUP).split("\n", false):
		if p.ends_with(".old") and FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(CLEANUP)
