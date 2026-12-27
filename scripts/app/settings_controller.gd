class_name SettingsController
extends RefCounted
## Player settings (main.settings): reading and writing settings.cfg,
## applying them (window, scale, text, sound, map look), mute toggles and music.

const SETTINGS_FILE := "user://settings.cfg"

const TOUCH_SCALE := "touch_scale"   # in the file: its scale was written since Platform.SCALE

const MUSIC_DIR := "res://assets/musics/"   # every track in it is the game's playlist

## Choices offered by Settings: [value, label].
const OPT := {
	# « Suit la fenêtre »: 125 % gives the 1280×720 canvas (MIN_CANVAS), beyond that the window must
	# be larger; « Pixels de l'écran »: up to 300 % on a large screen
	"scale": [[0.5, "50 %"], [0.6, "60 %"], [0.7, "70 %"], [0.8, "80 %"], [0.9, "90 %"], [1.0, "100 %"], [1.1, "110 %"], [1.25, "125 %"],
		[1.5, "150 %"], [1.75, "175 %"], [2.0, "200 %"], [2.5, "250 %"], [3.0, "300 %"]],
	"scale_mode": [["fit", "Adaptée à la fenêtre"], ["native", "Taille réelle"]],
	"text": [["net", "Net"], ["lisse", "Doux"], ["lcd", "Écran LCD"], ["msdf", "Vectoriel"]],
	"tip_delay": [[0.05, "Immédiat"], [0.25, "Rapide"], [0.5, "Normal"], [0.9, "Lent"], [1.5, "Très lent"]],
	"ai_pause": [[1.4, "Lent"], [0.7, "Normal"], [0.3, "Rapide"], [0.0, "Instantané"]],
	"dice": [["manual", "Manuels"], ["auto", "Automatiques"]],
	"toast": [[5.0, "5 s"], [9.0, "9 s"], [15.0, "15 s"], [30.0, "30 s"]],
	"cmd_follow": [["stuck", "Collés au héros"], ["fade", "Cachés pendant le mouvement"]],
	"map_mode": [["", "Royaumes"], ["inf", "Influence"], ["threat", "Menaces"]],
}

## The main screen.
var main: Main
var _origin: Dictionary   # settings of a first launch


func _init(m: Main) -> void:
	main = m
	_origin = m.settings.duplicate()


## A text setting must be one of its choices (OPT); a hand-edited or older file keeps the default.
static func allowed(k: String, v: Variant) -> bool:
	if not (v is String and OPT.has(k)):
		return true
	return OPT[k].any(func(o: Variant) -> bool: return o[0] == v)


## Takes the values of a settings file that fit: known setting, right type, allowed choice.
func read(from: Dictionary) -> void:
	for k: String in from:
		if not main.settings.has(k):
			continue
		var v: Variant = from[k]
		var own: Variant = main.settings[k]
		var number := (v is float or v is int) and (own is float or own is int)
		if (number or typeof(v) == typeof(own)) and allowed(k, v):
			main.settings[k] = type_convert(v, typeof(own))
	main.player_name = str(main.settings.player_name).strip_edges().left(20)


## 100 % in a phone's file of the first test builds was their default, not a choice.
static func drop_old_scale(from: Dictionary) -> void:
	if not from.has(TOUCH_SCALE) and from.get("scale") == 1.0:
		from.erase("scale")


## Reads settings.cfg (and its shortcuts) into main.settings, then applies them.
func load_file() -> void:
	var cf := ConfigFile.new()
	if main.settings_io and cf.load(SETTINGS_FILE) == OK and cf.has_section("ui"):
		var from := {}
		for k in cf.get_section_keys("ui"):
			from[k] = cf.get_value("ui", k)
		if Platform.mobile():
			drop_old_scale(from)
		read(from)
		if not from.has("sound_volume") and from.has("volume"):
			main.settings.sound_volume = float(from.volume)   # setting from before the music
	var keys := {}   # shortcuts changed by the player: action -> [bindings]
	if main.settings_io and cf.has_section("keys"):
		for id in cf.get_section_keys("keys"):
			keys[id] = cf.get_value("keys", id, [])
	Keybinds.install(keys)
	apply()
	if main.settings_io and DisplayServer.get_name() != "headless" and not Platform.mobile() and not main.settings.fullscreen:   # Android: would bring the status bar back
		main.get_window().mode = Window.MODE_MAXIMIZED


