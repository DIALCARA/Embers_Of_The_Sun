class_name MineBackdrop
extends MinePainter
## Escenario fijo de la mina: cielo, capas de roca, vetas, túneles y el guardián dormido.
## Se dibuja una sola vez (en un SubViewport) y pasa por el filtro de estilo del planeta.
## Lo que se mueve va aparte, en MineActors, sin filtro.
##
## Cielos, decorados y guardianes por planeta: métodos sky_<p.sky_fx>, decor_<p.decor>, boss_<p.boss_fx>.
## Si un planeta pide uno que aún no existe, simplemente no se dibuja.


func _draw() -> void:
	if L == null:
		return
	var w := L.size.x
	var sky := DayNight.sky(p)  # según la hora real del jugador
	vgrad(Rect2(0, 0, w, L.surface_y * 0.6), sky[0], sky[1])
	vgrad(Rect2(0, L.surface_y * 0.6, w, L.surface_y * 0.4 + 4), sky[1], sky[2])
	if p.get("id", "") != "tierra":  # en la Tierra, sol, luna y estrellas los pone MineActors (según la hora)
		_extra("sky_", p.sky_fx)
	_strata()
	_extra("decor_", p.decor)
	_core()
	_surface()
	_shaft_and_tunnels()
	if L.depth == MineLayout.LAYERS:
		draw_set_transform(L.boss_pos, 0, Vector2(1.6, 1.0))
		for i in 6:
			draw_circle(Vector2.ZERO, 44 - i * 5, Color(0.03, 0.01, 0.02, 0.3), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		_extra("boss_", p.boss_fx)


func _extra(prefix: String, what: String) -> void:
	if what != "" and has_method(prefix + what):
		call(prefix + what)


func _strata() -> void:
	var w := L.size.x
	var bottom := L.size.y
	for i in MineLayout.LAYERS:
		var y0 := L.layer_tops[i]
		var y1 := L.layer_tops[i + 1] if i < MineLayout.LAYERS - 1 else bottom
		var top := PackedVector2Array()
		for x in range(0, int(w) + 13, 12):
			top.append(Vector2(x, y0 + 7.0 * sin(x * 0.03 + i * 1.7)))
		var pts := top.duplicate()
		pts.append(Vector2(w, bottom))
		pts.append(Vector2(0, bottom))
		var cols := PackedColorArray()
		for q in pts:
			cols.append(Color(p.layers[i][0]).lerp(Color(p.layers[i][1]), clampf((q.y - y0) / (y1 - y0), 0, 1)))
		draw_polygon(pts, cols)
		if i > 0:
			draw_polyline(top, Color(Color(p.layers[i][2]), 0.8), 4, true)
		var n := int(w * (y1 - y0) / 2600.0)
		for k in n:  # motas y piedras
			var q := Vector2(hash01(k, i, 1) * w, y0 + 12 + hash01(k, i, 2) * (y1 - y0 - 20))
			blob(q, 4 + hash01(k, i, 3) * 11, Color(Color(p.layers[i][2] if k % 3 else p.layers[i][1]), 0.45), 6, k + i * 100)
	for k in L.veins.size():
		var q := L.veins[k]
		blob(q, 11, GOLD_D, 6, k)
		blob(q + Vector2(-2, -2), 8, GOLD, 6, k + 50)
		draw_circle(q + Vector2(-4, -4), 2.5, Color(1, 1, 0.85), true, -1, true)
	if L.layer_tops.size() > 3:  # cristales en la 3.ª capa
		for k in 10:
			var q := Vector2(30 + hash01(k, 21) * (w - 60), lerpf(L.layer_tops[2] + 14, L.layer_tops[3] - 14, hash01(k, 22)))
			var t := L.tunnels[2]
			if q.y > t.position.y - 18 and q.y < t.end.y + 18:
				continue
			_crystal(q, 13 + hash01(k, 24) * 9, (hash01(k, 23) - 0.5) * 0.8)
	var cy := L.layer_tops[3] + L.layer_height() * 0.15  # grieta en la 4.ª capa
	var line := PackedVector2Array()
	for x in range(0, int(w) + 25, 24):
		line.append(Vector2(x, cy + (hash01(x, 7) - 0.5) * 18))
	draw_polyline(line, Color(pc("crack"), 0.25), 16, true)
	draw_polyline(line, pc("crack").darkened(0.15), 5, true)
	draw_polyline(line, pc("crack").lightened(0.4), 2, true)


func _crystal(q: Vector2, h: float, rot: float) -> void:
	glow(q, h * 2.0, pc("crystal"), 4)
	var w := h * 0.45
	var t := Transform2D(rot, q)
	draw_colored_polygon(PackedVector2Array([t * Vector2(0, -h), t * Vector2(0, h * 0.8), t * Vector2(-w, h * 0.5), t * Vector2(-w, -h * 0.5)]), pc("crystal").lightened(0.3))
	draw_colored_polygon(PackedVector2Array([t * Vector2(0, -h), t * Vector2(w, -h * 0.5), t * Vector2(w, h * 0.5), t * Vector2(0, h * 0.8)]), pc("crystal").darkened(0.3))


func _core() -> void:
	var c := Vector2(L.size.x * 0.55, L.bottom_y + 70.0)
	for i in 12:
		var t := float(i) / 11.0
		draw_circle(c, 170 - t * 120, Color(pc("core", 0).lerp(pc("core", 1), t), 0.22 + t * 0.2), true, -1, true)


func _surface() -> void:
	var w := L.size.x
	var sy := L.surface_y
	var line := PackedVector2Array()
	for x in range(0, int(w) + 13, 12):
		line.append(Vector2(x, sy + sin(x * 0.05) * 3))
	var fill := line.duplicate()
	fill.append(Vector2(w, sy + 22))
	fill.append(Vector2(0, sy + 22))
	var shade := DayNight.night() * 0.55
	draw_colored_polygon(fill, pc("surface", 0).darkened(shade))
	draw_polyline(line, pc("surface", 1).darkened(shade), 5, true)
	# el castillete y las casetas, sin filtro (en MineActors), igual que el cielo de la Tierra


func _shaft_and_tunnels() -> void:
	var s := L.shaft
	box(s, DARK, 8)
	for rx in [s.position.x + 8, s.end.x - 8]:
		draw_line(Vector2(rx, s.position.y + 2), Vector2(rx, s.end.y - 4), Color("6b5a4a"), 3, true)
	var y := s.position.y + 8
	while y < s.end.y - 4:
		draw_line(Vector2(s.position.x + 8, y), Vector2(s.end.x - 8, y), Color("3e2a1c"), 3, true)
		y += 24
	for i in L.depth:
		var r := L.tunnels[i]
		box(r.grow(4), Color(0, 0, 0, 0.3), 24)
		box(r, DARK, 22)
		draw_line(Vector2(r.position.x, r.end.y - 8), Vector2(r.end.x - 16, r.end.y - 8), Color("6b5a4a"), 3, true)
		var x := r.position.x + 40.0
		while x < r.end.x - 30.0:  # entibado de madera
			draw_rect(Rect2(x, r.position.y + 2, 7, r.size.y - 6), Color("7a5434"))
			draw_rect(Rect2(x - 10, r.position.y + 2, 27, 6), Color("8c6440"))
			x += 96.0


# --- cielos --------------------------------------------------------------------

func sky_dying_sun() -> void:
	var sun := Vector2(L.size.x * 0.77, L.surface_y * 0.62)
	glow(sun, 110, Color("fff0d0"))
	draw_circle(sun, 30, Color("fff4e0"), true, -1, true)
	draw_circle(sun, 30, Color("6a3a20"), false, 4, true)
	for k in 16:  # estrellas tenues
		draw_circle(Vector2(hash01(k, 1) * L.size.x, hash01(k, 2) * L.surface_y * 0.5), 1.0 + hash01(k, 3) * 1.6,
			Color(1, 1, 1, 0.3 + hash01(k, 4) * 0.4), true, -1, true)


# --- decorados -------------------------------------------------------------------

func decor_meander() -> void:
	var y := L.surface_y + 14.0
	draw_rect(Rect2(0, y, L.size.x, 28), Color("f0c090"))
	var line := PackedVector2Array()
	var x := -10.0
	while x < L.size.x + 20:
		for v in [Vector2(0, 24), Vector2(0, 4), Vector2(20, 4), Vector2(20, 18), Vector2(7, 18), Vector2(7, 11), Vector2(13, 11), Vector2(13, 24), Vector2(28, 24)]:
			line.append(Vector2(x, y) + v)
		x += 28.0
	draw_polyline(line, Color("1a0e08"), 4, true)
	draw_rect(Rect2(0, y, L.size.x, 3), Color("1a0e08"))
	draw_rect(Rect2(0, y + 26, L.size.x, 3), Color("1a0e08"))


# --- guardianes ------------------------------------------------------------------

func boss_eyes() -> void:
	var b := L.boss_pos
	for e in [b + Vector2(-18, 0), b + Vector2(18, 0)]:
		glow(e, 24, pc("boss_color"), 4)
		poly([Vector2(-9, 0), Vector2(0, -4), Vector2(9, 0), Vector2(0, 4)], pc("boss_color"), e)


func boss_gea() -> void:
	var b := L.boss_pos
	for k in 9:  # raíces
		var a := k * TAU / 9.0
		var pts := PackedVector2Array()
		for s in 5:
			pts.append(b + Vector2(cos(a), sin(a) * 0.55) * (36 + s * 22) + Vector2(sin(s + k) * 7, 0))
		draw_polyline(pts, Color("2a1a10"), 6 - k % 3, true)
	ellipse(b, 38, 46, Color("3a2418"))
	var ec := pc("boss_color")
	for ex in [-15, 15]:
		draw_arc(b + Vector2(ex, -6), 9, 0.2, PI - 0.2, 12, ec, 4, true)
	draw_line(b + Vector2(0, -2), b + Vector2(-3, 12), ec, 3, true)
	draw_arc(b + Vector2(0, 24), 11, PI + 0.4, TAU - 0.4, 12, ec, 3, true)
