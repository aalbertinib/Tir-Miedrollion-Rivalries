class_name Keybinds
extends RefCounted
## Rebindable shortcuts: each game action is an InputMap action
## ("cg_<id>"), with its keys or mouse buttons. Escape is not one of them:
## it always opens the menu (or closes, cancels) and cannot be bound to anything.
## The player's choices are kept in settings.cfg, section [keys] (main.gd).
## Display and input only.

const PREFIX := "cg_"
const MAX_BINDS := 2   # two bindings per action: primary and secondary (the secondary is free by default)

## Written binding: {k: keycode (key as read), p: physical_keycode (position on the
## keyboard), b: mouse button} + modifiers {shift, ctrl, alt, meta}.
## [id, name (short: one line in the Settings), group, default bindings]
const ACTIONS := [
	["end_turn", "Fin du tour", "Partie", [{"k": KEY_ENTER}]],
	["undo", "Annuler l'ordre", "Partie", [{"k": KEY_Z, "ctrl": true}]],
	["next_ready", "Armées prêtes", "Partie", [{"k": KEY_N}]],
	["select_all", "Tout sélectionner", "Partie", [{"k": KEY_A, "ctrl": true}]],
	["todo", "Ordres encore possibles", "Partie", [{"k": KEY_A}]],
	["next_prov", "Votre province suivante", "Partie", [{"k": KEY_PAGEDOWN}]],
	["prev_prov", "Votre province précédente", "Partie", [{"k": KEY_PAGEUP}]],
	["next_prov_all", "Province suivante (toutes)", "Partie", [{"k": KEY_PAGEDOWN, "shift": true}]],
	["prev_prov_all", "Province précédente (toutes)", "Partie", [{"k": KEY_PAGEUP, "shift": true}]],
	["p_heroes", "Votre héros suivant", "Partie", [{"k": KEY_2}]],
	["p_armies", "Armées", "Écrans", [{"k": KEY_B}]],
	["p_embassy", "Diplomatie", "Écrans", [{"k": KEY_E}]],
	["p_journal", "Chronique", "Écrans", [{"k": KEY_J}]],
	["p_inf", "Influence", "Écrans", [{"k": KEY_I}]],
	["p_info", "Royaume", "Écrans", [{"k": KEY_P}]],
	["p_stats", "Statistiques", "Écrans", [{"k": KEY_G}]],
	["p_rules", "Règles", "Écrans", [{"k": KEY_F1}]],
	["p_mj", "Maître du jeu", "Écrans", [{"k": KEY_7}]],
	["p_settings", "Réglages", "Écrans", [{"k": KEY_F10}]],
	["p_keys", "Touches", "Écrans", [{"k": KEY_F9}]],
	["hide", "Carte seule", "Carte", [{"k": KEY_H}]],
	["mute", "Couper les sons", "Écrans", [{"k": KEY_M}]],
	["mute_music", "Couper la musique", "Écrans", [{"k": KEY_M, "shift": true}]],
	["home", "Vos capitales", "Carte", [{"k": KEY_HOME}]],
	["view_all", "Vue d'ensemble", "Carte", [{"k": KEY_F}]],
	["map_mode", "Filtre suivant", "Carte", [{"k": KEY_V}]],
	["recenter", "Recentrer", "Carte", [{"k": KEY_C}]],
	["next_path", "Autre trajet", "Carte", [{"k": KEY_R}]],
	["zoom_in", "Zoom avant", "Carte", [{"k": KEY_EQUAL}]],
	["zoom_out", "Zoom arrière", "Carte", [{"k": KEY_MINUS}]],
	["pan_up", "Défiler vers le haut", "Carte", [{"k": KEY_UP}]],
	["pan_down", "Défiler vers le bas", "Carte", [{"k": KEY_DOWN}]],
	["pan_left", "Défiler vers la gauche", "Carte", [{"k": KEY_LEFT}]],
	["pan_right", "Défiler vers la droite", "Carte", [{"k": KEY_RIGHT}]],
]
## Hover explanation of the name, when the short name is not enough.
const HINTS := {"undo": "Annule le dernier ordre (en solo, si aucun dé n'a été lancé).", "next_ready": "Choisit le prochain héros qui peut voyager avec des compagnies.",
	"select_all": "Sélectionne toutes vos compagnies du lieu, ou les désélectionne.",
	"next_prov": "Vos provinces et celles où se trouvent vos troupes.", "prev_prov": "Vos provinces et celles où se trouvent vos troupes.",
	"next_prov_all": "Toutes les provinces, une à une.", "prev_prov_all": "Toutes les provinces, une à une.",
	"p_heroes": "Sélectionne vos héros l'un après l'autre.", "recenter": "Recentre la carte sur la province sélectionnée.",
	"next_path": "Pendant un voyage, propose un autre trajet vers la province survolée.",
	"mute": "Effets sonores et voix ; la musique a sa propre touche.", "mute_music": "Musique de fond ; les effets sonores ont leur propre touche.", "hide": "Masque ou réaffiche l'interface.",
	"todo": "Liste les ordres encore possibles ce tour ; un clic les joue ou y mène."}


