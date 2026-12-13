class_name DescentRun
extends RefCounted
## La bajada: niveles 1 a 4 de la Tierra, POR TURNOS (sin dibujo, para poder probarla).
##   - Mapa de rutas: el nivel es una serie de pasos; en cada uno eliges la siguiente sala entre 2 o 3
##     (geodas, veta de oro, derrumbe, fragua, jaula…). La última es siempre la cámara.
##   - Cada sala es una cuadrícula pequeña: tocas una casilla junto a la excavadora y cava (un golpe =
##     un turno). Nada se mueve hasta que actúas. Solo hacia los lados y hacia abajo (subir, solo para
##     cortar una raíz); no hay callejones sin salida (_no_dead_ends). Llegar a la última fila te saca.
##   - Calor: cada golpe calienta (la roca más); moverse por el túnel o esperar enfría. Si pasa del
##     máximo, la perforadora se atasca: pierdes un corazón (o un escudo) y baja a la mitad.
##     Una geoda cavada muy caliente se agrieta (se pierde).
##   - Cada nivel tiene su peligro: raíces que te persiguen (1), Hundidos que patrullan y jaulas (2),
##     cristales que caen (3) y magma que se extiende por tus túneles (4).
##   - El taller cuenta: broca (menos golpes y menos calor), motor (aguanta y enfría más), blindaje
##     (escudos y corazones), Ferra (potencia y escudos), Bram (pico), Nita (dinamita), Ada (ves más filas).
## Coordenadas de sala: x = columna (0..COLS-1), y = fila (0 = entrada, ROWS-1 = salida).

signal room_started(kind: String)
signal room_cleared(kind: String)
signal forged                             ## pasaste por una fragua: enfría y cura
signal collected(cell: Vector2i, kind: int, units: float)
signal dug(cell: Vector2i, kind: int)
signal tapped(cell: Vector2i, kind: int)  ## golpe que aún no rompe el bloque
signal hit(where: Vector2i, absorbed: bool)
signal overheated(where: Vector2i)
signal finished(won: bool)
signal cage_freed(cell: Vector2i)         ## liberaste a un Hundido atrapado en raíces
signal geode_lost(cell: Vector2i)         ## nivel 3: un cristal te golpeó y rompió una geoda
signal geode_cracked(cell: Vector2i)      ## la cavaste demasiado caliente
signal root_killed(cell: Vector2i)
signal blast(center: Vector2i)            ## dinamita de Nita
signal fall_landed(cell: Vector2i)

enum { EMPTY, DIRT, ROCK, GOLD, GEODE, CRYSTAL, BASALT, LAVA, CAGE }

const COLS := 7
const ROWS := 9
const METERS_PER_ROW := 4

## Por nivel: pasos del mapa antes de la cámara, capa de la mina (colores), salas posibles,
## peligro propio, densidad de geodas, a qué fracción del calor máximo se agrietan las geodas…
const CONFIG := {
	1: {"steps": 3, "layer": 0, "pool": ["geodas", "veta", "derrumbe", "fragua"], "hazard": "roots",
		"geodes": 1.0, "rock": 0.22, "hot": 0.75},
	2: {"steps": 4, "layer": 1, "pool": ["geodas", "veta", "derrumbe", "fragua", "jaula", "jaula"], "hazard": "sunken",
		"geodes": 1.2, "rock": 0.26, "hot": 0.75, "cages": true},
	3: {"steps": 4, "layer": 2, "pool": ["geodas", "geodas", "veta", "derrumbe", "fragua"], "hazard": "crystals",
		"geodes": 2.2, "rock": 0.26, "hot": 0.5, "geode_goal": 8},
	4: {"steps": 4, "layer": 3, "pool": ["geodas", "veta", "derrumbe", "fragua", "fragua"], "hazard": "magma",
		"geodes": 1.5, "rock": 0.3, "hot": 0.75},
}
const CAGE_CREDIT := 3        ## geodas de llave adelantadas por cada Hundido liberado en el nivel 2
const GEODE_GOAL_BONUS := 5   ## nivel 3: el encargo de Ferra (llegar con N geodas)

