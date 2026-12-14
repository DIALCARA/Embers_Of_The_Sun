class_name JuntaRoom
extends RoomView
## La oficina de la Junta por dentro, en 2 zonas:
##   - El despacho: la mesa del delegado (volver a la superficie: brilla cuando ya da reliquias) y
##     el casillero de las cartas de la Junta.
##   - La sala de la Orden: la estantería con las reliquias (cada una con su forma) y el cuadro de
##     honor de los logros, bajo el estandarte del sol.


func _init() -> void:
	super()
	zones = 2


func spots() -> Array:
	var w := zw()
	return [
		{"id": "mesa", "zone": 0, "rect": Rect2(w * 0.2, 250, w * 0.56, FL - 256), "name": tr("Volver a la superficie")},
		{"id": "cartas", "zone": 0, "rect": Rect2(w * 0.74, 90, w * 0.22, 130), "name": tr("Cartas")},
		{"id": "reliquias", "zone": 1, "rect": Rect2(w * 0.05, 80, w * 0.46, FL - 92), "name": tr("Reliquias")},
		{"id": "logros", "zone": 1, "rect": Rect2(w * 0.6, 150, w * 0.34, 190), "name": tr("Logros")},
	]


func _paint() -> void:
	var w := zw()
	# papel pintado verde oscuro con rayas, y zócalo de madera
	draw_rect(Rect2(-60, 0, w * 2 + 120, FL), Color("1e3028"))
	for k in int((w * 2 + 120) / 36.0):
		draw_rect(Rect2(-60 + k * 36, 0, 12, FL), Color(1, 1, 1, 0.03))
	draw_rect(Rect2(-60, FL - 90, w * 2 + 120, 90), Color("4a2e1a"))
	draw_line(Vector2(-60, FL - 90), Vector2(w * 2 + 60, FL - 90), Color("6a4228"), 4)
	draw_rect(Rect2(-60, FL, w * 2 + 120, H - FL), Color("3a1e14"))
	for k in int((w * 2 + 120) / 60.0):  # alfombra
		draw_rect(Rect2(-60 + k * 60, FL + 30, 30, 50), Color(0.55, 0.15, 0.12, 0.25))
	_office(0.0, w)
	_hall(w, w)
	beam(w)
	for k in 2:
		lamp(Vector2(w * k + w * 0.5, 40))


