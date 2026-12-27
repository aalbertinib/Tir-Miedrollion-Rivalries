class_name Icons
extends RefCounted
## Interface icons: painted pictures (assets/icons) and small vector drawings (SVG; some taken or
## adapted from Lucide and Feather, notices in Licenses), rendered to a texture on demand and cached. Display only.
## The texture is rendered OVERSAMPLE times larger than its displayed size
## (set_size_override): it stays sharp when the interface is scaled up.
## Oversampling factor (main.gd raises it on large screens).
static var oversample := 2.0
## Icon of each hero object (GameData.ITEMS).
const ITEMS := {"potion": "potion", "arme": "weapon", "armure": "armor", "banniere_a": "flag_down", "banniere_d": "banner", "bottes": "boots"}

static var _cache := {}

## Icons drawn by hand: assets/icons/<name>.png, made by tools/art/pack_icons.py.
## PICTURE keeps its colours, INK is shaded in the colour asked for, MASK is filled with it.
enum Art { PICTURE, INK, MASK }
const ART := {"attack": Art.PICTURE, "banner": Art.INK, "card_attack": Art.MASK, "card_defence": Art.MASK, "coin": Art.PICTURE,
	"crown": Art.PICTURE, "dice": Art.PICTURE, "duel": Art.PICTURE, "ether": Art.PICTURE, "eye": Art.INK, "flag_down": Art.PICTURE,
	"game": Art.PICTURE, "garrison": Art.PICTURE, "heart": Art.INK, "helm": Art.INK, "heroes": Art.PICTURE, "hide": Art.INK,
	"home": Art.PICTURE, "hourglass": Art.PICTURE, "influence": Art.PICTURE, "influence_fill": Art.PICTURE, "letter": Art.PICTURE,
	"lock": Art.PICTURE, "map": Art.PICTURE, "move": Art.PICTURE, "orders": Art.PICTURE, "prestige": Art.PICTURE, "quest": Art.PICTURE,
	"recruit": Art.PICTURE, "rules": Art.PICTURE, "supply": Art.PICTURE, "tutorial": Art.PICTURE, "warn": Art.INK}
## Dark pictures: how much lighter they get on the slate.
const LIFT := {"flag_down": 2.6, "lock": 1.9, "garrison": 1.5, "home": 1.4, "hourglass": 1.4, "rules": 1.4, "attack": 1.5, "duel": 1.4, "recruit": 1.4, "heroes": 1.3, "quest": 1.3}
## Asked in one of these colours, a picture is greyed.
const OFF: Array[Color] = [UITheme.DISABLED, UITheme.OFF_LINE, UITheme.FAINT, UITheme.INK_OFF, UITheme.INK_OFF_LINE]