## Golpes que aguanta cada bloque (con potencia 1 por golpe) y calor que da cada golpe.
const HP := {DIRT: 1.0, GOLD: 1.0, GEODE: 2.0, CRYSTAL: 2.0, ROCK: 3.0, CAGE: 3.0, LAVA: 2.0}
const HEAT := {DIRT: 6.0, GOLD: 7.0, GEODE: 7.0, CRYSTAL: 8.0, ROCK: 8.0, CAGE: 8.0, LAVA: 18.0}  ## el magma se puede apartar, pero quema
const UNITS := {GOLD: 2.0, CRYSTAL: 1.5}
const BASE_HEAT := 100.0
const COOL_TURN := 2.0        ## enfría en cada turno, hagas lo que hagas
const COOL_MOVE := 4.0        ## de más, si te mueves por un túnel ya abierto
const COOL_WAIT := 18.0       ## de más, si esperas (y +4 por nivel del motor)
const COOL_ROOM := 20.0       ## entre sala y sala
const ROOT_HEAT := 5.0
const LAVA_HEAT := 8.0        ## por turno al lado del magma
const ROOT_EVERY := 2         ## las raíces avanzan una casilla cada 2 turnos
const FALL_WARN := 3          ## turnos de aviso antes de que caiga un cristal / una roca
const SPREAD_EVERY := 3       ## el magma se extiende cada 3 turnos
const LAVA_MAX := 10
const ROOM_UNITS := 4.0       ## botín por cada sala superada
const WIN_UNITS := 20.0       ## y por llegar a la cámara
const CAGES_AFTER_GEA := true ## tras Gea hay jaulas en todos los niveles

## Nombre y descripción de cada tipo de sala (en español; se traducen al mostrarlos).
const ROOMS := {
	"geodas": {"name": "Geodas", "desc": "Muchas geodas"},
	"veta": {"name": "Veta de oro", "desc": "Mucho oro"},
	"derrumbe": {"name": "Derrumbe", "desc": "Caen rocas, botín doble"},
	"fragua": {"name": "Fragua", "desc": "Enfría y cura un corazón"},
	"jaula": {"name": "Jaula", "desc": "Un Hundido atrapado"},
	"camara": {"name": "La cámara", "desc": "El final del nivel"},
}

var level := 1
var cfg: Dictionary = CONFIG[1]
var power: int
var hearts: int
var max_hearts: int
var shields: int
var state := "map"            ## map / room / won / lost / left (volviste por tu cuenta)
var time := 0.0               ## solo para animar (lo avanza la pantalla)
var turn := 0                 ## turnos en la sala actual
var turns_total := 0
var units := 0.0              ## botín en "pepitas" (el oro real lo calcula Combat.gold_per_nugget)
var geodes := 0
var geodes_lost := 0
var cracked := 0
var cages_freed := 0
var sunken_met := 0
var after_gea := false

# Taller (DescentLevel los rellena con setup_from_workshop; las pruebas, a mano)
var broca := 0
var motor := 0
var vision := 3               ## filas que ves por debajo de la excavadora (Ada)
var pick_uses := 1            ## Bram: rompe un bloque de un golpe y sin calor
var dyn_uses := 1             ## Nita: rompe todo alrededor (3x3) sin calor
var pick_armed := false
var heat := 0.0

# Mapa
var layers: Array = []        ## [paso] -> Array de tipos de sala
var step_i := 0               ## paso que toca elegir / que se está jugando
var node := -1                ## sala elegida en el paso anterior (-1 = aún ninguna)
var path: Array = []          ## índices elegidos en cada paso
var room_kind := ""

