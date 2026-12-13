extends Node
## Pruebas de misiones y bono de conexión:
##   godot --headless --path . res://tests/missions_test.tscn -- --save-dir=user://test_saves

const DAY := 86400.0

var _failures := 0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	Game.set_process(false)
	Game.auto_check_achievements = false
	Shop.set_process(false)
	Missions.set_process(false)
	# Un martes a la 1:00 (hora local): lejos de los cambios de día, semana y mes
	var bias := float(Time.get_time_zone_from_system().bias) * 60.0
	var t0: float = floor((1_800_000_000.0 + bias) / DAY) * DAY - bias + 3600.0
	Saves.time_override = t0
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Workshop.load_state()
	Themes.set_theme("excavadora")
	Saves.wipe()
	Missions.load_state()

	print("Periodos")
	_check(Missions.missions("daily").size() == 3, "3 misiones diarias")
	_check(Missions.missions("weekly").size() == 5 and Missions.missions("monthly").size() == 5, "5 semanales y 5 mensuales")
	var kinds: Array = Missions.missions("daily").map(func(m): return m.kind)
	_check(kinds.size() == 3 and not kinds.has("expedition"), "sin expediciones abiertas no se piden (%s)" % [kinds])
	Shop.vip_until = Saves.now() + 30 * DAY
	_check(Missions.missions("daily").size() == 4, "VIP: 4 diarias")
	Shop.vip_until = 0.0
	Missions.state.daily.list.resize(3)
	var day_id := Missions.period_id("daily")
	Saves.time_override = t0 + DAY
	_check(Missions.period_id("daily") != day_id and Missions.period_id("weekly") == Missions.state.weekly.id,
		"al día siguiente: nuevas diarias, misma semana")
	Missions.refresh()
	Saves.time_override = t0
	Missions.load_state()  # vuelve al día de la prueba (lo guardado era del día siguiente: se renuevan)

	print("Progreso y cobro")
	_put("daily", [{"kind": "tap", "target": 10.0}, {"kind": "buy_gen", "target": 5.0}, {"kind": "earn", "target": 1e9}])
	for i in 10:
		Game.click()
	Missions._track_counters()
	var tap: Dictionary = Missions.missions("daily")[0]
	_check(Missions.is_done(tap), "10 toques: misión de toques hecha")
	Game.earn(1000.0)
	Game.buy(Game.generators[0], 5)
	_check(Missions.is_done(Missions.missions("daily")[1]), "comprar 5 picos cuenta (por señal)")
	var gems := Shop.gems
	var xp := int(Shop.season.get("xp", 0))
	var gold := Game.currency
	_check(Missions.claim("daily", 0), "se cobra")
	var r := Missions.reward("daily")
	_check(Shop.gems == gems + 5 and int(Shop.season.xp) == xp + 15, "da 5 gemas y 15 XP del pase")
	_check(Game.currency > gold, "y oro")
	_check(not Missions.claim("daily", 0), "no se cobra dos veces")
	_check(not Missions.claim("daily", 2), "una sin terminar no se cobra")
	Missions._track_counters()
	_check(Missions.missions("daily")[2].progress == 0.0 or Missions.missions("daily")[2].progress < 2000.0,
		"el oro del premio no cuenta para 'gana oro'")
	Shop.no_ads = true
	gold = Game.currency
	Missions.claim("daily", 1)
	_check(is_equal_approx(Game.currency - gold, r.gold * 2.0), "Sin anuncios: oro x2")
	Shop.no_ads = false

	print("Cofre")
	_check(not Missions.can_claim_chest("daily"), "con una sin cobrar no hay cofre")
	Missions.state.daily.list[2].progress = 1e9
	Missions.claim("daily", 2)
	gems = Shop.gems
	_check(Missions.claim_chest("daily") and Shop.gems == gems + 10, "cofre diario: 10 gemas")
	_check(not Missions.claim_chest("daily"), "una sola vez")
	_put("weekly", [{"kind": "finds", "target": 1.0}, {"kind": "finds", "target": 1.0}, {"kind": "finds", "target": 1.0},
		{"kind": "finds", "target": 1.0}, {"kind": "finds", "target": 1.0}])
	Shop.grant_find({"kind": "gems", "amount": 1})
	_check(Missions.claim("weekly", 0), "abrir un cofre perdido cuenta")
	for i in range(1, 5):
		Missions.claim("weekly", i)
	_check(Missions.claim_chest("weekly") and Workshop.count("caja_piezas") == 1, "cofre semanal: Caja de piezas para el taller")
	_put("monthly", [{"kind": "expedition", "target": 1.0}, {"kind": "depth", "target": 160.0}])
	Combat.finish(1, false, 0.0, 0, 90)
	Combat.finish(1, false, 0.0, 0, 70)
	_check(Missions.missions("monthly")[1].progress == 90.0, "profundidad: cuenta la mejor, no la suma")
	Shop.season["premium"] = true
	_check(Missions.chest_reward("monthly").gems == 300, "con el pase premium, el cofre mensual trae +100")
	Shop.season["premium"] = false

	print("Cambiar misión")
	_put("daily", [{"kind": "tap", "target": 1e6}, {"kind": "buy_gen", "target": 1e6}, {"kind": "earn", "target": 1e9}])
	_check(Missions.free_rerolls_left() == 0 and not Missions.reroll("daily", 0), "gratis: sin cambios gratis (solo vídeo)")
	Shop.vip_until = Saves.now() + 30 * DAY
	_check(Missions.free_rerolls_left() == 3, "VIP: 3 cambios gratis al día")
	var before: String = Missions.missions("daily")[0].kind
	_check(Missions.reroll("daily", 0) and Missions.missions("daily")[0].kind != before, "cambiar da otra misión distinta")
	_check(Missions.free_rerolls_left() == 2, "gasta un cambio")
	_check(not Missions.can_reroll("monthly", 0), "las mensuales no se cambian")
	Shop.vip_until = 0.0

	print("Bono de conexión")
	gold = Game.currency
	_check(Missions.can_claim_login(), "el primer día se puede cobrar")
	var got := Missions.claim_login()
	_check(got.has("gold") and Game.currency > gold, "día 1: oro")
	_check(not Missions.can_claim_login() and Missions.claim_login().is_empty(), "una vez al día")
	Saves.time_override = t0 + 3 * DAY  # faltó un día: no pierde la racha
	gems = Shop.gems
	got = Missions.claim_login()
	_check(got.get("gems", 0) == 10 and Shop.gems == gems + 10, "tras faltar un día sigue con el día 2: 10 gemas")
	for d in range(3, 8):
		Saves.time_override = t0 + (2 + d) * DAY
		got = Missions.claim_login()
	_check(got.get("item", "") == "engranaje_brasa" and Workshop.count("engranaje_brasa") == 1, "día 7: Engranaje de Brasa para el taller")
	_check(Missions.login_state().next == 0 and Missions.login_mult() == 1.5, "semana 2: vuelve al día 1 con premios x1.5")
	Saves.time_override += DAY
	Shop.vip_until = Saves.now() + 30 * DAY
	_check(Missions.login_reward(1).gems == 30, "VIP x2: día 2 de la semana 2 = 10 x1.5 x2 = 30 gemas")
	Shop.vip_until = 0.0

	print("Guardado")
	Missions.claim_login()
	var saved := JSON.stringify(Missions.state)
	Missions.load_state()
	_check(Missions.login_state().next == 1 and Missions.login_state().cycle == 1, "el bono de conexión se guarda")
	_check(Missions.missions("weekly").size() == Missions.state.weekly.list.size() and saved.length() > 0, "las misiones se guardan")
	Workshop.load_state()
	_check(Workshop.count("caja_piezas") == 1 and Workshop.count("engranaje_brasa") == 1, "el inventario del taller se guarda")

	print("Avisos")
	var fake := FakeNative.new()
	Notify.native = fake
	Notify.enabled = true
	Notify.asked = false
	Notify.maybe_ask()
	Notify.maybe_ask()
	_check(fake.calls.count("requestNotificationPermission") == 1, "el permiso se pide una sola vez")
	var plan := Notify.plan()
	_check(plan.size() >= 2 and plan.all(func(n): return n[3] > 0), "avisos programados: %s" % [plan.map(func(n): return n[0])])
	_check(plan.all(func(n):
		var h := fposmod(Saves.now() + n[3] + bias, 86400.0) / 3600.0
		return h >= Notify.QUIET_TO and h < Notify.QUIET_FROM), "ninguno de 22:00 a 9:00")
	Notify.schedule()
	_check(fake.calls.count("scheduleLocal") == plan.size() and fake.calls.count("cancelLocal") == 5, "se programan (y antes se cancelan)")
	Notify.sync_push()
	_check(fake.last_topics.has("lang_es") and fake.last_topics.has("all"), "push: temas %s" % [fake.last_topics])
	I18n.current = "en"
	Notify.sync_push()
	_check(fake.unsubscribed.has("lang_es") and fake.last_topics.has("lang_en"), "al cambiar de idioma cambia el tema")
	I18n.current = "es"
	Notify.set_enabled(false)
	_check(Notify.plan().is_empty() and fake.unsubscribed.has("all"), "desactivadas: ni avisos ni push")
	Notify.set_enabled(true)
	Notify.native = null

	print("Ventana")
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var btn: Button = main.get_node("%MissionsButton")
	_check(btn.tooltip_text.begins_with("Misiones") and btn.get_child(0) is HudIcon, "botón de misiones con icono ('%s')" % btn.tooltip_text)
	var popup: Modal = main._open_modal(MissionsPopup)
	await get_tree().process_frame
	_check(popup is MissionsPopup and popup.content.get_child_count() > 4, "se abre la ventana de misiones")
	popup.tab = "login"
	popup.rebuild()
	await get_tree().process_frame
	popup.tab = "monthly"
	popup.rebuild()
	await get_tree().process_frame
	_check(popup.content.get_child_count() > 4, "las pestañas se construyen")
	popup.close()

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Pone misiones conocidas en un periodo (las reales son aleatorias).
func _put(period: String, list: Array) -> void:
	Missions.refresh()
	Missions.state[period].list = list.map(func(m): return {"kind": m.kind, "target": m.target, "progress": 0.0, "claimed": false})
	Missions.state[period].chest = false


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


## Imita el plugin de Android: anota las llamadas.
class FakeNative extends RefCounted:
	var calls: Array = []
	var last_topics: PackedStringArray = []
	var unsubscribed: Array = []

	func hasNotificationPermission() -> bool:
		calls.append("hasNotificationPermission")
		return false

	func requestNotificationPermission() -> void:
		calls.append("requestNotificationPermission")

	func scheduleLocal(_id: int, _title: String, _body: String, _delay: int) -> void:
		calls.append("scheduleLocal")

	func cancelLocal(_id: int) -> void:
		calls.append("cancelLocal")

	func pushInit(_channel: String, topics: PackedStringArray) -> void:
		last_topics = topics

	func pushUnsubscribe(topics: PackedStringArray) -> void:
		unsubscribed.append_array(Array(topics))
