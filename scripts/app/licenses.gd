class_name Licenses
extends RefCounted
## Licence notices shown in the « Licences » window (Escape menu): the fonts
## (SIL OFL 1.1, full texts taken from assets/fonts/OFL*.txt, exported with the game by the
## export presets' include_filter), the music, the icon notices (Lucide, Feather), then the Godot engine (MIT) and its third-party
## components, supplied by the engine itself. Display only.

## Font family -> its licence file in assets/fonts/.
const FONTS := {"ALEGREYA": "OFL.txt", "ALEGREYA SANS": "OFL-AlegreyaSans.txt", "GRENZE": "OFL-Grenze.txt", "GRENZE GOTISCH": "OFL-GrenzeGotisch.txt"}
const ISC := """ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE."""
const MIT := """The MIT License (MIT)

Copyright (c) 2013-present Cole Bemis

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE."""


static func text() -> String:
	var t := PackedStringArray()
	t.append(Lang.t("Tir-Miedrollion : Rivalries utilise les polices Alegreya, Alegreya Sans, Grenze et Grenze Gotisch, une musique de Pixabay, des icônes issues en partie de Lucide et Feather, et le moteur Godot. Voici leurs licences."))
	t.append("")
	for family: String in FONTS:
		t.append(Lang.t("POLICE %s — SIL Open Font License 1.1") % family)
		t.append("")
		var ofl := FileAccess.get_file_as_string(UITheme.FONT_DIR + FONTS[family])
		t.append(ofl.strip_edges() if ofl != "" else Lang.t("SIL Open Font License 1.1 : https://openfontlicense.org"))
		t.append("")
	t.append(Lang.t("ILLUSTRATIONS ET VOIX"))
	t.append("")
	t.append(Lang.t("Carte, figurines, blasons des maisons, icône du jeu et icônes peintes : Maxime Gutierrez"))
	t.append(Lang.t("Voix : Maxime Gutierrez et Adrien Albertini"))
	t.append("")
	t.append("MUSIQUE")
	t.append("")
	t.append(Lang.t("« Medieval Music » par kiravale | https://pixabay.com/music/celtic-medieval-music-593694/"))
	t.append(Lang.t("Licence de contenu Pixabay : https://pixabay.com/service/terms/"))
	t.append("")
	t.append(Lang.t("ICÔNES — Lucide (ISC) et Feather (MIT)"))
	t.append("")
	t.append(Lang.t("Certaines icônes de l'interface sont reprises ou adaptées de Lucide (https://lucide.dev), dont une partie vient de Feather."))
	t.append("")
	t.append(ISC)
	t.append("")
	t.append(MIT)
	t.append("")
	t.append(Lang.t("MOTEUR GODOT %s — licence MIT") % Engine.get_version_info().string)
	t.append("")
	t.append(Engine.get_license_text().strip_edges())
	t.append("")
	t.append(Lang.t("COMPOSANTS TIERS DE GODOT"))
	t.append("")
	for c in Engine.get_copyright_info():
		for part: Variant in c.parts:
			t.append("%s : %s — %s" % [c.name, ", ".join(part.copyright), part.license])
	var lic := Engine.get_license_info()
	for k: Variant in lic:
		t.append("")
		t.append("[%s]" % k)
		t.append(str(lic[k]).strip_edges())
	return "\n".join(t) + "\n"
