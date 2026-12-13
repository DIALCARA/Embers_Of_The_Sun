extends Node
## Estado de las expediciones (niveles de combate) de la partida actual y su puente con la mina.
##   - Estadísticas: salen de la mina (generadores -> potencia, mejoras -> armadura, reliquias -> corazones).
##   - Intentos: hacen falta para entrar a un nivel; se recargan con el tiempo (más rápido con VIP),
##     con la reserva gratis del nivel de cuenta (5/10/15 cada 12 h) o con vídeos (+1, sin límite).
##   - Desbloqueo: cada nivel se abre al abrir cierta capa de la mina Y superar el anterior.
## Se guarda dentro de la partida del tema (Game.get_save_data -> "combat"). Ver docs/diseno.md.

signal changed
## Una expedición terminó (para las misiones).
signal run_finished(level: int, won: bool, depth_m: int)

const MAX_ATTEMPTS := 5
const RECHARGE_SECONDS := 20.0 * 60.0
const BASE_HEARTS := 3
const ARMOR_PER_SHIELD := 25
## Nivel -> capa de la mina que hay que abrir (1..4) para jugarlo.
const UNLOCK_DEPTH := {1: 2, 2: 3, 3: 3, 4: 4, 5: 4}
## Niveles ya programados (los demás se ven como "Próximamente").
const PLAYABLE := [1, 2, 3, 4, 5]
## Gea (nivel 5) pide antes haber liberado a estos Hundidos en el taller (docs/lore.md).
const GEA_RESCUES := 10
## Reserva de intentos gratis por nivel de cuenta, cada RESERVE_WINDOW segundos.
const RESERVE := {1: 5, 2: 10, 3: 15}  # Shop.Tier: NO_ADS, NO_ADS_VIP, VIP (gratis: 0)
const RESERVE_WINDOW := 12.0 * 3600.0
## Veta nueva: en cada mina (tras cada vuelta a la superficie), la primera victoria en cada
## expedición da estas geodas de más. Opcional: nada se bloquea por no repetirlas.
const VEIN_GEODES := {1: 3, 2: 4, 3: 5, 4: 6, 5: 8}

## Barrido: en un nivel ya superado, Ada baja sola con la perforadora y trae un botín fijo
## (gasta un intento). La veta nueva no: esa solo la cobra quien baja.
const SWEEP_GEODES := {1: 3, 2: 4, 3: 6, 4: 5}
const SWEEP_NUGGETS := 30.0

var attempts := MAX_ATTEMPTS
var _recharge_from := 0.0   ## desde cuándo cuenta la recarga del siguiente intento
var geodes := 0             ## mineral raro que solo se consigue en las expediciones
var best_depth := {}        ## nivel -> mejor profundidad (m)
var completed: Array = []   ## niveles superados (para siempre: el prestige no lo borra)
var veins: Array = []       ## niveles cuya veta ya se cobró en ESTA mina
var _reserve_used := 0
var _reserve_since := 0.0


func reset() -> void:
	attempts = MAX_ATTEMPTS
	_recharge_from = Saves.now() if is_instance_valid(Saves) else 0.0
	geodes = 0
	best_depth = {}
	completed = []
	veins = []
	_reserve_used = 0
	_reserve_since = _recharge_from
	changed.emit()


# --- Estadísticas (desde la mina) ---------------------------------------------

## Potencia: cada generador suma tanto como su posición (los de capas hondas valen más).
func power() -> int:
	var p := 10
	for i in Game.generators.size():
		p += Game.generators[i].owned * (i + 1)
	return int(p * Workshop.expedition_power_multiplier())  # Ferra mejora el equipo


func armor() -> int:
	return Game.upgrades_purchased_count() * 5


## Escudos: absorben un golpe cada uno antes de perder corazones.
func shields() -> int:
	return armor() / ARMOR_PER_SHIELD + Workshop.extra_shields() + Workshop.drill_shields() \
		+ Workshop.cut_shields()


