class_name MineActors
extends MinePainter
## Todo lo que se mueve en la mina: la cuadrilla (un generador por puesto), lámparas, ascensor,
## destellos y los golpes del jugador. Igual en todos los planetas (sin filtro de estilo).

var t := 0.0
var dig_boost := 0.0       ## sube al tocar: la cuadrilla trabaja más rápido un momento
var ring_color := Color(1, 0.9, 0.5)
var _hits: Array = []      ## golpes del jugador: [posición, edad]
var _font: Font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	t += delta
	dig_boost = maxf(0.0, dig_boost - delta * 1.5)
	for h in _hits:
		h[1] += delta
	_hits = _hits.filter(func(h): return h[1] < 0.6)
	queue_redraw()


func add_hit(at: Vector2) -> void:
	_hits.append([at, 0.0])
	dig_boost = 1.0


func _draw() -> void:
	if L == null:
		return
	# sombra para que el marcador se lea sobre el cielo
	_surface_scene()
	var shadow := 0.25 + 0.45 * DayNight.night()  # para que el marcador se lea; de noche ya es oscuro
	vgrad(Rect2(0, 0, L.size.x, L.surface_y * 0.4), Color(0.06, 0.04, 0.06, shadow), Color(0.06, 0.04, 0.06, 0.0))
	_full_moon()
	_buildings()
	_selene_pool()
	_wheel_and_lift()
	_freed_sunken()
	_grieta()
	for i in L.depth:
		for lamp in L.lamps(i):
			var f := 0.85 + 0.15 * sin(t * 7.0 + lamp.x) * sin(t * 3.1 + lamp.y)
			glow(lamp, 34 * f, Color("ffd27a", 0.5), 4)
			draw_circle(lamp, 5, Color("ffe7a8"), true, -1, true)
	for k in L.veins.size():  # destellos del mineral
		var tw := sin(t * 1.7 + k * 2.3)
		if tw > 0.75 and L.layer_at(L.veins[k].y) < L.depth:
			sparkle(L.veins[k] + Vector2(8, -8), 9 * (tw - 0.75) * 4.0)
	var n := mini(Game.generators.size(), MineLayout.LAYERS * MineLayout.PER_LAYER)
	for i in n:
		if i / MineLayout.PER_LAYER >= L.depth:
			continue
		var gen: Generator = Game.generators[i]
		if gen.owned > 0:
			_station(i, gen.owned)
		elif Game.is_generator_revealed(i):
			_alpha = 0.22  # silueta: aún no lo tienes, pero ya se ve qué viene
			_actor(i, L.station(i), 0)
			_alpha = 1.0
	for h in _hits:
		var a: float = 1.0 - h[1] / 0.6
		draw_circle(h[0], 20 + h[1] * 90, Color(ring_color, 0.7 * a), false, 4, true)
		draw_circle(h[0], 8 + h[1] * 40, Color(ring_color, 0.35 * a), false, 3, true)
	_depth_gauge()


# --- partes comunes --------------------------------------------------------------

