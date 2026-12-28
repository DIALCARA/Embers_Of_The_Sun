extends Node
## Captura de pantalla con una partida de ejemplo (necesita ventana, no headless):
##   godot --path . res://tests/screenshot.tscn -- <ruta_salida.png> [tema] [offline|taller|caseta|intro0..intro6|...|play] --save-dir=user://test_saves

func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Usa --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Saves.wipe()
	Workshop.load_state()
	Missions.load_state()
	var out: String = args[0] if args.size() > 0 else "user://screenshot.png"
	for a in args:  # lang-<código>: captura en otro idioma (sin tocar los ajustes guardados)
		if a.begins_with("lang-"):
			I18n.current = a.substr(5)
			TranslationServer.set_locale(I18n.current)
	if args.size() > 1:
		Themes.set_theme(args[1])
	DayNight.force_hour = 12.0  # mediodía, salvo que se pida otra hora (hora<h>, p. ej. hora22)
	for a in args:
		if a.begins_with("hora"):
			DayNight.force_hour = float(a.substr(4))
	if args.has("barracon") or args.has("junta") or args.has("logros"):
		Shop.no_ads = true  # turno extra gratis a la vista

	var main: Control = load("res://scenes/main.tscn").instantiate()
	var view: SubViewport  # play: 1080x1920 exactos (ficha de Play), aunque la pantalla sea más baja
	if args.has("play"):
		view = SubViewport.new()
		view.size = Vector2i(1080, 1920)
		view.size_2d_override = Vector2i(720, 1280)
		view.size_2d_override_stretch = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		view.add_child(main)
	else:
		add_child(main)

	# Partida de ejemplo: algo de dinero y algunos generadores comprados
	Game.earn(2500.0)
	Game.buy(Game.generators[0], 12)
	Game.buy(Game.generators[1], 3)
	Game.earn(400.0)
	if args.has("mina"):  # mina avanzada: todos los generadores, algunos con varias copias
		Game.earn(1e15)
		for i in Game.generators.size():
			Game.buy(Game.generators[i], [60, 30, 12, 8, 3, 1, 1, 15, 2, 1, 1, 1][i % 12])
	if args.has("offline"):
		Game.apply_offline(7980.0)  # 2h 13m fuera
	Game.check_achievements()
	await get_tree().process_frame
	if args.has("misiones"):
		Game.earn(5000.0)
		Missions.state.daily.list[0].progress = Missions.state.daily.list[0].target
		main._show_modal(MissionsPopup.new())
	if args.has("conexion"):
		main._show_modal(MissionsPopup.new("login"))
	if args.has("idioma"):
		main._open_modal(LanguagePopup)
	if args.has("opciones") or args.has("cuenta") or args.has("correo") or args.has("conflicto"):
		Cloud.enabled = true  # como en el móvil, con un plugin de mentira
		Cloud.native = RefCounted.new()
		Notify.native = RefCounted.new()
		Cloud.last_upload = Time.get_unix_time_from_system() - 125.0
	if args.has("inventario"):
		Combat.geodes = 37
		Shop.gems = 120
		Workshop.add_item("caja_piezas", 2)
		main._refresh()
		var invp: Modal = main._open_modal(InventoryPopup)
		if args.has("abajo"):
			for i in 3:
				await get_tree().process_frame
			invp._scroll.scroll_vertical = 900
	if args.has("tope"):  # un generador en el tope de la mina
		Game.earn(1e40)
		Game.buy(Game.generators[0], 400)
		Game.buy(Game.generators[1], 120)
		main._refresh()
	if args.has("resultado-veta"):
		var res := DescentLevel.DescentResults.new()
		res.data = {"won": true, "depth": 160, "gold": 5000.0, "geodes": 5, "vein": 4}
		main._show_modal(res)
	if args.has("archivo") or args.has("coleccion"):
		Game.relics = 3
		Workshop.add_item("caja_piezas", 1)
		Workshop.rescued = 4
		Workshop.junta = ["tierra"]
		Workshop.selene_main = 1
		Workshop.minerals = ["ambar_raiz", "cuarzo_solar", "granate_galeria"]
		Combat.completed = [1, 2]
		Combat.best_depth = {1: 160, 2: 220}
		Combat.veins = [1]
		Shop.skins_owned = ["clasico", "lava"]
		var inv := InventoryPopup.new("archivo" if args.has("archivo") else "coleccion")
		main._show_modal(inv)
		if args.has("abajo"):
			for i in 3:
				await get_tree().process_frame
			inv._scroll.scroll_vertical = 1100
	if args.has("tallas"):  # tallas del pico: 5 liberados, dos tallas engarzadas
		Workshop.rescued = 5
		Shop.gems = 300
		Combat.geodes = 40
		Workshop.cuts = {"golpe": 3, "sustento": 1, "farol": 2}
		Workshop.sockets = ["golpe", "farol", ""]
		var cp := CutsPopup.new()
		cp._open = 0
		main._show_modal(cp)
		if args.has("abajo"):
			for i in 3:
				await get_tree().process_frame
			cp._scroll.scroll_vertical = 900
	if args.has("reflejo"):  # el minijuego de Selene, con un reflejo ya resuelto
		Selene.force = 1
		Workshop.solve_selene_puzzle()
		main._open_selene_game()
	if args.has("charco"):  # la mina en Noche de Selene: el charco de plata (sin avisos encima)
		Selene.force = 1
	if args.has("charco") or args.has("sinavisos"):
		for i in 5:
			await get_tree().process_frame
		for ch in main.get_children():
			if ch is Toast:
				ch.queue_free()
		main._toast_queue.clear()
	if args.has("hitos"):
		main._open_modal(MilestonesPopup)
	if args.has("opciones"):
		main._open_modal(SettingsPopup)
	if args.has("cuenta"):
		main._open_modal(AccountPopup)
	if args.has("correo"):
		main._open_modal(EmailPopup)
	if args.has("conflicto"):
		main._show_modal(CloudConflictPopup.create({"all_time": 3.2e9, "saved_at": Time.get_unix_time_from_system() - 7200.0}))
	if args.has("liberados"):
		Workshop.rescued = 5
	if args.has("taller") or args.has("caseta"):
		Workshop.add_item("caja_piezas", 2)
		Workshop.add_item("engranaje_brasa")
		Game.relics = 2
	if args.has("taller2"):  # taller avanzado: cuadrilla mejorada y Hundidos liberados
		Game.relics = 6
		Combat.geodes = 140
		Workshop.add_item("caja_piezas", 3)
		Workshop.crew = {"bram": 2, "ada": 1, "nita": 0, "ferra": 5}
		Workshop.rescued = 2
		var w: WorkshopPopup = main._open_modal(WorkshopPopup)
		await get_tree().process_frame
		w._freed = 2
		Workshop.rescued = 3
		w.rebuild()
		if args.has("abajo"):
			for i in 3:
				await get_tree().process_frame
			w._scroll.scroll_vertical = 1250
	if args.has("cuadrilla"):  # taller con la cuadrilla y la perforadora mejoradas
		Workshop.crew = {"bram": 5, "nita": 3, "ada": 4, "ferra": 5}
		Workshop.drill = {"broca": 5, "blindaje": 3, "motor": 2}
	if args.has("elva"):  # taller después de Gea: Elva y la Brasa
		Workshop.elva_freed = true
		Workshop.rescued = 10
	if args.has("objetivo"):  # el taller de una partida atascada antes de Gea: Ferra dice qué toca
		Game.relics = 6
		Combat.geodes = 1
		Combat.completed = [1, 2, 3, 4]
		Combat.veins = [2]
		Workshop.rescued = 3
		Workshop.key_credit = 3
		main._open_modal(WorkshopPopup)
	if args.has("taller"):
		main._open_modal(WorkshopPopup)
	if args.has("carta"):
		main._show_modal(JuntaLetterPopup.create(tr(Workshop.JUNTA.tierra.text)))
	for a in args:  # guia-<caso>: Ferra explicando algo, con el texto ya escrito
		if a.begins_with("guia-"):
			main.force_guide = true
			match a.substr(5):
				"comprar": main.say(tr("Ya puedes pagar tu primer %s. Los generadores pican por ti, incluso cuando no estás.") % I18n.lower(Game.generators[0].name), main._rect_of(main._rows[0].buy_button))
				"caseta": main.say(tr("Mi taller ya está abierto: toca la caseta de la superficie. Con geodas mejoro tu equipo."), func(): return main.mine.house_global_rect())
				"tope": main.say(tr("Esta mina no aguanta más de %d por generador: las vigas crujen. Un pozo nuevo (volver a la superficie) se apuntala mejor, y cada Hundido liberado refuerza las vigas.") % Game.generator_cap(), main._rect_of(main.prestige_button))
				_: main.say(tr("Las vigas aguantan más: ahora caben %d de cada generador.") % 250)
			for i in 3:
				await get_tree().process_frame
			main._guide._label.visible_characters = -1
	for a in args:  # momento-<tipo>: un momento corto de historia (LoreMoment), ya avanzado
		if a.begins_with("momento-"):
			var m: LoreMoment
			match a.substr(8):
				"rescate": m = LoreMoment.rescue(3)
				"pagina": m = LoreMoment.page(3)
				"capa2": m = LoreMoment.layer(2, tr("Capa de roca"), tr("Picos rotos y cascos con el emblema de la Orden: alguien cavó aquí antes."))
				"capa3": m = LoreMoment.layer(3, tr("Capa de cristal"), tr("Las gemas brillan con una luz cálida: es luz del Sol antiguo, atrapada en la roca."))
				"capa4": m = LoreMoment.layer(4, tr("Capa de magma"), tr("El calor sube aunque el Sol se apague: ahí abajo duerme una Brasa."))
				"selene": m = LoreMoment.selene(tr(Workshop.SELENE_MAIN[0]))
				"taller": m = LoreMoment.taller()
				"capitulo": m = LoreMoment.chapter(3, 3)
				"orden": m = LoreMoment.crowd(50)
				"plano":
					Workshop.minerals = ["ambar_raiz", "cuarzo_solar", "granate_galeria"]
					m = LoreMoment.brida(0)
				"bocado":
					Workshop.minerals = Workshop.MINERALS.keys()
					m = LoreMoment.brida(1)
				_: m = LoreMoment.letter()
			main.play_cinematic(m)
			await get_tree().process_frame
			main._cinematic.show_at(0, 12.0)
			main._cinematic.set_process(false)
	for a in args:  # final<escena>: el final de la Tierra (los 99)
		if a.begins_with("final") and a.length() == 6:
			main.play_cinematic(EarthEndCinematic.new())
			await get_tree().process_frame
			main._cinematic.show_at(int(a.substr(5)), 5.0)
			main._cinematic.set_process(false)
	for a in args:  # rescate<escena>: el primer rescate (Tomás)
		if a.begins_with("rescate"):
			main.play_cinematic(RescueCinematic.new())
			await get_tree().process_frame
			main._cinematic.show_at(int(a.substr(7)), 4.0)
			main._cinematic.set_process(false)
	for a in args:  # intro<escena>: una escena de la intro, ya avanzada
		if a.begins_with("intro"):
			main.play_intro()
			await get_tree().process_frame
			main._cinematic.show_at(int(a.substr(5)), 5.0 if a != "intro6" else 4.0)
			main._cinematic.set_process(false)  # quieta en ese momento
	for a in args:  # prestige<escena>: una escena de la cinemática de volver a la superficie
		if a.begins_with("prestige"):
			main.play_cinematic(PrestigeCinematic.create(3))
			await get_tree().process_frame
			main._cinematic.show_at(int(a.substr(8)), 5.0)
			main._cinematic.set_process(false)
	if args.has("store"):
		main._open_modal(StorePopup)
	if args.has("season"):
		Shop.add_season_xp(150)
		main._open_modal(SeasonPopup)
	if args.has("logros"):
		main.achievements_tab.button_pressed = true
		main._show_tab(main.TAB_ACHIEVEMENTS)
	if args.has("mejoras"):
		main.upgrades_tab.button_pressed = true
		main._show_tab(main.TAB_UPGRADES)

	if args.has("cofre"):
		main.spawn_find()
	if args.has("expediciones"):
		Game.earn(20000.0)
		if args.has("cuadrilla-exp"):  # barrido y cuadrilla de expedición (con Bram fuera)
			Game.relics = 1
			Combat.completed = [1]
			Workshop.crew = {"bram": 2, "nita": 1, "ada": 1, "ferra": 1}
			if not args.has("libre"):
				Workshop.send_trip("bram", 8)
		main._open_expeditions()
		if args.has("abajo"):
			for i in 3:
				await get_tree().process_frame
			main._modal._scroll.scroll_vertical = 2000
	if args.has("selene"):  # Noche de Selene: luna en el cielo y reflejos en el taller
		Selene.force = 1
		Game.relics = 1
		Workshop.selene_main = 1
		Workshop.check_selene()
		Workshop.selene_night.append(3)
		if args.has("taller"):
			main._close_modal()
			main._open_modal(WorkshopPopup)
	for a in args:  # nivel1..nivel4: a mitad de una bajada (nivelN-T: tras T turnos)
		if a.begins_with("nivel"):
			var parts: PackedStringArray = str(a).substr(5).split("-")
			var n := int(parts[0])
			var turns := int(parts[1]) if parts.size() > 1 else 14
			Game.earn(20000.0)
			main._start_level(n)
			await get_tree().process_frame
			var lrun: DescentRun = main._level.run
			lrun.hearts = 9
			lrun.max_hearts = maxi(lrun.max_hearts, 3)
			for i in turns:
				DescentBot.step(lrun)
			lrun.hearts = mini(lrun.hearts, lrun.max_hearts)
	if args.has("gea"):  # la cámara de Gea en plena fase 2
		main._start_level(5)
		await get_tree().process_frame
		var grun: GeaRun = main._level.run
		grun.freed_count = 3
		grun.phase = 2
		grun.cages = [{"lane": 0, "progress": 0.5}]
		grun.heat = 45.0
		grun.attacks = [{"lanes": [3], "kind": "root", "t": 1}, {"lanes": [0, 1, 3, 4], "kind": "quake", "t": 3}]
		main._level._strikes = [{"lanes": [4], "kind": "root", "age": 0.15}]
		main._level.lane_visual = grun.lane
		main._level._say(tr("Gea: «Ellos tocaron mi fuego. Y vosotros… los estáis sacando.»"))
		main._level.paused = true
	for a in args:  # geafin<escena>: la cinemática del final de la Tierra
		if a.begins_with("geafin"):
			main.play_cinematic(GeaCinematic.new())
			await get_tree().process_frame
			main._cinematic.show_at(int(a.substr(6)), 4.0)
			main._cinematic.set_process(false)
	if args.has("mapa"):  # el mapa de rutas del nivel 1, tras la primera sala
		Game.earn(20000.0)
		main._start_level(1)
		await get_tree().process_frame
		var mr: DescentRun = main._level.run
		mr.hearts = 9
		var guard := 0
		while mr.step_i < 1 and guard < 300:
			DescentBot.step(mr)
			guard += 1
		mr.hearts = mini(mr.hearts, mr.max_hearts)
	for a in args:  # bajada0.3 / subida0.5: la transición en ese segundo
		if a.begins_with("bajada") or a.begins_with("subida"):
			var lt := LevelTransition.new()
			lt.down = a.begins_with("bajada")
			lt.t = float(a.substr(6))
			lt.set_process(false)
			var tl := CanvasLayer.new()
			tl.layer = 30
			add_child(tl)
			tl.add_child(lt)
			lt.size = get_viewport().get_visible_rect().size
		if a.begins_with("encargo"):  # encargo1..5: el encargo de la cuadrilla sobre el nivel
			var en := int(a.substr(7))
			main._start_level(en)
			await get_tree().process_frame
			var b := Briefing.new()
			b.level = en
			main._level.paused = true
			main._level.add_child(b)
	if args.has("sin-avisos"):
		get_tree().process_frame.connect(func():
			for n in main.find_children("*", "Toast", true, false):
				n.visible = false)
	if args.has("barracon"):
		main._open_modal(BarracksPopup)
	if args.has("junta"):
		Game.earn(Game.prestige_threshold * 2.0)
		main._open_modal(JuntaPopup)
	if args.has("logros"):
		main._open_modal(AchievementsPopup)
	for a in args:  # dentro de una caseta: zona<N> (sala en esa zona, sin panel) o ver-<objeto> (panel abierto)
		var inside := main._modal as Interior
		if inside == null:
			break
		if a.begins_with("zona"):
			await get_tree().process_frame
			inside.room.go_zone(int(a.substr(4)))
			inside.room.pan = inside.room.zone * inside.room.size.x
		elif a.begins_with("ver-"):
			await get_tree().process_frame
			inside.open_spot(a.substr(4))
			inside.room.pan = inside.room.zone * inside.room.size.x
	for a in args:  # maqueta1..4: cómo se vería la entrada a las expediciones (tests/expedition_mock.gd)
		if a.begins_with("maqueta"):
			var m := int(a.substr(7))
			if m == 4:
				main._start_level(1)
				await get_tree().process_frame
				var mrun: DescentRun = main._level.run
				for i in 4:
					DescentBot.step(mrun)
				main._level.paused = true
			var layer := CanvasLayer.new()
			layer.layer = 30
			add_child(layer)
			var mock := ExpeditionMock.new()
			mock.mode = m
			mock.main = main
			layer.add_child(mock)
	for i in 40:  # deja terminar animaciones de entrada y avisos
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var shot := (view if view else get_viewport()).get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	shot.save_png(out)
	print("Captura: ", out)
	get_tree().quit()
