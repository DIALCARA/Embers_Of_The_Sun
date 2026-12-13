class_name DescentBot
extends RefCounted
## Un jugador sencillo para las pruebas y las capturas: juega la bajada (DescentRun) y la cámara de
## Gea (GeaRun) por turnos sin hacer trampas (solo usa lo que se ve en pantalla).

const DIRS: Array[Vector2i] = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]


## Juega hasta que el nivel termine o se acaben los turnos. Devuelve los turnos jugados.
static func play(run: DescentRun, max_turns := 2000) -> int:
	var n := 0
	while n < max_turns and (run.state == "map" or run.state == "room"):
		step(run)
		n += 1
	return n


## Un paso: elige sala en el mapa o hace una acción en la sala.
static func step(run: DescentRun) -> void:
	if run.state == "map":
		for k in run.layers[run.step_i].size():
			if run.reachable(k):
				run.choose(k)
				return
		return
	var p := run.player
	for f in run.falls:  # algo va a caer por mi columna: apartarse
		if f.col == p.x and f.t <= 2:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
				if run.can_act(p + d) and (run.cell(p + d) == DescentRun.EMPTY or run.taps_left(p + d) <= f.t - 0):
					run.act(p + d)
					return
	for d in DIRS:  # una raíz al lado: cortarla
		if run._root_at(p + d) >= 0:
			run.act(p + d)
			return
	if run.heat_frac() > 0.7:
		run.wait()
		return
	var next := next_step(run)
	if next == p or not run.act(next):
		run.wait()


## Primera casilla del camino más barato (en golpes) hasta la salida.
static func next_step(run: DescentRun) -> Vector2i:
	var start := run.player
	var dist := {start: 0}
	var first := {start: start}
	var todo: Array = [start]
	var best := Vector2i(-1, -1)
	while not todo.is_empty():
		var at: Vector2i = todo[0]
		for c: Vector2i in todo:
			if dist[c] < dist[at]:
				at = c
		todo.erase(at)
		if at.y == DescentRun.ROWS - 1:
			best = at
			break
		for d in DIRS:
			var n := at + d
			if not run.in_room(n) or d == Vector2i.UP:
				continue
			var k := run.cell(n)
			if k == DescentRun.BASALT or run._sunken_at(n) >= 0:
				continue
			var cost: int = dist[at] + 1 + (run.taps_left(n) if k != DescentRun.EMPTY else 0) + (6 if k == DescentRun.LAVA else 0)
			if not dist.has(n) or cost < dist[n]:
				dist[n] = cost
				first[n] = n if at == start else first[at]
				if not todo.has(n):
					todo.append(n)
	return first.get(best, start)


## La cámara de Gea: ir a la jaula, abrirla y apartarse de lo que va a caer.
static func play_gea(run: GeaRun, max_turns := 600) -> int:
	var n := 0
	while n < max_turns and run.state == "playing":
		step_gea(run)
		n += 1
	return n


static func step_gea(run: GeaRun) -> void:
	var target := run.lane
	if not run.cages.is_empty():
		target = run.cages[0].lane
	for a in run.attacks:  # un temblor: al hueco
		if a.kind == "quake":
			for l in GeaRun.LANES:
				if not a.lanes.has(l):
					target = l
	var options: Array = [run.lane]  # quedarse, ir hacia la jaula, o el otro lado
	options.append(clampi(run.lane + signi(target - run.lane), 0, GeaRun.LANES - 1))
	options.append(clampi(run.lane - 1, 0, GeaRun.LANES - 1))
	options.append(clampi(run.lane + 1, 0, GeaRun.LANES - 1))
	var stay_hot := run.cage_at(run.lane) >= 0 and run.heat + GeaRun.FREE_HEAT * run.heat_mult() >= run.max_heat()
	var choice := -1
	for l: int in ([options[1], options[0], options[2], options[3]] if target != run.lane else options):
		if run.danger(l) == 1:
			continue  # cae al terminar este turno
		if l == run.lane and stay_hot:
			continue
		choice = l
		break
	run.act(choice if choice >= 0 else run.lane)
