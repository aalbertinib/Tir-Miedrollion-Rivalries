class_name SetupScreen
extends RefCounted
## Everything chosen before a game: house, dye, heroes, the computer's manners, name and
## seat online. Holds the choices (pick_*) read by main.start_game and sent to the lobby;
## shows one page at a time: house, rivals (solo), join, table (online).

## The main screen.
var main: Main
var step := ""              # page shown ("": none)
var pages := {}             # step -> FrontPage
var pick_house := ""
var pick_heroes := {}       # hero profile -> true, two at most
var pick_set := ""          # chosen colour set ("": that of the house)
var pick_gender := {"dip": "m", "str": "m", "cha": "m"}
var pick_mj := false        # online: game master, may have no house
var name_asked := false     # the « Nom » sheet came up by itself already
var pick_ready := false     # guest: ready (the host starts when all are)
var ai_styles := {}         # solo: house -> AI.PROFILES key; missing: one at random (online: net.ai_styles)
var port := str(Net.PORT)   # typed on the join page
var address := ""


func _init(m: Main) -> void:
	main = m
	pages = {"house": HousePage.new(m), "rivals": RivalsPage.new(m), "join": JoinPage.new(m), "table": TablePage.new(m)}


## From the title or a game: fresh choices, then page first ("": the table when online).
func open(first := "") -> void:
	main.clear_children(main)
	main.game = null
	main.map = null
	main.turns.ai_running = false   # a computer turn left mid-way stops at its next step
	main.resume_data = {}
	main.is_mj = false
	main.net_sync.pick_sent = {}
	main.net_sync.waiting_host = false
	main.clear_overlay()
	pick_house = ""
	pick_heroes = {}
	pick_set = ""
	pick_mj = false
	pick_ready = false
	name_asked = false
	step = ""
	go(first if first != "" else ("table" if main.net.is_online() else "house"))


func shown() -> bool:
	return step != "" and page().is_open()


func page() -> FrontPage:
	return pages[step]


## Turns to another page, choices kept.
func go(to: String) -> void:
	main.clear_children(main)
	if step != "" and step != to:
		page().closed()
	step = to
	page().mount(main)
	main.fx.fade_in(page().root)


## The title or a game takes the screen.
func leave_screen() -> void:
	step = ""


## The way back of each page.
func go_back() -> void:
	match step:
		"rivals":
			go("house")
		"house" when main.net.is_online():
			go("table")
		"table":
			main.ask.confirm("exit", tr("Quitter la table ?"), tr("Vous êtes l'hôte : la table se ferme pour tous.") if main.net.role == "host" else tr("Votre place redevient libre. Le lien d'invitation reste valable."), tr("Quitter"), leave_table, tr("Rester"))
		_:
			main.reconnect.stop()
			main.net_msg = ""
			main.title.open()


## Leaves the online table, back to « Jouer en ligne ».
func leave_table() -> void:
	main.reconnect.stop()
	main.net.leave()
	main.net_msg = ""
	main.net_sync.pick_sent = {}
	main.resume_data = {}
	pick_mj = false
	pick_ready = false
	name_asked = false
	go("join")


## New line in the discussion of the table.
func on_chat() -> void:
	if step == "table":
		(pages.table as TablePage).on_chat()


# --- Choices --------------------------------------------------------------------------------

func choose_house(f: String) -> void:
	pick_house = f
	pick_set = ""
	pick_ready = false
	check()


## Raises or puts back a hero; a third one replaces the first.
func toggle_hero(k: String) -> void:
	if pick_heroes.has(k):
		pick_heroes.erase(k)
	else:
		if pick_heroes.size() >= 2:
			pick_heroes.erase(pick_heroes.keys()[0])
		pick_heroes[k] = true
	pick_ready = false
	check()


## Look of a hero; also raises them if a seat remains.
func choose_gender(k: String, g: String) -> void:
	pick_gender[k] = g
	if not pick_heroes.has(k) and pick_heroes.size() < 2:
		pick_heroes[k] = true
	check()


## Colour set worn by house f with the choices made: taking another house's set gives it ours.
func set_of(f: String) -> String:
	var worn := {}   # house -> set chosen by a player (mine, then those of the table)
	if main.net.is_online():
		for id: Variant in main.net.lobby:
			var p: Dictionary = main.net.lobby[id]
			if id != main.net.my_id() and p.get("house", "") != "":
				worn[p.house] = p.get("set", "") if p.get("set", "") != "" else Look.DEFAULT[p.house]
	if pick_house != "":
		worn[pick_house] = pick_set if pick_set != "" else Look.DEFAULT[pick_house]
	if worn.has(f):
		return worn[f]
	for h: String in worn:
		if worn[h] == Look.DEFAULT[f]:
			return Look.DEFAULT[h]
	return Look.DEFAULT[f]


## Resumed game: only its houses can be chosen, heroes and dyes are already set.
func resuming() -> bool:
	return not main.online.resume_houses().is_empty()


