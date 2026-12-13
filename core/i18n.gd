extends Node
## Idiomas del juego. El texto fuente está en español dentro del código (tr("...")) y cada idioma
## tiene su tabla en res://locale/<código>.json  ({"texto en español": "traducción"}).
##   - Idioma "" = automático (el del móvil; si no está traducido, inglés).
##   - Al cambiar de idioma se vuelve a cargar el tema (los nombres de generadores, mejoras
##     y logros se traducen al construirse) y la escena principal.
## Tablas: python tools/i18n.py (extrae los textos y dice qué falta traducir en cada idioma).

signal changed

const SOURCE := "es"
const FALLBACK := "en"
const DIR := "res://locale"
const SETTINGS_PATH := "user://settings.cfg"  ## lo escribe Settings (aquí se lee antes de que exista)
## Orden en el selector de Opciones: [código, nombre en su propio idioma]
const LANGUAGES := [
	["es", "Español"], ["en", "English"], ["pt", "Português"], ["fr", "Français"],
	["it", "Italiano"], ["de", "Deutsch"], ["ru", "Русский"], ["tr", "Türkçe"],
	["id", "Bahasa Indonesia"], ["ja", "日本語"], ["ko", "한국어"],
	["zh_CN", "简体中文"], ["zh_TW", "繁體中文"],
]

## Idioma elegido por el jugador ("" = automático)
var choice := ""
## Idioma en uso (uno de LANGUAGES)
var current := SOURCE


func _ready() -> void:
	for pair in LANGUAGES:
		var code: String = pair[0]
		var path := DIR.path_join(code + ".json")
		if code == SOURCE or not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY:
			push_error("Tabla de idioma inválida: %s" % path)
			continue
		var t := Translation.new()
		t.locale = code
		for key in data:
			if str(data[key]) != "":
				t.add_message(key, str(data[key]))
		TranslationServer.add_translation(t)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		choice = str(cfg.get_value("general", "language", ""))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save-dir="):
			choice = SOURCE  # pruebas: en español salvo que pidan otro con --lang=en
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			choice = arg.trim_prefix("--lang=")
	_apply()


## Nombre común en mitad de una frase ("+500 oro"): en minúscula, salvo en alemán (los sustantivos van en mayúscula).
func lower(noun: String) -> String:
	return noun if current == "de" else noun.to_lower()


## Traduce fuera de un nodo (funciones estáticas).
func t(text: String) -> String:
	return String(TranslationServer.translate(text))


func set_language(code: String) -> void:
	choice = code
	_apply()
	get_node("/root/Settings").save()  # por ruta: este script también se carga sin autoloads (pruebas unitarias)


func _apply() -> void:
	current = resolve(choice if choice != "" else OS.get_locale())
	TranslationServer.set_locale(current)
	changed.emit()


## Código de LANGUAGES para un locale cualquiera ("pt_BR" -> "pt", "zh_HK" -> "zh_TW", "sv" -> "en").
static func resolve(locale: String) -> String:
	var l := locale.replace("-", "_")
	var lang := l.get_slice("_", 0).to_lower()
	if lang == "zh":
		var trad := l.contains("TW") or l.contains("HK") or l.contains("MO") or l.contains("Hant")
		return "zh_TW" if trad else "zh_CN"
	if lang == "in":
		lang = "id"  # código antiguo de Java para indonesio
	for pair in LANGUAGES:
		if pair[0] == lang:
			return lang
	return FALLBACK


static func language_name(code: String) -> String:
	for pair in LANGUAGES:
		if pair[0] == code:
			return pair[1]
	return code
