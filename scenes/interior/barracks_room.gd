class_name BarracksRoom
extends RoomView
## El barracón por dentro, en 3 zonas:
##   - Las literas: se van llenando con los Hundidos liberados (hasta 99); el saco de las geodas que traen.
##   - La mesa: Bram, Nita, Ada y Ferra, cada uno con el aspecto de su nivel (si está de expedición, falta).
##   - La salida: el tablón de la cuadrilla de expedición y la campana del turno extra.

const CREW := ["bram", "nita", "ada", "ferra"]
const BEDS := 8


func _init() -> void:
	super()
	zones = 3


func spots() -> Array:
	var w := zw()
	var out := [
		{"id": "literas", "zone": 0, "rect": Rect2(w * 0.04, 92, w * 0.62, FL - 100), "name": tr("Literas")},
		{"id": "saco", "zone": 0, "rect": Rect2(w * 0.74, FL - 120, w * 0.2, 112), "name": tr("Geodas")},
		{"id": "tablon", "zone": 2, "rect": Rect2(w * 0.06, 90, w * 0.42, 164), "name": tr("Tablón")},
		{"id": "campana", "zone": 2, "rect": Rect2(w * 0.62, 70, w * 0.3, 220), "name": tr("Campana")},
	]
	for i in CREW.size():
		var x := w * (0.14 + i * 0.24)
		out.append({"id": CREW[i], "zone": 1, "rect": Rect2(x - 62, FL - 190, 124, 186), "name": Workshop.member_short(CREW[i])})
	return out


func _paint() -> void:
	var w := zw()
	wall(-60, w * 3 + 60, Color("40301e"), Color("2a1c10"))
	_bunks(0.0, w)
	_table(w, w)
	_exit(w * 2.0, w)
	beam(w)
	beam(w * 2.0)
	for k in 3:
		lamp(Vector2(w * k + w * 0.5, 40))


## Las literas: BEDS camas; la cama k se ocupa cuando hay más de k·12 liberados (8 camas ≈ 99).
func _bunks(x0: float, w: float) -> void:
	var sign_r := Rect2(x0 + w * 0.2, 60, w * 0.3, 30)
	_rbox(sign_r, Color("2a1a0e"), 6)
	text_at(sign_r.position + Vector2(0, 23), "%d / %d" % [Workshop.rescued, Workshop.SUNKEN_MAX], 20, Color("ffd060"), sign_r.size.x)
	var bw := w * 0.62 / 4.0
	for b in 4:
		var bx := x0 + w * 0.04 + b * bw
		var post := Color("5a3a22")
		draw_rect(Rect2(bx + 4, 110, 10, FL - 110), post)
		draw_rect(Rect2(bx + bw - 14, 110, 10, FL - 110), post)
		for level in 2:
			var y := 230.0 + level * 160.0 - 0.0
			var k := b * 2 + level
			draw_rect(Rect2(bx + 4, y, bw - 8, 14), post.lightened(0.1))
			draw_rect(Rect2(bx + 14, y - 16, bw - 28, 16), Color("c8bca0"))  # el colchón
			if Workshop.rescued > k * 12:
				var mid := bx + bw * 0.5
				draw_colored_polygon(PackedVector2Array([Vector2(bx + 22, y - 14), Vector2(mid - 10, y - 36), Vector2(mid + 30, y - 30),
					Vector2(bx + bw - 18, y - 14)]), Color("6a7a5a").lerp(Color("8a5a4a"), float(k % 3) / 2.0))
				draw_circle(Vector2(bx + 30, y - 26), 11, Color("d0a888"), true, -1, true)  # la cabeza
				draw_circle(Vector2(bx + 30, y - 32), 11, Color("c8a040"), true, -1, true)  # el casco de la Orden
				var lp := Vector2(bx + bw - 14, y - 40)  # su farol, colgado del poste
				glow(lp, 22.0, Color(1.0, 0.8, 0.4, 0.35 + 0.1 * sin(t * 2.0 + k)))
				draw_circle(lp, 4, Color("ffe7a8"), true, -1, true)
				if k == 0:
					text_at(Vector2(bx + 40, y - 46), "z", 16, Color(1, 1, 1, 0.4 + 0.3 * sin(t * 2.0)))
	# el saco de geodas que traen los liberados
	var sc := Vector2(x0 + w * 0.84, FL - 6)
	var pend := Workshop.pending_geodes()
	draw_colored_polygon(PackedVector2Array([sc + Vector2(-52, 0), sc + Vector2(-44, -70), sc + Vector2(-18, -92), sc + Vector2(18, -92),
		sc + Vector2(44, -70), sc + Vector2(52, 0)]), Color("8a6a40"))
	draw_line(sc + Vector2(-20, -86), sc + Vector2(20, -86), Color("4a3020"), 4)
	var shown := mini(pend, 6)
	for k in shown:
		var gp := sc + Vector2(-24 + (k % 3) * 24, -96 - (k / 3) * 16)
		glow(gp, 20.0, Color(0.55, 0.9, 1.0, 0.5))
		InventoryChip.Icon.paint(self, InventoryChip.GEODE, gp, 10.0)


