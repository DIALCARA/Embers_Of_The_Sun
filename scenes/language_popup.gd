class_name LanguagePopup
extends Modal
## Elegir idioma (desde Opciones). Cada idioma aparece escrito en su propio idioma.
## Al elegir, se vuelve a construir la partida con los textos nuevos y se recarga la pantalla.


func _init() -> void:
	scrollable = true


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var panel := Themes.color("panel").lightened(0.12)
	add_label(40, text, tr("Idioma"))
	var auto := tr("Automático (%s)") % I18n.language_name(I18n.resolve(OS.get_locale()))
	_option(auto, "", accent, panel, text)
	for pair in I18n.LANGUAGES:
		_option(pair[1], pair[0], accent, panel, text)
	SafeTap.connect_tap(add_button(tr("Cerrar"), panel, text), close)


func _option(label: String, code: String, accent: Color, panel: Color, text: Color) -> void:
	var chosen := I18n.choice == code
	var b := add_button(("✓  " if chosen else "") + label, accent if chosen else panel,
		Themes.color("background") if chosen else text)
	b.custom_minimum_size.y = 72
	SafeTap.connect_tap(b, _pick.bind(code))  # deslizar la lista sobre un idioma no lo elige


func _pick(code: String) -> void:
	if code == I18n.choice:
		close()
		return
	I18n.set_language(code)  # guarda la partida y la reconstruye con el nuevo idioma
	close()
	if get_tree().current_scene and get_tree().current_scene.scene_file_path == "res://scenes/main.tscn":
		get_tree().reload_current_scene.call_deferred()