static func action(id: String) -> StringName:
	return StringName(PREFIX + id)


static func defaults(id: String) -> Array:
	for a: Variant in ACTIONS:
		if a[0] == id:
			return a[3]
	return []


## Creates the actions with the saved bindings (id -> [bindings]) or the default ones.
static func install(saved: Dictionary) -> void:
	for a: Variant in ACTIONS:
		var saved_specs: Variant = saved.get(a[0], null)
		if saved_specs is Array:   # settings.cfg written by hand: keep only readable bindings
			saved_specs = saved_specs.filter(func(s: Variant) -> bool: return s is Dictionary)
		set_specs(a[0], (saved_specs if saved_specs is Array else a[3]).slice(0, MAX_BINDS))


static func set_specs(id: String, new_specs: Array) -> void:
	var name := action(id)
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, 0.2)
	for s: Variant in new_specs.slice(0, MAX_BINDS):
		var ev := to_event(s)
		if ev:
			InputMap.action_add_event(name, ev)


static func specs(id: String) -> Array:
	var name := action(id)
	if not InputMap.has_action(name):
		return []
	return InputMap.action_get_events(name).map(func(e: Variant) -> Variant: return to_spec(e)).filter(func(s: Variant) -> bool: return not s.is_empty())


## Bindings that differ from the default ones: id -> [bindings] (to be saved).
static func changed() -> Dictionary:
	var out := {}
	for a: Variant in ACTIONS:
		var s := specs(a[0])
		if s != a[3]:
			out[a[0]] = s
	return out


static func is_default(id: String) -> bool:
	return specs(id) == defaults(id)


static func to_event(s: Dictionary) -> InputEvent:
	var ev: InputEventWithModifiers
	if s.has("b"):
		var m := InputEventMouseButton.new()
		m.button_index = int(s.b) as MouseButton
		ev = m
	elif s.has("k") or s.has("p"):
		var k := InputEventKey.new()
		if s.has("k"):
			k.keycode = int(s.k) as Key
		else:
			k.physical_keycode = int(s.p) as Key
		ev = k
	else:
		return null
	ev.shift_pressed = s.get("shift", false)
	ev.ctrl_pressed = s.get("ctrl", false)
	ev.alt_pressed = s.get("alt", false)
	ev.meta_pressed = s.get("meta", false)
	return ev


static func to_spec(ev: InputEvent) -> Dictionary:
	var s := {}
	if ev is InputEventMouseButton:
		s.b = int(ev.button_index)
	elif ev is InputEventKey:
		if ev.keycode != KEY_NONE:
			s.k = int(ev.keycode)
		elif ev.physical_keycode != KEY_NONE:
			s.p = int(ev.physical_keycode)
		else:
			return {}
	else:
		return {}
	for m: Variant in ["shift", "ctrl", "alt", "meta"]:
		if ev.get(m + "_pressed"):
			s[m] = true
	return s


## Binding of a captured press (key as read, modifiers held). A lone
## modifier key keeps its name, without counting itself as a modifier.
static func spec_of(ev: InputEvent) -> Dictionary:
	var s := {}
	if ev is InputEventMouseButton:
		s.b = int(ev.button_index)
	elif ev is InputEventKey:
		var code: Key = ev.keycode if ev.keycode != KEY_NONE else local_key(ev.physical_keycode)
		if code == KEY_NONE:
			return {}
		s.k = int(code)
	else:
		return {}
	var own := int(s.get("k", 0))
	if ev is InputEventWithModifiers:
		if ev.shift_pressed and own != KEY_SHIFT: s.shift = true
		if ev.ctrl_pressed and own != KEY_CTRL: s.ctrl = true
		if ev.alt_pressed and own != KEY_ALT: s.alt = true
		if ev.meta_pressed and own != KEY_META: s.meta = true
	return s


