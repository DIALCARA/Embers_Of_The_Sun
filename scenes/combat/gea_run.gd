class_name GeaRun
extends RefCounted
## Lógica del nivel 5 de la Tierra: la cámara de Gea, POR TURNOS (sin dibujo, para poder probarla).
## No se gana dañando a Gea: se gana RESCATANDO bajo su fuego (docs/lore.md → Gea y su culpa).
##   - La excavadora está en uno de LANES carriles al fondo de la cámara. Cada toque es un turno:
##     moverse un carril, o quedarse (si hay una jaula en tu carril, la vas abriendo; si no, enfrías).
##   - Gea ataca: raíces que caen en un carril, temblores que dejan un solo hueco y brazos de roca que
##     barren dos carriles. Cada ataque lleva su cuenta atrás: el número es cuántos turnos te quedan.
##   - Abrir jaulas calienta la perforadora (como en la bajada): si se pasa, te cuesta un corazón.
##   - Cada liberado baja la furia de Gea; con TO_FREE liberados, Gea cede (gana el jugador).

signal attack_warned(attack: Dictionary)
signal attack_struck(attack: Dictionary)
signal hit(lane: int, absorbed: bool)
signal freed(lane: int, count: int)
signal phase_changed(phase: int)
signal overheated
signal finished(won: bool)

const LANES := 5
const TO_FREE := 6
const INTERVAL := [3, 2, 2]   ## turnos entre ataques en cada fase
const WARN := 2               ## turnos de aviso de una raíz o un brazo
const QUAKE_WARN := 3         ## el temblor avisa uno más (hay que llegar al hueco)
const CAGE_DELAY := 2
const BASE_HEAT := 100.0
const FREE_HEAT := 16.0       ## por turno abriendo una jaula
const COOL_MOVE := 6.0
const COOL_WAIT := 20.0

var power: int
var hearts: int
var max_hearts: int
var shields: int
var lane := 2
var freed_count := 0
var phase := 1
var attacks: Array = []     ## {lanes: Array, kind, t (turnos que faltan)}
var cages: Array = []       ## {lane, progress (0..1)}
var broca := 0              ## perforadora del taller
var motor := 0
var heat := 0.0
var units := 0.0            ## botín (oro = units x Combat.gold_per_nugget)
var state := "playing"
var turn := 0
var time := 0.0             ## solo para animar (lo avanza la pantalla)

var _rng := RandomNumberGenerator.new()
var _attack_timer := 2
var _cage_timer := 1


func _init(p_power: int, p_hearts: int, p_shields: int, seed := 0) -> void:
	power = p_power
	hearts = p_hearts
	max_hearts = p_hearts
	shields = p_shields
	if seed != 0:
		_rng.seed = seed
	else:
		_rng.randomize()
	_spawn_cage()


func setup_from_workshop() -> void:
	broca = Workshop.drill_level("broca")
	motor = Workshop.drill_level("motor")


## 0..1: lo que le queda de furia a Gea.
func fury() -> float:
	return 1.0 - float(freed_count) / TO_FREE


## Turnos que hace falta quedarse junto a una jaula para liberar al Hundido (broca y potencia ayudan).
func free_turns() -> int:
	return clampi(4 - broca / 2 - power / 300, 2, 4)


func max_heat() -> float:
	return BASE_HEAT + 10.0 * motor


func heat_frac() -> float:
	return clampf(heat / max_heat(), 0.0, 1.0)


func heat_mult() -> float:
	return maxf(0.4, 1.0 - 0.08 * broca)


func cage_at(l: int) -> int:
	for i in cages.size():
		if cages[i].lane == l:
			return i
	return -1


## Turnos hasta el próximo golpe en un carril (0 = ninguno avisado).
func danger(l: int) -> int:
	var best := 0
	for a in attacks:
		if a.lanes.has(l) and (best == 0 or a.t < best):
			best = a.t
	return best


