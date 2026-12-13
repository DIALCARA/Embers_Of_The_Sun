extends Node
## Pruebas de guardado y ganancias offline (con un reloj simulado):
##   godot --headless --path . res://tests/save_test.tscn -- --save-dir=user://test_saves

const HOUR := 3600.0
const T0 := 1_800_000_000.0  # una "hora actual" fija para el reloj simulado

var _failures := 0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	set_process(false)
	Game.set_process(false)  # que el reloj real no sume producción durante la prueba
	Saves.time_override = T0
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Themes.set_theme("excavadora")
	Saves.wipe()

	var pico: Generator = Game.generators[0]
	var minero: Generator = Game.generators[1]

	print("Guardar y cargar")
	Game.earn(600.0)  # 10 picos (304.6) + 2 mineros (215) = 519.6
	Game.buy(pico, 10)
	Game.buy(minero, 2)
	var currency := Game.currency
	var pps := Game.production_per_second()
	_check(Saves.save_game(), "se guarda sin errores")
	_check(FileAccess.file_exists(Saves.path_for("excavadora")), "existe el archivo de partida")
	Game.reset()
	_check(Game.currency == 0.0 and pico.owned == 0, "reiniciado en memoria")
	_check(Saves.load_game("excavadora"), "se carga")
	_check(is_equal_approx(Game.currency, currency), "moneda restaurada (%s)" % Game.currency)
	_check(pico.owned == 10 and minero.owned == 2, "generadores restaurados (10 picos, 2 mineros)")
	_check(Game.pending_offline == 0.0, "sin tiempo fuera no hay ganancias offline")

	print("Ganancias offline")
	_reload_after(HOUR)
	var expected := pps * HOUR * 0.5
	_check(is_equal_approx(Game.pending_offline, expected),
		"1 h fuera al 50%% = %s (hay %s)" % [expected, Game.pending_offline])
	_check(is_equal_approx(Game.currency, currency), "lo offline queda pendiente hasta cobrarlo")
	var collected := Game.collect_offline()
	_check(is_equal_approx(collected, expected) and Game.pending_offline == 0.0, "cobrar x1")
	_check(is_equal_approx(Game.currency, currency + expected), "la moneda sube al cobrar")

	currency = Game.currency
	_reload_after(HOUR)
	Game.collect_offline(2.0)
	_check(is_equal_approx(Game.currency, currency + expected * 2.0), "cobrar x2 (anuncio) duplica")

	_reload_after(10.0 * 24.0 * HOUR)
	_check(is_equal_approx(Game.pending_offline, pps * 4.0 * HOUR * 0.5), "10 días fuera -> solo cuentan 4 h")
	_check(Game.last_offline_counted == 4.0 * HOUR and Game.last_offline_away == 240.0 * HOUR,
		"se informa tiempo contado y tiempo real")
	Game.collect_offline()

	Game.offline_bonus_hours = 4.0
	_reload_after(10.0 * 24.0 * HOUR)
	_check(is_equal_approx(Game.pending_offline, pps * 8.0 * HOUR * 0.5), "con +4 h de bonus (VIP) cuentan 8 h")
	Game.collect_offline()
	Game.offline_bonus_hours = 0.0

	currency = Game.currency
	_reload_after(30.0)
	_check(Game.pending_offline == 0.0, "30 s fuera: sin ventana de bienvenida")
	_check(is_equal_approx(Game.currency, currency + pps * 30.0), "…pero se pagan al 100% en silencio")

	print("Pendiente sin cobrar")
	_reload_after(HOUR)
	var pending := Game.pending_offline
	_reload_after(0.0)
	_check(is_equal_approx(Game.pending_offline, pending), "si cierra sin cobrar, lo pendiente se conserva")
	Game.collect_offline()

	print("Trampas con el reloj")
	var t := Saves.time_override
	Saves.save_game()
	Saves.time_override = t + 200.0 * HOUR  # adelanta el reloj 200 h
	Saves.load_game("excavadora")
	_check(is_equal_approx(Game.pending_offline, pps * 4.0 * HOUR * 0.5), "adelantar el reloj: máximo 4 h")
	Game.collect_offline()
	Saves.save_game()
	Saves.time_override = t + 1.0 * HOUR  # vuelve a la hora real
	Saves.load_game("excavadora")
	_check(Game.pending_offline == 0.0, "atrasar el reloj: 0 ganancias")
	Saves.save_game()
	Saves.time_override = t + 2.0 * HOUR  # pasa 1 h real
	Saves.load_game("excavadora")
	_check(Game.pending_offline == 0.0, "1 h real después tampoco cobra: debe alcanzar la hora falsa")
	Saves.save_game()
	Saves.time_override = t + 201.0 * HOUR  # la hora real superó a la falsa
	Saves.load_game("excavadora")
	_check(is_equal_approx(Game.pending_offline, pps * HOUR * 0.5), "cuando la hora real la alcanza, vuelve a cobrar normal")
	Game.collect_offline()

	print("Archivos dañados")
	Saves.save_game()
	currency = Game.currency
	Saves.save_game()  # segundo guardado: el primero pasa a ser la copia .bak
	_corrupt(Saves.path_for("excavadora"))
	Game.reset()
	_check(Saves.load_game("excavadora"), "partida dañada: se recupera de la copia")
	_check(is_equal_approx(Game.currency, currency), "con la moneda correcta")
	_corrupt(Saves.path_for("excavadora"))
	_corrupt(Saves.path_for("excavadora", "bak"))
	_check(not Saves.load_game("excavadora") and Game.currency == 0.0, "todo dañado: empieza de cero sin colgarse")

	print("Partidas separadas por tema")
	Saves.wipe()
	Game.earn(123.0)
	Themes.set_theme("espacio")
	_check(Game.currency == 0.0, "espacio empieza de cero")
	Game.earn(7.0)
	Themes.set_theme("excavadora")
	_check(is_equal_approx(Game.currency, 123.0), "excavadora recupera sus 123")
	Themes.set_theme("espacio")
	_check(is_equal_approx(Game.currency, 7.0), "espacio recupera sus 7")

	print("Formato de duraciones")
	for c in [[0, "0s"], [45, "45s"], [60, "1m"], [200, "3m 20s"], [3600, "1h"], [7980, "2h 13m"], [200000, "2d 7h"]]:
		_check(NumberFormat.format_duration(c[0]) == c[1], "%s s -> %s" % [c[0], NumberFormat.format_duration(c[0])])

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Guarda ahora y vuelve a cargar 'seconds' segundos después.
func _reload_after(seconds: float) -> void:
	Saves.save_game()
	Saves.time_override += seconds
	Saves.load_game("excavadora")


func _corrupt(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ esto no es json")
	f.close()


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