func _office(x0: float, w: float) -> void:
	window(Rect2(x0 + w * 0.06, 80, w * 0.2, 150))
	# el reloj de pared
	var cc := Vector2(x0 + w * 0.5, 130)
	draw_circle(cc, 40, Color("6a4228"), true, -1, true)
	draw_circle(cc, 32, Color("f0e8d0"), true, -1, true)
	var hr := DayNight.hour()
	var ah := TAU * fposmod(hr, 12.0) / 12.0 - PI * 0.5
	var am := TAU * fposmod(hr, 1.0) - PI * 0.5
	draw_line(cc, cc + Vector2(cos(ah), sin(ah)) * 16, Color("2a1a0e"), 4, true)
	draw_line(cc, cc + Vector2(cos(am), sin(am)) * 26, Color("2a1a0e"), 2, true)
	# el casillero de las cartas
	var cr := Rect2(x0 + w * 0.74, 90, w * 0.22, 130)
	draw_rect(cr.grow(6), Color("4a2e1a"))
	draw_rect(cr, Color("2a1a0e"))
	for k in 3:
		for j in 2:
			var cell := Rect2(cr.position + Vector2(6 + j * (cr.size.x - 12) / 2.0, 6 + k * 40), Vector2((cr.size.x - 18) / 2.0, 34))
			draw_rect(cell, Color("3a2414"))
			var i := k * 2 + j
			if i < Workshop.junta.size():
				draw_rect(Rect2(cell.position + Vector2(6, 8), cell.size - Vector2(12, 12)), Color("efe2c0"))
				draw_circle(cell.get_center() + Vector2(0, 2), 4, Color("aa3a2a"), true, -1, true)
	# la mesa del delegado: el libro de cuentas, el tintero y el sello
	var pending := Game.pending_relics() > 0
	var top := 300.0
	var dx := x0 + w * 0.2
	var dw := w * 0.56
	if pending:
		glow(Vector2(dx + dw * 0.5, top), 180.0, Color(1.0, 0.8, 0.35, 0.25 + 0.1 * sin(t * 3.0)))
	draw_rect(Rect2(dx, top, dw, 24), Color("5a3420"))
	draw_rect(Rect2(dx + 10, top + 24, dw - 20, FL - top - 30), Color("4a2a18"))
	for k in 2:
		draw_rect(Rect2(dx + 30 + k * (dw * 0.5), top + 44, dw * 0.5 - 60, 50), Color(0, 0, 0, 0.18))
	var book := Vector2(dx + dw * 0.42, top - 4)
	draw_rect(Rect2(book - Vector2(70, 26), Vector2(140, 26)), Color("efe2c0"))
	draw_line(book - Vector2(0, 26), book, Color("8a6a3a"), 2)
	for k in 3:
		draw_line(book + Vector2(-60, -20 + k * 7), book + Vector2(-8, -20 + k * 7), Color(0.3, 0.2, 0.1, 0.5), 1.5)
	draw_rect(Rect2(dx + dw * 0.72, top - 26, 22, 26), Color("1a1a2a"))  # el tintero
	draw_line(Vector2(dx + dw * 0.72 + 12, top - 26), Vector2(dx + dw * 0.72 + 30, top - 66), Color("f0e8d0"), 3, true)
	var seal := Vector2(dx + dw * 0.86, top - 14)
	draw_circle(seal, 14, Color("c99a4a"), true, -1, true)
	draw_rect(Rect2(seal.x - 5, seal.y - 34, 10, 22), Color("6a4228"))
	if pending:  # las reliquias que ya te esperan, sobre la mesa
		for k in mini(Game.pending_relics(), 3):
			var rp := Vector2(dx + dw * 0.12 + k * 26, top - 12)
			glow(rp, 22.0, Color(1.0, 0.85, 0.4, 0.5))
			InventoryChip.Icon.paint(self, InventoryChip.RELIC, rp, 11.0)


func _hall(x0: float, w: float) -> void:
	# el estandarte: un sol dorado sobre negro
	var sb := Rect2(x0 + w * 0.66, 20, w * 0.22, 110)
	draw_colored_polygon(PackedVector2Array([sb.position, sb.position + Vector2(sb.size.x, 0), sb.end,
		sb.position + Vector2(sb.size.x * 0.5, sb.size.y - 24), sb.position + Vector2(0, sb.size.y)]), Color("141414"))
	var sun := sb.position + Vector2(sb.size.x * 0.5, 44)
	for k in 10:
		var a := TAU * k / 10.0
		draw_line(sun + Vector2(cos(a), sin(a)) * 16, sun + Vector2(cos(a), sin(a)) * 26, Color("f2b134"), 3, true)
	draw_circle(sun, 13, Color("f2b134"), true, -1, true)
	# la estantería: 3 baldas de 4 reliquias (las que no tienes, en sombra)
	var sr := Rect2(x0 + w * 0.05, 80, w * 0.46, FL - 92)
	draw_rect(sr.grow(8), Color("4a2a18"))
	draw_rect(sr, Color("2a1a10"))
	for shelf in 3:
		var y := sr.position.y + 100 + shelf * 112
		draw_rect(Rect2(sr.position.x, y, sr.size.x, 10), Color("6a4228"))
		for k in 4:
			var i := shelf * 4 + k
			var c := Vector2(sr.position.x + 30 + k * (sr.size.x - 60) / 3.0, y - 24)
			_relic(i, c, i < Game.relics)
	# el cuadro de honor de los logros: una medalla por cada 10%
	var hr := Rect2(x0 + w * 0.6, 150, w * 0.34, 190)
	draw_rect(hr.grow(8), Color("c99a4a"))
	draw_rect(hr, Color("2a1414"))
	var total := maxi(1, Game.achievements.size())
	var got := Game.achievements_unlocked_count()
	var medals := int(round(10.0 * got / total))
	for k in 10:
		var mc := hr.position + Vector2(30 + (k % 5) * (hr.size.x - 60) / 4.0, 52 + (k / 5) * 74)
		if k < medals:
			draw_line(mc - Vector2(6, 26), mc, Color("aa3a2a"), 5)
			draw_line(mc + Vector2(6, -26), mc, Color("3a5aaa"), 5)
			draw_circle(mc, 12, Color("f2c040"), true, -1, true)
			draw_circle(mc, 6, Color("ffe08a"), true, -1, true)
		else:
			draw_circle(mc, 11, Color(1, 1, 1, 0.08), true, -1, true)
	text_at(Vector2(hr.position.x, hr.end.y - 12), "%d / %d" % [got, Game.achievements.size()], 18, Color("f2c040"), hr.size.x)