# Sala
var grid: Array = []          ## [fila] -> PackedInt32Array
var player := Vector2i(3, 0)
var facing := Vector2i(0, 1)
var _hp := {}                 ## golpes que le faltan a los bloques empezados
var roots: Array = []         ## {pos: Vector2i, wait: int}
var sunken: Array = []        ## {pos: Vector2i, dir: int}
var falls: Array = []         ## {col: int, t: int}
var lava_next: Array = []     ## casillas a las que se extenderá el magma en el próximo turno
var _fall_timer := 0
var _lava_timer := 0

var _rng := RandomNumberGenerator.new()


func _init(p_power: int, p_hearts: int, p_shields: int, seed := 0, p_level := 1) -> void:
	level = p_level if CONFIG.has(p_level) else 1
	cfg = CONFIG[level]
	power = p_power
	hearts = p_hearts
	max_hearts = p_hearts
	shields = p_shields
	if seed != 0:
		_rng.seed = seed
	else:
		_rng.randomize()
	_make_map()


## Lee del taller la perforadora y lo que aporta cada miembro de la cuadrilla.
func setup_from_workshop() -> void:
	broca = Workshop.drill_level("broca")
	motor = Workshop.drill_level("motor")
	vision = 3 + Workshop.level("ada")
	pick_uses = 1 + Workshop.level("bram") / 2
	dyn_uses = 1 + Workshop.level("nita") / 2
	after_gea = Workshop.elva_freed and Workshop.rescued < Workshop.SUNKEN_MAX
	if after_gea and level != 2:
		_add_cage_rooms()


# --- Taller -> números ------------------------------------------------------------

func max_heat() -> float:
	return BASE_HEAT + 10.0 * motor


func heat_mult() -> float:
	return maxf(0.4, 1.0 - 0.08 * broca)


## Daño de cada golpe: la broca y la potencia de la mina (Ferra la sube) rompen con menos golpes.
func dig_power() -> float:
	return (1.0 + 0.25 * broca) * (1.0 + power / 400.0)


func wait_cool() -> float:
	return COOL_WAIT + 4.0 * motor


## Calor a partir del cual una geoda se agrieta al cavarla.
func hot_at() -> float:
	return max_heat() * float(cfg.hot)


func heat_frac() -> float:
	return clampf(heat / max_heat(), 0.0, 1.0)


## Golpes que le faltan a un bloque.
func taps_left(c: Vector2i) -> int:
	var k := cell(c)
	if not HP.has(k):
		return 0
	var hp: float = _hp.get(c, float(HP[k]))
	return maxi(1, ceili(hp / dig_power() - 0.001))


func geode_goal() -> int:
	return cfg.get("geode_goal", 0)


## Tras vencer a Gea, la orden de atacar desaparece.
static func sunken_calm() -> bool:
	return Workshop.elva_freed


# --- Mapa ------------------------------------------------------------------------------

func _make_map() -> void:
	layers = []
	var pool: Array = cfg.pool
	for i in int(cfg.steps):
		var n := 2 if i == 0 else _rng.randi_range(2, 3)
		var layer: Array = []
		var tries := 0
		while layer.size() < n and tries < 50:
			tries += 1
			var k: String = pool[_rng.randi_range(0, pool.size() - 1)]
			if layer.has(k) or (k == "fragua" and i == 0):
				continue
			layer.append(k)
		layers.append(layer)
	layers.append(["camara"])
	step_i = 0
	node = -1
	path = []
	state = "map"


## Tras Gea: en cada paso, una de las salas pasa a ser una jaula (si no la hay ya).
func _add_cage_rooms() -> void:
	for i in layers.size() - 1:
		if not layers[i].has("jaula") and _rng.randf() < 0.6:
			var j := _rng.randi_range(0, layers[i].size() - 1)
			if layers[i][j] != "fragua":
				layers[i][j] = "jaula"


func steps() -> int:
	return layers.size()


## ¿Se puede ir de la sala 'from' (paso i-1) a la 'to' (paso i)?
func linked(i: int, from: int, to: int) -> bool:
	if i <= 0 or from < 0:
		return true
	var n: int = layers[i - 1].size()
	var m: int = layers[i].size()
	if n <= 1 or m <= 1:
		return true
	var at := float(from) * (m - 1) / (n - 1)
	return absf(to - at) <= 1.0


