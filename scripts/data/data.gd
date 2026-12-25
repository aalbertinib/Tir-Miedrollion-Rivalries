class_name GameData
extends RefCounted
## Tir-Miedrollion : Rivalries data, taken from the game aid (Tir-Miedrollion, aide de jeu.html).
## The map comes from the board map (tools/map_source.png): provinces by
## region here, geometry and adjacencies generated in map_data.gd.

const MAX_TURN := 20
const CAPITAL_MAJORITY := 7  # 12 capitals on the map -> majority = 7 (not stated in the rules)

# Fixed play order (clockwise around the map).
const PLAYERS := ["ceste", "pertuisane", "contus", "bravecoeur", "framee"]

const FACTIONS := {
	"ceste": {"n": "Ceste", "col": "#969384", "kind": "player"},
	"pertuisane": {"n": "Pertuisane", "col": "#39f7ee", "kind": "player"},
	"contus": {"n": "Contus", "col": "#f774a3", "kind": "player"},
	"framee": {"n": "Framée", "col": "#39a7ee", "kind": "player"},
	"bravecoeur": {"n": "Bravecoeur", "col": "#f78830", "kind": "player"},
	"danebois": {"n": "Danebois", "col": "#c1f730", "kind": "neutral"},
	"hautecime": {"n": "Hautecime", "col": "#f7da30", "kind": "neutral"},
	"lanceau": {"n": "Lanceau", "col": "#983959", "kind": "neutral"},
	"carmes": {"n": "Carmes", "col": "#39f749", "kind": "neutral"},
	"lucerne": {"n": "Lucerne", "col": "#988830", "kind": "neutral"},
	"seurin": {"n": "Seurin", "col": "#399864", "kind": "neutral"},
	"curie": {"n": "La Curie", "col": "#f73930", "kind": "curie"},
	"beuvron": {"n": "Beuvron", "col": "#b9774a", "kind": "neutral"},
	"routiers": {"n": "Routiers", "col": "#2a2a2a", "kind": "routiers"},
}

const UNITS := {
	"levee": {"n": "Levée Soathairs", "s": "Levée", "a": 1, "d": 2, "c": 2, "rec": true},
	"dhuir": {"n": "Clan Dhuir", "s": "Dhuir", "a": 2, "d": 3, "c": 3, "rec": true},
	"arch": {"n": "Archers", "s": "Archers", "a": 3, "d": 2, "c": 3, "rec": true},
	"garde": {"n": "Gardes Saigdhuirs", "s": "Garde", "a": 3, "d": 3, "c": 5, "rec": true},
	"varh": {"n": "Varhliges", "s": "Varhlige", "a": 4, "d": 3, "c": 6, "rec": true},
	"curie": {"n": "Dhuir de la Curie", "s": "Dhuir Curie", "a": 3, "d": 4, "c": 0, "rec": false},
	"rout": {"n": "Routiers", "s": "Routier", "a": 2, "d": 1, "c": 0, "rec": false},
}
const RECRUITABLE := ["levee", "dhuir", "arch", "garde", "varh"]

const HERO_TYPES := {
	"dip": {"n": "Diplomate", "c": 1, "tal": "Influence : 2 paliers pour 2 R (1 à partir du palier 5)"},
	"str": {"n": "Stratège", "c": 2, "tal": "+3 en bataille au lieu de +2"},
	"cha": {"n": "Champion", "c": 3, "tal": "1 duel gratuit par tour ; Influence sans armée : 1 palier pour 2 R"},
}

## Companies a hero commands (a quest can add up to COMPANY_BONUS_MAX), items a hero carries.
const ACTS := 2   # Authority Actions per turn; heroes do not use them
const HERO_CMD := {"dip": 3, "cha": 3, "str": 4}
const HERO_INFL_COST := 2
const COMPANY_BONUS_MAX := 2
const ITEM_MAX := 2
const THIRD_HERO_TURN := 8
const ITEMS := {
	"potion": {"n": "Potion de soin", "d": "+1 point de vie, action gratuite, usage unique"},
	"arme": {"n": "Arme", "d": "+1 en duel quand le héros lance le défi"},
	"armure": {"n": "Armure", "d": "+1 en duel quand le héros reçoit le défi"},
	"banniere_a": {"n": "Bannière d'assaut", "d": "+1 en bataille quand le héros attaque"},
	"banniere_d": {"n": "Bannière de garde", "d": "+1 en bataille quand le héros défend"},
	"bottes": {"n": "Bottes", "d": "Voyage : +1 province quand le héros est sans armée"},
}

