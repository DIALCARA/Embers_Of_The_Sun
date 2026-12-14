class_name WorkshopRoom
extends RoomView
## El taller de Ferra por dentro, en 3 zonas:
##   - La forja: el horno, Ferra en el yunque con el tablero de llaves, el plano de la Brida y la pizarra.
##   - El banco: la perforadora de Ada en su soporte y el pico en el tornillo, con sus tallas.
##   - El rincón de Elva: la ventana, la mesa con el diario, la vitrina de minerales y, tras Gea, Elva.


func _init() -> void:
	super()
	zones = 3


func spots() -> Array:
	var w := zw()
	var out := [
		{"id": "llaves", "zone": 0, "rect": Rect2(w * 0.56 - 90, 120, 220, FL - 120), "name": tr("Llaves de brasa")},
		{"id": "pizarra", "zone": 0, "rect": Rect2(w * 0.78, 96, w * 0.19, 170), "name": tr("Pizarra")},
		{"id": "perforadora", "zone": 1, "rect": Rect2(w * 0.3 - 96, FL - 160, 250, 160), "name": tr("Perforadora")},
		{"id": "tallas", "zone": 1, "rect": Rect2(w * 0.62, 226, w * 0.32, 110), "name": tr("Tallas del pico")},
		{"id": "diario", "zone": 2, "rect": Rect2(w * 0.38, 262, w * 0.3, 96), "name": tr("Diario")},
		{"id": "vitrina", "zone": 2, "rect": Rect2(w * 0.73, 96, w * 0.23, FL - 110), "name": tr("Vitrina")},
	]
	if Workshop.brida_plan_known():
		out.append({"id": "brida", "zone": 0, "rect": Rect2(w * 0.31, 70, w * 0.16, 110), "name": tr("Brida")})
	if Workshop.selene_count() > 0 or Selene.is_night(Saves.now()):
		out.append({"id": "ventana", "zone": 2, "rect": Rect2(w * 0.05, 66, w * 0.27, 190), "name": tr("Ventana")})
	if Workshop.elva_freed:
		out.append({"id": "brasa", "zone": 2, "rect": Rect2(w * 0.2 - 46, FL - 170, 96, 170), "name": tr("Elva")})
	return out


func _paint() -> void:
	var w := zw()
	wall(-60, w * 3 + 60, Color("3a2414"), Color("24160c"))
	_forge(0.0, w)
	_bench(w, w)
	_corner(w * 2.0, w)
	beam(w)
	beam(w * 2.0)
	for k in 3:
		lamp(Vector2(w * k + w * 0.5, 40))


# --- La forja ----------------------------------------------------------------------------

