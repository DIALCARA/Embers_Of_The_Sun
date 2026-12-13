extends Node
## Prueba la copia en la nube contra el proyecto REAL de Firebase (necesita internet).
## Crea una cuenta anónima de prueba y la borra al terminar:
##   godot --headless --path . res://tests/cloud_test.tscn -- --save-dir=user://test_saves --cloud

var _failures := 0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	Game.set_process(false)
	Game.auto_check_achievements = false
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Workshop.load_state()
	Missions.load_state()
	Cloud.load_state()
	Themes.set_theme("excavadora")
	Saves.wipe()

	print("Cuenta")
	_check(Cloud.enabled, "activa con --cloud")
	_check(await Cloud.ensure_auth() and Cloud.signed_in(), "cuenta anónima creada (%s)" % Cloud.last_error)
	var first_uid := Cloud.uid
	Cloud.load_state()  # como al reabrir el juego: solo queda el refresh token
	_check(await Cloud.ensure_auth() and Cloud.uid == first_uid, "al reabrir entra con la misma cuenta")

	print("Subir")
	Game.earn(12345.0)
	Workshop.add_item("caja_piezas")
	var none := await Cloud.fetch()
	_check(none.get("none", false), "cuenta nueva: no hay copia")
	_check(await Cloud.upload(), "sube la partida (%s)" % Cloud.last_error)
	_check(Cloud.last_upload > 0.0 and Cloud.status_text().contains("hace"), "estado: '%s'" % Cloud.status_text())
	var t := Cloud.last_upload
	_check(await Cloud.upload() and Cloud.last_upload == t, "sin cambios no vuelve a subir")
	_check(not Cloud.collect_files().has("cloud.json"), "cloud.json (los tokens) no se sube")

	print("Recuperar")
	var snap := await Cloud.fetch()
	_check(snap.get("files", {}).has("excavadora.json") and snap.files.has("workshop.json"), "la copia trae partida y taller")
	_check(is_equal_approx(snap.get("all_time", 0.0), Game.all_time_earned), "resumen: oro total")
	Saves.wipe()
	Workshop.items = {}
	_check(Game.currency == 0.0, "partida local borrada")
	_check(Cloud.restore(snap), "restaura")
	_check(Game.currency >= 12345.0 and Workshop.count("caja_piezas") == 1, "vuelven el oro y el taller")

	print("Reglas")
	_check(await Cloud.probe("players/otro_jugador/saves/excavadora") == 403, "no puede leer la partida de otro")
	_check(await Cloud.probe("contacts/otro_jugador") == 403, "ni el correo de otro")
	_check(await Cloud.probe("cualquier/cosa") == 403, "el resto está cerrado")

	print("Perfil entre juegos")
	var games := await Cloud.owned_games()
	_check(games.has("excavadora") and float(games.excavadora.get("all_time", 0.0)) > 0.0,
		"players/{uid}.games.excavadora guardado (%s)" % [games])

	print("Correo")
	_check(not Cloud.is_valid_email("hola") and not Cloud.is_valid_email("a@b") and Cloud.is_valid_email("ana@mail.com"),
		"valida el formato")
	_check(not await Cloud.save_contact("no-es-correo"), "rechaza un correo mal escrito")
	_check(await Cloud.save_contact("prueba@example.com") and Cloud.contact_email == "prueba@example.com",
		"guarda el correo (%s)" % Cloud.last_error)
	_check(await Cloud.probe("contacts/" + Cloud.uid) == 200, "está en contacts/{uid}")
	_check(await Cloud.remove_contact() and Cloud.contact_email.is_empty(), "darse de baja")
	_check(await Cloud.probe("contacts/" + Cloud.uid) == 404, "y desaparece")
	await Cloud.save_contact("prueba@example.com")

	print("Borrar mis datos")
	var old_uid := Cloud.uid
	_check(await Cloud.delete_everything(), "borra copia, perfil, correo y cuenta (%s)" % Cloud.last_error)
	_check(not Cloud.signed_in() and Cloud.contact_email.is_empty(), "sin cuenta ni correo")
	_check(Cloud.paused and not await Cloud.upload(), "la nube queda en pausa: no sube nada")
	_check(Cloud.status_text().contains("desactivada"), "estado: '%s'" % Cloud.status_text())
	_check(Game.currency >= 12345.0, "la partida del móvil se conserva")
	Cloud.resume()
	while Cloud.busy:
		await get_tree().process_frame
	_check(Cloud.signed_in() and Cloud.uid != old_uid and Cloud.last_upload > 0.0, "reactivar: cuenta nueva y vuelve a subir")
	_check(await Cloud.delete_everything(), "limpieza final")

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