## La Grieta: hendidura que brilla al fondo de la galería más honda (entrada a las expediciones).
## Late más fuerte cuando hay un nivel que jugar y quedan intentos.
func _grieta() -> void:
	if not MineView.grieta_visible():
		return
	var r := L.grieta_rect()
	var c := r.get_center()
	var ready := Combat.attempts > 0 and Combat.PLAYABLE.any(func(n): return Combat.is_playable(n))
	var pulse := 0.6 + 0.4 * sin(t * (3.0 if ready else 1.2))
	glow(c, 70 + 20 * pulse, Color(1.0, 0.6, 0.2, (0.75 if ready else 0.35) * pulse), 6)
	var h := r.size.y * 0.5
	# zigzag sin cruzarse: el borde derecho siempre a la derecha del izquierdo (si no, falla el dibujo)
	var pts := PackedVector2Array([c + Vector2(-4, -h), c + Vector2(8, -h * 0.45), c + Vector2(2, 0), c + Vector2(9, h * 0.45),
		c + Vector2(1, h), c + Vector2(-8, h * 0.45), c + Vector2(-5, 0), c + Vector2(-11, -h * 0.45)])
	draw_colored_polygon(pts, Color("120806"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("ffb040", 0.6 + 0.4 * pulse), 2.5, true)
	for k in 3:  # chispas que salen de la grieta
		var u := fposmod(t * 0.7 + k * 0.33, 1.0)
		draw_circle(c + Vector2(sin(t + k * 2.0) * 10.0, h * 0.4 - u * h * 1.2), 2.5 * (1.0 - u), Color("ffe080", 1.0 - u), true, -1, true)


## Noche de Selene: un charco de agua quieta en la superficie refleja la luna (es su minijuego).
## Late mientras quedan reflejos por resolver esta noche.
func _selene_pool() -> void:
	if not Selene.is_night(Saves.now()):
		return
	var r := L.pool_rect()
	var c := r.get_center()
	var open := Workshop.selene_game_left() > 0
	var pulse := 0.6 + 0.4 * sin(t * (3.0 if open else 1.0))
	glow(c, 60 + 14 * pulse, Color(0.8, 0.86, 1.0, (0.5 if open else 0.2) * pulse), 5)
	ellipse(c, r.size.x * 0.5, r.size.y * 0.5, Color("2a3450"))
	ellipse(c, r.size.x * 0.42, r.size.y * 0.36, Color("3a4870"))
	draw_circle(c + Vector2(sin(t * 1.3) * 3.0, 0), 7, Color("eef2ff", 0.9), true, -1, true)  # la luna, reflejada
	for k in 2:  # ondas
		var rr := fposmod(t * 14.0 + k * 20.0, 40.0)
		draw_arc(c, rr, 0, TAU, 24, Color(0.85, 0.9, 1.0, 0.4 * (1.0 - rr / 40.0)), 1.5, true)


## La luna del cielo sigue la fase REAL (la pista de que el juego va con el calendario): pequeña y
## tenue, crece y mengua; en la Noche de Selene, llena y de plata, sobre el charco.
func _full_moon() -> void:
	var c := L.moon_center()
	var nightness := DayNight.night()
	if nightness < 0.3 and not Selene.is_night(Saves.now()):  # de día no se ve
		return
	if not Selene.is_night(Saves.now()):
		var p := Selene.phase(Saves.now())  # 0 = llena, 0.5 = nueva
		var lit := (1.0 + cos(TAU * p)) * 0.5
		if lit < 0.06:
			return
		var r := 20.0
		glow(c, 54, Color(0.8, 0.86, 1.0, 0.25 * nightness), 5)
		draw_circle(c, r, Color(0.86, 0.9, 1.0, 0.12), true, -1, true)  # la parte en sombra, apenas visible
		# la parte iluminada: borde exterior (media circunferencia) + terminador (media elipse)
		var s := 1.0 if p > 0.5 else -1.0  # creciente: luz a la derecha; menguante: a la izquierda
		var pts := PackedVector2Array()
		for k in 17:
			var a := -PI * 0.5 + PI * k / 16.0
			pts.append(c + Vector2(s * r * cos(a), r * sin(a)))
		for k in range(1, 16):  # sin repetir las puntas (polígono sin vértices duplicados)
			var a := PI * 0.5 - PI * k / 16.0
			pts.append(c + Vector2(-s * r * (2.0 * lit - 1.0) * cos(a), r * sin(a)))
		draw_colored_polygon(pts, Color(0.93, 0.95, 1.0, 0.35 + 0.6 * nightness))
		return
	glow(c, 80, Color(0.8, 0.86, 1.0, 0.55), 6)
	draw_circle(c, 24, Color("eef2ff"), true, -1, true)
	draw_circle(c + Vector2(-8, -5), 6, Color("cfd6ea"), true, -1, true)
	draw_circle(c + Vector2(9, 7), 4, Color("cfd6ea"), true, -1, true)


## La superficie sin filtro: cielo de la Tierra según la hora, castillete y las 3 casetas.
func _surface_scene() -> void:
	var sy := L.surface_y
	var w := L.size.x
	if p.get("id", "") == "tierra":
		var sky := DayNight.sky(p)
		vgrad(Rect2(0, 0, w, sy * 0.6), sky[0], sky[1])
		var pts := PackedVector2Array([Vector2(0, sy * 0.6), Vector2(w, sy * 0.6)])
		var cols := PackedColorArray([sky[1], sky[1]])
		var xs := range(0, int(w) + 13, 12)
		xs.reverse()
		for x: int in xs:
			pts.append(Vector2(minf(x, w), sy + sin(x * 0.05) * 3 + 1))
			cols.append(sky[2])
		draw_polygon(pts, cols)
		_sky_bodies()
	var cx := L.shaft.get_center().x
	var wood := Color("2c1e18")
	var top := Vector2(cx, sy - 112)
	draw_line(Vector2(cx - 34, sy + 2), top + Vector2(-3, 0), wood, 8, true)
	draw_line(Vector2(cx + 34, sy + 2), top + Vector2(3, 0), wood, 8, true)
	draw_line(Vector2(cx - 26, sy - 34), Vector2(cx + 26, sy - 34), wood, 7, true)
	draw_line(Vector2(cx - 18, sy - 66), Vector2(cx + 18, sy - 66), wood, 7, true)
	draw_line(Vector2(cx - 24, sy - 34), Vector2(cx + 16, sy - 66), wood, 6, true)
	# las 3 casetas (se tocan para entrar; ver MineLayout.building_rect). De noche, ventanas encendidas.
	var lit := DayNight.night() > 0.5
	_barracks(L.building_base(0), lit)
	_workshop(L.building_base(1), lit)
	_office(L.building_base(2), lit)


func _window(r: Rect2, lit: bool) -> void:
	if lit:
		glow(r.get_center(), r.size.x * 1.6, Color(1, 0.8, 0.4, 0.35), 3)
	box(r, Color("ffe08a") if lit else Color("8ab0c8"), 3)
	draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color("3a2a30"), 2)


