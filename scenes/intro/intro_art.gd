class_name IntroArt
extends StoryArt
## Los dibujos de la intro (IntroCinematic). Siluetas oscuras sobre cielos de crepúsculo,
## y la escena de la leyenda como una vasija griega (el estilo de la Tierra).
## Todo es vectorial y animado con 't' (segundos desde que empezó la escena).


func _draw() -> void:
	size = get_viewport_rect().size
	match scene:
		0: _dying_sun()
		1: _frost()
		2: _underground()
		3: _legend()
		4: _expedition()
		5: _your_mine()
		_: _title()


# --- 0. El Sol se apaga ------------------------------------------------------------

func _dying_sun() -> void:
	var w := size.x
	_sky(Color("12060a"), Color("5a1a12"), Color("b0451f"), 0.78)
	_stars(40, 0.6)
	var heat := lerpf(0.9, 0.3, smoothstep(0.0, 7.0, t)) + sin(t * 3.1) * 0.04
	_sun(Vector2(w * 0.5, size.y * 0.36), 150.0, heat)
	_hills(size.y * 0.7, INK, 3)
	_snow(36, 50.0, 0.0)


# --- 1. Todo se congela -------------------------------------------------------------

func _frost() -> void:
	var w := size.x
	var h := size.y
	_sky(Color("1e0c14"), Color("6a2c2a"), Color("c08070"), 0.62)
	_sun(Vector2(w * 0.72, h * 0.42), 54.0, 0.32)
	_hills(h * 0.6, Color("b8aab4"), 7)
	# pueblo helado: casas sin luz con el tejado nevado
	for i in 5:
		var x := w * 0.12 + i * 64.0 + hash01(i, 3) * 20.0
		var y := h * 0.64 + hash01(i, 4) * 18.0
		var hw := 26.0 + hash01(i, 5) * 10.0
		draw_rect(Rect2(x - hw, y - 40, hw * 2, 44), INK)
		poly([Vector2(-hw - 8, -38), Vector2(0, -70), Vector2(hw + 8, -38)], INK, Vector2(x, y))
		poly([Vector2(-hw - 8, -38), Vector2(0, -70), Vector2(hw + 8, -38), Vector2(0, -60)], SNOW, Vector2(x, y))
	_hills(h * 0.72, SNOW, 11)
	for i in 3:
		_dead_tree(Vector2(w * (0.62 + i * 0.13), h * (0.74 + hash01(i, 8) * 0.03)), 90.0 + i * 20.0, i)
	_frost_edges(smoothstep(0.0, 6.0, t))
	_snow(110, 120.0, 60.0)


# --- 2. La vida bajo tierra ---------------------------------------------------------

func _underground() -> void:
	var w := size.x
	var pan := -lerpf(0.0, 260.0, smoothstep(0.5, 7.5, t))
	draw_set_transform(Vector2(0, pan))
	var ground := size.y * 0.3
	_sky(Color("1e0c14"), Color("6a2c2a"), Color("b07060"), 0.3)
	vgrad(Rect2(0, ground, w, size.y + 500.0 - ground), Color("4a2618"), Color("1e0c08"))
	draw_rect(Rect2(0, ground - 6, w, 30), SNOW)
	# las capas de roca
	for k in 5:
		var y := ground + 160.0 + k * 230.0
		var line := PackedVector2Array()
		for x in range(0, int(w) + 21, 20):
			line.append(Vector2(x, y + sin(x * 0.02 + k) * 14.0))
		draw_polyline(line, Color(0, 0, 0, 0.25), 6, true)
	# pozos que bajan desde los pueblos de la superficie
	for x in [w * 0.3, w * 0.7]:
		draw_rect(Rect2(x - 14, ground, 28, 560), Color(0, 0, 0, 0.55))
	# cuevas con casas encendidas y gente
	var caves := [Vector2(w * 0.3, ground + 230), Vector2(w * 0.72, ground + 450), Vector2(w * 0.36, ground + 670)]
	for i in caves.size():
		var c: Vector2 = caves[i]
		ellipse(c, 230.0, 110.0, Color("140806"))
		soft_glow(c + Vector2(0, 30), 260.0, Color(1.0, 0.55, 0.2, 0.9))
		for j in 4:
			var hx := c.x - 150.0 + j * 92.0
			var hy := c.y + 64.0
			draw_rect(Rect2(hx - 26, hy - 44, 52, 46), INK)
			poly([Vector2(-32, -42), Vector2(0, -66), Vector2(32, -42)], INK, Vector2(hx, hy))
			var lit := 0.75 + 0.25 * sin(t * 2.0 + i * 3.0 + j)
			draw_rect(Rect2(hx - 12, hy - 32, 12, 12), Color(LIGHT, lit))
		for j in 3:
			var px := c.x - 100.0 + j * 90.0 + sin(t * 0.8 + j + i) * 14.0
			_person(Vector2(px, c.y + 70.0), 0.8)
	# el calor del planeta, abajo del todo
	soft_glow(Vector2(w * 0.5, size.y + 560.0), 700.0, Color(1.0, 0.35, 0.1))
	draw_set_transform(Vector2.ZERO)