func reachable(k: int) -> bool:
	return state == "map" and step_i < layers.size() and k >= 0 and k < layers[step_i].size() and linked(step_i, node, k)


## Elige la siguiente sala del mapa.
func choose(k: int) -> bool:
	if not reachable(k):
		return false
	node = k
	path.append(k)
	room_kind = layers[step_i][k]
	if room_kind == "fragua":
		heat = 0.0
		hearts = mini(max_hearts, hearts + 1)
		forged.emit()
		step_i += 1
		return true
	_make_room(room_kind)
	state = "room"
	room_started.emit(room_kind)
	return true


# --- Sala --------------------------------------------------------------------------------

func cell(c: Vector2i) -> int:
	if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS or grid.is_empty():
		return BASALT
	return grid[c.y][c.x]


func set_cell(c: Vector2i, kind: int) -> void:
	if c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS:
		grid[c.y][c.x] = kind


func in_room(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS


## ¿Se ve esta fila? (más abajo de lo que alcanza Ada, solo se ve que hay roca)
func visible(c: Vector2i) -> bool:
	return c.y <= player.y + vision


func is_last_room() -> bool:
	return room_kind == "camara"


func _make_room(kind: String) -> void:
	grid = []
	_hp = {}
	roots = []
	sunken = []
	falls = []
	lava_next = []
	turn = 0
	pick_armed = false
	player = Vector2i(COLS / 2, 0)
	facing = Vector2i(0, 1)
	var geo: float = cfg.geodes * (2.5 if kind == "geodas" else 2.0 if kind == "derrumbe" else 1.0)
	var gold := 0.25 if kind == "veta" else 0.16 if kind == "derrumbe" else 0.08
	var rock: float = cfg.rock + (0.15 if kind == "derrumbe" or kind == "camara" else 0.0)
	for y in ROWS:
		var r := PackedInt32Array()
		r.resize(COLS)
		r.fill(DIRT)
		if y == ROWS - 1:  # la salida: abierta
			r.fill(EMPTY)
		if y == 0:  # la entrada: tierra, con la excavadora en medio
			r[player.x] = EMPTY
		if y == 0 or y == ROWS - 1:
			grid.append(r)
			continue
		var basalt := 0
		for x in COLS:
			var h := _rng.randf()
			var t := DIRT
			var g := 0.035 * geo
			if y > 1 and basalt < 2 and _rng.randf() < 0.06:
				t = BASALT
				basalt += 1
			elif h < g:
				t = GEODE
			elif h < g + gold:
				t = GOLD
			elif level == 3 and h < g + gold + 0.06:
				t = CRYSTAL
			elif h < g + gold + 0.06 + rock:
				t = ROCK
			elif h > 0.97:
				t = EMPTY
			r[x] = t
		grid.append(r)
	match String(cfg.hazard):
		"roots":
			for i in (2 if kind == "camara" else 1):
				_place_root(_rng.randi_range(3, ROWS - 3))
		"sunken":
			_gallery(_rng.randi_range(3, 4))
			if step_i >= 2:
				_gallery(_rng.randi_range(6, ROWS - 2))
		"crystals":
			_fall_timer = 2
		"magma":
			for i in (1 if step_i == 0 else 2):
				_lava_source(_rng.randi_range(3, ROWS - 3))
			_lava_timer = SPREAD_EVERY
	if level == 4 and step_i >= 2:
		_gallery(_rng.randi_range(4, ROWS - 3))  # en el magma también patrulla algún Hundido
	if kind == "derrumbe":
		_fall_timer = 3
	if kind == "jaula" or (cfg.get("cages", false) and kind != "camara" and _rng.randf() < 0.4):
		var cy := _rng.randi_range(3, ROWS - 3)
		_place_cage(cy)
		if kind == "jaula" and level == 2:
			_place_cage(mini(ROWS - 2, cy + 2))
	if kind == "camara":  # la cámara: oro esperando al fondo
		for x in [1, 3, 5]:
			set_cell(Vector2i(x, ROWS - 2), GOLD)
	_ensure_path()
	_no_dead_ends()


## Una jaula en esa fila, en un bloque (nunca en una galería ni sobre el magma).
func _place_cage(y: int) -> void:
	var opts: Array = range(COLS).filter(func(x): return cell(Vector2i(x, y)) != EMPTY and cell(Vector2i(x, y)) != LAVA)
	if not opts.is_empty():
		set_cell(Vector2i(opts[_rng.randi_range(0, opts.size() - 1)], y), CAGE)


func _place_root(y: int) -> void:
	var x := _rng.randi_range(0, COLS - 1)
	set_cell(Vector2i(x, y), EMPTY)
	roots.append({"pos": Vector2i(x, y), "wait": ROOT_EVERY})


## Una galería (fila abierta de 4 o 5 casillas) con un Hundido que va y viene.
func _gallery(y: int) -> void:
	var len := _rng.randi_range(4, 5)
	var x0 := _rng.randi_range(0, COLS - len)
	for x in range(x0, x0 + len):
		set_cell(Vector2i(x, y), EMPTY)
	sunken.append({"pos": Vector2i(x0 + _rng.randi_range(0, len - 1), y), "dir": 1 if _rng.randf() > 0.5 else -1})


func _lava_source(y: int) -> void:
	var x := _rng.randi_range(0, COLS - 1)
	set_cell(Vector2i(x, y), LAVA)
	var side := Vector2i(x + (1 if x < COLS - 1 else -1), y)
	set_cell(side, EMPTY)  # un hueco por el que empieza a correr


## Sin callejones sin salida: desde cualquier casilla se llega a la salida yendo de lado y hacia abajo.
## Donde el basalto cierra un hueco, el de debajo pasa a ser roca (que sí se cava).
func _no_dead_ends() -> void:
	for y in range(ROWS - 2, -1, -1):
		for x in COLS:
			var c := Vector2i(x, y)
			if cell(c) == BASALT or reaches_exit_down(c):
				continue
			for xx in COLS:  # abre el basalto de debajo de su tramo de fila
				var b := Vector2i(xx, y + 1)
				if cell(b) == BASALT and cell(Vector2i(xx, y)) != BASALT:
					set_cell(b, ROCK)
					if reaches_exit_down(c):
						break


## Que siempre haya camino de la entrada a la salida (el basalto y el magma no se cavan).
func _ensure_path() -> void:
	if _reaches_exit():
		return
	for y in ROWS:
		for x in COLS:
			if grid[y][x] == BASALT:
				grid[y][x] = ROCK
	if not _reaches_exit():
		for y in ROWS:
			for x in COLS:
				if grid[y][x] == LAVA:
					grid[y][x] = ROCK


func _reaches_exit() -> bool:
	var seen := {player: true}
	var todo: Array = [player]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c.y == ROWS - 1:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
			var n := c + d
			if in_room(n) and not seen.has(n) and cell(n) != BASALT and cell(n) != LAVA:
				seen[n] = true
				todo.append(n)
	return false


# --- Turnos ----------------------------------------------------------------------------------

## Dirección (una casilla) hacia la que lleva tocar 'target': la de mayor distancia; en empate, de lado.
func dir_to(target: Vector2i) -> Vector2i:
	var d := target - player
	if d == Vector2i.ZERO:
		return Vector2i.ZERO
	if absi(d.y) > absi(d.x):
		return Vector2i(0, signi(d.y))
	return Vector2i(signi(d.x), 0)


## ¿Hacer algo en la casilla de al lado 'n' sirve? (para resaltar dónde se puede tocar)
func can_act(n: Vector2i) -> bool:
	if state != "room" or not in_room(n) or (n - player).length_squared() != 1:
		return false
	if _root_at(n) >= 0:
		return true
	if _sunken_at(n) >= 0:
		return false
	if n.y < player.y:  # no se sube: lo que dejas atrás, atrás se queda
		return false
	return cell(n) != BASALT


## ¿Hay camino a la salida desde 'from' yendo solo de lado y hacia abajo? (el basalto es lo único que
## no se cava; los Hundidos se mueven y el magma se puede apartar)
func reaches_exit_down(from: Vector2i) -> bool:
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if c.y >= ROWS - 1:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n := c + d
			if in_room(n) and not seen.has(n) and cell(n) != BASALT:
				seen[n] = true
				todo.append(n)
	return false


## El jugador toca una casilla: la excavadora cava / se mueve una casilla hacia allí (1 turno).
## Devuelve false si no pasó nada (no gasta turno).
func act(target: Vector2i) -> bool:
	if state != "room":
		return false
	var d := dir_to(target)
	if d == Vector2i.ZERO:
		return false
	var n := player + d
	if not can_act(n):
		return false
	facing = d
	var ri := _root_at(n)
	if ri >= 0:  # cortar una raíz
		roots.remove_at(ri)
		units += 1.0
		_heat_up(ROOT_HEAT)
		root_killed.emit(n)
	elif cell(n) == EMPTY:
		player = n
		heat = maxf(0.0, heat - COOL_MOVE)
	else:
		_dig(n)
	_end_turn()
	return true


## Esperar un turno: enfría (los peligros avanzan igual).
func wait() -> bool:
	if state != "room":
		return false
	heat = maxf(0.0, heat - wait_cool())
	_end_turn()
	return true


## Pico de Bram: el siguiente golpe rompe el bloque entero y sin calor.
func arm_pick() -> bool:
	if state != "room" or pick_uses <= 0 or pick_armed:
		return false
	pick_armed = true
	return true


## Dinamita de Nita: rompe todo lo que rodea a la excavadora (3x3), sin calor. Gasta un turno.
func dynamite() -> bool:
	if state != "room" or dyn_uses <= 0:
		return false
	dyn_uses -= 1
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := player + Vector2i(dx, dy)
			if c == player or not in_room(c):
				continue
			var ri := _root_at(c)
			if ri >= 0:
				roots.remove_at(ri)
				units += 1.0
			var k := cell(c)
			if HP.has(k):
				_break(c, k)
	blast.emit(player)
	_end_turn()
	return true


func _dig(n: Vector2i) -> void:
	var k := cell(n)
	if pick_armed:
		pick_armed = false
		pick_uses -= 1
		_break(n, k)
		player = n
		return
	var hp: float = _hp.get(n, float(HP[k])) - dig_power()
	_heat_up(float(HEAT[k]))
	if hp > 0.001:
		_hp[n] = hp
		tapped.emit(n, k)
		return
	_break(n, k)
	player = n


func _break(c: Vector2i, kind: int) -> void:
	_hp.erase(c)
	set_cell(c, EMPTY)
	dug.emit(c, kind)
	match kind:
		GEODE:
			if heat >= hot_at():
				cracked += 1
				geode_cracked.emit(c)
			else:
				geodes += 1
				collected.emit(c, kind, 0.0)
		CAGE:
			cages_freed += 1
			units += 3.0
			cage_freed.emit(c)
		GOLD, CRYSTAL:
			var gain: float = UNITS[kind] * (1.5 if room_kind == "derrumbe" else 1.0)
			units += gain
			collected.emit(c, kind, gain)


func _heat_up(amount: float) -> void:
	heat += amount * heat_mult()


func _end_turn() -> void:
	turn += 1
	turns_total += 1
	heat = maxf(0.0, heat - COOL_TURN)
	_step_roots()
	_step_sunken()
	_step_falls()
	_step_lava()
	if state != "room":
		return
	if heat >= max_heat():
		heat = max_heat() * 0.5
		overheated.emit(player)
		_take_hit(player)
	if state == "room" and player.y >= ROWS - 1:
		_clear_room()


func _clear_room() -> void:
	units += ROOM_UNITS
	room_cleared.emit(room_kind)
	if room_kind == "camara":
		state = "won"
		finished.emit(true)
		return
	step_i += 1
	heat = maxf(0.0, heat - COOL_ROOM)
	state = "map"


func _take_hit(where: Vector2i) -> void:
	if state != "room":
		return
	var absorbed := shields > 0
	if absorbed:
		shields -= 1
	else:
		hearts -= 1
	hit.emit(where, absorbed)
	if hearts <= 0:
		state = "lost"
		finished.emit(false)


## Volver a la superficie por tu cuenta: te llevas todo lo que lleves (pero no cuenta como superado).
func retreat() -> void:
	if state == "won" or state == "lost" or state == "left":
		return
	state = "left"
	finished.emit(false)


# --- Peligros ----------------------------------------------------------------------------------

func _root_at(c: Vector2i) -> int:
	for i in roots.size():
		if roots[i].pos == c:
			return i
	return -1


func _sunken_at(c: Vector2i) -> int:
	for i in sunken.size():
		if sunken[i].pos == c:
			return i
	return -1


## Raíces (nivel 1): cada ROOT_EVERY turnos avanzan una casilla hacia ti, comiéndose la tierra.
func _step_roots() -> void:
	for rt in roots.duplicate():
		rt.wait -= 1
		if rt.wait > 0:
			continue
		rt.wait = ROOT_EVERY
		var next := root_next(rt)
		if next == player:
			roots.erase(rt)
			_take_hit(player)
		elif next != rt.pos:
			if cell(next) == DIRT:
				set_cell(next, EMPTY)
			rt.pos = next


## Siguiente casilla de una raíz (la que más la acerca a ti por tierra o túnel).
func root_next(rt: Dictionary) -> Vector2i:
	var best: Vector2i = rt.pos
	var best_d := _dist(rt.pos, player)
	for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		var n: Vector2i = rt.pos + d
		if not in_room(n) or _root_at(n) >= 0 or _sunken_at(n) >= 0:
			continue
		if n != player and cell(n) != EMPTY and cell(n) != DIRT:
			continue
		var dd := _dist(n, player)
		if dd < best_d:
			best = n
			best_d = dd
	return best


static func _dist(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Hundidos (nivel 2): van y vienen por su galería, una casilla por turno.
func _step_sunken() -> void:
	for k in sunken.duplicate():
		var n: Vector2i = k.pos + Vector2i(k.dir, 0)
		if n == player:
			_meet_sunken(k)
			continue
		if not in_room(n) or cell(n) != EMPTY or _root_at(n) >= 0 or _sunken_at(n) >= 0:
			k.dir = -k.dir
			n = k.pos + Vector2i(k.dir, 0)
			if n == player:
				_meet_sunken(k)
				continue
			if not in_room(n) or cell(n) != EMPTY or _sunken_at(n) >= 0:
				continue
		k.pos = n


## Chocar con un Hundido: mientras Gea los obligue, duele (se derrumba); tras Gea, solo saluda.
func _meet_sunken(k: Dictionary) -> void:
	sunken.erase(k)
	sunken_met += 1
	units += 2.0
	if not sunken_calm():
		_take_hit(player)


## Cristales (nivel 3) y rocas (salas de derrumbe): se avisa la columna FALL_WARN turnos antes.
func _step_falls() -> void:
	var every := 4 if level == 3 or room_kind == "derrumbe" else 0
	for f in falls.duplicate():
		f.t -= 1
		if f.t <= 0:
			falls.erase(f)
			_drop(f.col)
	if every > 0:
		_fall_timer -= 1
		if _fall_timer <= 0:
			_fall_timer = every
			var col := player.x if _rng.randf() < 0.5 else _rng.randi_range(0, COLS - 1)
			if fall_top(col) >= 0 and not falls.any(func(f): return f.col == col):
				falls.append({"col": col, "t": FALL_WARN})


## Primera fila abierta de una columna (por donde se desprende lo que cae), o -1 si no hay hueco.
func fall_top(col: int) -> int:
	for y in ROWS - 1:
		var c := Vector2i(col, y)
		if c == player or cell(c) == EMPTY:
			return y
	return -1


## Lo que cae se desprende en el primer hueco de la columna y baja por el túnel hasta chocar.
func _drop(col: int) -> void:
	var y := fall_top(col)
	if y < 0:
		return
	while true:
		var c := Vector2i(col, y)
		if c == player:
			if level == 3 and geodes > 0:  # el cristal rompe la última geoda que llevas
				geodes -= 1
				geodes_lost += 1
				geode_lost.emit(player)
			_take_hit(player)
			return
		var ri := _root_at(c)
		if ri >= 0:
			roots.remove_at(ri)  # aplasta la raíz
		var below := c + Vector2i(0, 1)
		if below.y >= ROWS - 1 or (cell(below) != EMPTY and below != player) or _sunken_at(below) >= 0:
			if _sunken_at(c) < 0:
				set_cell(c, CRYSTAL if level == 3 else ROCK)
				fall_landed.emit(c)
			return
		y += 1


## Magma (nivel 4): cada SPREAD_EVERY turnos se extiende por los huecos, hacia ti. Al lado, calienta.
func _step_lava() -> void:
	if level != 4:
		return
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
		if cell(player + d) == LAVA:
			_heat_up(LAVA_HEAT)
			break
	_lava_timer -= 1
	if _lava_timer <= 0:
		_lava_timer = SPREAD_EVERY
		for c: Vector2i in lava_next:
			if cell(c) == EMPTY and c != player and _sunken_at(c) < 0 and _lava_count() < LAVA_MAX:
				set_cell(c, LAVA)
	lava_next = _lava_targets() if _lava_timer == 1 else []


func _lava_count() -> int:
	var n := 0
	for y in ROWS:
		for x in COLS:
			n += int(grid[y][x] == LAVA)
	return n


## A dónde irá el magma: desde cada casilla de magma, el hueco libre más cercano a ti.
func _lava_targets() -> Array:
	var out: Array = []
	for y in ROWS:
		for x in COLS:
			if grid[y][x] != LAVA:
				continue
			var best := Vector2i(-1, -1)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
				var n := Vector2i(x, y) + d
				if cell(n) == EMPTY and n != player and n.y < ROWS - 1 and not out.has(n) \
						and (best.x < 0 or _dist(n, player) < _dist(best, player)):
					best = n
			if best.x >= 0:
				out.append(best)
	return out


# --- Progreso y premio ---------------------------------------------------------------------

## Profundidad recorrida (salas superadas + fila actual).
func depth_m() -> int:
	var rows := step_i * ROWS + (player.y if state == "room" else 0)
	if state == "won":
		rows = steps() * ROWS
	return rows * METERS_PER_ROW


func goal_m() -> int:
	return steps() * ROWS * METERS_PER_ROW


## Capa de la mina (0..3) que se ve en la sala actual: cada nivel empieza más hondo.
func layer_now() -> int:
	var start: int = cfg.layer
	return clampi(start + step_i * (4 - start) / maxi(1, steps()), 0, 3)


## Oro y geodas que te llevas: todo si llegas o vuelves por tu cuenta; si te derrotan, la mitad del oro.
func rewards(gold_per_unit: float) -> Dictionary:
	var won := state == "won"
	var gold := units * gold_per_unit * (0.5 if state == "lost" else 1.0)
	if won:
		gold += gold_per_unit * WIN_UNITS
	var bonus := GEODE_GOAL_BONUS if won and geode_goal() > 0 and geodes >= geode_goal() else 0
	return {"gold": gold, "geodes": geodes + bonus, "depth": depth_m(), "won": won, "left": state == "left",
		"cages": cages_freed, "goal_bonus": bonus, "geodes_lost": geodes_lost, "cracked": cracked}