## El barracón: largo y bajo, con las literas (ventanas) y chimenea (el humo lo pone MineActors).
func _barracks(b: Vector2, lit: bool) -> void:
	var r := Rect2(b.x - 58, b.y - 44, 116, 46)
	box(r, Color("4a3428"), 5)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x - 8, r.position.y + 4), Vector2(b.x, r.position.y - 20), Vector2(r.end.x + 8, r.position.y + 4)]), Color("6a4a34"))
	box(Rect2(b.x + 26, r.position.y - 26, 12, 22), Color("3a2a24"), 2)
	for i in 3:
		_window(Rect2(r.position.x + 12 + i * 34, r.position.y + 12, 20, 16), lit)
	box(Rect2(b.x - 8, r.end.y - 22, 16, 22), Color("2a1c16"), 2)


## El taller: la forja de Ferra, con el yunque en el letrero y la puerta al rojo.
func _workshop(b: Vector2, lit: bool) -> void:
	var r := Rect2(b.x - 46, b.y - 54, 92, 56)
	box(r, Color("3a2a30"), 6)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x - 8, r.position.y + 4), Vector2(b.x, r.position.y - 26), Vector2(r.end.x + 8, r.position.y + 4)]), Color("5a3a3e"))
	box(Rect2(r.position.x + 10, r.position.y - 30, 14, 26), Color("2a1c20"), 2)
	var door := Rect2(b.x - 16, r.end.y - 32, 32, 32)
	glow(door.get_center(), 40, Color(1, 0.55, 0.2, 0.45 if lit else 0.25), 3)
	box(door, Color("ff9a40"), 4)
	poly([Vector2(-14, 4), Vector2(14, 4), Vector2(10, -2), Vector2(-10, -2)], Color("2a2026"), Vector2(b.x, r.position.y + 14))
	_window(Rect2(r.end.x - 24, r.position.y + 12, 14, 14), lit)


## La oficina de la Junta: dos plantas, reloj y bandera de la Orden.
func _office(b: Vector2, lit: bool) -> void:
	var r := Rect2(b.x - 40, b.y - 74, 80, 76)
	box(r, Color("5a4a44"), 5)
	box(Rect2(r.position.x - 4, r.position.y - 6, 88, 10), Color("3a2e2a"), 3)
	draw_line(Vector2(b.x, r.position.y - 6), Vector2(b.x, r.position.y - 44), Color("2a2026"), 3, true)
	draw_colored_polygon(PackedVector2Array([Vector2(b.x, r.position.y - 44), Vector2(b.x + 26, r.position.y - 37), Vector2(b.x, r.position.y - 30)]), Color("f2b134"))
	draw_circle(Vector2(b.x, r.position.y + 16), 10, Color("f5ead6"), true, -1, true)
	draw_line(Vector2(b.x, r.position.y + 16), Vector2(b.x, r.position.y + 9), Color("2a2026"), 2)
	draw_line(Vector2(b.x, r.position.y + 16), Vector2(b.x + 5, r.position.y + 18), Color("2a2026"), 2)
	for i in 2:
		_window(Rect2(r.position.x + 10 + i * 44, r.position.y + 34, 16, 14), lit)
	box(Rect2(b.x - 9, r.end.y - 22, 18, 22), Color("2a1c16"), 2)


## El cielo según la hora real (en la Tierra): el sol que se apaga cruza el día; de noche, estrellas.
func _sky_bodies() -> void:
	if p.get("id", "") != "tierra":
		return
	var n := DayNight.night()
	if n > 0.05:  # estrellas
		for k in 60:
			var q := Vector2(hash01(k, 1) * L.size.x, hash01(k, 2) * L.surface_y * 0.8)
			var tw := 0.5 + 0.5 * sin(t * (0.8 + hash01(k, 5)) + k * 1.7)
			draw_circle(q, 1.0 + hash01(k, 3) * 1.4, Color(1, 1, 1, n * (0.3 + 0.5 * tw)), true, -1, true)
	var arc := DayNight.sun_arc()
	if arc > 0.0 and arc < 1.0:
		var sun := Vector2(lerpf(L.size.x * 0.08, L.size.x * 0.92, arc), L.surface_y * (0.92 - 0.5 * sin(arc * PI)))
		var warm := DayNight.twilight()
		glow(sun, 90, Color(1.0, 0.92 - 0.3 * warm, 0.7 - 0.4 * warm, 0.5), 5)
		draw_circle(sun, 26, Color("fff2c0").lerp(Color("ffb060"), warm), true, -1, true)
		draw_circle(sun, 26, Color(0.42, 0.23, 0.13, 0.5), false, 3, true)  # el Sol que se apaga (el lore)