## Strokes on a 24×24 grid, stroke width 2 (colour applied on the fly).
## FILL: replaced by the colour, for filled shapes.
## A name also in ART: its flat version, for coins, badges and house dyes.
const SHAPES := {
	"shield": '<path d="M4 3h16v10c0 4-4 7-8 8-4-1-8-4-8-8z" fill="FILL"/>',
	"lock": '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
	"target": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/><path d="M12 1v4M12 19v4M1 12h4M19 12h4"/>',
	"journal": '<path d="M6 3h11a2 2 0 0 1 2 2v16H8a2 2 0 0 1-2-2z"/><path d="M6 19a2 2 0 0 1 2-2h11"/><path d="M10 7h6M10 11h6"/>',
	"chart": '<path d="M3 3v18h18"/><path d="M7 15l4-5 3 3 6-7"/>',
	"settings": '<circle cx="12" cy="12" r="3.2"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1"/><circle cx="12" cy="12" r="7"/>',
	"title": '<path d="M3 11l9-8 9 8"/><path d="M5 9.5V21h5v-6h4v6h5V9.5"/>',
	"crown": '<path d="M3 8l4.5 4L12 5l4.5 7L21 8l-2 11H5z"/><path d="M5 22h14"/>',
	"flag_down": '<path d="M5 21V3"/><path d="M5 11h11l-2.5 3.5L16 18H5"/>',
	"panels": '<rect x="3" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="3" width="7.5" height="7.5" rx="1.5"/><rect x="3" y="13.5" width="7.5" height="7.5" rx="1.5"/><rect x="13.5" y="13.5" width="7.5" height="7.5" rx="1.5"/>',
	"help": '<circle cx="12" cy="12" r="10"/><path d="M9.2 9.2a3 3 0 1 1 4.2 2.7c-.9.4-1.4 1.1-1.4 2.1"/><circle cx="12" cy="17.5" r=".6" fill="FILL"/>',
	"quit": '<path d="M12 2v10"/><path d="M6.3 5.8a8 8 0 1 0 11.4 0"/>',
	"exit": '<path d="M10 4H5a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h5"/><path d="M15 8l4 4-4 4M19 12H9"/>',
	"play": '<path d="M7 4l13 8-13 8z"/>',
	"trash": '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6"/>',
	"folder": '<path d="M3 6a1 1 0 0 1 1-1h5l2 2h9a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z"/>',
	"save": '<path d="M5 3h11l4 4v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1z"/><path d="M8 3v5h7V3M7 21v-7h10v7"/>',
	"move": '<path d="M4 12h14"/><path d="M13 6l6 6-6 6"/>',
	"recruit": '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z"/><path d="M12 8v7M8.5 11.5h7"/>',
	"spark": '<path d="M12 2c.8 5 2 6.2 7 7-5 .8-6.2 2-7 7-.8-5-2-6.2-7-7 5-.8 6.2-2 7-7z"/><path d="M19 15c.3 2 .9 2.7 3 3-2.1.3-2.7.9-3 3-.3-2.1-.9-2.7-3-3 2.1-.3 2.7-1 3-3z"/>',
	"check": '<path d="M4 12.5l5 5L20 6.5"/>',
	"close": '<path d="M6 6l12 12M18 6L6 18"/>',
	"undo": '<path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>',
	"copy": '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15H4a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v1"/>',
	"link": '<path d="M10 14a5 5 0 0 0 7 0l3-3a5 5 0 0 0-7-7l-1.5 1.5"/><path d="M14 10a5 5 0 0 0-7 0l-3 3a5 5 0 0 0 7 7l1.5-1.5"/>',
	"info": '<circle cx="12" cy="12" r="10"/><path d="M12 11v6"/><circle cx="12" cy="7.5" r=".6" fill="FILL"/>',
	"sound": '<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M16.5 8.5a5 5 0 0 1 0 7M19 6a8.5 8.5 0 0 1 0 12"/>',
	"mute": '<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M16 9l6 6M22 9l-6 6"/>',
	"music": '<path d="M9 18V5l11-2v13"/><circle cx="6.5" cy="18" r="2.5" fill="FILL"/><circle cx="17.5" cy="16" r="2.5" fill="FILL"/>',
	"music_off": '<path d="M7 18V5l10-2v5"/><circle cx="4.5" cy="18" r="2.5" fill="FILL"/><path d="M14 13l7 7M21 13l-7 7"/>',
	"next": '<path d="M9 5l7 7-7 7"/>',
	"prev": '<path d="M15 5l-7 7 7 7"/>',
	"end_turn": '<path d="M5 4l9 8-9 8z"/><path d="M18 4v16"/>',
	"chat": '<path d="M4 5h16v11H9l-5 4z"/>',
	"keys": '<rect x="2.5" y="6" width="19" height="12" rx="2"/><path d="M6 10h1M9.5 10h1M13 10h1M16.5 10h1M6 14h1M17 14h1M9.5 14h5"/>',
	"dot": '<circle cx="12" cy="12" r="4" fill="FILL"/>',
	"player": '<circle cx="12" cy="8" r="4" fill="FILL"/><path d="M4 21c0-4.4 3.6-7.5 8-7.5s8 3.1 8 7.5z" fill="FILL"/>',
	"hourglass": '<path d="M6 3h12M6 21h12M7 3c0 5 5 6 5 9s-5 4-5 9M17 3c0 5-5 6-5 9s5 4 5 9"/>',
	"bell": '<path d="M6 10a6 6 0 0 1 12 0c0 5 2 6.5 2 6.5H4S6 15 6 10z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
	"search": '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5L21 21"/>',
	# drawn for this interface
	"table": '<ellipse cx="12" cy="10" rx="9" ry="4.500"/><path d="M6 13.500V20M18 13.500V20M12 14.500V21"/>',
	"swap": '<path d="M4 8h14l-4-4M20 16H6l4 4"/>',
	"treaty": '<path d="M6 3h12v18H6z"/><path d="M9 8h6M9 12h6"/><circle cx="12" cy="17" r="1.500" fill="FILL"/>',
	"sell": '<path d="M4 12V4h8l8 8-8 8z"/><circle cx="8.500" cy="8.500" r="1.300" fill="FILL"/>',
	"feather": '<path d="M4 20L15 9"/><path d="M8 16c-2-6 4-12 12-12 0 8-6 14-12 12z"/>',
	"flame": '<path d="M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-2 1-3.500 2-4.500 .5 1.500 1 2 2 2.500 0-4 0-6 2-9z"/>',
	"chair": '<path d="M7 3v18M7 12h10v9M7 5h7v7"/>',
	"down": '<path d="M5 9l7 7 7-7"/>',
	"potion": '<path d="M9 3h6M10 3v6l-4.500 8a2.500 2.500 0 0 0 2 4h9a2.500 2.500 0 0 0 2-4L14 9V3"/><path d="M8 15h8"/>',
	"weapon": '<path d="M12 2l2.500 3v10h-5V5z"/><path d="M7 15h10M12 15v6"/>',
	"armor": '<path d="M8 3l-5 3 2 5h2v10h10V11h2l2-5-5-3c-1 2-7 2-8 0z"/>',
	"boots": '<path d="M7 3h6v10l7 3v4H7z"/><path d="M7 16h6"/>',
	"garrison": '<path d="M4 21V8h3v2h3V8h4v2h3V8h3v13z"/><path d="M10 21v-5h4v5"/>',
	"man": '<circle cx="10" cy="14" r="6"/><path d="M14.500 9.500L20 4M15 4h5v5"/>',
	"woman": '<circle cx="12" cy="9" r="6"/><path d="M12 15v7M9 19h6"/>',
	"defense": '<path d="M4 3h16v10c0 4-4 7-8 8-4-1-8-4-8-8z"/>',
	"plus": '<path d="M12 5v14M5 12h14"/>',
	"select_all": '<path d="M8 3h12v14"/><rect x="4" y="7" width="12" height="14" rx="1.500"/><path d="M7 14l2.500 2.500L13.500 12"/>',
	"minus": '<path d="M5 12h14"/>',
	# house shape markers (Look.EMBLEM), filled in the house colour: « em_ » + shape
	"em_circle": '<circle cx="12" cy="12" r="7" fill="FILL"/>',
	"em_square": '<rect x="5" y="5" width="14" height="14" fill="FILL"/>',
	"em_triangle": '<path d="M12 4l8 15H4z" fill="FILL"/>',
	"em_down": '<path d="M4 5h16l-8 15z" fill="FILL"/>',
	"em_diamond": '<path d="M12 3l8 9-8 9-8-9z" fill="FILL"/>',
	"em_pentagon": '<path d="M12 3.5l8.5 6.2-3.2 10H6.7l-3.2-10z" fill="FILL"/>',
	"em_hexagon": '<path d="M12 3l7.8 4.5v9L12 21l-7.8-4.5v-9z" fill="FILL"/>',
	"em_star": '<path d="M12 2.5l2.9 6 6.6.9-4.8 4.6 1.2 6.5L12 17.4l-5.9 3.1 1.2-6.5-4.8-4.6 6.6-.9z" fill="FILL"/>',
	"em_cross": '<path d="M12 4v16M4 12h16" stroke-width="5" stroke-linecap="butt"/>',
	"em_x": '<path d="M6 6l12 12M18 6L6 18" stroke-width="4"/>',
	"em_ring": '<circle cx="12" cy="12" r="6.5" stroke-width="3.5"/>',
	"em_bar": '<rect x="4" y="9" width="16" height="6" fill="FILL"/>',
	"em_dot": '<circle cx="12" cy="12" r="4" fill="FILL"/>',
	"bot":'<rect x="4.5" y="8" width="15" height="11" rx="3"/><path d="M12 4v4M9 13h.01M15 13h.01M2 13v2M22 13v2"/>',
}

