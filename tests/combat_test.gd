extends Node
## Pruebas de las expediciones (nivel 1, Descenso):
##   godot --headless --path . res://tests/combat_test.tscn -- --save-dir=user://test_saves

const T0 := 1_800_000_000.0
const MIN := 60.0

var _failures := 0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	Game.set_process(false)
	Game.auto_check_achievements = false
	Shop.set_process(false)
	Saves.time_override = T0
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Themes.set_theme("excavadora")
	Saves.wipe()

	print("Estadísticas desde la mina")
	_check(Combat.power() == 10 and Combat.armor() == 0 and Combat.hearts() == 3, "al empezar: potencia 10, armadura 0, 3 corazones")
	Game.earn(1e6)
	Game.buy(Game.generators[0], 10)  # 10 picos -> +10
	Game.buy(Game.generators[1], 5)   # 5 mineros -> +10
	_check(Combat.power() == 30, "potencia = 10 + unidades x posición (hay %d)" % Combat.power())
	Game.relics = 1
	_check(Combat.hearts() == 4, "1 reliquia -> 4 corazones")
	Game.relics = 3
	_check(Combat.hearts() == 5, "3 reliquias -> 5 corazones")
	Game.relics = 0

	print("Desbloqueo por profundidad")
	Saves.wipe()
	_check(Game.mine_depth() == 1 and not Combat.is_unlocked(1), "mina con 1 capa: nivel 1 cerrado")
	Game.earn(12000.0)  # ya se puede pagar la Excavadora (capa de roca)
	_check(Game.mine_depth() == 2 and Combat.is_playable(1), "al abrir la capa de roca se puede jugar el nivel 1")
	_check(Combat.is_unlocked(2) == false and not Combat.is_playable(5), "los demás siguen cerrados")

	print("Intentos")
	_check(Combat.attempts == 5, "5 intentos")
	_check(Combat.consume_attempt() and Combat.attempts == 4, "jugar gasta uno")
	Saves.time_override = T0 + 10 * MIN
	_check(Combat.attempts == 4 and is_equal_approx(Combat.next_attempt_in(), 10 * MIN), "a los 10 min falta otro tanto")
	Saves.time_override = T0 + 21 * MIN
	Combat.refresh_attempts()
	_check(Combat.attempts == 5, "a los 20 min se recupera")
	for i in 5:
		Combat.consume_attempt()
	_check(not Combat.consume_attempt() and Combat.attempts == 0, "sin intentos no se entra")
	_check(Combat.reserve_size() == 0 and not Combat.can_use_reserve(), "gratis: sin reserva")
	Combat._video_reward()
	_check(Combat.attempts == 1, "cada vídeo: +1 intento")
	_check(Combat.can_video_refill(), "los vídeos no tienen límite")
	Shop.no_ads = true
	_check(Combat.reserve_left() == 5, "Sin anuncios: reserva de 5 cada 12 h")
	_check(Combat.use_reserve() == 4 and Combat.attempts == 5 and Combat.reserve_left() == 1, "usar la reserva rellena hasta 5 (gasta 4)")
	Combat.consume_attempt()
	Combat.consume_attempt()
	_check(Combat.use_reserve() == 1 and Combat.attempts == 4 and not Combat.can_use_reserve(), "solo quedaba 1 en la reserva")
	_check(Combat.can_video_refill(), "y con vídeos se puede seguir")
	Shop.no_ads_vip_until = Saves.now() + 3600.0
	_check(Combat.reserve_left() == 5, "Sin anuncios VIP: reserva de 10 (quedan 5)")
	Shop.vip_until = Saves.now() + 3600.0
	_check(Combat.reserve_left() == 10, "VIP: reserva de 15 (quedan 10)")
	Saves.time_override += 12.0 * 3600.0
	Shop.vip_until = Saves.now() + 3600.0
	_check(Combat.reserve_left() == 15, "a las 12 h la reserva se llena (lo que sobra no se acumula)")
	Shop.no_ads = false
	Shop.no_ads_vip_until = 0.0
	Shop.vip_until = 0.0

	print("La bajada: mapa de rutas")
	var run := DescentRun.new(10, 3, 0, 1234)
	_check(run.state == "map" and run.steps() == DescentRun.CONFIG[1].steps + 1 and run.layers[-1] == ["camara"],
		"el nivel 1 es un mapa de %d pasos y la cámara" % DescentRun.CONFIG[1].steps)
	_check(run.layers[0].size() == 2 and not run.layers[0].has("fragua"), "el primer paso ofrece 2 salas (sin fragua)")
	_check(not run.reachable(5) and run.choose(0) and run.state == "room" and run.player == Vector2i(3, 0), "elegir una sala entra en ella")
	_check(run.linked(1, 0, 0) and DescentRun.new(10, 3, 0, 1).linked(2, 0, 0), "las salas siguientes están unidas")

	print("La bajada: por turnos")
	run.set_cell(Vector2i(3, 1), DescentRun.DIRT)
	run.heat = 0.0
	_check(run.act(Vector2i(3, 6)) and run.player == Vector2i(3, 1) and run.turn == 1, "tocar abajo cava la tierra de un golpe y baja (1 turno)")
	_check(not run.act(run.player) and run.turn == 1, "tocar la propia casilla no gasta turno")
	run.set_cell(Vector2i(4, 1), DescentRun.ROCK)
	run.act(Vector2i(4, 1))
	_check(run.player == Vector2i(3, 1) and run.taps_left(Vector2i(4, 1)) == 2 and run.heat > 0.0, "la roca aguanta 3 golpes y calienta")
	var heat1 := run.heat
	run.wait()
	_check(run.heat < heat1 and run.turn == 3, "esperar enfría (y gasta un turno)")
	run.set_cell(Vector2i(3, 0), DescentRun.DIRT)
	_check(not run.can_act(Vector2i(3, 0)) and not run.act(Vector2i(3, 0)), "no se puede subir")
	run.roots = [{"pos": Vector2i(3, 0), "wait": 9}]
	_check(run.can_act(Vector2i(3, 0)), "salvo para cortar una raíz que viene por arriba")
	run.roots = []
	run.set_cell(Vector2i(3, 2), DescentRun.BASALT)
	_check(not run.can_act(Vector2i(3, 2)) and not run.act(Vector2i(3, 2)), "el basalto no se cava")
	var dead := 0
	for seed in 40:
		for lv in [1, 2, 3, 4]:
			var dr := DescentRun.new(10, 3, 0, seed + 1, lv)
			dr.choose(0)
			for y in DescentRun.ROWS - 1:
				for x in DescentRun.COLS:
					if dr.cell(Vector2i(x, y)) != DescentRun.BASALT and not dr.reaches_exit_down(Vector2i(x, y)):
						dead += 1
	_check(dead == 0, "no hay callejones sin salida: desde cualquier casilla se baja (%d)" % dead)
	var drilled := DescentRun.new(10, 3, 0, 1234)
	drilled.broca = 2
	drilled.choose(0)
	drilled.set_cell(Vector2i(3, 1), DescentRun.ROCK)
	_check(drilled.taps_left(Vector2i(3, 1)) == 2 and drilled.heat_mult() < 1.0, "con la broca a nivel 2: la roca en 2 golpes y menos calor")
	drilled.motor = 3
	_check(drilled.max_heat() == 130.0 and drilled.wait_cool() > run.wait_cool(), "el motor aguanta más calor y enfría más")

	print("La bajada: calor, golpes y geodas")
	var hot := DescentRun.new(10, 3, 0, 5)
	hot.choose(0)
	hot.set_cell(Vector2i(3, 1), DescentRun.DIRT)
	hot.heat = hot.max_heat() - 1.0
	hot.act(Vector2i(3, 1))
	_check(hot.hearts == 2 and hot.heat <= hot.max_heat() * 0.5, "pasarse de calor atasca la perforadora: un corazón")
	var hits := DescentRun.new(10, 2, 1, 7)
	hits.choose(0)
	var got := []
	hits.hit.connect(func(_c, absorbed): got.append(absorbed))
	hits._take_hit(hits.player)
	_check(hits.shields == 0 and hits.hearts == 2 and got == [true], "el escudo absorbe el primer golpe")
	hits._take_hit(hits.player)
	hits._take_hit(hits.player)
	_check(hits.hearts == 0 and hits.state == "lost", "sin corazones: derrota")
	var geo := DescentRun.new(10, 3, 0, 3)
	geo.choose(0)
	geo.set_cell(Vector2i(3, 1), DescentRun.GEODE)
	geo.act(Vector2i(3, 1))
	geo.act(Vector2i(3, 1))
	_check(geo.geodes == 1 and geo.player == Vector2i(3, 1), "una geoda: 2 golpes y es tuya")
	geo.set_cell(Vector2i(3, 2), DescentRun.GEODE)
	geo.heat = geo.hot_at() + 1.0
	_check(geo.arm_pick() and geo.act(Vector2i(3, 2)), "el pico de Bram la rompe de un golpe")
	_check(geo.geodes == 1 and geo.cracked == 1 and geo.pick_uses == 0, "pero muy caliente, la geoda se agrieta")
	geo.heat = 0.0
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		geo.set_cell(geo.player + d, DescentRun.GOLD)
	var u0 := geo.units
	_check(geo.dynamite() and geo.units >= u0 + 6.0 and geo.heat < 1.0 and geo.dyn_uses == 0, "la dinamita de Nita rompe todo alrededor sin calor")

	print("La bajada: salas y victoria")
	var loot := DescentRun.new(10, 3, 0, 3)
	DescentBot.play(loot)
	_check(loot.state == "won", "jugando, se llega a la cámara (%s, %d corazones)" % [loot.state, loot.hearts])
	_check(loot.path.size() == loot.steps() and loot.depth_m() == loot.goal_m(), "pasando por una sala de cada paso")
	var r := loot.rewards(100.0)
	_check(r.won and is_equal_approx(r.gold, (loot.units + DescentRun.WIN_UNITS) * 100.0), "premio: botín + %d pepitas de bonus" % int(DescentRun.WIN_UNITS))
	loot.state = "lost"
	_check(is_equal_approx(loot.rewards(100.0).gold, loot.units * 50.0), "derrota: la mitad del botín, sin bonus")
	loot.state = "left"
	_check(is_equal_approx(loot.rewards(100.0).gold, loot.units * 100.0) and not loot.rewards(100.0).won, "volver por tu cuenta: todo el botín, sin superar el nivel")
	var forge := DescentRun.new(10, 3, 0, 3)
	forge.layers[0] = ["fragua", "veta"]
	forge.hearts = 1
	forge.heat = 50.0
	_check(forge.choose(0) and forge.heat == 0.0 and forge.hearts == 2 and forge.state == "map" and forge.step_i == 1,
		"la fragua enfría y cura un corazón")

	print("Final y guardado")
	var gold := Game.currency
	var vein := Combat.finish(1, true, 5000.0, 3, 160)
	_check(vein == Combat.VEIN_GEODES[1], "primera victoria en esta mina: veta nueva (+%d geodas)" % vein)
	_check(is_equal_approx(Game.currency, gold + 5000.0) and Combat.geodes == 3 + vein, "el botín llega a la mina")
	_check(Combat.finish(1, true, 0.0, 0, 100) == 0 and Combat.geodes == 3 + vein, "la veta se cobra una vez por mina")
	_check(Combat.finish(2, false, 0.0, 0, 50) == 0, "perder no cobra la veta")
	_check(Combat.completed == [1] and Combat.best_depth[1] == 160, "queda superado con su récord")
	Combat.consume_attempt()
	Saves.save_game()
	Combat.reset()
	Saves.load_game("excavadora")
	_check(Combat.geodes == 3 + vein and Combat.completed == [1] and Combat.best_depth.get(1) == 160 and Combat.attempts == 4,
		"geodas, récord e intentos se guardan con la partida")
	_check(Combat.veins == [1], "la veta cobrada se guarda con la partida")
	Game.earn(Game.next_relic_at())
	_check(Game.prestige() > 0, "vuelta a la superficie")
	_check(Combat.geodes == 3 + vein and Combat.completed == [1], "el prestige no toca las expediciones")
	_check(Combat.veins.is_empty() and Combat.vein_bonus(1) == Combat.VEIN_GEODES[1], "mina nueva: las vetas vuelven a estar por cobrar")

	print("Desde la mina")
	Saves.wipe()
	Game.earn(12000.0)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var grieta: Rect2 = main.mine.grieta_global_rect()
	_check(grieta.size.x > 0.0, "con la capa de roca aparece la Grieta en la mina")
	var touch := InputEventScreenTouch.new()
	touch.position = grieta.get_center()
	touch.pressed = true
	main._input(touch)
	await get_tree().process_frame
	_check(main._modal is ExpeditionPopup, "tocar la Grieta abre las Expediciones (el mapa)")
	_check(main._modal.selected == 1, "el mapa selecciona el nivel 1")
	var play := _button(main._modal, "Jugar")
	_check(play != null and not play.disabled, "el nivel 1 tiene 'Jugar'")
	play.pressed.emit()
	await get_tree().process_frame
	_check(main._level is DescentLevel and Combat.attempts == 4, "empieza el Descenso y gasta un intento")
	var level: DescentLevel = main._level
	for i in 30:
		await get_tree().process_frame
	_check(level.run.time > 0.0 and level.run.state == "map", "el nivel empieza en el mapa")
	level.tap(level.node_pos(0, 0))
	_check(level.run.state == "room", "tocar una sala del mapa entra en ella")
	var below := level.run.player + Vector2i(0, 1)
	level.run.set_cell(below, DescentRun.DIRT)
	level.tap(level.cell_center(Vector2(level.run.player + Vector2i(0, 3))))
	_check(level.run.player == below and level.run.turn == 1, "tocar debajo de la excavadora cava (un turno)")
	var before := Game.currency
	level._abandon()
	await get_tree().process_frame
	_check(Game.currency >= before, "al abandonar te llevas lo que tengas")
	var results: Modal = level.get_children().filter(func(n): return n is Modal)[0]
	results.close()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main._level == null, "cerrar los resultados vuelve a la mina")

	print("Barrido y cuadrilla de expedición")
	Combat.completed = [1]
	Combat.veins = []
	Combat.attempts = 2
	var geo0 := Combat.geodes
	_check(Combat.can_sweep(1) and not Combat.can_sweep(2), "barrido solo en niveles ya superados")
	var sw := Combat.sweep(1)
	_check(not sw.is_empty() and Combat.attempts == 1 and Combat.geodes >= geo0 + Combat.SWEEP_GEODES[1],
		"Ada baja sola: trae geodas y gasta un intento")
	_check(not Combat.veins.has(1), "el barrido no cobra la veta nueva")
	Workshop.drill = {"broca": 3}
	_check(Combat.sweep_geodes(1) == Combat.SWEEP_GEODES[1] + 1, "la perforadora de Ada mejora el barrido")
	Combat.attempts = 0
	_check(Combat.sweep(1).is_empty(), "sin intentos no hay barrido")
	Game.relics = 1  # el taller abierto
	Workshop.rescued = 0
	_check(Workshop.trips_unlocked() and Workshop.trip_slots() == 1, "cuadrilla de expedición: 1 hueco al principio")
	_check(Workshop.send_trip("bram", 8) and not Workshop.send_trip("nita", 2), "solo uno fuera a la vez")
	_check(Workshop.trips[0].geodes == Workshop.TRIP_GEODES[8] + roundi(Workshop.level("bram") * 1.0),
		"trae las geodas de la duración y de su nivel")
	_check(Workshop.collect_trips() == 0 and Workshop.next_trip_in() > 0.0, "antes de volver no se cobra nada")
	Workshop.rescued = 4
	_check(Workshop.trip_slots() == 2 and Workshop.send_trip("nita", 2) and not Workshop.send_trip("bram", 2),
		"con 4 liberados, dos huecos (y nadie sale dos veces)")
	Saves.time_override += 9 * 3600.0
	var g1 := Combat.geodes
	var trip_got := Workshop.collect_trips()
	_check(trip_got > 0 and Combat.geodes == g1 + trip_got and Workshop.trips.is_empty(), "al volver se recogen sus geodas")
	main._open_modal(ExpeditionPopup)
	await get_tree().process_frame
	_check(_button(main._modal, "Mandar a Ada") != null, "la ficha del nivel superado ofrece el barrido")
	_check(_button(main._modal, "Recoger") == null and _button(main._modal, "8 h") != null, "la ventana deja mandar a la cuadrilla")
	main._close_modal()

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _button(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text or b.text.begins_with(text):
			return b
	return null


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