## Why house f cannot be taken ("": it can).
func house_reason(f: String) -> String:
	if resuming() and f not in main.online.resume_houses():
		return tr("Cette maison ne fait pas partie de la sauvegarde.")
	if main.net.is_online():
		var holder := main.net.peer_of(f)
		if holder != 0 and holder != main.net.my_id():
			return tr("Prise par %s.") % main.net.name_of(holder)
		if main.net.is_locked(f):
			return tr("Réservée par l'hôte ou le maître du jeu.")
	return ""


## Why the choices are not complete yet ("": they are).
func choice_reason() -> String:
	if main.net.is_online():
		if main.player_name == "":
			return tr("Indiquez d'abord votre nom.")
		if _name_clash():
			return tr("« %s » est déjà le nom d'un autre joueur.") % main.player_name
		if pick_mj and pick_house == "":
			return ""
	if pick_house == "":
		return tr("Choisissez une maison.")
	var why := house_reason(pick_house)
	if why != "":
		return why
	if not resuming():
		if pick_heroes.size() != 2:
			return tr("Choisissez un second héros.") if pick_heroes.size() == 1 else tr("Choisissez deux héros.")
		if main.net.is_online() and pick_set != "" and pick_set in main.net.taken("set"):
			return tr("Cette couleur est déjà prise.")
	return ""


## Is my name already that of a player who arrived before me? (exact comparison; the first
## to arrive keeps it, the host refuses to start while two names are identical)
func _name_clash() -> bool:
	for id: int in main.net.lobby:
		if id == main.net.my_id():
			return false
		if str(main.net.lobby[id].get("name", "")) == main.player_name:
			return true
	return main.player_name in main.net.taken("name")   # not yet in the lobby: everyone counts


## Something changed (a choice, the lobby, the connection): sent to the table, page up to date.
func check() -> void:
	if not shown():
		return
	var online := main.net.is_online()
	if online:
		if choice_reason() != "":
			pick_ready = false
		main.net_sync.send_pick()
	if online and step in ["join", "rivals"]:
		go("table")
	elif not online and step == "table":
		go("join")
	else:
		page().fill()
	if online and main.player_name == "" and not name_asked and main.net.rejoin_key == "":
		ask_name()


## The name shown at the table: asked once when the table is reached without one
## (invitation link, save hosted from the title), then from the « Nom » tile.
func ask_name() -> void:
	name_asked = true
	var e := LineEdit.new()
	e.text = main.player_name
	e.placeholder_text = tr("Obligatoire")
	e.max_length = 20
	var done := func() -> void:
		main.player_name = e.text.strip_edges()
		main.prefs.keep_name()
		pick_ready = false
		check()
	main.ask.close("name")
	main.ask.show("player", tr("Votre nom"), tr("Les autres joueurs le voient à la table."), [Order.make("check", tr("Valider"), tr("Raccourci : Entrée"), done)], Callable(), e, "name")
	e.text_submitted.connect(func(_t: String) -> void:
		main.ask.close("name")
		done.call())
	e.grab_focus.call_deferred()


# --- The computer's manners ------------------------------------------------------------------

## Name of an AI style ("": at random).
static func ai_style_name(k: String) -> String:
	return AI.PROFILES[k].n if AI.PROFILES.has(k) else Lang.t("Aléatoire")


## Picker of an AI style: « Au hasard » ("") then AI.PROFILES; on_pick(key).
static func ai_style_button(cur: String, on_pick: Callable) -> OptionButton:
	var ob := OptionButton.new()
	ob.tooltip_text = Lang.t("Style de jeu\nAléatoire : tiré au sort au début de la partie.")
	for k: String in [""] + AI.PROFILES.keys():
		ob.add_item(ai_style_name(k))
		ob.set_item_metadata(ob.item_count - 1, k)
		if k == cur:
			ob.select(ob.item_count - 1)
	if cur != "" and not AI.PROFILES.has(cur):
		ob.select(-1)   # not the same for every house
	ob.item_selected.connect(func(i: int) -> void: on_pick.call(str(ob.get_item_metadata(i))))
	return ob


## Tiles of the computer's levels; on_pick(key).
static func ai_level_tiles(parent: Node, cur: String, on_pick: Callable) -> void:
	const SAYS := {"facile": ["chair", "L'ordinateur oublie des ordres et attaque sans calculer."], "normal": ["shield", "L'ordinateur joue de son mieux, sans aucun bonus."], "difficile": ["crown", "L'ordinateur prépare ses coups et garde des réserves."]}
	for k: String in AI.LEVELS:
		if not AI.LEVELS[k].get("hidden", false) or k == cur:
			parent.add_child(CommandTile.make(SAYS[k][0], AI.LEVELS[k].n, on_pick.bind(k), Lang.t(SAYS[k][1])).toggled_on(k == cur))


## The style every house has (house -> key, missing = ""), or "mixed".
static func common_ai_style(styles: Dictionary) -> String:
	var first := str(styles.get(GameData.PLAYERS[0], ""))
	for f: String in GameData.PLAYERS:
		if str(styles.get(f, "")) != first:
			return "mixed"
	return first