func _forge(x0: float, w: float) -> void:
	# el horno de ladrillo, con su boca encendida y la chimenea
	var fx := x0 + w * 0.03
	var fw := w * 0.25
	draw_rect(Rect2(fx + fw * 0.3, 0, fw * 0.4, 200), Color("4a2a1e"))
	draw_rect(Rect2(fx, 190, fw, FL - 190), Color("6a3424"))
	for row in 9:
		var y := 200.0 + row * 28.0
		draw_line(Vector2(fx, y), Vector2(fx + fw, y), Color(0, 0, 0, 0.25), 2)
		for col in 4:
			var bx := fx + fmod(col * fw / 4.0 + (row % 2) * fw / 8.0, fw)
			draw_line(Vector2(bx, y), Vector2(bx, y + 28), Color(0, 0, 0, 0.2), 2)
	var mouth := Rect2(fx + fw * 0.18, 300, fw * 0.64, 110)
	var flick := 0.5 + 0.5 * sin(t * 7.0) * sin(t * 3.3)
	glow(mouth.get_center() + Vector2(0, 20), 150.0, Color(1.0, 0.45, 0.15, 0.35 + 0.1 * flick))
	_rbox(mouth, Color("1a0a04"), 40)
	for k in 5:
		var px := mouth.position.x + 18 + k * (mouth.size.x - 36) / 4.0
		var hh := 30.0 + 22.0 * absf(sin(t * 5.0 + k * 1.7))
		draw_colored_polygon(PackedVector2Array([Vector2(px - 14, mouth.end.y - 8), Vector2(px, mouth.end.y - 8 - hh),
			Vector2(px + 14, mouth.end.y - 8)]), Color("ff8a2a").lerp(Color("ffd060"), 0.5 * flick))
	# el plano de la Brida, clavado en la pared
	if Workshop.brida_plan_known():
		var r := Rect2(x0 + w * 0.31, 70, w * 0.16, 110)
		draw_rect(r, Color("e8d8b0"))
		draw_rect(r, Color("8a6a3a"), false, 3)
		var c := r.get_center()
		draw_arc(c, 30, 0, TAU, 32, Color("5a3a24"), 3, true)
		draw_arc(c, 18, 0, TAU, 24, Color("5a3a24"), 2, true)
		for k in 8:
			var a := TAU * k / 8.0
			var got: bool = Workshop.brida.size() > k
			draw_circle(c + Vector2(cos(a), sin(a)) * 30, 5, Color("ff8a3a") if got else Color("8a6a3a"), true, -1, true)
		draw_circle(r.position + Vector2(r.size.x * 0.5, 6), 5, Color("aa3a2a"), true, -1, true)
	# el tablero de las llaves de brasa (una colgada por cada Hundido liberado, hasta 10)
	var kr := Rect2(x0 + w * 0.47, 132, w * 0.2, 54)
	_rbox(kr, Color("5a3a22"), 8)
	var keys := mini(Workshop.rescued, 10)
	for k in 10:
		var kp := kr.position + Vector2(14 + k * (kr.size.x - 28) / 9.0, 14)
		draw_circle(kp, 3, Color("2a1a0e"), true, -1, true)
		if k < keys:
			draw_line(kp, kp + Vector2(0, 26), Color("ffb060"), 3, true)
			draw_circle(kp + Vector2(0, 30), 5, Color("ffb060"), false, 2.5, true)
	if Workshop.keys_unlocked() and Workshop.rescued < Workshop.SUNKEN_MAX:  # la llave que se está forjando
		glow(Vector2(x0 + w * 0.56 + 68, FL - 50), 30.0, Color(1.0, 0.6, 0.2, 0.5 + 0.2 * sin(t * 4.0)))
	# Ferra en el yunque
	_at(Vector2(x0 + w * 0.56, FL), 1.9)
	ferra(Vector2.ZERO, Workshop.level("ferra"))
	_base()
	# la pizarra de Ferra
	var pr := Rect2(x0 + w * 0.78, 96, w * 0.19, 170)
	draw_rect(pr.grow(8), Color("6a4a2a"))
	draw_rect(pr, Color("24382c"))
	var chalk := Color(0.92, 0.95, 0.9, 0.75)
	for k in 4:
		var y := pr.position.y + 30 + k * 34
		var ln := pr.size.x * (0.8 - 0.15 * (k % 3))
		draw_line(Vector2(pr.position.x + 14, y), Vector2(pr.position.x + 14 + ln, y + sin(k * 3.0) * 3), chalk, 3, true)
	draw_circle(pr.position + Vector2(pr.size.x - 26, 30), 12, chalk, false, 3, true)
	draw_rect(Rect2(pr.position.x + 10, pr.end.y + 8, 40, 8), Color("e8e8e0"))


# --- El banco ----------------------------------------------------------------------------

