extends SceneTree
## Pruebas rápidas sin editor:
##   godot --headless --path . -s tests/run_tests.gd

const NF := preload("res://core/number_format.gd")
const Gen := preload("res://core/generator.gd")
const Lang := preload("res://core/i18n.gd")

var _failures := 0


func _init() -> void:
	_test_number_format()
	_test_cost_format()
	_test_rate_format()
	_test_generator()
	_test_languages()
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	quit(1 if _failures > 0 else 0)


func _eq(actual, expected, label: String) -> void:
	var same: bool = is_equal_approx(actual, expected) if actual is float else actual == expected
	if same:
		print("  ok   %s -> %s" % [label, actual])
	else:
		_failures += 1
		print("  FAIL %s -> %s (esperado %s)" % [label, actual, expected])


func _test_number_format() -> void:
	print("NumberFormat (dinero: trunca)")
	var cases := [
		[0.0, "0"], [0.7, "0"], [1.0, "1"], [999.99, "999"],
		[1000.0, "1.00K"], [1234.0, "1.23K"], [1239.0, "1.23K"],
		[12345.0, "12.3K"], [123456.0, "123K"], [999999.0, "999K"],
		[1e6, "1.00M"], [1.5e9, "1.50B"], [2.5e12, "2.50T"],
		[1e33, "1.00Dc"], [1.5e36, "1.50e36"], [-1234.0, "-1.23K"],
		[INF, "∞"],
	]
	for c in cases:
		_eq(NF.format(c[0]), c[1], str(c[0]))


func _test_cost_format() -> void:
	print("NumberFormat (costes: redondea hacia arriba)")
	var cases := [
		[15.0, "15"], [17.25, "18"], [999.5, "1.00K"], [1000.0, "1.00K"],
		[1234.1, "1.24K"], [999999.5, "1.00M"], [2.5e12, "2.50T"],
	]
	for c in cases:
		_eq(NF.format(c[0], true), c[1], str(c[0]))


func _test_rate_format() -> void:
	print("NumberFormat (producción por segundo)")
	var cases := [
		[0.0, "0"], [0.1, "0.1"], [0.3, "0.3"], [7.0, "7"],
		[12.55, "12.5"], [99.99, "99.9"], [1500.0, "1.50K"],
	]
	for c in cases:
		_eq(NF.format_rate(c[0]), c[1], str(c[0]))


func _test_generator() -> void:
	print("Generator (coste exponencial)")
	var g = Gen.from_dict({"id": "pico", "name": "Pico", "base_cost": 15, "base_production": 0.1})
	_eq(g.growth, 1.15, "crecimiento por defecto")
	_eq(g.next_cost(), 15.0, "coste de la 1ª unidad")
	_eq(g.cost_for(1), 15.0, "comprar 1")
	_eq(g.cost_for(2), 15.0 + 17.25, "comprar 2 = 15 + 17.25")
	_eq(g.cost_for(10), 304.5557, "comprar 10 (serie geométrica)")
	_eq(g.cost_for(0), 0.0, "comprar 0 no cuesta nada")
	_eq(g.max_affordable(14.99), 0, "máximo con 14.99")
	_eq(g.max_affordable(15.0), 1, "máximo con 15")
	_eq(g.max_affordable(304.5), 9, "máximo con 304.5")
	_eq(g.max_affordable(304.56), 10, "máximo con 304.56")

	g.owned = 1
	_eq(g.next_cost(), 17.25, "con 1 en propiedad, la siguiente cuesta 17.25")
	g.owned = 10
	_eq(g.production(), 1.0, "10 picos x 0.1 = 1/s")
	# Comprar de 10 en 10 debe costar lo mismo que comprar 1 a 1
	var sum := 0.0
	for i in 10:
		g.owned = 10 + i
		sum += g.next_cost()
	g.owned = 10
	_eq(g.cost_for(10), sum, "fórmula = suma unidad a unidad")

	var flat = Gen.from_dict({"base_cost": 10, "cost_growth": 1.0})
	_eq(flat.cost_for(5), 50.0, "crecimiento 1.0 = precio fijo")
	_eq(flat.max_affordable(55.0), 5, "máximo con precio fijo")


func _test_languages() -> void:
	print("Idiomas")
	for c in [["es_PE", "es"], ["en_US", "en"], ["pt_BR", "pt"], ["zh_CN", "zh_CN"], ["zh_HK", "zh_TW"],
			["zh-Hant", "zh_TW"], ["in_ID", "id"], ["sv_SE", "en"], ["ja", "ja"]]:
		_eq(Lang.resolve(c[0]), c[1], "resolve(%s)" % c[0])
	# Todas las tablas tienen las mismas claves que la inglesa y ninguna vacía
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://locale/en.json"))
	for pair in Lang.LANGUAGES:
		var code: String = pair[0]
		if code == "es":
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://locale/%s.json" % code))
		var ok: bool = data is Dictionary and data.size() == en.size()
		if ok:
			for k in en:
				if str(data.get(k, "")) == "":
					ok = false
		_eq(ok, true, "tabla %s completa (%d textos)" % [code, en.size()])