## Writes main.settings and the changed shortcuts to settings.cfg (not during tests).
func save_file() -> void:
	if not main.settings_io:
		return
	var cf := ConfigFile.new()
	for k: Variant in main.settings:
		cf.set_value("ui", k, main.settings[k])
	if Platform.mobile():
		cf.set_value("ui", TOUCH_SCALE, true)
	var keys := Keybinds.changed()
	for id: Variant in keys:
		cf.set_value("keys", id, keys[id])
	cf.save(SETTINGS_FILE)


## The name used at the online table is proposed again at the next launch.
func keep_name() -> void:
	if main.settings.player_name != main.player_name:
		main.settings.player_name = main.player_name
		save_file()


## Applies every setting (window, text, sounds, map, bubbles).
func apply() -> void:
	var w := main.get_window()
	fit_scale()
	if DisplayServer.get_name() != "headless" and not Platform.mobile():
		var fs: bool = w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
		if main.settings.fullscreen != fs:
			w.mode = Window.MODE_FULLSCREEN if main.settings.fullscreen else Window.MODE_MAXIMIZED
	Look.cb = main.settings.map_cb
	if main.map:
		if main.map.mode != main.settings.map_mode:
			main.map.set_mode(main.settings.map_mode)
		main.map.queue_redraw()
	if UITheme.text_mode != main.settings.text:
		UITheme.apply_text(main.settings.text)
		var th := w.theme
		w.theme = null   # controls take their fonts again (text re-layout)
		w.theme = th
		if main.overlay_root:
			main.overlay_root.theme = null
			main.overlay_root.theme = th
	if main.tips:
		main.tips.delay = main.settings.tip_delay
		main.tips.always = main.settings.names
	KitButton.animate = main.settings.anim
	if main.sfx:
		main.sfx.sound_volume = 0.0 if main.settings.mute else main.settings.sound_volume
		main.sfx.music_volume = 0.0 if main.settings.mute_music else main.settings.music_volume
	if main.fx:
		main.fx.anim = main.settings.anim
		main.snackbar.anim = main.settings.anim
		main.snackbar.hold = minf(main.settings.toast, 5.0) if Platform.mobile() else float(main.settings.toast)   # phone: over the map
	if main.map:
		main.map.anim = main.settings.anim
		MapView.set_look(main.map.board_mat, main.settings)


## Applies « Taille de l'interface », reduced if needed so that the canvas stays
## at least MIN_CANVAS in this window. Called again on every size change.
## « Mise à l'échelle »: fit, the 1600×900 base canvas follows the window size;
## native, one canvas pixel is one screen pixel (× screen DPI / 96), the
## sharpest, and the interface size can go up to 300 % on a large screen.
## Phone without « Image nette »: drawn at the canvas size, then stretched to the screen.
func fit_scale() -> void:
	var w := main.get_window()
	var mode := Window.CONTENT_SCALE_MODE_VIEWPORT if Platform.mobile() and not main.settings.sharp else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if w.content_scale_mode != mode:
		w.content_scale_mode = mode
	var base := Vector2i(1600, 900)
	var k := 1.0
	var least := main.MIN_CANVAS
	if Platform.mobile() and w.size.x > 0 and w.size.y > 0:
		base = w.size   # touch screen: sized in millimetres, whatever the window
		k = Platform.touch_factor(w.current_screen)
		least = Platform.MIN_CANVAS
	elif main.settings.scale_mode == "native" and DisplayServer.get_name() != "headless" and w.size.x > 0 and w.size.y > 0:
		base = w.size
		k = maxf(1.0, DisplayServer.screen_get_dpi(w.current_screen) / 96.0)
	if w.content_scale_size != base:
		w.content_scale_size = base
	var c1 := main.get_viewport_rect().size * w.content_scale_factor   # canvas at 100 %
	var cap := minf(c1.x / least.x, c1.y / least.y)
	var f := minf(main.settings.scale * k, maxf(cap, 0.5))
	if Platform.mobile() and GameScreen.is_phone(c1 / k):   # a phone keeps its own layout, however small the text
		f = maxf(f, c1.y / (GameScreen.PHONE - 4.0))
	if absf(w.content_scale_factor - f) > 0.005:
		w.content_scale_factor = f
	var one := k if Platform.mobile() else 1.0   # a phone counts from its own 100 %
	main.settings_win.show_scale(roundi(main.settings.scale * k / one * 100), roundi(f / one * 100))