## Lo que se mueve en las casetas: humo del barracón con el turno extra, farol del pozo de noche y
## el nombre de cada una.
func _buildings() -> void:
	var b0 := L.building_base(0)
	if Shop.boost_active():
		for k in 3:
			var ph := fposmod(t * 0.5 + k / 3.0, 1.0)
			draw_circle(b0 + Vector2(32 + ph * 14, -70 - ph * 40), 6 + ph * 8, Color(0.8, 0.78, 0.75, 0.6 * (1.0 - ph)), true, -1, true)
		var tag := "x%d" % int(Shop.boost_mult)
		draw_circle(b0 + Vector2(60, -58), 14, Color("8ee06a"), true, -1, true)
		draw_string(_font, b0 + Vector2(46, -52), tag, HORIZONTAL_ALIGNMENT_CENTER, 28, 16, Color("1a100c"))
	if DayNight.night() > 0.5:
		var lamp := Vector2(L.shaft.get_center().x + 24, L.surface_y - 82)
		glow(lamp, 40, Color(1, 0.8, 0.4, 0.5), 4)
		draw_circle(lamp, 5, Color("ffd070"), true, -1, true)
	for i in 3:
		var label := tr("Barracón") if i == 0 else tr("Taller") if i == 1 else tr("Junta")
		var c := L.building_base(i) + Vector2(0, 28)
		var wd := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 14
		box(Rect2(c.x - wd / 2, c.y - 13, wd, 22), Color(0.08, 0.05, 0.05, 0.7), 11)
		draw_string(_font, Vector2(c.x - wd / 2, c.y + 4), label, HORIZONTAL_ALIGNMENT_CENTER, wd, 15, Color("fbf1dc"))


## Los Hundidos liberados en el taller pasean por la superficie: vuelven a ver el cielo.
## Se dibujan como mucho FREED_SHOWN; el resto se cuenta en el taller.
const FREED_SHOWN := 5

func _freed_sunken() -> void:
	var n := mini(Workshop.rescued, FREED_SHOWN)
	if n == 0:
		return
	var left := L.building_rect(0).position.x  # por delante de las casetas, hasta el medidor de profundidad
	var right := L.size.x - 52.0
	if right - left < 60.0:
		return
	# primero los que llevan su talla engarzada en el pico (con la lámpara de su color)
	var order: Array = []
	for id in Workshop.sockets.slice(0, Workshop.sockets_open()):
		var ci := Workshop.cut_index(id)
		if ci >= 0 and ci < Workshop.rescued:
			order.append(ci)
	for i in Workshop.rescued:
		if order.size() >= n:
			break
		if not order.has(i):
			order.append(i)
	for i: int in order:
		var w := t * (0.11 + 0.03 * hash01(i, 1)) + i * 1.9
		var x := lerpf(left, right, (sin(w) + 1.0) * 0.5)
		var dir := 1.0 if cos(w) > 0.0 else -1.0
		var bob := absf(sin(t * 5.0 + i)) * 2.0
		_sunken_walker(Vector2(x, L.surface_y + sin(x * 0.05) * 3.0 - bob), dir, i)


## Un excavador de la primera expedición: casco de bronce, ropa gastada y restos de roca.
func _sunken_walker(q: Vector2, dir: float, i: int) -> void:
	var step := sin(t * 5.0 + i) * 3.0
	draw_rect(Rect2(q.x - 8 + step, q.y - 12, 6, 12), Color("3a3236"))
	draw_rect(Rect2(q.x + 2 - step, q.y - 12, 6, 12), Color("3a3236"))
	box(Rect2(q.x - 11, q.y - 31, 22, 22), Color("6e5a48"), 6)
	box(Rect2(q.x - 9, q.y - 22, 9, 8), Color("8c8478"), 3)  # la roca que aún no se ha caído
	draw_circle(q + Vector2(0, -37), 8.5, Color("c9a690"), true, -1, true)
	draw_circle(q + Vector2(-3 * dir, -34), 3.0, Color("8c8478"), true, -1, true)
	draw_circle(q + Vector2(0, -41), 10, Color("a87838"), true, -1, true)  # casco de bronce de la Orden
	draw_rect(Rect2(q.x - 12, q.y - 41, 24, 4), Color("7a5426"))
	# el farol, colgando de la mano
	var lamp := q + Vector2(14 * dir, -14 + sin(t * 3.0 + i) * 1.5)
	draw_line(q + Vector2(9 * dir, -24), lamp + Vector2(0, -6), Color("2a2026"), 2, true)
	var lit := Color("ffcf70")
	if i < Workshop.CUTS.size() and Workshop.is_socketed(Workshop.CUTS[i].id):
		lit = Workshop.cut_color(i)  # la lámpara de su talla
		glow(lamp, 26, Color(lit, 0.9), 5)
	glow(lamp, 18, Color(lit, 0.8), 4)
	box(Rect2(lamp.x - 4, lamp.y - 6, 8, 10), lit.lightened(0.4), 2)