## Cada reliquia con nombre tiene su forma (Workshop.RELICS, en orden); en sombra si aún no es tuya.
func _relic(i: int, c: Vector2, have: bool) -> void:
	var col := Color("c99a4a") if have else Color(1, 1, 1, 0.07)
	var dark := Color("5a3a1a") if have else Color(1, 1, 1, 0.05)
	if have:
		glow(c, 30.0, Color(1.0, 0.85, 0.45, 0.25))
	match i:
		0:  # brújula
			draw_circle(c, 16, col, true, -1, true)
			draw_line(c + Vector2(0, -12), c + Vector2(0, 12), Color("aa3a2a") if have else dark, 3)
		1:  # casco
			draw_circle(c + Vector2(0, 6), 18, col, true, -1, true)
			draw_rect(Rect2(c.x - 22, c.y + 4, 44, 10), dark)
		2:  # mapas
			draw_rect(Rect2(c - Vector2(16, 14), Vector2(32, 28)), Color("e0d0a8") if have else col)
			draw_line(c - Vector2(10, 4), c + Vector2(10, 6), dark, 2)
		3:  # cucharón
			draw_line(c + Vector2(-14, -16), c + Vector2(4, 6), col, 4)
			draw_circle(c + Vector2(8, 10), 9, col, true, -1, true)
		4:  # farol
			draw_rect(Rect2(c - Vector2(10, 16), Vector2(20, 30)), col)
			draw_circle(c, 5, dark, true, -1, true)
		5:  # martillo
			draw_line(c + Vector2(0, 18), c + Vector2(0, -8), dark, 5)
			draw_rect(Rect2(c - Vector2(16, 18), Vector2(32, 12)), col)
		6:  # flauta
			draw_line(c + Vector2(-20, 8), c + Vector2(20, -8), col, 6)
		7:  # silbato
			draw_rect(Rect2(c - Vector2(14, 6), Vector2(22, 12)), col)
			draw_circle(c + Vector2(10, 4), 7, col, true, -1, true)
		8:  # catalejo
			draw_line(c + Vector2(-20, 10), c + Vector2(18, -10), col, 9)
		9:  # campana
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -14), c + Vector2(8, -14), c + Vector2(16, 14), c + Vector2(-16, 14)]), col)
		10:  # jirón del estandarte
			draw_rect(Rect2(c - Vector2(14, 16), Vector2(28, 30)), Color("141414") if have else col)
			draw_circle(c, 6, Color("f2b134") if have else dark, true, -1, true)
		11:  # la primera llave, rota
			draw_line(c + Vector2(-16, 0), c + Vector2(10, 0), Color("ffb060") if have else col, 4)
			draw_circle(c + Vector2(14, 0), 6, Color("ffb060") if have else col, false, 3, true)
		_:
			draw_circle(c, 12, col, true, -1, true)