## Corazones: 3, +1 con la primera reliquia, +1 más con 3 reliquias.
func hearts() -> int:
	return BASE_HEARTS + int(Game.relics >= 1) + int(Game.relics >= 3) + Workshop.drill_hearts()


## Oro por bloque de oro en las expediciones: escala con la mina para que siempre merezca la pena.
func gold_per_nugget() -> float:
	return maxf(10.0, Game.production_per_second() * 3.0)


# --- Intentos ------------------------------------------------------------------

func _recharge_seconds() -> float:
	return RECHARGE_SECONDS * (0.5 if Shop.is_vip() else 1.0)


## Suma los intentos recargados desde la última vez.
func refresh_attempts() -> void:
	var now := Saves.now()
	if attempts >= MAX_ATTEMPTS:
		_recharge_from = now
		return
	var gained := int((now - _recharge_from) / _recharge_seconds())
	if gained > 0:
		attempts = mini(MAX_ATTEMPTS, attempts + gained)
		_recharge_from = now if attempts >= MAX_ATTEMPTS else _recharge_from + gained * _recharge_seconds()
		changed.emit()


## Segundos hasta el siguiente intento (0 si están llenos).
func next_attempt_in() -> float:
	refresh_attempts()
	if attempts >= MAX_ATTEMPTS:
		return 0.0
	return maxf(0.0, _recharge_seconds() - (Saves.now() - _recharge_from))


func consume_attempt() -> bool:
	refresh_attempts()
	if attempts <= 0:
		return false
	if attempts >= MAX_ATTEMPTS:
		_recharge_from = Saves.now()
	attempts -= 1
	changed.emit()
	return true


## Reserva de intentos gratis según el nivel de cuenta (se llena cada 12 h; lo que no se usa no se acumula).
func reserve_size() -> int:
	return RESERVE.get(Shop.tier(), 0)


func _roll_reserve() -> void:
	if Saves.now() - _reserve_since >= RESERVE_WINDOW:
		_reserve_since = Saves.now()
		_reserve_used = 0


func reserve_left() -> int:
	_roll_reserve()
	return maxi(0, reserve_size() - _reserve_used)


## Segundos hasta que la reserva se vuelve a llenar.
func reserve_refills_in() -> float:
	return maxf(0.0, RESERVE_WINDOW - (Saves.now() - _reserve_since))


func can_use_reserve() -> bool:
	return attempts < MAX_ATTEMPTS and reserve_left() > 0


## Rellena los intentos hasta el máximo sacando de la reserva.
func use_reserve() -> int:
	if not can_use_reserve():
		return 0
	var n := mini(MAX_ATTEMPTS - attempts, reserve_left())
	_reserve_used += n
	attempts += n
	if attempts >= MAX_ATTEMPTS:
		_recharge_from = Saves.now()
	changed.emit()
	return n


## Vídeo = +1 intento. Para todos los niveles de cuenta y sin límite.
func can_video_refill() -> bool:
	return attempts < MAX_ATTEMPTS and Shop.available()


func video_refill() -> bool:
	if not can_video_refill():
		return false
	return Shop.show_rewarded(_video_reward)


func _video_reward() -> void:
	refresh_attempts()
	if attempts < MAX_ATTEMPTS:
		attempts += 1
		if attempts >= MAX_ATTEMPTS:
			_recharge_from = Saves.now()
		changed.emit()


func refill_attempts() -> void:
	attempts = MAX_ATTEMPTS
	_recharge_from = Saves.now()
	changed.emit()


# --- Niveles ---------------------------------------------------------------------

func is_unlocked(level: int) -> bool:
	return Game.mine_depth() >= UNLOCK_DEPTH.get(level, 99)


func is_playable(level: int) -> bool:
	return PLAYABLE.has(level) and is_unlocked(level) and previous_done(level) and (level != 5 or gea_ready())


