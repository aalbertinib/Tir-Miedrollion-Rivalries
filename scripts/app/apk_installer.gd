class_name ApkInstaller
extends RefCounted
## Android only (Java reached through JavaClassWrapper and the AndroidRuntime plugin; every call is
## checked, a failure returns false and the updater falls back to the system downloader).
## Silent path: the verified .apk is written into a PackageInstaller session of this very app and
## committed with USER_ACTION_NOT_REQUIRED; Android then replaces the app without a prompt if it
## allows it (this app updating itself, REQUEST_INSTALL_PACKAGES granted by the user in Settings,
## UPDATE_PACKAGES_WITHOUT_USER_ACTION declared, Android 12+). Android still refuses an .apk that is
## not signed with the installed key.
const ACTION := "com.tirmiedrollion.game.UPDATE_STATUS"
const SDK_SILENT := 31   # Android 12: setRequireUserAction

static var _session := -1


## True (and logged) if the last Java call threw.
static func _threw(step: String) -> bool:
	var e: Variant = JavaClassWrapper.get_exception()
	if e == null:
		return false
	push_warning("ApkInstaller %s: %s" % [step, str(e)])
	return true


static func _ctx() -> Variant:
	var rt: Variant = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	return rt.getApplicationContext() if rt != null else null


static func sdk() -> int:
	var v: Variant = JavaClassWrapper.wrap("android.os.Build$VERSION")
	return int(v.SDK_INT) if v != null else 0


## May this app install packages (the user allowed it in Settings « Installer des applis inconnues »)?
static func allowed() -> bool:
	var ctx: Variant = _ctx()
	if ctx == null:
		return false
	var pm: Variant = ctx.getPackageManager()
	return pm != null and bool(pm.canRequestPackageInstalls())


## Opens the Settings page where the user allows this app to install. False if it could not open.
static func ask_permission() -> bool:
	var ctx: Variant = _ctx()
	var rt: Variant = Engine.get_singleton("AndroidRuntime") if Engine.has_singleton("AndroidRuntime") else null
	if ctx == null or rt == null:
		return false
	var Intent: Variant = JavaClassWrapper.wrap("android.content.Intent")
	var Uri: Variant = JavaClassWrapper.wrap("android.net.Uri")
	var intent: Variant = Intent.Intent("android.settings.MANAGE_UNKNOWN_APP_SOURCES")   # Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES
	var activity: Variant = rt.getActivity()
	if intent == null or Uri == null or activity == null:
		return false
	intent.setData(Uri.parse("package:" + str(ctx.getPackageName())))
	activity.startActivity(intent)
	return true


## Hands the .apk at path (a verified file in the app's own folder) to a PackageInstaller session.
## True once committed: the app is then replaced and closed by Android, or nothing happens (see abandon).
static func session_install(path: String) -> bool:
	if sdk() < SDK_SILENT or not allowed():
		return false
	var ctx: Variant = _ctx()
	var inst: Variant = ctx.getPackageManager().getPackageInstaller()
	var Params: Variant = JavaClassWrapper.wrap("android.content.pm.PackageInstaller$SessionParams")
	var Pending: Variant = JavaClassWrapper.wrap("android.app.PendingIntent")
	var Intent: Variant = JavaClassWrapper.wrap("android.content.Intent")
	var Files: Variant = JavaClassWrapper.wrap("java.io.FileInputStream")
	var Utils: Variant = JavaClassWrapper.wrap("android.os.FileUtils")
	if inst == null or Params == null or Pending == null or Intent == null or Files == null or Utils == null:
		return false
	var params: Variant = Params.call("PackageInstaller$SessionParams", Params.MODE_FULL_INSTALL)   # nested class: its constructor keeps the « Outer$ »
	if params == null:
		return false
	params.setAppPackageName(ctx.getPackageName())
	params.setRequireUserAction(Params.USER_ACTION_NOT_REQUIRED)
	var id: Variant = inst.createSession(params)
	if _threw("createSession") or not (id is int) or int(id) < 0:
		return false
	_session = int(id)
	var session: Variant = inst.openSession(_session)
	var src: Variant = Files.FileInputStream(path)
	var out: Variant = session.openWrite("update.apk", 0, -1) if session != null else null
	if _threw("openWrite") or src == null or out == null:
		abandon()
		return false
	Utils.copy(src, out)
	if _threw("copy"):
		abandon()
		return false
	session.fsync(out)
	out.close()
	src.close()
	var intent: Variant = Intent.Intent(ACTION)
	intent.setPackage(ctx.getPackageName())
	var pending: Variant = Pending.getBroadcast(ctx, _session, intent, Pending.FLAG_MUTABLE | Pending.FLAG_UPDATE_CURRENT)
	if pending == null:
		abandon()
		return false
	session.commit(pending.getIntentSender())
	if _threw("commit"):
		abandon()
		return false
	return true


## The session did not end the app in time (Android wanted a confirmation we cannot show): drop it.
static func abandon() -> void:
	var ctx: Variant = _ctx()
	if ctx != null and _session >= 0:
		var inst: Variant = ctx.getPackageManager().getPackageInstaller()
		if inst != null:
			inst.abandonSession(_session)
			_threw("abandon")
	_session = -1


## Queues url in the system downloader (public Download folder, notice when done: the user taps it, then Install).
static func download(url: String, file: String) -> bool:
	var ctx: Variant = _ctx()
	if ctx == null or not url.to_lower().begins_with("https://github.com/"):
		return false
	var Uri: Variant = JavaClassWrapper.wrap("android.net.Uri")
	var Req: Variant = JavaClassWrapper.wrap("android.app.DownloadManager$Request")
	if Uri == null or Req == null:
		return false
	var dm: Variant = ctx.getSystemService("download")
	var req: Variant = Req.call("DownloadManager$Request", Uri.parse(url))
	if dm == null or req == null:
		return false
	req.setMimeType("application/vnd.android.package-archive")
	req.setNotificationVisibility(1)   # VISIBILITY_VISIBLE_NOTIFY_COMPLETED
	req.setDestinationInExternalPublicDir("Download", file)
	var id: Variant = dm.enqueue(req)
	return (id is int or id is float) and int(id) > 0