const PLAYER_START := ["garde", "dhuir", "dhuir"]  # module: 1 Garde + 2 Dhuirs
const NEUTRAL_START := {
	"danebois": {"units": ["garde", "dhuir", "dhuir"], "hero": []},
	"hautecime": {"units": ["garde", "dhuir"], "hero": ["Freohild", "cha"]},
	"lanceau": {"units": ["dhuir", "dhuir"], "hero": []},
	"carmes": {"units": ["garde", "garde"], "hero": ["Reynalt", "str"]},
	"lucerne": {"units": ["garde"], "hero": ["Veinhild", "dip"]},
	"seurin": {"units": ["dhuir", "dhuir", "dhuir"], "hero": []},
	"curie": {"units": ["garde", "curie", "curie"], "hero": ["Isembard", "str"]},  # units: prototype choice; Stratège: meeting 23/12
	"beuvron": {"units": ["dhuir", "dhuir"], "hero": ["Gaudric", "cha"]},  # name provisional; Champion: meeting 23/12
}

# Battle resolution table: D10 + (Attack − Defence), clamped to 2..10.
## Extra Cohésion lost by the loser of a battle, by result read (every company engaged also loses 1).
const COH_LOSS := {2: 1, 3: 1, 4: 0, 7: 1, 8: 1, 9: 2, 10: 2}
const COH_MAX := 5

const OUTCOMES := {
	2: ["Défaite sévère", "L'attaquant recule et chacune de ses compagnies perd 1 Cohésion de plus."],
	3: ["Repli de l'attaquant", "L'attaquant recule et chacune de ses compagnies perd 1 Cohésion de plus."],
	4: ["Repli de l'attaquant", "L'attaquant recule."],
	5: ["Statu quo", "Aucun camp ne recule."],
	6: ["Statu quo", "Aucun camp ne recule."],
	7: ["Victoire mineure", "Le défenseur recule et chacune de ses compagnies perd 1 Cohésion de plus."],
	8: ["Victoire", "Le défenseur recule et chacune de ses compagnies perd 1 Cohésion de plus."],
	9: ["Victoire majeure", "Le défenseur recule et chacune de ses compagnies perd 2 Cohésion de plus."],
	10: ["Victoire décisive", "Le défenseur recule et chacune de ses compagnies perd 2 Cohésion de plus."],
}

const EVENTS := {
	5: ["Les Routiers", "« Privées d'employeur, d'anciennes bandes de mercenaires reprennent les armes et ravagent les campagnes. » Une compagnie de Routiers apparaît chez chaque maison, dans une province sans troupes.", [
		["key", "attack", "Des Routiers chez chaque maison", "Une compagnie de Routiers apparaît dans une province sans troupes."],
		["line", "coin", "Une province où se trouve un ennemi ne rapporte rien."],
		["lore", "« Privées d'employeur, d'anciennes bandes de mercenaires reprennent les armes et ravagent les campagnes. »"]]],
	10: ["Émanation d'Éther", "Une source d'Éther jaillit dans une province. Un héros sur place peut y puiser pour 1 action de héros : 3 R, ou 2 paliers d'Influence auprès d'une maison neutre. Une seule fois par maison.", [
		["key", "plus", "3 R, ou 2 paliers d'Influence", "Pour un héros sur place, contre 1 action de héros."],
		["line", "ether", "Une source d'Éther jaillit dans une province."],
		["line", "influence", "L'Influence se gagne auprès d'une maison neutre."],
		["warn", "warn", "Une seule fois par maison."]]],
	15: ["Varhliges", "Les moniales-guerrières de Varrh prennent les armes. Chaque maison peut recruter 1 compagnie de Varhliges (6 R, Attaque 4, Défense 3).", [
		["key", "recruit", "Recrutez 1 compagnie de Varhliges", "6 R, Attaque 4, Défense 3."],
		["line", "", "Les moniales-guerrières de Varrh prennent les armes."],
		["warn", "warn", "Une seule compagnie par maison."]]],
}

## Events taken out on 23/12 (meeting): move an entry into EVENTS to bring it back.
const EVENTS_SPARE := {
	7: ["Bonnes récoltes", "Les greniers sont pleins. Chaque maison gagne 3 R."],
	13: ["Mauvaises récoltes", "La saison est maigre. Chaque maison perd 2 R, sans passer sous 0."],
	18: ["Largesse du trône", "Le trône vacant récompense ses fidèles. Chaque maison reçoit un objet, si l'un de ses héros peut le porter."],
}