## El jugador toca un carril: si es el suyo, se queda (abre la jaula o enfría); si no, va uno hacia allí.
func act(target: int) -> bool:
	if state != "playing":
		return false
	target = clampi(target, 0, LANES - 1)
	if target == lane:
		var ci := cage_at(lane)
		if ci >= 0:
			heat += FREE_HEAT * heat_mult()
			cages[ci].progress += 1.0 / free_turns()
			if cages[ci].progress >= 0.999:
				cages.remove_at(ci)
				freed_count += 1
				units += 5.0
				freed.emit(lane, freed_count)
		else:
			heat = maxf(0.0, heat - COOL_WAIT - 4.0 * motor)
	else:
		lane += signi(target - lane)
		heat = maxf(0.0, heat - COOL_MOVE)
	_end_turn()
	return true


func _end_turn() -> void:
	turn += 1
	for a in attacks.duplicate():
		a.t -= 1
		if a.t <= 0:
			attacks.erase(a)
			attack_struck.emit(a)
			if a.lanes.has(lane):
				_take_hit()
	if state != "playing":
		return
	if heat >= max_heat():
		heat = max_heat() * 0.5
		overheated.emit()
		_take_hit()
	var new_phase := 1 + int(freed_count >= 2) + int(freed_count >= 4)
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)
	if freed_count >= TO_FREE:
		state = "won"
		finished.emit(true)
		return
	_attack_timer -= 1
	if _attack_timer <= 0:
		_attack_timer = INTERVAL[phase - 1]
		_launch()
	var wanted := 1 if phase < 3 else 2
	if cages.size() < wanted and freed_count + cages.size() < TO_FREE:
		_cage_timer -= 1
		if _cage_timer <= 0:
			_cage_timer = CAGE_DELAY
			_spawn_cage()


func _spawn_cage() -> void:
	var free_lanes := range(LANES).filter(func(l): return l != lane and cage_at(l) < 0)
	if not free_lanes.is_empty():
		cages.append({"lane": free_lanes[_rng.randi_range(0, free_lanes.size() - 1)], "progress": 0.0})


## Elige el ataque según la fase. Nunca tapa todos los carriles y siempre se puede esquivar a tiempo.
func _launch() -> void:
	var roll := _rng.randf()
	var a := {"t": WARN}
	if phase >= 2 and roll < 0.3:
		var lo := maxi(0, lane - 2)
		var hi := mini(LANES - 1, lane + 2)
		var gap := _rng.randi_range(lo, hi)  # temblor: todo menos un hueco que se alcanza a tiempo
		a.kind = "quake"
		a.lanes = range(LANES).filter(func(l): return l != gap)
		a.t = QUAKE_WARN
	elif phase >= 3 and roll < 0.6:
		var l0 := _rng.randi_range(0, LANES - 2)  # brazo de roca: dos carriles
		a.kind = "arm"
		a.lanes = [l0, l0 + 1]
	else:
		var target := lane if _rng.randf() < 0.6 else _rng.randi_range(0, LANES - 1)  # raíz: apunta a ti
		a.kind = "root"
		a.lanes = [target]
	attacks.append(a)
	attack_warned.emit(a)


func _take_hit() -> void:
	if state != "playing":
		return
	var absorbed := shields > 0
	if absorbed:
		shields -= 1
	else:
		hearts -= 1
	hit.emit(lane, absorbed)
	if hearts <= 0:
		state = "lost"
		finished.emit(false)


## Oro y geodas: cada liberado da botín; si Gea cede, premio grande y geodas extra.
func rewards(gold_per_unit: float) -> Dictionary:
	var won := state == "won"
	var gold := units * gold_per_unit * (1.0 if won else 0.5)
	if won:
		gold += gold_per_unit * 40.0
	return {"gold": gold, "geodes": freed_count + (6 if won else 0), "depth": 0, "won": won, "freed": freed_count}
