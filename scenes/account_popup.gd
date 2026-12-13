class_name AccountPopup
extends Modal
## Opciones -> Cuenta y nube: estado de la copia, vincular con Google, novedades por correo
## y "Borrar mis datos" (obligatorio en Google Play para apps que crean cuentas).

var _error := ""
var _confirm_delete := false


func _ready() -> void:
	Cloud.status_changed.connect(_on_status)
	Cloud.google_result.connect(_on_google_result)
	super._ready()


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.35)
	var panel := Themes.color("panel").lightened(0.12)
	add_label(40, text, tr("Cuenta y nube"))
	add_label(24, text.darkened(0.15), Cloud.status_text())

	if not Cloud.paused:
		if Cloud.provider == "google":
			add_label(22, dim, tr("Cuenta de Google: %s") % Cloud.account_email)
		elif Cloud.can_link_google():
			var link := add_button(tr("Vincular con Google"), Themes.color("accent"), Themes.color("background"))
			link.disabled = Cloud.busy
			link.pressed.connect(func():
				_error = ""
				Cloud.link_google())
			add_label(20, dim, tr("Recupera tu partida en otro móvil y recibe un regalo de bienvenida en los próximos juegos de Dialcara."))
		add_button(tr("Novedades de Dialcara") + "  ›", panel, text).pressed.connect(func():
			switch_to.emit(EmailPopup.new()))

	if not _error.is_empty():
		add_label(22, Color("#e74c3c"), _error)

	if Cloud.paused:
		add_button(tr("Activar copia en la nube"), Themes.color("accent"), Themes.color("background")).pressed.connect(func():
			Cloud.resume()
			rebuild())
	else:
		var label := tr("Pulsa otra vez para borrar") if _confirm_delete else tr("Borrar mis datos de la nube")
		var del := add_button(label, Color("#c0392b") if _confirm_delete else panel, Color.WHITE if _confirm_delete else text)
		del.disabled = Cloud.busy
		del.pressed.connect(_on_delete)
		if _confirm_delete:
			add_label(20, dim, tr("Se borrarán tu copia en la nube, tu correo y tu cuenta. La partida de este móvil se conserva."))

	add_button(tr("Volver"), panel, text).pressed.connect(func(): switch_to.emit(SettingsPopup.new()))


func _on_delete() -> void:
	if not _confirm_delete:
		_confirm_delete = true
		rebuild()
		return
	_confirm_delete = false
	if not await Cloud.delete_everything():
		_error = tr("No se pudo borrar. Revisa tu conexión e inténtalo de nuevo.")
	if is_inside_tree():
		rebuild()


func _on_status() -> void:
	if is_inside_tree():
		rebuild()


func _on_google_result(status: String, info: Dictionary) -> void:
	match status:
		"conflict":
			switch_to.emit(CloudConflictPopup.create(info))
			return
		"error":
			_error = tr("No se pudo vincular. Revisa tu conexión e inténtalo de nuevo.")
	if is_inside_tree():
		rebuild()