var _alpha := 1.0


## Color con la transparencia del actor (siluetas de lo que aún no tienes).
func k(hex) -> Color:
	var c: Color = hex if hex is Color else Color(hex)
	return Color(c, c.a * _alpha)


func _wheel_and_lift() -> void:
	var cx := L.shaft.get_center().x
	var hub := Vector2(cx, L.surface_y - 112)
	var spin := t * (2.0 + dig_boost * 4.0)
	draw_circle(hub, 18, Color("2c1e18"), false, 6, true)
	for s in 4:
		var a := spin + s * PI / 4.0
		draw_line(hub - Vector2(cos(a), sin(a)) * 16, hub + Vector2(cos(a), sin(a)) * 16, Color("2c1e18"), 3, true)
	draw_circle(hub, 5, Color("ffe08a"), true, -1, true)
	# ascensor: baja y sube entre la superficie y el túnel más hondo
	var deepest := L.tunnels[L.depth - 1].get_center().y
	var phase := fmod(t / 7.0, 1.0)
	var u := smoothstep(0.0, 0.4, phase) - smoothstep(0.5, 0.9, phase)
	var y := lerpf(L.surface_y - 6, deepest - 26, u)
	draw_line(hub + Vector2(0, 18), Vector2(cx, y), Color("9a8a7a"), 2, true)
	box(Rect2(cx - 20, y, 40, 52), Color("8a6a4a"), 6, Color("c09060"), 3)
	box(Rect2(cx - 13, y + 8, 26, 36), Color("2a2026"), 4)
	if L.depth > 1:
		blob(Vector2(cx, y + 36), 7, GOLD, 6, 3)


func _depth_gauge() -> void:
	var x := L.size.x - 22.0
	var top := L.layer_tops[0]
	var bottom := L.layer_tops[MineLayout.LAYERS]
	box(Rect2(x, top, 8, bottom - top), Color(0, 0, 0, 0.35), 4)
	var fill := L.tunnels[L.depth - 1].end.y - top
	box(Rect2(x, top, 8, fill), GOLD_D, 4)
	poly([Vector2(-14, -10), Vector2(0, 0), Vector2(-14, 10)], GOLD, Vector2(x, top + fill))


## Un puesto: 1 a 3 copias del generador según cuántos tienes, y su contador.
func _station(i: int, owned: int) -> void:
	var feet := L.station(i)
	var copies := 1 + int(owned >= 10) + int(owned >= 50)
	for c in range(copies - 1, -1, -1):
		_alpha = 1.0 if c == 0 else 0.55
		_actor(i, feet + Vector2(-24 * c, 0), c)
	_alpha = 1.0
	var label := "x%d" % owned if owned < 1000 else "x" + NumberFormat.format(owned)
	var pos := Vector2(feet.x - 30, L.tunnels[i / MineLayout.PER_LAYER].end.y + 6)
	box(Rect2(pos, Vector2(60, 24)), Color(0.08, 0.05, 0.06, 0.75), 12)
	draw_string(_font, pos + Vector2(0, 18), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 17, GOLD)


func _actor(i: int, q: Vector2, copy: int) -> void:
	var ph := copy * 1.3 + i * 0.7  # desfase para que las copias no vayan sincronizadas
	match i:
		0: _pick_miner(q, ph)
		1: _cart_miner(q, ph, L.station_width(i))
		2: _drill(q, ph)
		3: _excavator(q, ph)
		4: _tbm(q, ph)
		5: _dynamite(q, ph)
		6: _conveyor(q, ph, L.station_width(i))
		7: _laser(q, ph, L.station_width(i))
		8: _worm(q, ph)
		9: _city(q, ph)
		10: _probe(q, ph)
		11: _forge(q, ph)


func _speed() -> float:
	return 1.0 + dig_boost * 1.5


