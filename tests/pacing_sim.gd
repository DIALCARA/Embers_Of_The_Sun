extends Node
## Simulador de ritmo: juega solo con la economía REAL del juego y mide dónde se vuelve lento.
##   godot --headless --path . res://tests/pacing_sim.tscn -- --save-dir=user://test_saves [horas=12] [perfil=activo|casual]
## El jugador simulado compra siempre lo que antes se amortiza (tiempo hasta poder pagarlo +
## tiempo en recuperar lo pagado) y hace prestige cuando ganaría al menos tantas reliquias como tiene.
##   activo: juega sin parar tocando 2 veces por segundo.
##   casual: entra 10 min cada 2 h (tocando) y el resto produce fuera de la app (offline).

const TAPS := 2.0
const SESSION := 600.0
const AWAY := 7200.0

var _events: Array = []        ## [t, tipo, texto]
var _purchases: Array = []     ## tiempos de cada compra
var _t := 0.0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Usa --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	var args := Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	var hours: float = float(args[0]) if args.size() > 0 and not "=" in str(args[0]) else 12.0
	var profile: String = args[1] if args.size() > 1 and not "=" in str(args[1]) else "activo"
	Game.set_process(false)
	Game.auto_check_achievements = false
	Shop.set_process(false)
	Combat.set_process(false)
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Themes.set_theme("excavadora")
	Saves.wipe()
	# Variantes para probar sin tocar el tema: exp=0.33 th=1e6 bonus=0.1 ms=25,50,100 (hitos x2) growth=1.15
	for a in args:
		var kv: PackedStringArray = str(a).split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"exp": Game.relic_exponent = float(kv[1])
			"th": Game.prestige_threshold = float(kv[1])
			"bonus": Game.relic_bonus = float(kv[1])
			"ms": Game.milestones = Array(kv[1].split(",")).map(func(n): return {"owned": int(n), "mult": 2.0})
			"growth":
				for g in Game.generators:
					g.growth = float(kv[1])
	Game.milestone_reached.connect(func(g, n, _m): _event("hito", "%s %d" % [g.name, n]))
	print("Variante: exp=%s th=%s bonus=%s hitos=%s" % [Game.relic_exponent, Game.prestige_threshold, Game.relic_bonus,
		Game.milestones.map(func(m): return m.owned)])
	_simulate(hours * 3600.0, profile)
	_report(hours, profile)
	TestUtil.clear_dir(Saves.save_dir)
	get_tree().quit()


# --- Jugador simulado -------------------------------------------------------------

func _income(taps: float) -> float:
	return Game.production_per_second() + taps * Game.click_power()


## Mejor compra: [coste, nombre, Callable que compra] o [] si no hay nada.
func _best(taps: float) -> Array:
	var base := _income(taps)
	var best: Array = []
	var best_score := INF
	for g in Game.generators:
		var i := Game.generators.find(g)
		if not Game.is_generator_revealed(i):
			continue
		g.owned += 1
		var gain := _income(taps) - base
		g.owned -= 1
		var cost := g.cost_for(1)  # lo mismo que cobra Game.buy (puede diferir de next_cost por redondeo)
		var score := _score(cost, gain, base)
		if score < best_score:
			best_score = score
			best = [cost, g.name, func(): return Game.buy(g, 1)]
	for u in Game.available_upgrades():
		u.purchased = true
		Game._recalculate()
		var gain := _income(taps) - base
		u.purchased = false
		Game._recalculate()
		var score := _score(u.cost, gain, base)
		if score < best_score:
			best_score = score
			best = [u.cost, "Mejora: " + u.name, func(): return Game.buy_upgrade(u)]
	return best


func _score(cost: float, gain: float, income: float) -> float:
	if gain <= 0.0:
		return INF
	return maxf(0.0, cost - Game.currency) / maxf(income, 1e-9) + cost / gain


func _simulate(total: float, profile: String) -> void:
	var depth := Game.mine_depth()
	var owned_types := 0
	var session_end := SESSION if profile == "casual" else INF
	while _t < total:
		var taps := TAPS
		var best := _best(taps)
		if best.is_empty():
			break
		# Prestige: cuando ganaría al menos tantas reliquias como tiene y lo siguiente tarda > 10 min
		var wait := maxf(0.0, best[0] - Game.currency) / maxf(_income(taps), 1e-9)
		if Game.pending_relics() >= maxi(1, Game.relics) and wait > 600.0:
			var n := Game.prestige()
			_event("PRESTIGE", "+%d reliquias (total %d)" % [n, Game.relics])
			continue
		if Game.currency >= best[0] and best[2].call():
			_purchases.append(_t)
			var types := Game.generators.filter(func(g): return g.owned > 0).size()
			if types > owned_types:
				owned_types = types
				_event("GENERADOR", best[1])
			elif best[1].begins_with("Mejora"):
				_event("mejora", best[1].trim_prefix("Mejora: "))
			if Game.mine_depth() > depth:
				depth = Game.mine_depth()
				_event("CAPA", "capa %d abierta" % depth)
			continue
		# Esperar: hasta poder pagar, como mucho 60 s (para revisar logros y desbloqueos)
		var dt := clampf(wait, 1.0, 60.0)
		if _t + dt > session_end:  # casual: se va y vuelve en 2 h
			dt = maxf(session_end - _t, 0.0)
			_advance(dt, taps)
			var away := AWAY
			Game.earn(Game.production_per_second() * minf(away, Game.offline_limit_seconds()) * Game.offline_efficiency)
			_t += away
			session_end = _t + SESSION
			continue
		_advance(dt, taps)


func _advance(dt: float, taps: float) -> void:
	Game.earn(_income(taps) * dt)
	Game.total_clicks += int(taps * dt)
	_t += dt
	for a in Game.check_achievements():
		_event("logro", a.name)


func _event(kind: String, text: String) -> void:
	_events.append([_t, kind, text])


# --- Informe ---------------------------------------------------------------------------

func _report(hours: float, profile: String) -> void:
	print("\n=== Ritmo: perfil %s, %.0f h ===" % [profile, hours])
	for e in _events:
		if e[1] in ["GENERADOR", "CAPA", "PRESTIGE"]:
			print("%8s  %-10s %s" % [_fmt(e[0]), e[1], e[2]])
	print("\nPor hora: compras, mayor espera entre compras y mayor rato sin NADA nuevo (generador, mejora, logro, capa)")
	var novelty: Array = _events.map(func(e): return e[0])
	for h in int(ceil(hours)):
		var a := h * 3600.0
		var b := a + 3600.0
		var buys := _purchases.filter(func(t): return t >= a and t < b)
		print("  h%-3d compras %4d   espera máx %8s   sin novedades %8s" % [h + 1, buys.size(),
			_fmt(_max_gap(_purchases, a, b)), _fmt(_max_gap(novelty, a, b))])
	print("\nFinal: %s oro/s · %d reliquias · %d logros · %d mejoras" % [NumberFormat.format(Game.production_per_second()),
		Game.relics, Game.achievements_unlocked_count(), Game.upgrades_purchased_count()])


func _max_gap(times: Array, a: float, b: float) -> float:
	var prev := a
	var gap := 0.0
	for t in times:
		if t < a:
			prev = maxf(prev, t)
			continue
		if t >= b:
			break
		gap = maxf(gap, t - prev)
		prev = t
	return maxf(gap, minf(b, _t) - prev)


func _fmt(s: float) -> String:
	return NumberFormat.format_duration(s)