## Game resources in a text: icon and colour of each (amounts spotted by rich()).
const RES := {"R": ["coin", UITheme.RICHES], "Prestige": ["prestige", UITheme.PRESTIGE], "palier": ["influence_fill", UITheme.INFLUENCE]}
static var _res_re: RegEx
## What counts in a sentence besides resources: amounts (« 1 action », « +1 Cohésion », « 60 % »)
## and what limits or forbids.
const AMOUNT := "(?<![\\p{L}\\w/#=+−-])[+−-]?\\d+\\s(?:actions? de héros|Actions? d'Autorité|[Aa]ctions?|compagnies?|provinces?|capitales?|Cohésion|Combativité|points? de vie|PV|%)(?![\\p{L}])"
const LIMIT := "(?<![\\p{L}])(?:[Ii]mpossible|[Uu]ne seule fois|ne s'annule(?:nt)? pas)(?![\\p{L}])"
static var _strong_re: RegEx
static var _tag_re: RegEx


## Texture of icon `name`, square, `px` pixels displayed, drawn in `col`.
static func tex(name: String, px := 20, col := UITheme.TEXT, flat := false) -> Texture2D:
	var key := "%s|%d|%s|%.2f|%s" % [name, px, col.to_html(), oversample, flat]
	if _cache.has(key):
		return _cache[key]
	if ART.has(name) and not (flat and SHAPES.has(name)):
		_cache[key] = _art(name, px, col)
		return _cache[key]
	var hex := col.to_html(false)
	var body: String = SHAPES.get(name, SHAPES.dot).replace("FILL", "#" + hex)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-opacity="%.3f" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [hex, col.a, body]
	var image := Image.new()
	if image.load_svg_from_string(svg, px * oversample / 24.0) != OK:
		image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	var t := ImageTexture.create_from_image(image)
	t.set_size_override(Vector2i(px, px))
	_cache[key] = t
	return t