func _bench(x0: float, w: float) -> void:
	# la pared de herramientas
	var pb := Rect2(x0 + w * 0.06, 74, w * 0.88, 120)
	draw_rect(pb, Color("5a3e26"))
	for gx in 14:
		for gy in 4:
			draw_circle(pb.position + Vector2(14 + gx * (pb.size.x - 28) / 13.0, 16 + gy * 29), 2, Color(0, 0, 0, 0.3), true, -1, true)
	var tool := Color("9aa0a8")
	var hx := pb.position.x + 30
	draw_line(Vector2(hx, 92), Vector2(hx, 170), Color("8a5a34"), 6)  # martillo
	draw_rect(Rect2(hx - 16, 86, 32, 14), tool)
	var sx := pb.position.x + pb.size.x * 0.25
	draw_colored_polygon(PackedVector2Array([Vector2(sx, 96), Vector2(sx + 90, 104), Vector2(sx + 90, 124), Vector2(sx, 120)]), tool)  # sierra
	draw_rect(Rect2(sx - 26, 94, 28, 28), Color("8a5a34"))
	for k in 3:  # llaves inglesas
		var kx := pb.position.x + pb.size.x * 0.58 + k * 30
		draw_line(Vector2(kx, 92), Vector2(kx, 150 + k * 8), tool, 6)
		draw_circle(Vector2(kx, 92), 8, tool, false, 4, true)
	gear(Vector2(pb.end.x - 50, 134), 22.0, t * 0.6, Color("b8a070"))
	# la perforadora de Ada, en su soporte
	var dx := x0 + w * 0.3
	draw_rect(Rect2(dx - 100, FL - 14, 240, 14), Color("4a4048"))
	_at(Vector2(dx, FL - 12), 2.0)
	drill(Vector2.ZERO)
	_base()
	# el banco con el tornillo y el pico
	var top := 336.0
	var bx := x0 + w * 0.58
	var bw := w * 0.4
	draw_rect(Rect2(bx, top, bw, 18), Color("7a5232"))
	draw_rect(Rect2(bx + 12, top + 18, 16, FL - top - 18), Color("5a3a22"))
	draw_rect(Rect2(bx + bw - 28, top + 18, 16, FL - top - 18), Color("5a3a22"))
	var vx := bx + bw * 0.5
	draw_rect(Rect2(vx - 34, top - 26, 68, 26), Color("5a5e66"))
	draw_rect(Rect2(vx - 6, top - 40, 12, 14), Color("3a3e46"))
	draw_line(Vector2(vx + 34, top - 14), Vector2(vx + 62, top - 14), Color("3a3e46"), 5)
	# el pico, con sus huecos y las tallas engarzadas
	var ph := Vector2(vx, top - 40)
	draw_line(ph, ph + Vector2(0, -62), Color("8a5a34"), 9, true)
	var head := ph + Vector2(0, -66)
	draw_polyline(PackedVector2Array([head + Vector2(-70, 22), head + Vector2(-30, -2), head, head + Vector2(30, -2), head + Vector2(70, 22)]),
		Color("c8d4e0"), 12, true)
	var open := Workshop.sockets_open()
	for k in 3:
		var sp := head + Vector2((k - 1) * 30, -2 + (0 if k == 1 else 1))
		if k >= open:
			draw_circle(sp, 6, Color("3a3e46"), true, -1, true)
			continue
		var id: String = Workshop.sockets[k]
		if id == "":
			draw_circle(sp, 7, Color("1a1a20"), true, -1, true)
			draw_circle(sp, 7, Color("f2b134"), false, 2, true)
		else:
			var col := Workshop.cut_color(Workshop.cut_index(id))
			glow(sp, 18.0, Color(col, 0.6))
			draw_circle(sp, 7, col, true, -1, true)


# --- El rincón de Elva -------------------------------------------------------------------