# --- 3. La leyenda de las Brasas (vasija griega) ------------------------------------

func _legend() -> void:
	var w := size.x
	var h := size.y
	vgrad(Rect2(0, 0, w, h), Color("d0804a"), Color("9a4e26"))
	_meander(h * 0.1)
	_meander(h * 0.7)
	var sun := Vector2(w * 0.5, h * 0.33)
	var split := smoothstep(1.2, 4.5, t)
	# los dioses, de pie a los lados, con los brazos hacia el Sol
	for i in 4:
		var side := -1.0 if i < 2 else 1.0
		var x := w * 0.5 + side * (w * 0.2 + (i % 2) * w * 0.16)
		_god(Vector2(x, h * 0.665), side, 1.0 + (i % 2) * -0.12)
	# el Sol: primero entero, luego se apaga mientras sus Brasas salen volando
	soft_glow(sun, 230.0, Color(1.0, 0.85, 0.5, 1.0 - split * 0.7))
	draw_circle(sun, 96.0, Color("ffe2a0").lerp(Color("6a2410"), split), true, -1, true)
	draw_circle(sun, 96.0, INK, false, 6.0, true)
	for k in 12:
		var a := k * TAU / 12.0
		var r0 := 112.0
		draw_line(sun + Vector2(cos(a), sin(a)) * r0, sun + Vector2(cos(a), sin(a)) * (r0 + 34.0 * (1.0 - split)),
			INK, 6.0, true)
	for k in 8:
		var a := -PI * 0.5 + k * TAU / 8.0
		var target := sun + Vector2(cos(a) * 290.0, sin(a) * 220.0 + 120.0)
		var e := smoothstep(1.2 + k * 0.12, 4.0 + k * 0.12, t)
		if e <= 0.0:
			continue
		var bend := Vector2(-sin(a), cos(a)) * 80.0 * sin(e * PI)
		var pos := sun.lerp(target, e) + bend
		# al llegar, cada Brasa se hunde en su mundo (un círculo de tinta)
		if e >= 1.0:
			draw_circle(target, 30.0, INK, true, -1, true)
		glow(pos, 46.0, Color(1.0, 0.55, 0.15))
		draw_circle(pos, 10.0, Color("ffcf70"), true, -1, true)


# --- 4. La expedición de Elva Soler -------------------------------------------------

func _expedition() -> void:
	var w := size.x
	var h := size.y
	# la superficie arriba, nevada, con el castillete; debajo, la oscuridad
	_sky(Color("2a1014"), Color("5a2420"), Color("7a3a2a"), 0.12)
	vgrad(Rect2(0, h * 0.12, w, h * 0.88), Color("1e100c"), Color("050303"))
	draw_rect(Rect2(0, h * 0.12, w, 16), SNOW)
	_headframe(Vector2(w * 0.5, h * 0.12 + 4.0), 1.0)
	# el camino en zigzag hacia el fondo
	var path := PackedVector2Array()
	var rows := 8
	for i in rows + 1:
		var y := h * 0.13 + i * (h * 0.62 / rows)
		path.append(Vector2(w * (0.2 if i % 2 == 0 else 0.8), y))
	draw_polyline(path, Color(1, 1, 1, 0.06), 34.0, true)
	var lengths: Array[float] = [0.0]
	for i in range(1, path.size()):
		lengths.append(lengths[-1] + path[i].distance_to(path[i - 1]))
	var total: float = lengths[-1]
	# cien faroles: el primero, el de Elva, más grande; se apagan al llegar abajo
	for i in range(99, -1, -1):
		var s := t * 0.13 - i * 0.0075
		if s <= 0.0:
			continue
		var fade := 1.0 - smoothstep(0.55, 0.95, s)
		if fade <= 0.0:
			continue
		var pos := _along(path, lengths, minf(s, 1.0) * total)
		var big := i == 0
		glow(pos, 34.0 if big else 18.0, Color(1.0, 0.7, 0.3, fade))
		draw_circle(pos, 5.0 if big else 3.0, Color(LIGHT, fade), true, -1, true)
	# la oscuridad del fondo se traga el camino
	vgrad(Rect2(0, h * 0.62, w, h * 0.4), Color(0, 0, 0, 0), Color(0, 0, 0, 1))