## La mesa de la cuadrilla, con sus jarras; delante, cada uno (o su hueco si está fuera).
func _table(x0: float, w: float) -> void:
	var top := 320.0
	draw_rect(Rect2(x0 + w * 0.04, top, w * 0.92, 16), Color("7a5232"))
	for lx in [0.08, 0.5, 0.88]:
		draw_rect(Rect2(x0 + w * lx, top + 16, 14, FL - top - 16), Color("5a3a22"))
	for k in 5:
		var mx := x0 + w * (0.12 + k * 0.19)
		draw_rect(Rect2(mx, top - 22, 18, 22), Color("b8b0a0"))
		draw_arc(Vector2(mx + 20, top - 11), 6, -PI * 0.5, PI * 0.5, 8, Color("b8b0a0"), 3)
	# un mapa de la mina, en la pared
	var m := Rect2(x0 + w * 0.3, 90, w * 0.4, 150)
	draw_rect(m, Color("e0d0a8"))
	draw_rect(m, Color("8a6a3a"), false, 3)
	for k in 4:
		var y := m.position.y + 30 + k * 30
		draw_line(Vector2(m.position.x + 14, y), Vector2(m.end.x - 14, y), Color(0.4, 0.28, 0.16, 0.35), 2)
	draw_line(m.position + Vector2(m.size.x * 0.5, 10), m.position + Vector2(m.size.x * 0.5, m.size.y - 10), Color("aa3a2a"), 3)
	for i in CREW.size():
		var foot := Vector2(x0 + w * (0.14 + i * 0.24), FL)
		if Workshop.is_away(CREW[i]):  # de expedición: su sitio vacío, con el casco colgado
			draw_rect(Rect2(foot.x - 2, FL - 150, 4, 30), Color("5a3a22"))
			draw_circle(foot + Vector2(0, -116), 16, Color("f0b030").darkened(0.3), true, -1, true)
			text_at(foot + Vector2(-60, -60), tr("de expedición"), 17, Color(1, 1, 1, 0.55), 120)
			continue
		_at(foot, 1.55)
		if CREW[i] == "ferra":
			ferra(Vector2.ZERO, Workshop.level("ferra"), false)
		else:
			crew_member(CREW[i], Vector2.ZERO)
		_base()
		_level_dots(foot + Vector2(0, -176), Workshop.level(CREW[i]))


func _level_dots(c: Vector2, lv: int) -> void:
	for k in Workshop.MAX_LEVEL:
		draw_circle(c + Vector2((k - 2) * 14, 0), 5, Color("f2b134") if k < lv else Color("5a4030"), true, -1, true)


## La salida: la puerta a la mina, el tablón de las salidas y la campana del turno extra.
func _exit(x0: float, w: float) -> void:
	# la puerta, abierta, con la luz roja de fuera
	var door := Rect2(x0 + w * 0.5 - 40, 250, 80, FL - 250)
	draw_rect(door.grow(8), Color("2a1a0e"))
	draw_rect(door, Color("d0703a").darkened(0.2))
	# el tablón: una nota por hueco de la cuadrilla de expedición
	var br := Rect2(x0 + w * 0.06, 96, w * 0.42, 150)
	draw_rect(br.grow(8), Color("5a3a22"))
	draw_rect(br, Color("b08a5a"))
	var slots := 3
	for k in slots:
		var nr := Rect2(br.position + Vector2(14 + k * (br.size.x - 28) / 3.0, 20 + (k % 2) * 12), Vector2((br.size.x - 56) / 3.0, 90))
		var open := k < Workshop.trip_slots() and Workshop.trips_unlocked()
		draw_rect(nr, Color("f0e8d0") if open else Color("8a7050"))
		draw_circle(nr.position + Vector2(nr.size.x * 0.5, 6), 4, Color("aa3a2a"), true, -1, true)
		if k < Workshop.trips.size():
			var tr_: Dictionary = Workshop.trips[k]
			var back := Workshop.trip_left(tr_) <= 0.0
			text_at(nr.position + Vector2(0, 40), Workshop.member_short(tr_.member), 16, Color("3a2414"), nr.size.x)
			draw_circle(nr.position + Vector2(nr.size.x * 0.5, 64), 9, Color("8ee06a") if back else Color("e0a040"), true, -1, true)
		elif open:
			for l in 3:
				draw_line(nr.position + Vector2(8, 34 + l * 14), nr.position + Vector2(nr.size.x - 8, 34 + l * 14), Color(0.3, 0.2, 0.1, 0.3), 2)
	# la campana: se mece y brilla cuando hay turno extra gratis
	var bc := Vector2(x0 + w * 0.77, 110)
	draw_line(Vector2(bc.x - 70, 90), Vector2(bc.x + 30, 90), Color("3a2414"), 10)
	draw_rect(Rect2(bc.x + 22, 90, 10, FL - 90), Color("3a2414"))
	var free := Shop.can_claim_free_boost()
	var a := sin(t * 3.0) * (0.25 if free else 0.04)
	var dir := Vector2(sin(a), cos(a))
	var perp := Vector2(dir.y, -dir.x)
	var mouth := bc + dir * 110
	if free:
		glow(bc + dir * 70, 90.0, Color(1.0, 0.8, 0.3, 0.35 + 0.15 * sin(t * 4.0)))
	draw_line(Vector2(bc.x, 90), bc, Color("3a2414"), 4)
	draw_colored_polygon(PackedVector2Array([bc + perp * 22, bc - perp * 22, mouth - perp * 52, mouth + perp * 52]), Color("c99a3a"))
	draw_circle(bc, 22, Color("c99a3a"), true, -1, true)
	draw_line(mouth - perp * 52, mouth + perp * 52, Color("8a6a1a"), 6)
	draw_circle(mouth + dir * 8, 9, Color("6a4a1a"), true, -1, true)
	if Shop.boost_active():  # el humo de la caldera: el turno extra está en marcha
		for k in 4:
			var u := fposmod(t * 0.6 + k * 0.25, 1.0)
			draw_circle(Vector2(x0 + w * 0.5 + sin(t + k) * 10.0, 240 - u * 120.0), 8.0 + u * 14.0, Color(0.8, 0.8, 0.8, 0.35 * (1.0 - u)), true, -1, true)
		text_at(Vector2(bc.x - 80, 330), "x%d" % int(Shop.boost_mult), 34, Color("8ee06a"), 160)