func _corner(x0: float, w: float) -> void:
	window(Rect2(x0 + w * 0.05, 66, w * 0.27, 190))
	if Selene.is_night(Saves.now()):  # la luz de Selene entra por la ventana
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + w * 0.05, 256), Vector2(x0 + w * 0.32, 256),
			Vector2(x0 + w * 0.5, FL), Vector2(x0 + w * 0.12, FL)]), Color(0.75, 0.85, 1.0, 0.1 + 0.04 * sin(t * 2.0)))
	# la mesa con el diario abierto y la vela
	var top := 340.0
	var dx := x0 + w * 0.36
	var dw := w * 0.34
	draw_rect(Rect2(dx, top, dw, 16), Color("6a4228"))
	draw_rect(Rect2(dx + 10, top + 16, 14, FL - top - 16), Color("4a2e1a"))
	draw_rect(Rect2(dx + dw - 24, top + 16, 14, FL - top - 16), Color("4a2e1a"))
	var book := Vector2(dx + dw * 0.48, top - 6)
	draw_colored_polygon(PackedVector2Array([book + Vector2(-70, 0), book + Vector2(-66, -40), book + Vector2(0, -34), book]), Color("efe2c0"))
	draw_colored_polygon(PackedVector2Array([book, book + Vector2(0, -34), book + Vector2(66, -40), book + Vector2(70, 0)]), Color("e6d6b0"))
	draw_line(book, book + Vector2(0, -34), Color("8a6a3a"), 2)
	for k in 4:
		draw_line(book + Vector2(-58, -30 + k * 7), book + Vector2(-10, -26 + k * 7), Color(0.35, 0.25, 0.15, 0.55), 1.5)
		draw_line(book + Vector2(10, -26 + k * 7), book + Vector2(56, -30 + k * 7), Color(0.35, 0.25, 0.15, 0.55), 1.5)
	var cx := dx + dw * 0.88
	draw_rect(Rect2(cx - 6, top - 34, 12, 34), Color("f0e8d0"))
	var fl := Vector2(cx, top - 44 + sin(t * 9.0) * 1.5)
	glow(fl, 50.0, Color(1.0, 0.8, 0.4, 0.4))
	draw_colored_polygon(PackedVector2Array([fl + Vector2(-5, 6), fl + Vector2(0, -10), fl + Vector2(5, 6)]), Color("ffd060"))
	# Elva, ya libre, con el farol de la Brasa
	if Workshop.elva_freed:
		_at(Vector2(x0 + w * 0.2, FL), 1.6)
		elva(Vector2.ZERO)
		_base()
		var lp := Vector2(dx + dw * 0.14, top - 22)
		glow(lp, 60.0, Color(1.0, 0.5, 0.15, 0.5 + 0.15 * sin(t * 2.5)))
		_rbox(Rect2(lp - Vector2(12, 18), Vector2(24, 36)), Color("2a2026"), 5)
		draw_circle(lp, 8, Color("ff8a3a"), true, -1, true)
	# la vitrina: los minerales encontrados en sus baldas, y los objetos abajo
	var vr := Rect2(x0 + w * 0.73, 96, w * 0.23, FL - 110)
	draw_rect(vr.grow(8), Color("4a2e1a"))
	draw_rect(vr, Color(0.55, 0.7, 0.8, 0.18))
	var ids: Array = Workshop.MINERALS.keys()
	for shelf in 3:
		var y := vr.position.y + 90 + shelf * 92
		draw_rect(Rect2(vr.position.x, y, vr.size.x, 6), Color("6a4228"))
		if shelf == 2:
			var n := mini(Workshop.total_items(), 4)
			for k in n:
				draw_rect(Rect2(vr.position.x + 12 + k * 30, y - 22, 24, 22), Color("8a6a3a"))
				draw_rect(Rect2(vr.position.x + 12 + k * 30, y - 22, 24, 22), Color("3a2819"), false, 2)
			continue
		for k in 4:
			var i := shelf * 4 + k
			if i >= ids.size():
				break
			var c := Vector2(vr.position.x + 20 + k * (vr.size.x - 40) / 3.0, y - 14)
			if Workshop.minerals.has(ids[i]):
				var col := Color(Workshop.MINERALS[ids[i]].color)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 10), c + Vector2(-6, -8), c + Vector2(0, -14),
					c + Vector2(7, -6), c + Vector2(9, 10)]), col)
				if sin(t * 1.3 + i * 1.7) > 0.9:
					star(c + Vector2(3, -8), 5.0)
			else:
				draw_circle(c, 7, Color(0, 0, 0, 0.3), true, -1, true)
	draw_line(vr.position + Vector2(vr.size.x * 0.5, 0), vr.position + Vector2(vr.size.x * 0.5, vr.size.y), Color("4a2e1a"), 3)
	draw_line(vr.position + Vector2(10, 20), vr.position + Vector2(40, 60), Color(1, 1, 1, 0.25), 3)