func _along(path: PackedVector2Array, lengths: Array[float], d: float) -> Vector2:
	for i in range(1, path.size()):
		if d <= lengths[i]:
			var seg := lengths[i] - lengths[i - 1]
			return path[i - 1].lerp(path[i], (d - lengths[i - 1]) / maxf(seg, 0.001))
	return path[path.size() - 1]


# --- 5. Tu mina ---------------------------------------------------------------------

func _your_mine() -> void:
	var w := size.x
	var h := size.y
	var zoom := 1.0 + smoothstep(0.0, 9.0, t) * 0.08
	draw_set_transform(Vector2(w * 0.5, h * 0.5) * (1.0 - zoom), 0.0, Vector2.ONE * zoom)
	_sky(Color("1e0c14"), Color("6a2c2a"), Color("d08a5a"), 0.62)
	_stars(20, 0.4)
	_sun(Vector2(w * 0.78, h * 0.3), 46.0, 0.34)
	var gy := h * 0.62
	vgrad(Rect2(0, gy, w, h - gy), Color("3a2018"), Color("120806"))
	draw_rect(Rect2(0, gy - 6, w, 22), SNOW)
	_headframe(Vector2(w * 0.34, gy), 1.5)
	# la caseta cerrada (el futuro Taller de la Orden)
	var hx := w * 0.6
	draw_rect(Rect2(hx, gy - 74, 120, 76), INK)
	poly([Vector2(-14, -70), Vector2(60, -112), Vector2(134, -70)], INK, Vector2(hx, gy))
	poly([Vector2(-14, -70), Vector2(60, -112), Vector2(134, -70), Vector2(60, -100)], SNOW, Vector2(hx, gy))
	for wx in [18, 76]:
		draw_rect(Rect2(hx + wx, gy - 54, 26, 24), Color("2e2228"))
	draw_line(Vector2(hx + 46, gy - 30), Vector2(hx + 74, gy - 10), Color("6a5a4a"), 5, true)  # tablones
	draw_line(Vector2(hx + 74, gy - 30), Vector2(hx + 46, gy - 10), Color("6a5a4a"), 5, true)
	# tú, con el pico oxidado al hombro
	var me := Vector2(w * 0.17, gy + 2.0)
	_person(me, 2.2, true)
	_snow(70, 70.0, 30.0)
	draw_set_transform(Vector2.ZERO)


# --- 6. Título ----------------------------------------------------------------------

func _title() -> void:
	var w := size.x
	var h := size.y
	_sky(Color("0e0406"), Color("4a1410"), Color("9a3a1a"), 0.75)
	_stars(50, 0.7)
	var grow := smoothstep(0.0, 6.0, t)
	var sun := Vector2(w * 0.5, h * 0.34)
	# chispas que suben desde la tierra hasta el Sol
	for k in 40:
		var life := fposmod(t * 0.35 + hash01(k, 1), 1.0)
		var start := Vector2(hash01(k, 2) * w, h * 0.78)
		var pos := start.lerp(sun, life * life) + Vector2(sin(t * 2.0 + k) * 10.0, 0)
		var a := sin(life * PI)
		draw_circle(pos, 2.0 + hash01(k, 3) * 2.5, Color(1.0, 0.7, 0.3, a), true, -1, true)
	_sun(sun, 130.0, lerpf(0.35, 0.75, grow) + sin(t * 2.4) * 0.03)
	_hills(h * 0.76, INK, 5)
	vgrad(Rect2(0, h * 0.76, w, h * 0.24), INK, Color.BLACK)
