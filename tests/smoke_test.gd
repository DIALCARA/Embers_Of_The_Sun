extends Node
## Prueba de humo con el juego real (autoloads incluidos):
##   godot --headless --path . res://tests/smoke_test.tscn -- --save-dir=user://test_saves

var _failures := 0
var _main: Control


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Saves.wipe()
	Workshop.load_state()  # el taller ya cambia la producción: que no quede nada de otra prueba
	Game.auto_check_achievements = false  # aquí se comprueban cifras exactas de producción

	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_main = main
	await get_tree().process_frame

	var click: Control = main.get_node("%ClickArea")
	var amount: Label = main.get_node("%CurrencyAmount")
	var rate: Label = main.get_node("%RateLabel")
	var mode_btn: Button = main.get_node("%BuyModeButton")
	var rows: Array = main.get_node("%GeneratorList").get_children()

	print("Clic y moneda")
	_check(Themes.ids().size() == 5, "hay 5 temas")
	_check(Themes.current.id == "excavadora", "tema por defecto = excavadora")
	var center := click.get_global_rect().get_center()
	for i in 5:
		_touch(center, i)
	_check(Game.currency == 5.0, "5 toques en la mina = 5 de moneda (hay %s)" % Game.currency)
	_check(amount.text == "5", "la etiqueta muestra 5 (muestra '%s')" % amount.text)
	var fx := main.get_node("%FloatingLayer").get_children()
	_check(fx.filter(func(n): return n is Label).size() == 5, "5 textos flotantes")
	_check(fx.filter(func(n): return n is CPUParticles2D).size() == 5, "5 explosiones de partículas")
	_touch(Vector2(5, 5), 0)  # marcador
	_touch(main.get_node("%ShopPanel").get_global_rect().get_center(), 0)  # tienda
	_check(Game.currency == 5.0, "tocar el marcador o la tienda no cuenta")
	var mine: MineView = main.get_node("%Mine")
	_check(mine.layout != null and mine.layout.depth == 1, "la mina se dibuja con 1 túnel abierto")
	_check(mine.layout.surface_y < click.get_global_rect().position.y + 60.0, "el suelo queda justo bajo el marcador")
	_touch(center + Vector2(-60, 0), 0, true)
	_touch(center + Vector2(60, 0), 1, true)
	_check(Game.currency == 7.0, "dos dedos a la vez = 2 toques (hay %s)" % Game.currency)
	Game.spend(2.0)
	var settings: Modal = main._open_modal(SettingsPopup)
	_touch(center, 0)
	_check(Game.currency == 5.0, "con una ventana abierta, tocar detrás no cuenta")
	settings.close()
	_touch(center, 0)
	_check(Game.currency == 6.0, "al cerrarla, vuelve a contar")
	Game.spend(1.0)
	_check(not Game.spend(10.0), "no se puede gastar más de lo que hay")

	print("Tienda de generadores")
	_check(rows.size() == Game.generators.size() and rows.size() >= 10, "una fila por generador (%d)" % rows.size())
	_check(rows[0].visible and not rows[1].visible, "solo se ve el primero al empezar")
	var pico: Generator = rows[0].generator
	var buy_btn: Button = rows[0].get_node("%BuyButton")
	_check(buy_btn.disabled, "con 5 de oro no se puede comprar el pico (cuesta 15)")
	for i in 10:
		_touch(center, 0)
	_check(not buy_btn.disabled, "con 15 de oro el botón se activa")
	_tap(buy_btn)
	_check(pico.owned == 1 and Game.currency == 0.0, "compra x1: 1 pico, 0 de oro")
	_check(buy_btn.text == "x1\n18", "siguiente precio 17.25 se muestra como 18 ('%s')" % buy_btn.text.replace("\n", " "))
	_check(rate.text == "+0.1/s", "producción mostrada +0.1/s ('%s')" % rate.text)
	_check(rows[1].visible, "tener un pico revela el minero")

	mode_btn.pressed.emit()  # x1 -> x10
	_check(buy_btn.text.begins_with("x10"), "modo x10 cambia el botón ('%s')" % buy_btn.text.replace("\n", " "))

	Game.earn(1000.0)
	mode_btn.pressed.emit()  # x10 -> x100
	mode_btn.pressed.emit()  # x100 -> MAX
	_check(mode_btn.text == "MAX", "el botón de modo rota hasta MAX")
	var expected := pico.max_affordable(Game.currency)
	_check(buy_btn.text.begins_with("x%d" % expected), "modo MAX ofrece x%d" % expected)
	_tap(buy_btn)
	_check(pico.owned == 1 + expected, "MAX compró %d picos (tiene %d)" % [expected, pico.owned])
	_check(Game.currency < pico.next_cost(), "tras MAX no alcanza para otro")
	_check(Game.lifetime_earned >= 1000.0 and rows[3].visible == false, "la excavadora (12K) sigue oculta")

	print("Producción automática")
	var pps := Game.production_per_second()
	_check(is_equal_approx(pps, pico.owned * 0.1), "producción = %d picos x 0.1 = %s/s" % [pico.owned, pps])
	var before := Game.currency
	var lifetime_before := Game.lifetime_earned
	Game.tick(10.0)
	_check(is_equal_approx(Game.currency - before, pps * 10.0), "10 s de producción = +%s" % (pps * 10.0))
	_check(is_equal_approx(Game.lifetime_earned - lifetime_before, pps * 10.0), "también cuenta en lo ganado de por vida")

	before = Game.currency
	for i in 60:
		Game.tick(1.0 / 60.0)
	_check(absf(Game.currency - before - pps) < 1e-9, "60 fotogramas de 1/60 s = 1 s exacto (sin perder decimales)")

	before = Game.currency
	Game.tick(0.0)
	Game.tick(-5.0)
	_check(Game.currency == before, "tiempo 0 o negativo no produce nada")

	# Con el reloj del juego: un temporizador de 0.5 s debe producir ~0.5 s
	# (margen de un par de fotogramas porque timer y producción no arrancan en el mismo instante)
	before = Game.currency
	await get_tree().create_timer(0.5).timeout
	var gained := Game.currency - before
	_check(absf(gained - pps * 0.5) < pps * 0.05,
		"0.5 s de juego real -> +%.3f (esperado ~%.3f)" % [gained, pps * 0.5])
	_check(amount.text == NumberFormat.format(Game.currency), "la etiqueta sigue a la moneda ('%s')" % amount.text)

	print("Taller (la caseta)")
	Workshop.load_state()  # carpeta de pruebas vacía: sin objetos ni nada visto
	var house: Rect2 = main.mine.house_global_rect()
	_check(house.size.x > 0.0 and house.get_center().y < main.get_node("%ClickArea").get_global_rect().get_center().y,
		"la caseta está en la superficie (%s)" % house)
	var c0 := Game.currency
	_touch(house.get_center(), 0)
	_check(main._modal == null and Game.currency == c0 and not Workshop.is_open(),
		"cerrado: tocar la caseta no abre nada ni cava")
	Workshop.add_item("caja_piezas")
	main._refresh()
	_check(Workshop.is_open() and main._house_badge.visible, "con el primer objeto se abre y la caseta muestra '!'")
	_touch(house.get_center(), 0)
	_check(main._modal is WorkshopPopup, "tocar la caseta abre el taller")
	await get_tree().process_frame
	_check(Workshop.seen_intro and not Workshop.has_news() and Workshop.pages_unlocked() == 1,
		"visto: sin aviso; 1 página del diario")
	var ws: WorkshopPopup = main._modal
	_check(ws.room.zones == 3 and ws.spot == "pizarra" and ws.room.zone == 0, "se entra en la forja, con la pizarra de Ferra abierta")
	_check(ws.content.get_child_count() > 2 and ws.spot_news("diario"), "la pizarra tiene contenido; '!' en el diario (página nueva)")
	ws.open_spot("diario")
	_check(ws.room.zone == 2 and ws.spot == "diario", "el diario está en el rincón de Elva")
	ws.open_spot("vitrina")
	_check(_press(ws, tr("Recursos y objetos")), "la vitrina lleva al inventario")
	await get_tree().process_frame
	_check(main._modal == ws and ws._child is InventoryPopup, "el inventario se abre encima del taller")
	ws.close_spot()
	_check(ws.spot == "" and _find(ws, tr("Vitrina")) != null, "sin objeto abierto, el panel lista los de la zona")
	main._close_modal()

	print("Las casetas de la superficie")
	_check(main.get_node("%Title").visible == false and not main.prestige_button.visible and not main.boost_button.visible
		and not main.achievements_tab.visible, "arriba solo el oro: sin título, sin reliquias, multiplicador ni pestaña de logros")
	var barracks: Rect2 = main.mine.building_global_rect(0)
	var junta: Rect2 = main.mine.building_global_rect(2)
	_check(barracks.end.x <= house.position.x and junta.position.x >= house.end.x, "barracón, taller y Junta, de izquierda a derecha")
	_touch(barracks.get_center(), 0)
	_check(main._modal is BarracksPopup, "tocar el barracón entra en él")
	var bar: BarracksPopup = main._modal
	await get_tree().process_frame
	_check(bar.room.zones == 3 and bar.room.zone == 1 and bar.spot == "", "el barracón empieza en la mesa de la cuadrilla")
	Combat.geodes = 5
	bar.open_spot("bram")
	_check(_press(bar, tr("Mejorar")) and Workshop.level("bram") == 1 and Combat.geodes == 0, "en la mesa se mejora a Bram")
	bar.open_spot("campana")
	_check(bar.room.zone == 2 and bar.spot == "campana", "la campana del turno extra está en la salida")
	bar.room.go_zone(0)
	await get_tree().process_frame
	_check(bar.spot == "", "al deslizar a otra zona se cierra el panel del objeto")
	var pt: Vector2 = bar.room.spot_point("literas")
	bar.room._tap(pt)
	_check(bar.spot == "literas", "tocar las literas en la sala abre su panel")
	main._close_modal()
	Workshop.crew = {}
	Game.refresh_bonuses()
	_touch(junta.get_center(), 0)
	_check(main._modal is JuntaPopup and main._modal.spot == "mesa", "tocar la Junta entra en el despacho")
	var jp: JuntaPopup = main._modal
	await get_tree().process_frame
	jp.open_spot("logros")
	_check(jp.room.zone == 1 and _press(jp, tr("Ver los logros")), "en la sala de la Orden, el cuadro de honor")
	await get_tree().process_frame
	_check(main._modal == jp and jp._child is AchievementsPopup, "los logros se abren encima de la Junta")
	jp._child.close()
	await get_tree().process_frame
	_check(main._modal == jp and not is_instance_valid(jp._child), "al cerrarlos se vuelve a la Junta")
	main._close_modal()
	_check(DayNight.period(13.0) == "dia" and DayNight.period(23.0) == "noche" and DayNight.period(18.7) == "tarde"
		and DayNight.period(3.0) == "noche", "el cielo sigue la hora: día, atardecer y noche")
	var noon: Array = DayNight.sky({"id": "tierra"}, 12.0)
	var midnight: Array = DayNight.sky({"id": "tierra"}, 0.0)
	_check(noon[0].get_luminance() > midnight[0].get_luminance() + 0.2, "de noche el cielo es oscuro")
	main._refresh()
	_check(not main._house_badge.visible, "el '!' desaparece")
	Game.relics = 2
	_check(Workshop.pages_unlocked() == 3 and Workshop.has_news(), "cada reliquia trae una página nueva")
	Game.relics = 9
	_check(Workshop.pages_unlocked() == Workshop.PAGES.size(), "no pasa del total de páginas")
	Game.relics = 0

	print("Taller: cuadrilla y Hundidos")
	Combat.geodes = 3
	_check(not Workshop.can_upgrade("bram"), "sin geodas suficientes no se mejora (cuesta 5)")
	Combat.geodes = 100
	var pico_pps := Game.generator_production(pico)
	_check(Workshop.upgrade("bram") and Workshop.level("bram") == 1 and Combat.geodes == 95,
		"Bram nivel 1: cuesta 5 geodas")
	_check(is_equal_approx(Game.generator_production(pico), pico_pps * 2.0), "los picos producen el doble")
	_check(Workshop.upgrade("bram") and Workshop.count("caja_piezas") == 0 and Combat.geodes == 83,
		"nivel 2: 12 geodas y la caja de piezas")
	_check(not Workshop.upgrade("bram"), "nivel 3 pide un engranaje que no hay")
	var power0 := Combat.power()
	var shields0 := Combat.shields()
	Workshop.crew["ferra"] = 3
	_check(Combat.power() == int(power0 * 1.6) and Combat.shields() == shields0 + 1,
		"Ferra nivel 3: +60%% potencia y un escudo (%d -> %d)" % [power0, Combat.power()])
	_check(not Workshop.keys_unlocked() and Workshop.rescue() == -1, "las llaves esperan a la página 6 del diario")
	Game.relics = 5
	Game.refresh_bonuses()
	var gm := Game.global_multiplier
	_check(Workshop.keys_unlocked() and Workshop.rescue() == 0 and Combat.geodes == 78,
		"página 6: la primera llave cuesta 5 geodas y libera a Tomás")
	_check(is_equal_approx(Game.global_multiplier, gm * 1.02), "cada liberado: +2%% de producción")
	_check(Workshop.sunken_name(0) == "Tomás" and Workshop.key_cost() == 6, "la siguiente llave cuesta más")
	_check("10" in Workshop.current_goal() and not Workshop.geode_tips().is_empty(), "Ferra dice el objetivo (Gea) y dónde sacar geodas")
	var geo_now := Combat.geodes
	Combat.geodes = 2
	_check(Workshop.geodes_for_key() == Workshop.key_price() - 2, "cuántas geodas faltan para la llave")
	Combat.geodes = geo_now
	var popup: Modal = main._open_modal(WorkshopPopup)
	await get_tree().process_frame
	_check(popup is WorkshopPopup, "el taller se abre con la cuadrilla y los Hundidos")
	main._close_modal()
	Workshop.load_state()
	_check(Workshop.level("bram") == 2 and Workshop.rescued == 1, "la cuadrilla y los liberados se guardan")
	Game.relics = 0
	Combat.geodes = 0
	Workshop.crew = {}
	Workshop.rescued = 0
	Workshop.items = {}
	Workshop.mark_seen()
	Game.refresh_bonuses()

	print("Intro de la historia")
	_check(not is_instance_valid(main._cinematic), "en las pruebas no sale sola al empezar")
	main.play_intro()
	var intro: IntroCinematic = main._cinematic
	await get_tree().process_frame
	_check(intro != null and intro.index == 0, "Opciones → Ver la historia la abre en la primera escena")
	var c1 := Game.currency
	_touch(center, 0)
	_check(Game.currency == c1, "con la intro delante, tocar no cava")
	await get_tree().create_timer(1.3).timeout  # termina el fundido de entrada
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	intro._gui_input(click_ev)
	_check(intro.index == 0 and intro._caption.visible_characters == -1, "un toque completa el texto")
	intro._gui_input(click_ev)
	await get_tree().create_timer(0.6).timeout
	_check(intro.index == 1, "otro toque pasa a la escena siguiente")
	for i in IntroCinematic.LINES.size():
		intro.show_at(i, 4.0)
		await get_tree().process_frame
	_check(intro.is_last() and intro._start.visible and not intro._skip.visible, "la última escena muestra Empezar")
	intro._start.pressed.emit()
	await get_tree().create_timer(0.7).timeout
	_check(not is_instance_valid(main._cinematic) and Settings.intro_seen, "Empezar la cierra y queda como vista")
	c1 = Game.currency
	_touch(center, 0)
	_check(is_equal_approx(Game.currency, c1 + 1.0), "al cerrarla se vuelve a cavar")
	Game.spend(1.0)

	print("Cinemática de volver a la superficie")
	_check(main.play_cinematic(PrestigeCinematic.create(2)), "se abre la cinemática del prestige")
	var pc: Cinematic = main._cinematic
	_check(not main.play_cinematic(IntroCinematic.new()), "no se abre otra encima")
	await get_tree().process_frame
	pc.show_at(PrestigeCinematic.LINES.size() - 1, 4.0)
	await get_tree().process_frame
	_check(pc.is_last() and pc._title.text.begins_with("+2") and pc._start.visible, "al final: +2 reliquias y el botón")
	pc._skip.pressed.emit()
	await get_tree().create_timer(0.7).timeout
	_check(not is_instance_valid(main._cinematic), "Saltar la cierra")

	print("Temas")
	for id in Themes.ids():
		Themes.set_theme(id)
		await get_tree().process_frame
		var title: String = main.get_node("%Title").text
		var new_rows := main.get_node("%GeneratorList").get_children().filter(
			func(r): return not r.is_queued_for_deletion())
		var fresh: bool = id == "excavadora" or Game.currency == 0.0  # excavadora conserva su partida guardada
		_check(title == Themes.themes[id].name and fresh and new_rows.size() == Game.generators.size(),
			"tema %s: aplicado, partida propia, %d generadores" % [id, new_rows.size()])

	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Toque en un botón protegido con SafeTap (apoyar y soltar sin mover el dedo).
func _tap(b: BaseButton) -> void:
	b.button_down.emit()
	b.pressed.emit()


## Simula un toque real (llega por el mismo camino que en el móvil).
## (Se entrega directamente a _input de la pantalla, ya en coordenadas del juego:
##  por la ventana, Godot reescalaría la posición al tamaño de la ventana de escritorio.)
func _touch(pos: Vector2, finger: int, keep_pressed: bool = false) -> void:
	var down := InputEventScreenTouch.new()
	down.index = finger
	down.position = pos
	down.pressed = true
	_main._input(down)
	if not keep_pressed:
		var up := down.duplicate()
		up.pressed = false
		_main._input(up)


## Botón cuyo texto empieza por 'text' dentro de una ventana (o null).
func _find(m: Node, text: String) -> Button:
	for b in m.find_children("*", "Button", true, false):
		if b.text.begins_with(text) or b.text.ends_with(text) or text in b.text:
			return b
	return null


## Pulsa ese botón como un toque (SafeTap mira que el dedo no se moviera). false si no está o está apagado.
func _press(m: Node, text: String) -> bool:
	var b := _find(m, text)
	if b == null or b.disabled:
		return false
	b.button_down.emit()
	b.pressed.emit()
	return true


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
