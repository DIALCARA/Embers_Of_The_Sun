class_name SettingsPopup
extends Modal
## Ventana de Opciones.

## La política de privacidad, publicada en Firebase Hosting (firebase/public/privacidad.html).
const PRIVACY_URL := "https://dialcara-labs-tech.web.app/privacidad.html"


func _build() -> void:
	var text := Themes.color("text")
	add_label(40, text, tr("Opciones"))
	add_toggle(tr("Sonido"), Settings.sound_enabled, Settings.set_sound)
	add_toggle(tr("Música"), Settings.music_enabled, Settings.set_music)
	add_toggle(tr("Vibración"), Settings.vibration_enabled, func(on: bool):
		Settings.set_vibration(on)
		if on:
			Feedback.buy()  # que el jugador sienta cómo es
	)
	if Notify.available():
		add_toggle(tr("Notificaciones"), Notify.enabled, Notify.set_enabled)
		if Notify.enabled:
			if Notify.needs_autostart():  # Xiaomi y similares bloquean los avisos sin "inicio automático"
				add_label(17, text.darkened(0.35), tr("En este móvil, para recibir avisos con el juego cerrado hay que permitir el inicio automático."))
				add_button(tr("Permitir avisos en este móvil") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(Notify.open_autostart)
			var tb := add_button(tr("Probar aviso (20 s)"), Themes.color("panel").lightened(0.12), text)
			tb.pressed.connect(func():
				Notify.test(20)
				tb.text = tr("Sal del juego y espera 20 segundos")
				tb.disabled = true)
	var lang := add_button(tr("Idioma") + ":  " + I18n.language_name(I18n.current) + "  ›",
		Themes.color("panel").lightened(0.12), text)
	lang.pressed.connect(func(): switch_to.emit(LanguagePopup.new()))
	add_button(tr("Ver la historia") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(func():
		close()
		Settings.intro_requested.emit())
	if Cloud.enabled:
		add_button(tr("Cuenta y nube") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(func():
			switch_to.emit(AccountPopup.new()))
	if Shop.store != null and Shop.store.privacy_required():  # UE y similares: cambiar el consentimiento de anuncios
		add_button(tr("Privacidad de los anuncios") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(Shop.store.show_privacy)
	add_button(tr("Política de privacidad") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(func():
		OS.shell_open(PRIVACY_URL))
	# Borrar la partida (antes en la barra de desarrollo): siempre con confirmación
	add_button(tr("Reiniciar"), Themes.color("panel").lightened(0.12), Color("ff8a7a")).pressed.connect(func():
		switch_to.emit(ConfirmPopup.create(
			tr("¿Borrar la partida de %s?") % Themes.current.get("name", ""), tr("Borrar"), Saves.wipe)))
	add_button(tr("Cerrar"), Themes.color("accent"), Themes.color("background")).pressed.connect(close)
	add_label(18, text.darkened(0.45), "v%s" % ProjectSettings.get_setting("application/config/version", "0.0.0"))
