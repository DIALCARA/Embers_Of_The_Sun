extends Node
## Pruebas de las mejoras:
##   godot --headless --path . res://tests/upgrade_test.tscn -- --save-dir=user://test_saves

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

	print("Construcción desde el tema")
	_check(Game.upgrades.size() == 12 * 4 + 9, "excavadora: 12 generadores x 4 escalones + 9 propias = 57 (hay %d)" % Game.upgrades.size())
	var pico_t1 := _find("pico_t1")
	_check(pico_t1 != null and pico_t1.name == "Picos templados", "nombre propio del tema: Picos templados")
	_check(pico_t1.cost == 15.0 * 25.0 and pico_t1.unlock_owned == 10, "cuesta 25x el pico (375) y aparece con 10 picos")
	_check(pico_t1.description == "Pico oxidado produce x2", "descripción automática: '%s'" % pico_t1.description)
	_check(Game.available_upgrades().is_empty(), "al empezar no hay mejoras disponibles")

	print("Mejoras de toque")
	Game.earn(20.0)
	var available := Game.available_upgrades()
	_check(available.size() == 1 and available[0].id == "guantes", "con 20 ganados aparecen los Guantes")
	_check(not Game.buy_upgrade(_find("guantes")), "no se compra sin dinero (cuesta 50)")
	Game.earn(30.0)
	_check(Game.buy_upgrade(_find("guantes")), "se compran los Guantes")
	_check(Game.currency == 0.0, "se cobró el precio")
	_check(not Game.buy_upgrade(_find("guantes")), "no se puede comprar dos veces")
	_check(Game.click_power() == 2.0, "toque = 1 + 1 = 2")
	_check(Game.click() == 2.0 and Game.currency == 2.0, "tocar da 2")
	_check(not Game.buy_upgrade(_find("suerte")), "no se compra una mejora bloqueada aunque sobre dinero")
	Game.earn(498.0)
	Game.buy_upgrade(_find("martillo"))
	_check(Game.click_power() == 4.0, "Martillo: (1 + 1) x 2 = 4")

	print("Mejoras de generador")
	Game.earn(10000.0)
	var pico: Generator = Game.generators[0]
	Game.buy(pico, 9)
	_check(not _ids(Game.available_upgrades()).has("pico_t1"), "con 9 picos no aparece Picos templados")
	Game.buy(pico, 1)
	_check(_ids(Game.available_upgrades()).has("pico_t1"), "con 10 picos aparece Picos templados")
	_check(is_equal_approx(Game.production_per_second(), 1.0), "antes: 10 picos = 1/s")
	Game.buy_upgrade(pico_t1)
	_check(is_equal_approx(Game.production_per_second(), 2.0), "Picos templados: 10 picos x 0.1 x 2 = 2/s")
	_check(is_equal_approx(Game.generator_production(pico), 2.0), "la fila del pico muestra 2/s")

	print("Mejoras globales y toque proporcional")
	var vetas := _find("vetas")
	Game.earn(vetas.unlock_lifetime + vetas.cost)
	Game.buy_upgrade(vetas)
	_check(is_equal_approx(Game.production_per_second(), 3.0), "Vetas ricas: 2/s x 1.5 = 3/s")
	Game.buy_upgrade(_find("certero"))
	_check(is_equal_approx(Game.click_power(), 4.0 + 3.0 * 0.01), "Golpe certero: toque = 4 + 1% de 3/s")
	var sorted := Game.available_upgrades()
	var in_order := true
	for i in range(1, sorted.size()):
		in_order = in_order and sorted[i - 1].cost <= sorted[i].cost
	_check(in_order, "las disponibles salen ordenadas por precio")

	print("Offline con mejoras")
	var pps := Game.production_per_second()
	Game.apply_offline(3600.0)
	_check(is_equal_approx(Game.pending_offline, pps * 3600.0 * 0.5), "lo offline usa la producción con mejoras")
	Game.collect_offline()

	print("Guardar y cargar")
	var click_before := Game.click_power()
	Saves.save_game()
	Game.reset()
	_check(Game.click_power() == 1.0 and Game.production_per_second() == 0.0, "reiniciar quita todas las mejoras")
	Saves.load_game("excavadora")
	_check(_find("guantes").purchased and _find("vetas").purchased and pico_t1.purchased, "las mejoras compradas se restauran")
	_check(is_equal_approx(Game.click_power(), click_before), "el toque vuelve a valer lo mismo")
	_check(is_equal_approx(Game.production_per_second(), pps), "la producción vuelve a ser la misma")

	print("Tema sin mejoras propias (espacio)")
	Themes.set_theme("espacio")
	_check(Game.upgrades.size() == 10 * 4 + 6, "usa los escalones y mejoras por defecto (10 x 4 + 6)")
	_check(_find("sonda_t2").name == "Sonda minera II", "nombre por defecto: '%s'" % _find("sonda_t2").name)
	Themes.set_theme("excavadora")

	print("Pestaña de mejoras en la tienda")
	Saves.wipe()
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var tab: Button = main.get_node("%UpgradesTab")
	var list: VBoxContainer = main.get_node("%UpgradeList")
	_check(tab.text == "Mejoras", "sin mejoras: la pestaña dice 'Mejoras'")
	Game.earn(20.0)
	await get_tree().process_frame
	_check(tab.text == "Mejoras (1)", "con una disponible: 'Mejoras (1)' ('%s')" % tab.text)
	tab.button_pressed = true
	tab.pressed.emit()
	await get_tree().process_frame
	var rows := list.get_children().filter(func(r): return not r.is_queued_for_deletion())
	_check(list.visible and rows.size() == 1, "la pestaña muestra 1 fila")
	var buy: Button = rows[0]._button
	_check(buy.disabled, "con 20 de oro el botón está apagado (cuesta 50)")
	Game.earn(30.0)
	_check(not buy.disabled, "con 50 se enciende")
	buy.button_down.emit()
	buy.pressed.emit()
	await get_tree().process_frame
	_check(_find("guantes").purchased, "tocar el botón compra la mejora")
	rows = list.get_children().filter(func(r): return not r.is_queued_for_deletion())
	_check(rows.is_empty() and tab.text == "Mejoras", "la mejora comprada desaparece de la lista")
	_check(main.get_node("%NoUpgradesLabel").visible, "se muestra el aviso de 'sigue comprando generadores'")
	_check(not main.get_node("%BuyModeButton").visible, "el botón x1/x10 se oculta en la pestaña de mejoras")

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _find(id: String) -> Upgrade:
	for u in Game.upgrades:
		if u.id == id:
			return u
	return null


func _ids(list: Array) -> Array:
	return list.map(func(u): return u.id)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
