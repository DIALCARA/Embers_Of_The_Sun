extends Node
## Pruebas de logros:
##   godot --headless --path . res://tests/achievement_test.tscn -- --save-dir=user://test_saves

var _failures := 0
var _signals: Array = []


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	Game.set_process(false)
	Saves.time_override = 1_800_000_000.0
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Themes.set_theme("excavadora")
	Saves.wipe()
	Game.achievement_unlocked.connect(func(a): _signals.append(a.id))

	print("Construcción")
	_check(Game.achievements.size() == 7 + 3 + 12 * 3 + 3 + 2, "excavadora: 51 logros (hay %d)" % Game.achievements.size())
	_check(_find("earn_2").description == "Gana 100 oro en total", "descripción: '%s'" % _find("earn_2").description)
	_check(_find("prestige_5").description == "«Volver a la superficie» 5 veces", "usa la acción del tema: '%s'" % _find("prestige_5").description)
	_check(Game.achievements_unlocked_count() == 0 and Game.achievement_multiplier() == 1.0, "al empezar: ninguno, sin bonus")

	print("Desbloqueo")
	Game.earn(99.0)
	_check(Game.check_achievements().is_empty(), "con 99 de oro aún no")
	Game.earn(1.0)
	var got := Game.check_achievements()
	_check(got.size() == 1 and got[0].id == "earn_2" and _signals == ["earn_2"], "con 100: 'Primeros pasos' y su señal")
	_check(is_equal_approx(Game.achievement_multiplier(), 1.02), "+2% de producción")
	Game.buy(Game.generators[0], 1)
	Game.check_achievements()
	_check(_find("own_pico_1").unlocked, "comprar 1 pico: 'Pico oxidado I'")
	_check(is_equal_approx(Game.production_per_second(), 0.1 * 1.04), "la producción lleva el bonus de 2 logros")
	for i in 100:
		Game.click()
	Game.check_achievements()
	_check(_find("clicks_100").unlocked and Game.total_clicks == 100, "100 toques: 'Dedo inquieto'")
	_check(Game.check_achievements().is_empty(), "no se desbloquea dos veces")

	print("Se conservan con el prestige")
	Game.earn(1e7)
	Game.check_achievements()
	var count := Game.achievements_unlocked_count()
	Game.prestige()
	Game.check_achievements()
	_check(_find("prestige_1").unlocked, "hacer prestige desbloquea 'Primer regreso'")
	_check(Game.achievements_unlocked_count() == count + 1, "los logros anteriores siguen desbloqueados")
	_check(Game.total_clicks == 100, "los toques totales se conservan")
	_check(_find("own_pico_1").unlocked and Game.generators[0].owned == 0, "'Pico oxidado I' sigue aunque ya no tengas picos")

	print("Guardar y cargar")
	count = Game.achievements_unlocked_count()
	Saves.save_game()
	Game.reset()
	_check(Game.achievements_unlocked_count() == 0 and Game.total_clicks == 0, "reset (partida nueva) los borra")
	Saves.load_game("excavadora")
	_check(Game.achievements_unlocked_count() == count and Game.total_clicks == 100, "se restauran")
	_signals.clear()
	Game.load_save_data({"currency": 0.0, "lifetime_earned": 1e6, "generators": {"pico": 30}})
	var retro := Game.check_achievements()
	_check(retro.size() >= 5, "partida antigua: se desbloquean de golpe los ya cumplidos (%d)" % retro.size())

	print("Pestaña y avisos")
	Saves.wipe()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var tab: Button = main.get_node("%AchievementsTab")
	tab.button_pressed = true
	tab.pressed.emit()
	await get_tree().process_frame
	var list: VBoxContainer = main.get_node("%AchievementList")
	_check(list.visible and list.get_child_count() == 51 + 2, "la pestaña muestra resumen + hitos + 51 filas")
	_check(main.get_node("%AchievementSummary").text.begins_with("0 / 51"), "resumen: '%s'" % main.get_node("%AchievementSummary").text)
	Game.earn(100.0)
	Game.check_achievements()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_toasts(main) == 1, "1 logro -> 1 aviso")
	_check(main.get_node("%AchievementSummary").text.begins_with("1 / 51"), "el resumen se actualiza")
	main._toast_queue.clear()
	for t in _toast_nodes(main):
		t.free()
	Game.earn(1e8)
	Game.buy(Game.generators[0], 24)  # 25 daría además el aviso de hito
	Game.check_achievements()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_toasts(main) == 1 and _toast_nodes(main)[0].get_child(0).get_child(0).text.contains("logros desbloqueados"),
		"varios a la vez -> un único aviso agrupado")

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _find(id: String) -> Achievement:
	for a in Game.achievements:
		if a.id == id:
			return a
	return null


func _toast_nodes(main: Node) -> Array:
	return main.get_children().filter(func(n): return n is Toast)


func _toasts(main: Node) -> int:
	return _toast_nodes(main).size()


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
