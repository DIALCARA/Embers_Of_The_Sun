extends Node
## Pruebas de la Tierra completa: Noche de Selene, niveles 2-4, la cámara de Gea, Elva y los avisos de capa.
##   godot --headless --path . res://tests/earth_test.tscn -- --save-dir=user://test_saves

const T0 := 1_800_000_000.0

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

	print("La Luna real")
	Selene.force = -1
	var full := Selene.REF_FULL + 300 * Selene.SYNODIC  # una luna llena cualquiera
	_check(Selene.is_night(full) and Selene.is_night(full + 86400.0) and Selene.is_night(full - 86400.0),
		"es Noche de Selene el día de la llena y un día antes y después")
	_check(not Selene.is_night(full + 2.0 * 86400.0) and not Selene.is_night(full + Selene.SYNODIC * 0.5),
		"a los 2 días ya no; en luna nueva tampoco")
	_check(Selene.edition(full) == 300 and Selene.edition(full + 86400.0) == 300, "cada noche tiene su número de edición")
	var wait := Selene.next_night_in(full + 2.0 * 86400.0)
	_check(wait > 25.0 * 86400.0 and wait < 27.0 * 86400.0, "la siguiente noche empieza ~26 días después (%.1f d)" % (wait / 86400.0))
	_check(is_equal_approx(Selene.night_left(full), Selene.HALF_WINDOW), "en la llena quedan 1,5 días")
	# una luna llena real conocida: 2025-01-13 22:27 UTC
	_check(Selene.is_night(1736807220.0), "13-01-2025 fue luna llena")

	print("Noche de Selene en el taller")
	Saves.time_override = full
	Workshop.load_state()
	Workshop.check_selene()
	_check(Workshop.selene_night.is_empty() and Workshop.selene_game_left() == 3, "de noche el recuerdo no llega solo: hay 3 reflejos que resolver")
	var geo0 := Combat.geodes
	var r1 := Workshop.solve_selene_puzzle()
	Workshop.solve_selene_puzzle()
	_check(r1.geodes == 3 and not r1.memory and Combat.geodes == geo0 + 6, "cada reflejo da 3 geodas")
	_check(Workshop.solve_selene_puzzle().memory and Workshop.selene_night.size() == 1, "con el tercero llega el recuerdo de Selene")
	_check(Workshop.selene_game_left() == 0 and Workshop.solve_selene_puzzle().is_empty(), "y no hay más esa noche")
	_check(Workshop.take_selene_toast() and not Workshop.take_selene_toast(), "el aviso de la noche sale una sola vez")
	Saves.time_override = full + Selene.SYNODIC
	_check(Workshop.selene_game_left() == 3, "la luna siguiente trae reflejos nuevos")
	for k in 3:
		Workshop.solve_selene_puzzle()
	_check(Workshop.selene_night.size() == 2, "y otro recuerdo")
	Saves.time_override = full + Selene.SYNODIC * 0.5
	_check(Workshop.selene_game_left() == 0 and not Workshop.check_selene(), "en luna nueva no hay nada")
	Workshop.load_state()
	_check(Workshop.selene_night.size() == 2 and Workshop.selene_memories().size() == 2, "los reflejos se guardan")
	Selene.force = 0
	Saves.time_override = T0

	print("Avisos de capa")
	_check(Workshop.take_layer_news(1).is_empty(), "con 1 capa no hay aviso")
	var news := Workshop.take_layer_news(3)
	_check(news.size() == 2 and news[0][0] == "Capa de roca", "al llegar a la capa 3 se anuncian la de roca y la de cristal")
	_check(Workshop.take_layer_news(3).is_empty(), "y no se repiten")

	print("Niveles 1 a 4: cada uno con su peligro")
	for n in [1, 2, 3, 4]:
		var run := DescentRun.new(400, 9, 9, 77 + n, n)
		_check(run.layers.size() == DescentRun.CONFIG[n].steps + 1 and run.layer_now() == DescentRun.CONFIG[n].layer,
			"nivel %d: %d pasos hasta la cámara, empieza en la capa %d" % [n, run.layers.size(), run.layer_now()])
		run.choose(0)
		match n:
			1:
				_check(run.roots.size() >= 1 and run.sunken.is_empty(), "nivel 1: raíces que persiguen (%d)" % run.roots.size())
			2:
				_check(run.sunken.size() >= 1 and run.roots.is_empty(), "nivel 2: Hundidos que patrullan (%d)" % run.sunken.size())
			3:
				_check(run._fall_timer > 0 and run.hot_at() < run.max_heat() * 0.6, "nivel 3: caen cristales y las geodas se agrietan antes")
			4:
				_check(run._lava_count() >= 1, "nivel 4: magma (%d)" % run._lava_count())
		DescentBot.play(run)
		_check(run.state == "won", "nivel %d: se puede terminar (%s, %d corazones, sala %d/%d)" % [n, run.state, run.hearts, run.step_i + 1, run.steps()])
	var geo1 := 0
	var geo3 := 0
	for seed in 20:
		var a := DescentRun.new(10, 3, 0, seed + 1, 1)
		a.choose(0)
		geo1 += _count(a, DescentRun.GEODE)
		var b := DescentRun.new(10, 3, 0, seed + 1, 3)
		b.choose(0)
		geo3 += _count(b, DescentRun.GEODE)
	_check(geo3 > geo1, "el nivel 3 tiene más geodas que el 1 (%d > %d)" % [geo3, geo1])

	print("Objetivos y peligros de cada nivel")
	var rt1 := DescentRun.new(10, 3, 0, 21, 1)
	rt1.choose(0)
	rt1.roots = [{"pos": rt1.player + Vector2i(0, 2), "wait": 1}]
	rt1.set_cell(rt1.player + Vector2i(0, 2), DescentRun.EMPTY)
	rt1.set_cell(rt1.player + Vector2i(0, 1), DescentRun.DIRT)
	rt1.wait()
	_check(rt1.roots[0].pos == rt1.player + Vector2i(0, 1) and rt1.cell(rt1.player + Vector2i(0, 1)) == DescentRun.EMPTY,
		"nivel 1: la raíz avanza hacia ti comiéndose la tierra")
	_check(rt1.act(rt1.player + Vector2i(0, 1)) and rt1.roots.is_empty() and rt1.hearts == 3, "tocarla la corta antes de que llegue")
	rt1.roots = [{"pos": rt1.player + Vector2i(1, 0), "wait": 1}]
	rt1.wait()
	_check(rt1.roots.is_empty() and rt1.hearts == 2, "si llega hasta ti, duele")
	var c2 := DescentRun.new(10, 3, 0, 21, 2)
	c2.layers[0][0] = "jaula"
	c2.choose(0)
	_check(_count(c2, DescentRun.CAGE) >= 1, "nivel 2: la sala de la jaula tiene Hundidos atrapados (%d)" % _count(c2, DescentRun.CAGE))
	c2.set_cell(c2.player + Vector2i(0, 1), DescentRun.CAGE)
	c2.arm_pick()
	c2.act(c2.player + Vector2i(0, 1))
	_check(c2.cages_freed == 1 and c2.rewards(1.0).cages == 1, "romper una jaula libera al Hundido")
	var credit0 := Workshop.key_credit
	Workshop.add_key_credit(DescentRun.CAGE_CREDIT)
	_check(Workshop.key_credit == credit0 + 3, "cada rescate adelanta 3 geodas de llave")
	c2.sunken = [{"pos": c2.player + Vector2i(2, 0), "dir": -1}]
	c2.set_cell(c2.player + Vector2i(1, 0), DescentRun.EMPTY)
	c2.set_cell(c2.player + Vector2i(2, 0), DescentRun.EMPTY)
	c2.wait()
	_check(c2.sunken[0].pos == c2.player + Vector2i(1, 0), "el Hundido avanza una casilla por turno")
	c2.wait()
	_check(c2.sunken.is_empty() and c2.hearts == 2 and c2.sunken_met == 1, "chocar con un Hundido quita un corazón (se derrumba)")
	var c3 := DescentRun.new(10, 5, 0, 21, 3)
	c3.choose(0)
	c3.geodes = 2
	c3.falls = [{"col": c3.player.x, "t": 1}]
	c3._fall_timer = 99
	c3.wait()
	_check(c3.geodes == 1 and c3.geodes_lost == 1 and c3.hearts == 4, "nivel 3: un cristal que cae por tu columna rompe una geoda")
	c3.player += Vector2i(0, 1)
	c3.set_cell(c3.player, DescentRun.EMPTY)
	c3.set_cell(c3.player + Vector2i(1, 0), DescentRun.EMPTY)
	c3.falls = [{"col": c3.player.x + 1, "t": 1}]
	c3.wait()
	_check(c3.hearts == 4 and c3.cell(c3.player + Vector2i(1, 0)) == DescentRun.CRYSTAL, "si estás en otra columna, el cristal se queda en el hueco")
	_check(c3.hot_at() < DescentRun.new(10, 5, 0, 21, 1).hot_at(), "nivel 3: las geodas se agrietan antes")
	c3.geodes = 8
	c3.state = "won"
	_check(c3.rewards(1.0).geodes == 8 + DescentRun.GEODE_GOAL_BONUS, "con 8 geodas, el encargo de Ferra da +5")
	var c4 := DescentRun.new(10, 9, 0, 21, 4)
	c4.choose(0)
	for y in DescentRun.ROWS:
		for x in DescentRun.COLS:
			if c4.cell(Vector2i(x, y)) == DescentRun.LAVA:
				c4.set_cell(Vector2i(x, y), DescentRun.DIRT)
	c4.set_cell(c4.player + Vector2i(1, 0), DescentRun.LAVA)
	c4.set_cell(c4.player + Vector2i(0, 1), DescentRun.EMPTY)
	c4.set_cell(c4.player + Vector2i(0, 2), DescentRun.EMPTY)
	c4.set_cell(c4.player + Vector2i(1, 1), DescentRun.EMPTY)
	var heat0 := c4.heat
	c4._lava_timer = 2
	c4.wait()
	_check(c4.heat > heat0 - DescentRun.COOL_WAIT, "nivel 4: al lado del magma, esperar enfría menos")
	_check(c4.lava_next.has(c4.player + Vector2i(1, 1)), "se ve a dónde se extenderá el magma")
	c4.wait()
	_check(c4.cell(c4.player + Vector2i(1, 1)) == DescentRun.LAVA, "y se extiende por los huecos")
	var hb := c4.heat
	_check(c4.can_act(c4.player + Vector2i(1, 0)) and c4.act(c4.player + Vector2i(1, 0)) and c4.heat > hb + 10.0,
		"el magma se puede apartar, pero quema")

	print("La perforadora de Ada")
	Combat.geodes = 40
	_check(Workshop.upgrade_drill("broca") and Combat.geodes == 37, "broca nivel 1: 3 geodas")
	var wr := DescentRun.new(10, 3, 0, 1)
	wr.setup_from_workshop()
	_check(wr.broca == 1 and wr.heat_mult() < 1.0, "la bajada usa la broca del taller")
	var sh0 := Combat.shields()
	Workshop.upgrade_drill("blindaje")
	Workshop.upgrade_drill("blindaje")
	_check(Combat.shields() == sh0 + 1, "blindaje nivel 2: un escudo más")
	Workshop.load_state()
	_check(Workshop.drill_level("broca") == 1 and Workshop.drill_level("blindaje") == 2, "la perforadora se guarda")
	Workshop.drill = {}
	var crew_was := Workshop.crew.duplicate()
	Workshop.crew = {"bram": 2, "nita": 4, "ada": 3}
	wr.setup_from_workshop()
	_check(wr.pick_uses == 2 and wr.dyn_uses == 3 and wr.vision == 6, "la cuadrilla: más picos (Bram), dinamita (Nita) y vista (Ada)")
	Workshop.crew = crew_was

	print("Hundidos: atacan hasta que Gea cede")
	Workshop.elva_freed = true
	var calm := DescentRun.new(10, 3, 0, 9, 2)
	calm.choose(0)
	calm.sunken = [{"pos": calm.player + Vector2i(1, 0), "dir": -1}]
	calm.set_cell(calm.player + Vector2i(1, 0), DescentRun.EMPTY)
	calm.wait()
	_check(calm.hearts == 3 and calm.sunken_met == 1, "tras Gea, ya no atacan")
	Workshop.elva_freed = false

	print("La cámara de Gea")
	Game.earn(1e15)
	for i in Game.generators.size():
		Game.buy(Game.generators[i], 1)
	Combat.completed = [1, 2]
	_check(Combat.is_playable(3) and Combat.is_unlocked(4) and not Combat.is_playable(4),
		"los niveles van en orden: sin superar el 3, el 4 sigue cerrado")
	Combat.completed = [1, 2, 3, 4]
	_check(Combat.is_unlocked(5) and not Combat.is_playable(5), "con la capa de magma pero sin 10 liberados, Gea está cerrada")
	Workshop.rescued = 10
	Game.refresh_bonuses()
	_check(Combat.is_playable(5), "con 10 liberados se puede entrar")
	var g := GeaRun.new(100, 9, 0, 42)
	_check(g.fury() == 1.0 and g.phase == 1 and g.cages.size() == 1, "empieza con toda la furia, fase 1 y una jaula")
	var lane0 := g.lane
	_check(g.act(4) and g.lane == lane0 + 1 and g.turn == 1, "tocar un carril mueve uno hacia allí (un turno)")
	g.act(g.lane)
	_check(g.turn == 2, "tocar el tuyo te deja quieto (también un turno)")
	DescentBot.play_gea(g)
	_check(g.state == "won" and g.freed_count == GeaRun.TO_FREE and g.fury() == 0.0,
		"rescatando a %d Hundidos, Gea cede (%s, %d corazones)" % [GeaRun.TO_FREE, g.state, g.hearts])
	_check(g.phase == 3, "pasó por las 3 fases")
	var r := g.rewards(10.0)
	_check(r.won and r.geodes == GeaRun.TO_FREE + 6 and r.gold > 0.0, "premio: oro y %d geodas" % r.geodes)
	var warned := GeaRun.new(10, 9, 0, 3)
	warned.attacks = [{"kind": "root", "lanes": [warned.lane], "t": 2}]
	warned._attack_timer = 99
	warned.act(warned.lane)
	_check(warned.hearts == 9 and warned.danger(warned.lane) == 1, "el ataque avisa: el número baja con cada turno")
	warned.act(warned.lane)
	_check(warned.hearts == 8, "al llegar a 0, golpea el carril")
	var hotg := GeaRun.new(10, 9, 0, 3)
	hotg._attack_timer = 99
	hotg.lane = hotg.cages[0].lane
	var ft := hotg.free_turns()
	for i in ft:
		hotg.act(hotg.lane)
	_check(hotg.freed_count == 1 and hotg.heat > 0.0, "quedarse %d turnos en la jaula libera al Hundido (y calienta)" % ft)
	var lose := GeaRun.new(10, 1, 0, 3)
	var safety := 0
	while lose.state == "playing" and safety < 300:
		lose.act(lose.lane)  # quieto en el centro: le acaban dando
		safety += 1
	_check(lose.state == "lost", "quedarse quieto acaba en derrota")

	print("Elva libre")
	var gm := Game.global_multiplier
	Workshop.free_elva()
	_check(Workshop.elva_freed and is_equal_approx(Game.global_multiplier, gm * (1.0 + 0.02 * 10 + 0.1) / (1.0 + 0.02 * 10)),
		"Elva libre: +10% de producción")
	_check(Workshop.selene_main == 2, "y llega el segundo reflejo principal de Selene")
	Workshop.load_state()
	_check(Workshop.elva_freed, "se guarda")

	print("Lore de la Tierra")
	var boxes := Workshop.count("caja_piezas")
	_check(Workshop.take_junta_letter(2) == "", "con 2 capas aún no llega la carta de la Junta")
	_check(Workshop.take_junta_letter(3) != "" and Workshop.count("caja_piezas") == boxes + 2,
		"al abrir la capa de cristal llega la carta y trae 2 cajas de piezas")
	_check(Workshop.take_junta_letter(4) == "", "la carta llega una sola vez")
	var line1 := Workshop.take_elva_line()
	var line2 := Workshop.take_elva_line()
	_check(line1 != "" and line2 != "" and line1 != line2, "Elva dice una frase distinta en cada visita")
	Workshop.load_state()
	_check(Workshop.junta.has("tierra") and Workshop.elva_visits == 2, "carta y visitas se guardan")
	var first := []
	Workshop.sunken_freed.connect(func(i: int): first.append(i), CONNECT_ONE_SHOT)
	Combat.geodes += 999
	Game.relics = maxi(Game.relics, Workshop.KEY_PAGE)  # las llaves esperan a la página 6
	Workshop.rescue()
	_check(first.size() == 1 and first[0] == Workshop.rescued - 1, "cada llave avisa (el primero lanza la escena del rescate)")

	print("Momentos de historia (animaciones)")
	Workshop.moments = []
	var ms := Workshop.take_lore_moments()
	var kinds := ms.map(func(m): return m[0])
	_check(kinds.count("taller") == 1 and kinds.count("page") == Workshop.pages_unlocked() - 1,
		"taller abierto: su animación + una por página (salvo la primera) (%s)" % str(kinds))
	_check(Workshop.take_lore_moments().is_empty(), "y no se repiten")
	Game.relics += 1
	var more := Workshop.take_lore_moments()
	_check(Workshop.pages_unlocked() <= Workshop.PAGES.size() and (more.size() == 1 or Workshop.pages_unlocked() == Workshop.PAGES.size()),
		"una reliquia nueva: la animación de su página")
	_check(LoreMoment.rescue(3).title.contains(Workshop.sunken_name(3)) and LoreMoment.page(2).line.contains("Gea"),
		"los momentos llevan su texto (rescate, página)")
	Workshop.load_state()
	_check(Workshop.moments.has("taller"), "los momentos vistos se guardan")

	print("Sonido y música")
	var missing := Feedback.SOUNDS.keys().filter(func(k): return Feedback.SOUNDS[k] == null)
	_check(missing.is_empty() and Feedback.SOUNDS.size() >= 16, "los %d efectos cargan" % Feedback.SOUNDS.size())
	var music_was := Settings.music_enabled
	Settings.music_enabled = true  # sin Settings.set_music: no se toca settings.cfg real
	Settings.changed.emit()
	for track in Feedback.MUSIC:
		Feedback.music(track)
		var wav := load(Feedback.MUSIC[track]) as AudioStreamWAV
		_check(Feedback.current_music() == track and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.get_length() > 25.0,
			"pista %s: suena en bucle (%.0f s)" % [track, wav.get_length()])
	Settings.music_enabled = false
	Settings.changed.emit()
	_check(Feedback.current_music() == "", "con la música apagada no suena nada")
	Settings.music_enabled = true
	Settings.changed.emit()
	_check(Feedback.current_music() == "historia", "al encenderla vuelve la última pista")
	Settings.music_enabled = music_was
	Settings.changed.emit()

	print("Tope de generadores")
	var pc_was := Game.prestige_count
	var resc_was := Workshop.rescued
	Game.prestige_count = 0
	Workshop.rescued = 0
	_check(Game.generator_cap() == 200, "mina joven: tope 200 (%d)" % Game.generator_cap())
	Game.prestige_count = 2
	Workshop.rescued = 3
	_check(Game.generator_cap() == 330, "+50 por vuelta a la superficie y +10 por Hundido (%d)" % Game.generator_cap())
	Game.prestige_count = 10
	Workshop.rescued = 10
	_check(Game.generator_cap() == 500, "nunca pasa de 500")
	Game.prestige_count = 0
	Workshop.rescued = 0
	var pico := Game.generators[0]
	var owned_was := pico.owned
	pico.owned = 195
	Game.earn(1e30)
	Game.buy(pico, 100)
	_check(pico.owned == 200, "comprar x100 cerca del tope solo llena hasta el tope (%d)" % pico.owned)
	_check(not Game.buy(pico, 1) and Game.buy_max(pico) == 0 and Game.room(pico) == 0, "en el tope no se compra más")
	pico.owned = owned_was
	Game.prestige_count = pc_was
	Workshop.rescued = resc_was
	Game.refresh_bonuses()

	print("Colección y archivo")
	Workshop.minerals = []
	Workshop.mineral_misses = 0
	var prod_before := Game.global_multiplier
	_check(Workshop.roll_mineral(1, false, 0.0) == "", "perder no da mineral")
	_check(Workshop.roll_mineral(1, true, 0.9) == "" and Workshop.roll_mineral(1, true, 0.9) == "", "sin suerte dos veces…")
	var got := Workshop.roll_mineral(1, true, 0.9)
	_check(got != "" and Workshop.MINERALS[got].level == 1, "…la tercera es segura (%s)" % got)
	_check(Game.global_multiplier > prod_before, "cada mineral sube la producción")
	_check(Workshop.roll_mineral(1, true, 0.0) != "" and Workshop.minerals_missing(1).is_empty()
		and Workshop.roll_mineral(1, true, 0.0) == "", "completado el nivel, ya no salen más de ahí")
	Workshop.minerals = Workshop.MINERALS.keys()
	_check(is_equal_approx(Workshop.collection_multiplier(), 1.0 + 0.01 * 8 + 0.05), "colección completa: +8% y +5% más")
	Workshop.load_state()
	_check(Workshop.minerals.size() == 2, "la colección se guarda")
	print("La Brida de Elva")
	Workshop.brida = []
	Workshop.moments.erase("brida_plano")
	Workshop.minerals = ["ambar_raiz"]
	_check(Workshop.take_lore_moments().has(["brida", 0]), "el primer mineral trae el plano (con su animación)")
	_check(not Workshop.brida_ready("bocado"), "con 1 mineral aún no se puede forjar")
	Workshop.minerals = Workshop.MINERALS.keys()
	Combat.geodes = 30
	var mult_before := Game.global_multiplier
	var forged := []
	var on_forged := func(id: String): forged.append(id)
	Workshop.brida_forged.connect(on_forged)
	_check(Workshop.forge_brida("bocado") and Combat.geodes == 30 - Workshop.brida_cost("bocado"), "con los 8, Ferra forja el bocado (cobra geodas)")
	_check(forged == ["bocado"] and Game.global_multiplier > mult_before and Workshop.minerals.size() == 8,
		"+10% de producción, su animación y los minerales no se gastan")
	_check(not Workshop.forge_brida("bocado"), "solo se forja una vez")
	Workshop.brida_forged.disconnect(on_forged)
	Workshop.load_state()
	_check(Workshop.brida == ["bocado"], "la pieza se guarda")
	_check(LoreMoment.brida(0).title != "" and LoreMoment.brida(1).subtitle.contains("10"), "las dos escenas de la Brida")
	Workshop.brida = []
	Workshop.minerals = []
	Workshop._save()
	Game.refresh_bonuses()
	_check(Workshop.relic_name(0) != Workshop.relic_name(1) and Workshop.relic_name(50) != "", "las reliquias tienen nombre (y fragmentos de sobra)")
	for t in ["recursos", "archivo", "coleccion"]:
		var inv := InventoryPopup.new(t)
		add_child(inv)
		await get_tree().process_frame
		_check(inv.content.get_child_count() > 4, "inventario: la pestaña %s se construye" % t)
		inv.queue_free()

	print("Tallas del pico")
	var resc_before := Workshop.rescued
	Workshop.cuts = {}
	Workshop.sockets = ["", "", ""]
	Workshop.rescued = 0
	_check(Workshop.sockets_open() == 0 and not Workshop.can_cut("golpe"), "sin liberados no hay huecos ni tallas")
	Workshop.rescued = 4
	_check(Workshop.sockets_open() == 2 and Workshop.cut_available(3) and not Workshop.cut_available(4),
		"4 liberados: 2 huecos y las tallas de los 4 primeros")
	Shop.gems = 1000
	Combat.geodes = 100
	var told := []
	var on_chapter := func(i: int, n: int): told.append([i, n])
	Workshop.chapter_unlocked.connect(on_chapter)
	var click_before := Game.click_power()
	_check(Workshop.upgrade_cut("golpe") and Shop.gems == 1000 - Workshop.CUT_GEMS[0] and Combat.geodes == 100 - Workshop.CUT_GEODES[0],
		"tallar cobra gemas y geodas")
	_check(Workshop.sockets[0] == "golpe" and Game.click_power() > click_before, "la primera talla se engarza sola y hace efecto")
	_check(told == [[0, 0]], "y Tomás cuenta su primer capítulo")
	Workshop.upgrade_cut("sustento")
	Workshop.upgrade_cut("sustento")
	_check(Workshop.sockets[1] == "sustento" and is_equal_approx(Workshop.offline_bonus(), 0.12), "dos tallas engarzadas, la de sustento a nivel 2 (+12%)")
	_check(not Workshop.upgrade_cut("aviso"), "la talla de Mateo pide haberlo liberado")
	Workshop.upgrade_cut("rumbo")
	Workshop.socket(1, "rumbo")
	Workshop.minerals = []
	_check(Workshop.rumbo_geodes(1, true) == 0, "Irene: con minerales por encontrar, ayuda a encontrarlos (sin geodas)")
	Workshop.minerals = Workshop.minerals_missing(1)
	_check(Workshop.rumbo_geodes(1, true) == 1 and Workshop.rumbo_geodes(1, false) == 0, "con los de ese nivel ya encontrados, +1 geoda por nivel al ganar")
	Workshop.minerals = []
	Workshop.socket(1, "sustento")
	Workshop.upgrade_cut("farol")
	_check(not Workshop.is_socketed("farol") and Workshop.find_interval_mult() == 1.0, "sin hueco libre la talla espera (sin efecto)")
	Workshop.socket(0, "farol")
	_check(Workshop.sockets[0] == "farol" and is_equal_approx(Workshop.find_interval_mult(), 0.9) and Workshop.click_bonus() == 1.0,
		"engarzarla en un hueco quita la que había")
	Workshop.load_state()
	_check(Workshop.cut_level("sustento") == 2 and Workshop.sockets[0] == "farol", "las tallas se guardan")
	_check(Workshop.chapter_text(2, 0).length() > 20 and LoreMoment.chapter(0, 0).title.contains(Workshop.sunken_name(0)),
		"cada capítulo tiene su texto y su animación")
	Workshop.chapter_unlocked.disconnect(on_chapter)
	var cp := CutsPopup.new()
	add_child(cp)
	await get_tree().process_frame
	_check(cp.content.get_child_count() > 8, "la ventana de las tallas se construye")
	cp.queue_free()
	Workshop.cuts = {}
	Workshop.sockets = ["", "", ""]
	Workshop.rescued = resc_before
	Workshop._save()
	Game.refresh_bonuses()

	print("La luna y sus avisos")
	var sel_was := Workshop.selene_main
	var force_was := Selene.force
	var notify_was := Notify.enabled
	Selene.force = -1  # calendario real
	Workshop.selene_main = 0
	Notify.enabled = true
	_check(not Notify.plan().any(func(n): return n[0] == Notify.ID_SELENE), "sin conocer a Selene, no hay aviso de luna llena")
	Workshop.selene_main = 1
	var sn: Array = Notify.plan().filter(func(n): return n[0] == Notify.ID_SELENE)
	_check(sn.size() == 1 and sn[0][3] > 0 and Selene.is_night(Saves.now() + sn[0][3]),
		"conociéndola, se avisa cuando empieza la próxima Noche de Selene")
	Workshop.selene_main = sel_was
	Selene.force = force_was
	Notify.enabled = notify_was

	print("El reflejo (minijuego de Selene)")
	var all_ok := true
	for seed in range(1, 41):
		var bd := SeleneGame.Board.generate(seed, 3 + seed % 3)
		var unsolved := not bd.solved()
		bd.solve_all()
		all_ok = all_ok and unsolved and bd.solved() and bd.crystals().size() >= 1
	_check(all_ok, "40 tableros: empiezan sin resolver y todos tienen solución")
	var fb := SeleneGame.Board.new()
	fb._fallback()
	_check(not fb.solved() and fb.rotate(Vector2i(1, 3)) and fb.solved(), "girar el espejo correcto lleva la luz al cristal")
	_check(not fb.rotate(Vector2i(0, 0)), "las casillas sin espejo no giran")
	Saves.time_override = 1736807220.0  # una luna llena
	var sg := SeleneGame.new()
	add_child(sg)
	await get_tree().process_frame
	_check(sg.board != null and sg._memory.text != "", "la pantalla del minijuego se construye")
	sg.queue_free()
	Saves.time_override = T0

	print("Los 99 Hundidos")
	var rescued_was := Workshop.rescued
	var elva_was := Workshop.elva_freed
	Workshop.elva_freed = false
	Workshop.rescued = 10
	Workshop.geode_bank = 0.0
	Workshop.geode_at = 0.0
	Saves.time_override = T0
	Workshop.pending_geodes()  # empieza a contar
	Saves.time_override = T0 + 86400.0
	_check(Workshop.pending_geodes() == 10, "10 liberados traen 10 geodas en un día (%d)" % Workshop.pending_geodes())
	Saves.time_override = T0 + 86400.0 * 9
	_check(Workshop.pending_geodes() == 20, "se acumulan como mucho 2 días (%d)" % Workshop.pending_geodes())
	var geo_before := Combat.geodes
	_check(Workshop.collect_geodes() == 20 and Combat.geodes == geo_before + 20 and Workshop.pending_geodes() == 0, "recogerlas en el taller")
	_check(Workshop.key_cost() == Workshop.KEY_BASE + 10 * Workshop.KEY_STEP, "antes de Gea, la llave sube de precio (%d)" % Workshop.key_cost())
	Workshop.elva_freed = true
	_check(Workshop.key_cost() == Workshop.KEY_AFTER_GEA, "después de Gea cuesta siempre %d" % Workshop.KEY_AFTER_GEA)
	var run_g := DescentRun.new(100, 3, 0, 3, 1)
	run_g.setup_from_workshop()
	var cage_rooms := 0
	for lay in run_g.layers:
		cage_rooms += int(lay.has("jaula"))
	_check(run_g.after_gea and cage_rooms >= 1, "tras Gea hay jaulas con Hundidos en todas las bajadas (%d salas)" % cage_rooms)
	_check(Workshop.free_found(3) == 3 and Workshop.rescued == 13, "los encontrados en la expedición se liberan allí mismo")
	Workshop.rescued = 30
	Combat.geodes = 200
	_check(Workshop.rescue_master() == Workshop.MASTER_FREES and Workshop.rescued == 35, "la llave maestra libera a 5 a la vez")
	Workshop.moments = Workshop.moments.filter(func(m): return not str(m).begins_with("crowd") and m != "tierra_final")
	var lm := Workshop.take_lore_moments()
	_check(lm.has(["crowd", 25]) and not lm.has(["crowd", 50]), "con 25 liberados, su escena (y no la de 50)")
	Workshop.rescued = 97
	_check(Workshop.free_found(5) == 2 and Workshop.rescued == Workshop.SUNKEN_MAX, "nunca pasan de 99")
	lm = Workshop.take_lore_moments()
	_check(lm.has(["crowd", 75]) and lm.has(["final", 0]), "con los 99 y Elva libre: el final de la Tierra")
	_check(EarthEndCinematic.LINES.size() == 4 and LoreMoment.crowd(50).title != "", "las escenas de la Orden que vuelve")
	Workshop.rescued = rescued_was
	Workshop.elva_freed = elva_was
	Workshop._save()
	Game.refresh_bonuses()
	Saves.time_override = T0

	print("Compras y producción")
	var gq := Game.generators[2]
	var gq_was := gq.owned
	var cap_rules_was := Game.cap_rules
	Game.cap_rules = {}
	gq.owned = 3
	Game.refresh_bonuses()
	Game.earn(1e30)
	var unit := Game.generator_production(gq) / 3.0
	var p0 := Game.production_per_second()
	var pred1 := Game.production_gain(gq, 1)
	Game.buy(gq, 1)
	_check(is_equal_approx(Game.production_per_second() - p0, pred1) and is_equal_approx(pred1, unit), "comprar x1 suma lo de una unidad (+%.2f/s)" % pred1)
	p0 = Game.production_per_second()
	var pred10 := Game.production_gain(gq, 10)
	Game.buy(gq, 10)
	_check(gq.owned == 14 and is_equal_approx(Game.production_per_second() - p0, pred10) and is_equal_approx(pred10, unit * 10.0),
		"comprar x10 suma 10 unidades (+%.2f/s), no 1" % pred10)
	gq.owned = 20
	Game.refresh_bonuses()
	p0 = Game.production_per_second()
	var pred_ms := Game.production_gain(gq, 10)
	Game.buy(gq, 10)
	_check(is_equal_approx(Game.production_per_second() - p0, pred_ms) and pred_ms > unit * 10.0 * 1.5,
		"cruzar el hito de 25 en la compra: lo que se anuncia cuenta el x2 (+%.2f/s)" % pred_ms)
	gq.owned = gq_was
	Game.cap_rules = cap_rules_was
	Game.refresh_bonuses()

	print("Ferra, la guía")
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	add_child(holder)
	var target := Rect2(300, 1000, 120, 80)
	var guide := FerraGuide.create("Toca la pared de la mina para picar oro.", func(): return target)
	var gone := []
	guide.dismissed.connect(func(): gone.append(true))
	holder.add_child(guide)
	for i in 4:
		await get_tree().process_frame
	_check(guide.typing(), "el texto se va escribiendo")
	_check(guide.box_global_rect().end.y < target.position.y, "el bocadillo no tapa lo que señala")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	guide._on_box_input(tap)
	_check(not guide.typing(), "un toque al bocadillo lo escribe entero")
	tap.position = target.get_center()
	guide._input(tap)
	await get_tree().create_timer(0.5).timeout
	_check(gone.size() == 1 and not is_instance_valid(guide), "tocar lo señalado la despide")
	holder.queue_free()

	Saves.time_override = -1.0
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _count(run: DescentRun, kind: int) -> int:
	var n := 0
	for y in DescentRun.ROWS:
		for x in DescentRun.COLS:
			n += int(run.cell(Vector2i(x, y)) == kind)
	return n



func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
