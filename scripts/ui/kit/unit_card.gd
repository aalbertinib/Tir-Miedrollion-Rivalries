class_name UnitCard
extends KitButton
## A company as a card: name, figure, Attack and Defence, Cohesion as diamonds on the
## left. Its state is a sign on the corner, never the colour alone.

const FULL := Vector2(136, 188)
const PIPS := 5

var fac := ""
var type := ""
var cohesion := PIPS
var attack := 0           # as it stands, Cohésion counted
var defence := 0
var chosen := false
var dim := false          # greyed: already played, or out of reach
var state_icon := ""      # sign on the corner ("": none)
var state_red := false
var price := -1           # coin on the corner (recruiting)
var mirrored := false     # faces left: the other side
var note := ""            # small line under the card
var times := 1            # stands for this many companies, all alike
var k := 1.0
var zone := ""            # where the company stands: "garrison", "free", "hero" ("": not said)
var flash := 0.0          # 1 to 0 after a change of zone: a ring that widens
var flash_col := UITheme.GOLD


static func make(f: String, t: String, coh := PIPS, zoom := 1.0) -> UnitCard:
	var c := UnitCard.new()
	c.fac = f
	c.type = t
	c.cohesion = coh
	c.k = zoom
	var u: Dictionary = GameData.UNITS[t]
	c.attack = u.a
	c.defence = u.d
	c.say(u.n, Lang.t("Attaque %d, Défense %d.\nCohésion %d sur %d : à 0, la compagnie se disperse.") % [u.a, u.d, coh, PIPS])
	return c


## The card of company u of the game.
static func of(game: Game, u: Dictionary, zoom := 1.0) -> UnitCard:
	var c := make(u.fac, u.type, game.coh_of(u), zoom)
	c.attack = game.stat_of(u, "a")
	c.defence = game.stat_of(u, "d")
	c.say(Lang.t(GameData.UNITS[u.type].n), Lang.t("Attaque %d, Défense %d.\nCohésion %d sur %d : à 0, la compagnie se disperse.") % [c.attack, c.defence, c.cohesion, PIPS])
	return c


## Colour and sign of a zone.
static func zone_col(z: String) -> Color:
	return {"garrison": UITheme.ZONE_GARRISON, "free": UITheme.ZONE_FREE, "hero": UITheme.ZONE_HERO}.get(z, UITheme.GOLD)


static func zone_icon(z: String) -> String:
	return {"garrison": "garrison", "free": "hourglass", "hero": "helm"}.get(z, "")


func named() -> bool:
	return true


func _get_minimum_size() -> Vector2:
	return FULL * k + Vector2(0, UITheme.sans.get_height(UITheme.FS_SMALL) + 4.0 if note != "" else 0.0)


func _paint(off: Vector2) -> void:
	var u: Dictionary = GameData.UNITS[type]
	var box := Rect2(Vector2((size.x - FULL.x * k) / 2.0, 0) + off * (2.0 if not chosen else 0.0), FULL * k)
	var o := box.position
	var ground := UITheme.VELLUM
	var ink := UITheme.INK
	if dim:
		ground = Color("#a89f8b")
		ink = Color("#3a3228")
	var sb := UITheme.box(ground, int(7 * k), Vector4.ZERO, UITheme.GOLD if chosen or has_focus(true) or _lift > 0.5 else UITheme.INK, 4 if chosen else 2)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	draw_style_box(sb, box)
	if flash > 0.01:
		var ring := UITheme.box(Color.TRANSPARENT, int(7 * k + (1.0 - flash) * 8.0), Vector4.ZERO, Color(flash_col, flash), 4)
		draw_style_box(ring, box.grow((1.0 - flash) * 10.0 + 3.0))
	var fs := int(UITheme.FS_VALUE * k)
	var small := maxi(int(UITheme.FS_VALUE * k), 15)
	Paint.text(self, o + Vector2(0, 6 * k), u.s, UITheme.title_font, fs, ink, box.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var tex := Look.unit_tex(fac, type)
	if tex:
		var px := 112.0 * k
		var c := o + Vector2(box.size.x / 2.0, 92.0 * k)
		draw_set_transform(c, 0.0, Vector2(-1 if mirrored else 1, 1))
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		draw_texture_rect(tex, Rect2(-Vector2(px, px) / 2.0, Vector2(px, px)), false, Color(1, 1, 1, 0.75 if dim else 1.0))
		draw_set_transform(Vector2.ZERO)
	Paint.pips(self, o + Vector2(15 * k, 38 * k), cohesion, PIPS, ink if dim else UITheme.INK_DANGER, 5.2 * k)
	var y := box.size.y - UITheme.sans_bold.get_height(small) - 6.0 * k
	var ih := UITheme.sans_bold.get_height(small) / 2.0
	Paint.icon(self, o + Vector2(20 * k, y + ih), "card_attack", int(18 * k), ink)
	Paint.text(self, o + Vector2(32 * k, y), str(attack), UITheme.sans_bold, small, ink)
	Paint.icon(self, o + Vector2(box.size.x - 20 * k, y + ih), "card_defence", int(18 * k), ink)
	Paint.text(self, o + Vector2(0, y), str(defence), UITheme.sans_bold, small, ink, box.size.x - 32 * k, HORIZONTAL_ALIGNMENT_RIGHT)
	var corner := o + Vector2(box.size.x - 8 * k, 8 * k)
	if zone != "" and chosen:   # the tick lies apart from the state, top left
		Paint.badge(self, o + Vector2(14 * k, 14 * k), "check", UITheme.GOLD, UITheme.INK, 14.0)
	if price >= 0:
		Paint.coin(self, corner, 19.0, str(price))
	elif chosen and zone == "":
		Paint.badge(self, corner, "check", UITheme.GOLD, UITheme.INK, 14.0)
	elif state_icon != "":
		Paint.badge(self, corner, state_icon, UITheme.WAX if state_red else UITheme.VELLUM_MARK, UITheme.IVORY if state_red else UITheme.INK, 14.0)
	if times > 1:
		var t := "×%d" % times
		var wide := Paint.width(t, UITheme.sans_bold, UITheme.FS_VALUE) + 16.0
		var r := Rect2(o + Vector2((box.size.x - wide) / 2.0, box.size.y - 15.0), Vector2(wide, 28.0))
		draw_style_box(UITheme.box(UITheme.INK, 14, Vector4.ZERO, UITheme.VELLUM, 2), r)
		Paint.text(self, r.position + Vector2(0, 14.0 - UITheme.sans_bold.get_height(UITheme.FS_VALUE) / 2.0), t, UITheme.sans_bold, UITheme.FS_VALUE, UITheme.IVORY, wide, HORIZONTAL_ALIGNMENT_CENTER)
	if note != "":
		Paint.text(self, Vector2(0, FULL.y * k + 4.0), note, UITheme.sans_bold, UITheme.FS_SMALL, UITheme.kit(self, "muted"), size.x, HORIZONTAL_ALIGNMENT_CENTER)
