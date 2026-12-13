extends Node
## Carga los temas ("pieles") desde res://themes/*.json y expone el activo.
##
## Un tema define TODO lo que cambia entre juegos: nombres, textos, colores
## y los números de la economía. El motor (core/) no conoce ningún tema concreto.

signal theme_will_change(old_theme: Dictionary)
signal theme_changed(theme: Dictionary)

const THEMES_DIR := "res://themes"
const DEFAULT_THEME := "excavadora"

## id -> Dictionary con el contenido del JSON
var themes: Dictionary = {}
## Tema activo
var current: Dictionary = {}


func _ready() -> void:
	_load_all()
	set_theme(DEFAULT_THEME)
	I18n.changed.connect(_on_language_changed)


func _on_language_changed() -> void:
	if not current.is_empty():
		set_theme(current.id)  # vuelve a construir la partida con los textos del nuevo idioma


func _load_all() -> void:
	for file in DirAccess.get_files_at(THEMES_DIR):
		if not file.ends_with(".json"):
			continue
		var path := THEMES_DIR.path_join(file)
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) != TYPE_DICTIONARY or not data.has("id"):
			push_error("Tema inválido: %s" % path)
			continue
		themes[data.id] = data


## Lista de ids ordenada (el tema por defecto primero).
func ids() -> Array:
	var list := themes.keys()
	list.sort()
	if list.has(DEFAULT_THEME):
		list.erase(DEFAULT_THEME)
		list.push_front(DEFAULT_THEME)
	return list


func set_theme(id: String) -> void:
	if not themes.has(id):
		push_error("Tema no encontrado: %s" % id)
		return
	if not current.is_empty():
		theme_will_change.emit(current)  # p. ej. para guardar la partida del tema que se deja
	current = localized(themes[id])
	theme_changed.emit(current)


## Copia del tema con sus textos en el idioma actual (las claves que lee tools/i18n.py).
static func localized(theme: Dictionary) -> Dictionary:
	var t: Dictionary = theme.duplicate(true)
	for path in [["name"], ["currency", "name"], ["click", "label"],
			["prestige", "currency"], ["prestige", "action"], ["prestige", "description"]]:
		var d: Dictionary = t
		for i in path.size() - 1:
			d = d.get(path[i], {})
		var key: String = path[-1]
		if d.has(key):
			d[key] = I18n.t(str(d[key]))
	for g in t.get("generators", []):
		g["name"] = I18n.t(str(g.get("name", "")))
		g["upgrade_names"] = g.get("upgrade_names", []).map(func(n): return I18n.t(str(n)))
	for u in t.get("upgrades", []):
		for key in ["name", "description"]:
			if u.has(key):
				u[key] = I18n.t(str(u[key]))
	return t


## Color del tema activo por nombre ("background", "panel", "accent", "text").
func color(key: String) -> Color:
	return Color.html(current.get("colors", {}).get(key, "#ff00ff"))