# --- Map -----------------------------------------------------------------------
# Provinces of each region, capital first (names from the board map).
const RICH := ["Rambures", "Bricogne"]  # yield 2 R

const REGIONS := [
	{"id": "ceste", "name": "Ceste", "fac": "ceste", "provs": ["Attres-bois", "Bassane", "Touvre", "Bandiat"]},
	{"id": "hautecime", "name": "Hautecime", "fac": "hautecime", "provs": ["Kaldwyn", "Monrollet", "Braud", "Veauce"]},
	{"id": "pertuisane", "name": "Pertuisane", "fac": "pertuisane", "provs": ["Barante", "Clive", "Caunelat", "Mansle"]},
	{"id": "danebois", "name": "Danebois", "fac": "danebois", "provs": ["Bruc", "Langon", "Beliet", "Capèle"]},
	{"id": "lanceau", "name": "Lanceau", "fac": "lanceau", "provs": ["Calande", "Haguerue", "Rambures"]},
	{"id": "curie", "name": "La Curie", "fac": "curie", "provs": ["Demetras"]},
	{"id": "beuvron", "name": "Beuvron", "fac": "beuvron", "provs": ["Aulps", "Montbrun", "Loyère", "Carcans"]},
	{"id": "carmes", "name": "Carmes", "fac": "carmes", "provs": ["Vertcastel", "Hilaire", "Aume", "Pombarat"]},
	{"id": "contus", "name": "Contus", "fac": "contus", "provs": ["Coutras", "Donssant", "Castelblanc", "Landebois"]},
	{"id": "framee", "name": "Framée", "fac": "framee", "provs": ["Morogues", "Montguy", "Marennes", "Hauterive"]},
	{"id": "lucerne", "name": "Lucerne", "fac": "lucerne", "provs": ["Tugurio", "Montalivet", "Bricogne"]},
	{"id": "bravecoeur", "name": "Bravecoeur", "fac": "bravecoeur", "provs": ["Queren", "Puy-las", "Argis", "Layre"]},
	{"id": "seurin", "name": "Seurin", "fac": "seurin", "provs": ["Rochecastel", "Adour", "Genteau"]},
]