## Minero con casco; 'pick' = ángulo del pico (null = sin pico).
func _miner(q: Vector2, dir: float, pick = null) -> void:
	draw_polygon(PackedVector2Array([q + Vector2(8 * dir, -40), q + Vector2(64 * dir, -54), q + Vector2(64 * dir, -16)]),
		PackedColorArray([k(Color(1, 0.9, 0.5, 0.4)), k(Color(1, 0.9, 0.5, 0)), k(Color(1, 0.9, 0.5, 0))]))
	draw_rect(Rect2(q.x - 9, q.y - 12, 7, 12), k("2a2026"))
	draw_rect(Rect2(q.x + 2, q.y - 12, 7, 12), k("2a2026"))
	box(Rect2(q.x - 12, q.y - 32, 24, 24), k("3a6ab8"), 6)
	draw_rect(Rect2(q.x - 6, q.y - 30, 12, 8), k("27477e"))
	draw_circle(q + Vector2(0, -38), 9, k("e8b090"), true, -1, true)
	draw_circle(q + Vector2(0, -42), 11, k("f0b030"), true, -1, true)
	draw_rect(Rect2(q.x - 13, q.y - 42, 26, 4), k("d09020"))
	draw_circle(q + Vector2(8 * dir, -44), 3.5, k("fff6c0"), true, -1, true)
	if pick != null:
		var hand := q + Vector2(12 * dir, -22)
		var a: float = pick
		var end := hand + Vector2(cos(a) * dir, sin(a)) * 26
		draw_line(hand, end, k("7a5434"), 4, true)
		var perp := Vector2(-sin(a) * dir, cos(a)) * 12
		draw_polyline(PackedVector2Array([end - perp, end + Vector2(cos(a) * dir, sin(a)) * 3, end + perp]), k("b8bec8"), 5, true)


# --- un dibujo animado por generador ------------------------------------------------

func _pick_miner(q: Vector2, ph: float) -> void:
	var cyc := fmod(t * 1.1 * _speed() + ph, 1.0)
	var a := lerpf(-2.2, 0.2, ease(cyc / 0.35, 0.4)) if cyc < 0.35 else lerpf(0.2, -2.2, (cyc - 0.35) / 0.65)
	_miner(q, 1.0, a)
	if cyc < 0.42 and cyc > 0.3:  # esquirlas al impactar
		for s in 4:
			blob(q + Vector2(40 + s * 6, -14 - s * 5), 3, k(GOLD if s % 2 else Color("8e6444")), 5, s)


func _cart_miner(q: Vector2, ph: float, span: float) -> void:
	var u := (sin(t * 0.6 * _speed() + ph) + 1.0) * 0.5
	var x := q.x + lerpf(-span * 0.32, span * 0.32, u)
	var dir := 1.0 if cos(t * 0.6 * _speed() + ph) > 0 else -1.0
	var cart := Vector2(x + 18 * dir - 32, q.y)
	for s in 5:
		blob(cart + Vector2(10 + s * 9, -30 - (s % 2) * 5), 7, k(GOLD if s % 2 else GOLD_D), 6, s)
	draw_colored_polygon(PackedVector2Array([cart + Vector2(0, -28), cart + Vector2(64, -28), cart + Vector2(58, -8), cart + Vector2(6, -8)]), k("6c6c7c"))
	for wx in [16, 48]:
		draw_circle(cart + Vector2(wx, -5), 6, k("2a2026"), true, -1, true)
	_miner(Vector2(x - 34 * dir, q.y), dir)


func _drill(q: Vector2, ph: float) -> void:
	var j := Vector2(sin(t * 60.0 + ph), 0) * (1.0 + dig_boost)
	var o := q + Vector2(-40, 0) + j
	box(Rect2(o.x - 4, o.y - 16, 64, 16), k("2a2026"), 8)
	for wx in [8, 26, 44]:
		draw_circle(o + Vector2(wx, -8), 5, k("6c6c7c"), true, -1, true)
	box(Rect2(o.x, o.y - 44, 56, 30), k("f0b030"), 8)
	box(Rect2(o.x + 6, o.y - 56, 26, 18), k("d09020"), 6)
	box(Rect2(o.x + 10, o.y - 53, 18, 11), k("bfe6ff"), 3)
	draw_colored_polygon(PackedVector2Array([o + Vector2(56, -42), o + Vector2(94, -29), o + Vector2(56, -16)]), k("9aa0aa"))
	var sh := fmod(t * 4.0 * _speed(), 1.0) * 10.0
	for s in 3:
		var x := 60.0 + s * 10.0 + sh
		if x < 90.0:
			var hh := 13.0 * (1.0 - (x - 56.0) / 38.0)
			draw_line(o + Vector2(x, -29 - hh), o + Vector2(x + 4, -29 + hh), k("6c7080"), 3, true)
	for s in 4:  # polvo
		var u := fmod(t * 1.3 + s * 0.25 + ph, 1.0)
		draw_circle(o + Vector2(96 + u * 24, -29 - u * 18 + s * 6), 3 + u * 6, k(Color(0.6, 0.5, 0.4, 0.5 * (1.0 - u))), true, -1, true)


