class_name EmailPopup
extends Modal
## Novedades de Dialcara: el jugador deja su correo (con permiso explícito) para enterarse
## de los próximos juegos. Se guarda en Firestore: contacts/{uid}.

var _consent := false
var _error := ""
var _saving := false
var _email: LineEdit
var _save: Button


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.35)
	var panel := Themes.color("panel").lightened(0.12)
	add_label(40, text, tr("Novedades de Dialcara"))

	if not Cloud.contact_email.is_empty():
		add_label(24, text.darkened(0.15), tr("Te avisaremos en %s cuando salga nuestro próximo juego.") % Cloud.contact_email)
		var off := add_button(tr("Dejar de recibir avisos"), panel, text)
		off.disabled = _saving
		off.pressed.connect(func():
			_saving = true
			rebuild()
			if not await Cloud.remove_contact():
				_error = tr("No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.")
			_saving = false
			if is_inside_tree():
				rebuild())
	else:
		add_label(24, text.darkened(0.15), tr("Déjanos tu correo y te avisaremos cuando salga nuestro próximo juego."))
		_email = LineEdit.new()
		_email.placeholder_text = tr("tu@correo.com")
		_email.text = Cloud.account_email
		_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
		_email.custom_minimum_size = Vector2(0, 80)
		_email.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_email.add_theme_font_size_override("font_size", 28)
		_email.add_theme_color_override("font_color", text)
		_email.add_theme_color_override("font_placeholder_color", dim)
		var box := Styles.box(Themes.color("background"), Themes.color("accent").darkened(0.3), 16, 2)
		_email.add_theme_stylebox_override("normal", box)
		_email.add_theme_stylebox_override("focus", Styles.box(Themes.color("background"), Themes.color("accent"), 16, 2))
		_email.text_changed.connect(func(_t): _refresh())
		content.add_child(_email)
		add_toggle(tr("Acepto recibir correos de Dialcara"), _consent, func(on: bool):
			_consent = on
			_refresh())
		add_label(18, dim, tr("Solo lo usaremos para avisarte de nuestros juegos. Puedes darte de baja cuando quieras."))
		_save = add_button(tr("Guardar"), Themes.color("accent"), Themes.color("background"))
		_save.pressed.connect(_on_save)
		_refresh()

	if not _error.is_empty():
		add_label(22, Color("#e74c3c"), _error)
	add_button(tr("Volver"), panel, text).pressed.connect(func(): switch_to.emit(AccountPopup.new()))


func _refresh() -> void:
	if _save:
		_save.disabled = _saving or not _consent or not Cloud.is_valid_email(_email.text.strip_edges())
		_save.text = tr("Guardando…") if _saving else tr("Guardar")


func _on_save() -> void:
	_saving = true
	_error = ""
	_refresh()
	if not await Cloud.save_contact(_email.text):
		_error = tr("No se pudo guardar. Revisa tu conexión e inténtalo de nuevo.")
	_saving = false
	if is_inside_tree():
		rebuild()