## Named province quests (« Liste évènements de quêtes.md »): province -> [title, text, hero type or "any"].
## A province quest is drawn from them (Game._new_quest).
const QUESTS := {
	"Demetras": [
		["Les archives de la Curie", "Les plus anciens registres du royaume seraient conservés à Demetras. Certains affirment qu'ils renferment des écrits d'Almyr lui-même : de quoi légitimer nos droits sur le trône.", "dip"],
		["Le Lexignose apocryphe", "Un jugement rendu par Almyr avant sa disparition pourrait encore faire autorité. Mais il est de la main de son page, et son authenticité est contestée. Les dhuirs de la Curie gardent le texte ; à nous de l'atteindre et de l'interpréter en notre faveur.", "cha"],
		["Les voix du sanctuaire", "Dans les plus anciennes salles du temple, des pèlerins entendraient encore les paroles du Champion. Qu'un prêtre reconnaisse ce miracle à notre héritier, et nos droits au trône en sortiraient renforcés.", "any"],
	],
	"Aulps": [
		["La chevalière perdue", "C'est dans les forêts d'Aulps qu'Almyr aurait perdu sa chevalière en poursuivant un immense cerf capable de disparaître dans la brume. La retrouver renforcerait nos droits au trône.", "str"],
		["La dernière chasse", "De vieux chasseurs jurent connaître le vallon où débuta la traque qui fit entrer Almyr dans la légende. Refaire la chasse du Champion servirait notre renommée.", "any"],
		["Les traces du brouillard", "Aux premières brumes de l'automne, certains disent revoir les empreintes du Cerf Blanc. Si l'animal vit encore, rapporter ses bois nous couvrirait de gloire.", "cha"],
	],
	"Capèle": [
		["Le champ du Champion", "Les terres de Capèle portent encore les cicatrices du combat qui opposa Almyr au terrible Gévaud. Soyons la première maison à y organiser une cérémonie d'hommage.", "dip"],
		["Les reliques du duel", "Beaucoup cherchent encore la lance, la cape ou le bouclier abandonnés durant ce combat titanesque. Retrouver ne serait-ce qu'une de ces reliques nous vaudrait une gloire immense.", "cha"],
		["Le sang des héros", "On raconte que certaines pierres de Capèle portent encore la trace du sang du Champion. Un phylactère de ce sang, vrai ou prétendu, ferait pâlir d'envie toute la Curie.", "any"],
	],
	"Bricogne": [
		["Les Véneurs", "Les doyens des Véneurs de l'Œil Blanc se réunissent encore à Bricogne pour transmettre leurs traditions.", "dip"],
		["Le sanctuaire oublié", "Une ancienne pierre sacrée de Sudha serait cachée dans les bois qui entourent la cité.", "str"],
		["Le dernier serment", "Les jeunes chasseurs viennent encore à Bricogne prêter leur premier serment devant les anciens.", "any"],
	],
	"Aume": [
		["Les bêtes de l'éther", "Les créatures qui hantent Aume nourrissent bien des légendes. Rapporter la preuve de leur existence montrerait que notre maison veille encore sur les terres d'Almyr.", "cha"],
		["Le bois interdit", "Peu de voyageurs osent s'aventurer dans les profondeurs d'Aume. En revenir vivants les premiers ferait grandir notre renommée.", "any"],
		["Les lueurs de l'éther", "D'étranges lueurs apparaissent dans les sous-bois. Selon les Scriobhs, elles pourraient révéler un lieu sacré oublié depuis la Guerre sacrée.", "dip"],
	],
	"Veauce": [
		["Les chroniques Direac", "Les archives de la maison Direac remontent à la fondation de la Caringie. Peut-être prouvent-elles que notre maison a servi le règne du Champion mieux que toute autre.", "dip"],
		["Le savoir des Scriobhs", "Les érudits de Veauce compilent depuis des siècles les généalogies des grandes maisons. Une découverte pourrait y établir l'ancienneté de notre lignée.", "str"],
		["Le Lexignose disparu", "Un très ancien Lexignose serait enfermé dans une crypte du clan Direac. Il contiendrait des révélations qu'aucune maison ne souhaite voir ressurgir.", "cha"],
	],
	"Bassane": [
		["Les gardiens de la frontière", "Les capitaines de Bassane sont le premier rempart du royaume face au Hohenfeld. Gagner leur confiance prouverait notre capacité à protéger la Caringie.", "str"],
		["Le traité du Nord", "Un accord conclu par Almyr avec les chefs du Nord dormirait dans une forteresse oubliée. Le retrouver renforcerait notre légitimité aux yeux des autres maisons.", "any"],
		["Les jouteurs", "Des Scriobhs du Hohenfeld ont apporté une tradition de joute verbale : selon des règles complexes, il faut convaincre une assemblée de soathairs qu'une idée est bonne ou mauvaise. Peu d'Almyrains l'ont emporté. À nous d'essayer.", "dip"],
	],
	"Haguerue": [
		["Les marchands du Nord", "Les plus riches marchands du royaume se retrouvent à Haguerue. Leur soutien assurerait à notre maison un poids considérable.", "str"],
		["Entrevues discrètes", "Un informateur détient des secrets compromettants sur la Curie et veut nous les remettre en personne. Retrouvons-le au plus vite.", "dip"],
		["La fête du marché", "Chaque année, trois jours de fête célèbrent à Haguerue l'ouverture du commerce avec le Hohenfeld par Almyr. Un tournoi y est organisé : le remporter nous couvrirait de gloire.", "any"],
	],
	"Landebois": [
		["Les pierres levées", "Les anciens menhirs de Landebois auraient été dressés du vivant d'Almyr. Leur étude pourrait révéler un symbole oublié de son règne.", "any"],
		["Chasse aux loups", "Une meute de loups capables de manier la glace a été repérée. La chasser ferait de nous les protecteurs du peuple.", "str"],
		["Les sentiers oubliés", "Les plus vieux chemins de Landebois mèneraient à un refuge où Almyr s'arrêtait durant ses voyages. Le retrouver serait une découverte majeure.", "cha"],
	],
	"Marennes": [
		["Le feu éternel", "Le clan Sartes veille sur un foyer consacré à Belffo qui brûle depuis le diktat divin. La reconnaissance de ses gardiens rehausserait notre nom.", "dip"],
		["Le tournoi des dames", "Chaque année, le clan Sartes célèbre l'été par un tournoi. Le remporter nous couvrirait de gloire.", "cha"],
		["Le serment des Sartes", "Le clan Sartes affirme qu'un pacte ancien le lie à la maison du Champion. Si cette tradition est authentique, sa reconnaissance appuierait puissamment notre légitimité.", "any"],
	],
}

## The duel quest: a win against a hero with at least this Combativity.
const DUEL_QUEST := ["Prouver sa valeur", "Vaincre en duel un héros adverse d'au moins %d de Combativité."]
const DUEL_QUEST_MIN_COMB := 2
const QUEST_TURNS := 4   # turns a quest stays open, its own included