static func painted(name: String) -> bool:
	return ART.get(name, Art.INK) == Art.PICTURE


static func _art(name: String, px: int, col: Color) -> Texture2D:
	var image: Image = (load("res://assets/icons/%s.png" % name) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var side := maxi(1, roundi(px * oversample))
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	if not painted(name):
		_ink(image, col, ART[name] == Art.MASK)
	elif OFF.has(col):
		_ink(image, Color(col, 0.75), false, 0.6 if col.get_luminance() > 0.4 else 1.0)
	elif LIFT.has(name) and col.get_luminance() > 0.4:
		image.adjust_bcs(LIFT[name], 1.0, 1.0)
	image.generate_mipmaps()
	var t := ImageTexture.create_from_image(image)
	t.set_size_override(Vector2i(px, px))
	return t


## Redraws an image in shades of col, its lightest part in col itself; fill: all of it in col;
## gamma under 1: its dark parts lighter, for the slate.
static func _ink(image: Image, col: Color, fill: bool, gamma := 1.0) -> void:
	var d := image.get_data()
	var top := 0
	for i in range(0, d.size(), 4):
		if d[i + 3] > 128:
			top = maxi(top, maxi(d[i], maxi(d[i + 1], d[i + 2])))
	for i in range(0, d.size(), 4):
		var v := minf(maxi(d[i], maxi(d[i + 1], d[i + 2])) / float(top), 1.0) ** gamma if not fill else 1.0
		d[i] = int(col.r8 * v)
		d[i + 1] = int(col.g8 * v)
		d[i + 2] = int(col.b8 * v)
		d[i + 3] = int(d[i + 3] * col.a)
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, d)


## Icon of a Button: a picture keeps its colours, whatever the theme does to a drawing.
static func put(b: Button, name: String, px := 20, col := Color.WHITE) -> void:
	b.icon = tex(name, px, col)
	if painted(name):
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_color_override("icon_%s_color" % st, Color.WHITE)
		b.add_theme_color_override("icon_disabled_color", Color(0.75, 0.75, 0.75, 0.55))


## The icon as BBCode for a RichTextLabel: the texture takes a fictitious res:// path
## (take_over_path) that [img] finds in the resource cache.
static func img(name: String, px := 16, col := UITheme.TEXT) -> String:
	var t := tex(name, px, col)
	var path := "res://__icones/%s.png" % ("%s|%d|%s|%.2f" % [name, px, col.to_html(), oversample]).md5_text()
	if t.resource_path != path:
		t.take_over_path(path)
	return "[img=%dx%d]%s[/img]" % [px, px, path]


## Colour of a resource (RES key: « R », « Prestige », « palier »).
static func res_col(key: String, on_vellum := false) -> Color:
	return UITheme.ROLES.vellum[key] if on_vellum else RES[key][1]


## Formatted resource amount: icon, then the text in bold, in its colour.
static func res(key: String, text: String, px := 18, on_vellum := false) -> String:
	var c := res_col(key, on_vellum)
	return "%s\u2009[color=#%s][b]%s[/b][/color]" % [img(RES[key][0], px, c), c.to_html(false), text.replace(" ", "\u00a0")]   # « 2 R » never splits