## Action this press triggers, "" if none. Exact modifiers first
## (Shift+Page Down is not Page Down), then ignoring them ("+" which
## requires Shift on some keyboards).
static func find(ev: InputEvent) -> String:
	if not ev.is_pressed() or ev.is_echo():
		return ""
	for exact: Variant in [true, false]:
		for a: Variant in ACTIONS:
			var nm := action(a[0])
			if InputMap.has_action(nm) and InputMap.event_is_action(ev, nm, exact):
				return a[0]
	return ""


static func held(id: String) -> bool:
	return InputMap.has_action(action(id)) and Input.is_action_pressed(action(id))


## Action bound to exactly this binding (other than id), "" if none.
static func owner_of(s: Dictionary, except := "") -> String:
	for a: Variant in ACTIONS:
		if a[0] != except and specs(a[0]).has(s):
			return a[0]
	return ""


static func title(id: String) -> String:
	for a: Variant in ACTIONS:
		if a[0] == id:
			return a[1]
	return id


## "5, P": the action's bindings, readable; "" if none.
static func text(id: String, sep := ", ") -> String:
	return sep.join(specs(id).map(func(s: Variant) -> Variant: return label(s)))


const MOUSE_NAMES := {MOUSE_BUTTON_LEFT: "Clic gauche", MOUSE_BUTTON_RIGHT: "Clic droit",
	MOUSE_BUTTON_MIDDLE: "Clic molette", MOUSE_BUTTON_WHEEL_UP: "Molette haut",
	MOUSE_BUTTON_WHEEL_DOWN: "Molette bas", MOUSE_BUTTON_WHEEL_LEFT: "Molette gauche",
	MOUSE_BUTTON_WHEEL_RIGHT: "Molette droite", MOUSE_BUTTON_XBUTTON1: "Souris 4",
	MOUSE_BUTTON_XBUTTON2: "Souris 5"}
const KEY_NAMES := {"Enter": "Entrée", "Kp Enter": "Pavé Entrée", "Equal": "= / +", "Minus": "−", "PageDown": "Page suiv.",
	"PageUp": "Page préc.", "Home": "Origine", "End": "Fin", "Space": "Espace", "Shift": "Maj",
	"Up": "↑", "Down": "↓", "Left": "←", "Right": "→", "Backspace": "Retour arrière",
	"Delete": "Suppr", "Insert": "Inser", "Tab": "Tab", "CapsLock": "Verr. maj"}


## Key as read at this position on the player's keyboard (Z on AZERTY for W).
static func local_key(physical: Key) -> Key:
	if DisplayServer.get_name() == "headless" or Platform.mobile():
		return physical   # no keyboard: the position as is (Android logs an error when asked)
	return DisplayServer.keyboard_get_keycode_from_physical(physical)


static func label(s: Dictionary) -> String:
	var parts: Array = []
	if s.get("ctrl", false): parts.append("Ctrl")
	if s.get("alt", false): parts.append("Alt")
	if s.get("shift", false): parts.append(Lang.t("Maj"))
	if s.get("meta", false): parts.append(Lang.t("Méta"))
	if s.has("b"):
		parts.append(MOUSE_NAMES.get(int(s.b), "Souris %d" % int(s.b)))
	else:
		var code: int = int(s.k) if s.has("k") else int(local_key(int(s.p) as Key))
		var n := OS.get_keycode_string(code)
		if n.begins_with("Kp ") and n != "Kp Enter":
			var r := n.substr(3)
			n = Lang.t("Pavé ") + {"Add": "+", "Subtract": "−", "Multiply": "×", "Divide": "/", "Period": "."}.get(r, r)
		parts.append(KEY_NAMES.get(n, n))
	return "+".join(parts)


## First binding of the action ("—" if none), for help texts.
static func first_label(id: String) -> String:
	var sp := specs(id)
	return label(sp[0]) if not sp.is_empty() else "—"


## "(G)": reminder of the shortcut in a text, "" if there is none.
static func hint(id: String) -> String:
	var t := text(id, " ou ")
	return " (%s)" % t if t != "" else ""