func _excavator(q: Vector2, ph: float) -> void:
	var o := q + Vector2(-36, 0)
	box(Rect2(o.x - 6, o.y - 16, 70, 16), k("2a2026"), 8)
	for wx in [6, 22, 38, 54]:
		draw_circle(o + Vector2(wx, -8), 5, k("6c6c7c"), true, -1, true)
	box(Rect2(o.x, o.y - 40, 60, 26), k("f0b030"), 6)
	box(Rect2(o.x + 2, o.y - 58, 24, 20), k("d09020"), 5)
	box(Rect2(o.x + 6, o.y - 55, 16, 12), k("bfe6ff"), 3)
	var a := -0.9 + 0.6 * sin(t * 1.4 * _speed() + ph)
	var j1 := o + Vector2(44, -38)
	var j2 := j1 + Vector2(cos(a), sin(a)) * 40
	var b := a + 1.6 + 0.4 * sin(t * 1.4 * _speed() + ph + 1.0)
	var j3 := j2 + Vector2(cos(b), sin(b)) * 28
	draw_line(j1, j2, k("e0a020"), 8, true)
	draw_line(j2, j3, k("e0a020"), 6, true)
	poly([Vector2(-8, -6), Vector2(10, -4), Vector2(8, 10), Vector2(-6, 8)], k("6c6c7c"), j3)


func _tbm(q: Vector2, ph: float) -> void:
	var o := q + Vector2(-50, 0)
	for s in 3:
		box(Rect2(o.x + s * 26, o.y - 40, 24, 36), k("7a7a8a" if s % 2 else "6a6a7a"), 6)
	box(Rect2(o.x + 72, o.y - 46, 22, 46), k("e07030"), 6)
	var c := o + Vector2(104, -23)
	draw_circle(c, 23, k("4a4a58"), true, -1, true)
	var spin := t * 3.0 * _speed() + ph
	for s in 5:
		var a := spin + s * TAU / 5.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * 21, k("c8c8d0"), 4, true)
	draw_circle(c, 6, k("e07030"), true, -1, true)


func _dynamite(q: Vector2, ph: float) -> void:
	var o := q + Vector2(10, 0)
	for s in 3:
		box(Rect2(o.x + (s % 2) * 16, o.y - 18 - (s / 2) * 18, 30, 18), k("b02a1a"), 3)
		draw_rect(Rect2(o.x + (s % 2) * 16 + 4, o.y - 12 - (s / 2) * 18, 22, 5), k("f0e0c0"))
	_miner(q + Vector2(-34, 0), 1.0)
	draw_rect(Rect2(q.x - 14, q.y - 26, 4, 22), k("5a3a20"))
	draw_rect(Rect2(q.x - 20, q.y - 28, 16, 4), k("5a3a20"))
	var cyc := fmod(t / 4.5 + ph * 0.1, 1.0)
	if cyc > 0.9:  # ¡bum!
		var u := (cyc - 0.9) / 0.1
		glow(o + Vector2(60, -24), 30 + u * 70, k(Color(1.0, 0.7, 0.3, 1.0 - u)), 6)
		for s in 6:
			var a := s * TAU / 6.0
			blob(o + Vector2(60, -24) + Vector2(cos(a), sin(a)) * u * 50, 4, k(Color(0.6, 0.45, 0.3, 1.0 - u)), 5, s)


func _conveyor(q: Vector2, ph: float, span: float) -> void:
	var w := span * 0.9
	var o := Vector2(q.x - w * 0.5, q.y - 14)
	box(Rect2(o.x, o.y - 6, w, 14), k("3a3a46"), 7)
	var sh := fmod(t * 40.0 * _speed(), 16.0)
	var x := sh
	while x < w - 6:
		draw_line(Vector2(o.x + x, o.y - 4), Vector2(o.x + x + 6, o.y - 4), k("8a8a9a"), 2, true)
		x += 16.0
	for s in 4:
		var u := fmod(t * 0.35 * _speed() + s * 0.25 + ph, 1.0)
		blob(Vector2(o.x + 8 + u * (w - 16), o.y - 12), 7, k(GOLD if s % 2 else Color("e8c0a0")), 6, s)
	for wx in [0.1, 0.9]:
		draw_rect(Rect2(o.x + w * wx - 3, o.y + 6, 6, 14), k("2a2026"))


func _laser(q: Vector2, ph: float, span: float) -> void:
	var o := q + Vector2(-40, 0)
	draw_line(o + Vector2(0, 0), o + Vector2(12, -30), k("5a5a6a"), 4, true)
	draw_line(o + Vector2(24, 0), o + Vector2(12, -30), k("5a5a6a"), 4, true)
	box(Rect2(o.x - 2, o.y - 46, 34, 18), k("d8d8e8"), 5)
	var tip := o + Vector2(32, -37)
	var hit := tip + Vector2(span * 0.55, 0)
	var pulse := 0.6 + 0.4 * sin(t * 20.0 + ph)
	draw_line(tip, hit, k(Color(1, 0.2, 0.3, 0.35 * pulse)), 12, true)
	draw_line(tip, hit, k(Color(1, 0.7, 0.75, pulse)), 3, true)
	glow(hit, 26 * pulse, k(Color(1, 0.4, 0.4)), 4)