## One setting changed by the player: kept, applied and saved, with its side effects.
func set_value(k: String, v: Variant) -> void:
	main.settings[k] = v
	if k == "sound_volume":
		main.settings.mute = false   # choosing a volume restores the sounds
	if k == "music_volume":
		main.settings.mute_music = false   # likewise for the music
	if k == "confirm_end":
		main.end_ask = v
	if k == "beta" and main.updater:
		main.updater.set_beta(v)
	apply()
	save_file()
	if k == "sound_volume" and main.sfx:
		main.sfx.play("confirm")
	main.windows.refresh.call_deferred()   # an open settings page follows


## Every setting as at the first launch; the lesson stays learnt, the name known.
func reset() -> void:
	var learnt: bool = main.settings.tutorial_done
	main.settings.assign(_origin)
	main.settings.player_name = main.player_name
	main.settings.tutorial_done = learnt
	main.end_ask = main.settings.confirm_end
	if main.updater:
		main.updater.set_beta(main.settings.beta)
	apply()
	save_file()
	main.windows.refresh.call_deferred()


## Sounds and music muted separately: settings page, pause screen (sounds),
## M and Shift+M keys. Restoring gives back the chosen volume (70 % if it was 0).
func sounds_muted() -> bool:
	return main.settings.mute or main.settings.sound_volume <= 0.001


## Background music of a game (new, resumed or online); keeps going if it is already
## playing. Not in the videos (--trailer): their music is added at editing.
func play_music() -> void:
	if not Array(OS.get_cmdline_user_args()).any(func(x: Variant) -> bool: return x.begins_with("--trailer")):
		main.sfx.play_music(music_tracks())


## The tracks of MUSIC_DIR (list_directory also sees them in an exported game).
static func music_tracks() -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(MUSIC_DIR):
		if f.get_extension() in ["mp3", "ogg", "wav"]:
			out.append(MUSIC_DIR + f)
	return out


## Music off (muted, or volume at 0).
func music_muted() -> bool:
	return main.settings.mute_music or main.settings.music_volume <= 0.001


## M: sounds off or back on.
func toggle_mute() -> void:
	if sounds_muted():
		main.settings.mute = false
		if main.settings.sound_volume <= 0.001:
			main.settings.sound_volume = 0.7
	else:
		main.settings.mute = true
	apply()
	save_file()
	main.sfx.play("confirm")
	_tell_muted(tr("Sons coupés") + _way_back("mute", "les") if sounds_muted() else tr("Sons rétablis"))


## Shift+M: music off or back on.
func toggle_music() -> void:
	if music_muted():
		main.settings.mute_music = false
		if main.settings.music_volume <= 0.001:
			main.settings.music_volume = 0.5
	else:
		main.settings.mute_music = true
	apply()
	save_file()
	main.sfx.play("confirm")
	_tell_muted(tr("Musique coupée") + _way_back("mute_music", "la") if music_muted() else tr("Musique rétablie"))


static func _way_back(key: String, them: String) -> String:
	return "" if Platform.mobile() else Lang.t(" (%s pour %s rétablir)") % [Keybinds.first_label(key), them]


## The settings page shows it itself; elsewhere, a short message.
func _tell_muted(words: String) -> void:
	if main.windows.is_open("settings"):
		main.windows.refresh.call_deferred()
	elif is_instance_valid(main.snackbar):
		main.snack(words)