## Spots amounts in a text (already escaped for BBCode): « 3 R », « −1 R »,
## « +2 Prestige », « 2 paliers », « un palier d'Influence ». Display only.
static func rich(t: String, px := 18, on_vellum := false) -> String:
	if _res_re == null:
		_res_re = RegEx.create_from_string("(?<![\\w/#=])((?:[+−-]?\\d+)\\s?R(?:ichesses?)?\\b|(?:[+−-]?\\d+|un)\\s+Prestige\\b|(?:[+−-]?\\d+|un)\\s+paliers?(?: d'Influence)?\\b)")
	var out := ""
	var at := 0
	for m in _res_re.search_all(t):
		var s := m.get_string(1)
		var key := "R" if s.contains("R") else (Lang.t("Prestige") if s.contains(Lang.t("Prestige")) else "palier")
		out += t.substr(at, m.get_start(1) - at) + res(key, s, px, on_vellum)
		at = m.get_end(1)
	return _strong(out + t.substr(at), on_vellum)


## Bold on amounts and limits, outside tags and what is already marked.
static func _strong(bb: String, on_vellum: bool) -> String:
	if _strong_re == null:
		_strong_re = RegEx.create_from_string("(%s)|(%s)" % [AMOUNT, LIMIT])
		_tag_re = RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]|\\[[^\\]]*\\]")
	var danger: Color = UITheme.ROLES.vellum.danger if on_vellum else UITheme.ROLES.slate.danger
	var out := ""
	var at := 0
	var depth := 0
	for m in _tag_re.search_all(bb):
		var chunk := bb.substr(at, m.get_start() - at)
		out += _strong_chunk(chunk, danger) if depth == 0 else chunk
		var tag := m.get_string()
		if tag in ["[b]", "[i]"] or tag.begins_with("[url"):
			depth += 1
		elif tag in ["[/b]", "[/i]", "[/url]"]:
			depth = maxi(depth - 1, 0)
		out += tag
		at = m.get_end()
	return out + (_strong_chunk(bb.substr(at), danger) if depth == 0 else bb.substr(at))


static func _strong_chunk(t: String, danger: Color) -> String:
	var out := ""
	var at := 0
	for m in _strong_re.search_all(t):
		var s := m.get_string()
		out += t.substr(at, m.get_start() - at)
		if m.get_string(2) != "":
			out += "[color=#%s][b]%s[/b][/color]" % [danger.to_html(false), s]
		else:
			out += "[b]%s[/b]" % s.replace(" ", "\u00a0")
		at = m.get_end()
	return out + t.substr(at)


## House crest: shield in col, the house's emblem (assets/houses/<f>.png) inked on it;
## plain shield for a house without one.
static func crest(f: String, px := 20, col := UITheme.TEXT) -> Texture2D:
	var path := "res://assets/houses/%s.png" % f
	if not Look.has_crest(f):
		return tex("shield", px, col)
	var key := "crest|%s|%d|%s|%.2f" % [f, px, col.to_html(), oversample]
	if _cache.has(key):
		return _cache[key]
	var ink := UITheme.ink_on(col)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="M4 3h16v10c0 4-4 7-8 8-4-1-8-4-8-8z" fill="#%s" stroke="#%s" stroke-width="1.2" stroke-linejoin="round"/></svg>' % [col.to_html(false), ink.to_html(false)]
	var image := Image.new()
	var s := px * oversample / 24.0
	if image.load_svg_from_string(svg, s) != OK:
		image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	image.convert(Image.FORMAT_RGBA8)
	var mark: Image = (load(path) as Texture2D).get_image()
	if mark.is_compressed():
		mark.decompress()
	mark.convert(Image.FORMAT_RGBA8)
	var side := maxi(1, roundi(15.0 * s))
	mark.resize(side, side, Image.INTERPOLATE_LANCZOS)
	for y in side:
		for x in side:
			mark.set_pixel(x, y, Color(ink, mark.get_pixel(x, y).a))
	image.blend_rect(mark, Rect2i(0, 0, side, side), Vector2i(roundi(12.0 * s - side / 2.0), roundi(11.5 * s - side / 2.0)))
	image.generate_mipmaps()
	var t := ImageTexture.create_from_image(image)
	t.set_size_override(Vector2i(px, px))
	_cache[key] = t
	return t
