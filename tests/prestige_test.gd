extends Node
## Pruebas del prestige:
##   godot --headless --path . res://tests/prestige_test.tscn -- --save-dir=user://test_saves

var _failures := 0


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

	print("Fórmula")
	for c in [[0.0, 0], [999_999.0, 0], [1e6, 1], [15_999_999.0, 1], [16e6, 2], [81e6, 3], [1e10, 10], [1e14, 100]]:
		_check(Game.relics_for(c[0]) == c[1], "%s ganado -> %d reliquias (da %d)" % [
			NumberFormat.format(c[0]), c[1], Game.relics_for(c[0])])
	_check(Game.next_relic_at() == 1e6, "la primera reliquia se consigue al ganar 1M (raíz cuarta: luego cuestan cada vez más)")
	_check(Game.prestige() == 0, "sin reliquias pendientes no se puede hacer prestige")

	print("Hacer prestige")
	Game.earn(1e10)
	var pico: Generator = Game.generators[0]
	Game.buy(pico, 30)
	Game.buy_upgrade(_find("guantes"))
	_check(Game.pending_relics() == 10, "con 10B ganados hay 10 reliquias pendientes")
	var all_time := Game.all_time_earned
	_check(Game.prestige() == 10, "prestige da 10 reliquias")
	_check(Game.relics == 10 and Game.prestige_count == 1, "se tienen 10 reliquias y 1 prestige")
	_check(Game.currency == 0.0 and Game.lifetime_earned == 0.0, "se reinicia el oro y lo ganado en la partida")
	_check(pico.owned == 0, "se reinician los generadores")
	_check(not _find("guantes").purchased and Game.click_power() == 1.0, "se reinician las mejoras")
	_check(Game.all_time_earned == all_time, "se conserva lo ganado en todas las partidas")
	_check(Game.pending_relics() == 0, "justo después no hay más reliquias pendientes")
	_check(is_equal_approx(Game.relic_multiplier(), 2.0), "10 reliquias x 10% = producción x2")

	print("El bonus se aplica")
	Game.earn(1000.0)
	Game.buy(pico, 10)
	_check(is_equal_approx(Game.production_per_second(), 10 * 0.1 * 2.0), "10 picos producen el doble: 2/s")
	Game.buy_upgrade(_find("vetas"))  # bloqueada: no se compra
	Game.apply_offline(3600.0)
	_check(is_equal_approx(Game.pending_offline, 2.0 * 3600.0 * 0.5), "lo offline también lleva el bonus")
	Game.collect_offline()

	print("Siguiente reliquia")
	var need := Game.next_relic_at()
	_check(is_equal_approx(need, 14641.0 * 1e6), "la 11ª reliquia pide 14.6B en total (11^4 x 1M)")
	Game.earn(need - Game.all_time_earned - 1.0)
	_check(Game.pending_relics() == 0, "un poco antes de 14.6B aún no hay reliquia")
	Game.earn(1.0)
	_check(Game.pending_relics() == 1, "al llegar a 14.6B hay 1 pendiente")

	print("Guardar y cargar")
	Saves.save_game()
	var relics := Game.relics
	all_time = Game.all_time_earned
	Game.reset()
	_check(Game.relics == 0 and Game.all_time_earned == 0.0, "reset borra también las reliquias (partida nueva)")
	Saves.load_game("excavadora")
	_check(Game.relics == relics and Game.prestige_count == 1, "las reliquias se restauran")
	_check(Game.all_time_earned == all_time, "lo ganado en total se restaura")
	_check(is_equal_approx(Game.relic_multiplier(), 2.0) and is_equal_approx(Game.production_per_second(), 2.0),
		"el bonus vuelve a aplicarse al cargar")

	print("Partida antigua (sin campos de prestige)")
	Game.load_save_data({"currency": 50.0, "lifetime_earned": 81e6, "generators": {}})
	_check(Game.relics == 0 and Game.all_time_earned == 81e6, "lo ganado cuenta para las reliquias")
	_check(Game.pending_relics() == 3, "y ya puede conseguir 3 reliquias")

	print("Hitos")
	Saves.wipe()
	var hits := []
	Game.milestone_reached.connect(func(g, n, m): hits.append([g.id, n, m]))
	Game.earn(1e9)
	Game.buy(pico, 24)
	_check(pico.multiplier == 1.0 and Game.next_milestone(pico).owned == 25, "con 24 picos: sin hito, el siguiente es 25")
	Game.buy(pico, 1)
	_check(pico.multiplier == 2.0 and hits == [["pico", 25, 2.0]], "con 25 picos: hito x2 y aviso")
	Game.buy(pico, 80)
	_check(pico.multiplier == 8.0 and hits.size() == 3, "comprar de golpe hasta 105 cruza 50 y 100: x8")
	_check(Game.next_milestone(pico).owned == 150, "el siguiente es 150")
	Game.prestige()
	_check(pico.multiplier == 1.0, "el prestige reinicia los hitos (se reinician los generadores)")

	print("Ventana de prestige")
	Saves.wipe()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	_check(not JuntaPopup.prestige_known(), "al empezar, la Junta aún no habla de volver a la superficie")
	Game.earn(100_000.0)
	await get_tree().process_frame
	_check(JuntaPopup.prestige_known() and not JuntaPopup.has_news(), "al acercarse a la primera reliquia (100K de 1M) ya lo explica")
	Game.earn(16e6 - 100_000.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(JuntaPopup.has_news() and main._junta_badge.visible, "con reliquias pendientes, '!' en la Junta")
	var popup: Modal = main._open_modal(PrestigePopup)
	await get_tree().process_frame
	var go := _find_button(popup, "Volver a la superficie")
	_check(go != null and not go.disabled, "la ventana tiene el botón 'Volver a la superficie' activo")
	go.pressed.emit()
	await get_tree().process_frame
	_check(Game.relics == 2 and Game.currency == 0.0, "pulsarlo hace el prestige")
	_check(main._modal == null, "y cierra la ventana")
	_check(FileAccess.get_file_as_string(Saves.path_for("excavadora")).contains("\"relics\":2"),
		"y guarda en el acto")
	popup = main._open_modal(PrestigePopup)
	await get_tree().process_frame
	go = _find_button(popup, "Volver a la superficie")
	_check(go.disabled, "sin reliquias pendientes, el botón está desactivado")
	popup.close()

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _find(id: String) -> Upgrade:
	for u in Game.upgrades:
		if u.id == id:
			return u
	return null


func _find_button(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if n.text == text:
			return n
	return null


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