func _worm(q: Vector2, ph: float) -> void:
	var o := q + Vector2(-50, -20)
	var tt := t * 2.0 * _speed() + ph
	var head := Vector2.ZERO
	for s in range(6, -1, -1):
		var pos := o + Vector2(s * 15, sin(tt - s * 0.7) * 7)
		draw_circle(pos, 12 - s * 0.6, k("8a8aa0" if s % 2 else "6a6a80"), true, -1, true)
		if s == 0:
			head = pos
	head = o + Vector2(6 * 15, sin(tt - 6 * 0.7) * 7)
	poly([Vector2(8, -10), Vector2(30, 0), Vector2(8, 10)], k("c8c8d0"), head)
	draw_circle(head + Vector2(4, -4), 3, k("ff6060"), true, -1, true)


func _city(q: Vector2, ph: float) -> void:
	var o := q + Vector2(-52, 0)
	var hs := [34, 46, 28, 40]
	for b in 4:
		var x := o.x + b * 27
		var h: float = hs[b]
		draw_rect(Rect2(x, q.y - h, 24, h), k("4a3a50" if b % 2 else "5a4a60"))
		for wy in int(h / 12):
			for wx in 2:
				var on := sin(t * 0.8 + b * 3.1 + wy * 1.7 + wx + ph) > -0.2
				draw_rect(Rect2(x + 4 + wx * 10, q.y - h + 5 + wy * 12, 6, 6), k("ffe08a" if on else "2a2030"))


func _probe(q: Vector2, ph: float) -> void:
	var bob := sin(t * 2.0 + ph) * 3.0
	var o := q + Vector2(0, -50 + bob)
	glow(o + Vector2(0, 46), 30, k(pc("crack")), 4)
	box(Rect2(o.x - 14, o.y - 6, 28, 34), k("c8c8d8"), 8)
	box(Rect2(o.x - 8, o.y, 16, 10), k("60c0ff"), 3)
	var spin := fmod(t * 3.0 * _speed(), 1.0)
	poly([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 26)], k("8a8a9a"), o + Vector2(0, 28))
	for s in 2:
		var y := 30.0 + fmod(spin + s * 0.5, 1.0) * 18.0
		var hw := 14.0 * (1.0 - (y - 28.0) / 26.0)
		draw_line(o + Vector2(-hw, y), o + Vector2(hw, y + 4), k("5a5a6a"), 3, true)
	for s in [-1, 1]:
		poly([Vector2(0, 0), Vector2(s * 12, 10), Vector2(0, 16)], k("e07030"), o + Vector2(s * 14, 4))


func _forge(q: Vector2, ph: float) -> void:
	var o := q + Vector2(-50, 0)
	var heat := 0.75 + 0.25 * sin(t * 3.0 + ph)
	box(Rect2(o.x, o.y - 52, 44, 52), k("4a3a3a"), 6)
	box(Rect2(o.x + 8, o.y - 34, 28, 22), k(Color(1.0, 0.55 * heat + 0.2, 0.1)), 10)
	glow(o + Vector2(22, -24), 40 * heat, k(Color(1, 0.6, 0.2)), 4)
	var an := o + Vector2(70, 0)
	poly([Vector2(-16, -22), Vector2(20, -22), Vector2(14, -14), Vector2(6, -14), Vector2(10, 0), Vector2(-8, 0), Vector2(-4, -14), Vector2(-12, -14)], k("3a3a46"), an)
	blob(an + Vector2(2, -26), 6, k(Color(1, 0.7, 0.2)), 6, 1)
	var cyc := fmod(t * 0.9 * _speed() + ph, 1.0)
	var lift := 1.0 - ease(cyc, 0.3) if cyc < 0.8 else (cyc - 0.8) / 0.2
	var hammer := an + Vector2(-2, -34 - lift * 26)
	draw_rect(Rect2(hammer.x - 9, hammer.y - 6, 18, 10), k("8a8a9a"))
	draw_line(hammer + Vector2(9, 0), hammer + Vector2(30, -6), k("7a5434"), 4, true)
	if cyc > 0.78 or cyc < 0.04:
		for s in 5:
			var a := -PI * (0.15 + s * 0.17)
			draw_line(an + Vector2(2, -28), an + Vector2(2, -28) + Vector2(cos(a), sin(a)) * 16, k(Color(1, 0.85, 0.3)), 2, true)