## Los niveles se abren en orden: hay que superar antes el anterior (el prestige no lo borra).
func previous_done(level: int) -> bool:
	return level <= 1 or completed.has(level - 1)


func gea_ready() -> bool:
	return Workshop.rescued >= GEA_RESCUES


## Mina nueva (prestige): las vetas de todas las expediciones vuelven a estar por cobrar.
func new_mine() -> void:
	veins = []
	changed.emit()


func can_sweep(level: int) -> bool:
	return SWEEP_GEODES.has(level) and completed.has(level) and is_playable(level)


## Geodas de un barrido: las del nivel y una más por cada 3 niveles de la perforadora de Ada.
func sweep_geodes(level: int) -> int:
	var drill := 0
	for part in Workshop.DRILL:
		drill += Workshop.drill_level(part)
	return int(SWEEP_GEODES.get(level, 0)) + drill / 3


## Hace el barrido (gasta un intento). Devuelve el botín ({} si no se pudo).
func sweep(level: int) -> Dictionary:
	if not can_sweep(level) or not consume_attempt():
		return {}
	var r := {"level": level, "geodes": sweep_geodes(level), "gold": gold_per_nugget() * SWEEP_NUGGETS * Shop.reward_free_mult(),
		"selene": Selene.is_night(Saves.now()), "credit": 0, "found": 0}
	if r.selene:
		r.geodes *= Selene.GEODE_MULT
	if Workshop.elva_freed:  # tras Gea, Ada encuentra a uno de los que faltan
		r.found = Workshop.free_found(1)
	elif level == 2:  # rompe una jaula de las cavernas
		r.credit = DescentRun.CAGE_CREDIT
		Workshop.add_key_credit(r.credit)
	r.rumbo = Workshop.rumbo_geodes(level, true)
	r.mineral = Workshop.roll_mineral(level, true)
	Game.earn(r.gold)
	geodes += r.geodes + r.rumbo
	changed.emit()
	run_finished.emit(level, true, 0)
	Saves.save_game()
	return r


## Geodas de la veta nueva que da ganar 'level' en esta mina (0 si ya se cobró).
func vein_bonus(level: int) -> int:
	return 0 if veins.has(level) else int(VEIN_GEODES.get(level, 0))


## Final de una expedición: suma el botín y guarda el récord.
## Devuelve las geodas de la veta nueva (si fue la primera victoria en este nivel en esta mina).
func finish(level: int, won: bool, gold: float, found_geodes: int, depth_m: int) -> int:
	if gold > 0.0:
		Game.earn(gold)
	var vein := vein_bonus(level) if won else 0
	if vein > 0:
		veins.append(level)
	geodes += found_geodes + vein
	best_depth[level] = maxi(int(best_depth.get(level, 0)), depth_m)
	if won and not completed.has(level):
		completed.append(level)
	changed.emit()
	run_finished.emit(level, won, depth_m)
	return vein


# --- Guardado ----------------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {"attempts": attempts, "recharge_from": _recharge_from, "geodes": geodes,
		"best_depth": best_depth, "completed": completed, "veins": veins,
		"reserve_used": _reserve_used, "reserve_since": _reserve_since}


func load_save_data(data: Dictionary) -> void:
	reset()
	attempts = clampi(int(data.get("attempts", MAX_ATTEMPTS)), 0, MAX_ATTEMPTS)
	_recharge_from = minf(float(data.get("recharge_from", Saves.now())), Saves.now())  # sin trampas de reloj
	geodes = maxi(0, int(data.get("geodes", 0)))
	_reserve_used = maxi(0, int(data.get("reserve_used", 0)))
	_reserve_since = minf(float(data.get("reserve_since", Saves.now())), Saves.now())
	for k in data.get("best_depth", {}):
		best_depth[int(k)] = int(data.best_depth[k])  # JSON guarda las claves como texto
	for n in data.get("completed", []):
		completed.append(int(n))
	for n in data.get("veins", []):
		veins.append(int(n))
	refresh_attempts()
	changed.emit()
