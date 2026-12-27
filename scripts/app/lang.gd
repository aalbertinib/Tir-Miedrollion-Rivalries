class_name Lang
extends RefCounted
## Language of the player texts. French is written in the code (tr(), tr_n()); the .po files
## listed in project.godot (internationalization/locale/translations) are loaded by Godot itself.
## locale/fr.po gives the French plural rule; locale/texts.pot, from tools/extract_texts.py,
## is the template a translator starts from.

const SOURCE := "fr"


## Sets the language of the texts (an unknown one falls back to French).
static func use(code: String = SOURCE) -> void:
	TranslationServer.set_locale(code if code in TranslationServer.get_loaded_locales() else SOURCE)


## tr() for static functions, which have no object to call it on.
static func t(text: String, context: String = "") -> String:
	return TranslationServer.translate(text, context)


## tr_n() for static functions.
static func tn(one: String, many: String, n: int, context: String = "") -> String:
	return TranslationServer.translate_plural(one, many, n, context)
