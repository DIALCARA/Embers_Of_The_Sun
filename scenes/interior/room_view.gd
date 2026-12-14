class_name RoomView
extends Control
## Una caseta por dentro (taller, barracón, Junta): una sala más ancha que la pantalla, dividida en
## zonas, que se desliza de lado con el dedo y se ajusta a la zona más cercana. Los objetos que se
## pueden tocar ("spots") llevan su nombre debajo y un "!" si hay novedades; al tocarlos, la caseta
## (Interior) abre su panel abajo.
##
## Se dibuja en unidades de diseño: la sala mide H = 560 de alto, y cada zona, lo que ocupe la
## pantalla de ancho a esa escala (zw()). Las subclases dibujan en _paint() y dicen sus objetos en
## spots(). Aquí también están las figuras de la cuadrilla, que cambian de aspecto con su nivel.

signal zone_changed(zone: int)

const H := 560.0
const FL := 448.0  ## el suelo
const SWIPE := 70.0  ## lo que hay que arrastrar para cambiar de zona

var interior  ## la caseta (Interior) que la contiene
var zones := 1
var zone := 0
var pan := 0.0  ## desplazamiento en píxeles de pantalla
var t := 0.0
var _font := ThemeDB.fallback_font
var _down := false
var _moved := false
var _start := Vector2.ZERO
var _pan0 := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


## Escala de las unidades de diseño a la pantalla.
func s() -> float:
	return size.y / H if size.y > 0.0 else 1.0


## Ancho de una zona en unidades de diseño.
func zw() -> float:
	return size.x / s()


## Los objetos que se pueden tocar: [{id, zone, rect (diseño, dentro de la zona), name}].
func spots() -> Array:
	return []


func spot_zone(id: String) -> int:
	for sp in spots():
		if sp.id == id:
			return sp.zone
	return -1


## Se dibuja la sala entera (todas las zonas, una tras otra) en unidades de diseño.
func _paint() -> void:
	pass


func go_zone(z: int) -> void:
	z = clampi(z, 0, zones - 1)
	if z != zone:
		zone = z
		zone_changed.emit(z)


func _process(delta: float) -> void:
	t += delta
	if not _down:
		pan = lerpf(pan, zone * size.x, minf(1.0, delta * 12.0))
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_moved = false
			_start = e.position
			_pan0 = pan
		elif _down:
			_down = false
			var d: float = e.position.x - _start.x
			if not _moved:
				_tap(e.position)
			elif d < -SWIPE:
				go_zone(zone + 1)
			elif d > SWIPE:
				go_zone(zone - 1)
		accept_event()
	elif e is InputEventMouseMotion and _down:
		if absf(e.position.x - _start.x) > 14.0:
			_moved = true
		if _moved and zones > 1:
			pan = clampf(_pan0 - (e.position.x - _start.x), -40.0, (zones - 1) * size.x + 40.0)
		accept_event()


func _tap(p: Vector2) -> void:
	var d := Vector2((p.x + pan) / s(), p.y / s())
	for sp in spots():
		var r: Rect2 = sp.rect
		r.position.x += sp.zone * zw()
		if r.grow(10.0).has_point(d):
			Feedback.tap()
			go_zone(sp.zone)
			if interior:
				interior.open_spot(sp.id)
			return


## Toque de pruebas: el centro de un objeto, en coordenadas de la sala.
func spot_point(id: String) -> Vector2:
	for sp in spots():
		if sp.id == id:
			return (sp.rect.get_center() + Vector2(sp.zone * zw(), 0)) * s() - Vector2(pan, 0)
	return Vector2(-1, -1)


func _draw() -> void:
	_base()
	_paint()
	_base()
	for sp in spots():
		_spot_marks(sp)
	draw_set_transform(Vector2.ZERO)
	_edge_hints()


## La transformación base: unidades de diseño, con el desplazamiento de la sala.
func _base() -> void:
	draw_set_transform(Vector2(-pan, 0), 0.0, Vector2(s(), s()))


## Dibuja una figura con su origen en 'pos' (diseño) y escala k. Se vuelve con _base().
func _at(pos: Vector2, k: float) -> void:
	draw_set_transform(Vector2(-pan, 0) + pos * s(), 0.0, Vector2(s() * k, s() * k))


## El nombre bajo cada objeto, el "!" de las novedades y el brillo del abierto.
func _spot_marks(sp: Dictionary) -> void:
	var r: Rect2 = sp.rect
	r.position.x += sp.zone * zw()
	var open: bool = interior != null and interior.spot == sp.id
	if open:
		var a := 0.55 + 0.3 * sin(t * 4.0)
		draw_style_box(Styles.box(Color(1, 0.85, 0.5, 0.08), Color(1.0, 0.85, 0.45, a), 18, 4), r.grow(6.0))
	var label: String = sp.name
	var fs := 19
	var tw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24.0
	var tag := Rect2(Vector2(r.get_center().x - tw * 0.5, r.end.y + 6.0), Vector2(tw, 30))
	draw_style_box(Styles.box(Color(0.08, 0.05, 0.03, 0.78), Color(1.0, 0.85, 0.5, 0.9 if open else 0.35), 15, 2), tag)
	draw_string(_font, tag.position + Vector2(12, 22), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color("ffe0a0") if open else Color("f5ead6"))
	if interior != null and interior.spot_news(sp.id):
		var c := Vector2(r.end.x - 4.0, r.position.y + 4.0)
		var k := 1.0 + 0.12 * sin(t * 6.0)
		draw_circle(c, 17.0 * k, Color("e04a2a"), true, -1, true)
		draw_circle(c, 17.0 * k, Color("fff0d0"), false, 2.5, true)
		draw_string(_font, c + Vector2(-5, 9), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)


## Flechas tenues a los lados: hay más sala hacia allí.
func _edge_hints() -> void:
	var a := 0.35 + 0.2 * sin(t * 3.0)
	var y := size.y * 0.5
	if zone > 0:
		draw_polyline(PackedVector2Array([Vector2(26, y - 22), Vector2(10, y), Vector2(26, y + 22)]), Color(1, 0.9, 0.7, a), 5, true)
	if zone < zones - 1:
		var x := size.x
		draw_polyline(PackedVector2Array([Vector2(x - 26, y - 22), Vector2(x - 10, y), Vector2(x - 26, y + 22)]), Color(1, 0.9, 0.7, a), 5, true)


# --- Piezas comunes de las salas ----------------------------------------------------------

## Pared de tablones, de x0 a x1 (diseño), con el suelo.
func wall(x0: float, x1: float, col: Color, floor_col: Color) -> void:
	draw_rect(Rect2(x0, 0, x1 - x0, FL), col)
	for k in 12:
		draw_line(Vector2(x0, 20 + k * 38), Vector2(x1, 20 + k * 38), Color(0, 0, 0, 0.16), 2)
	draw_rect(Rect2(x0, FL, x1 - x0, H - FL), floor_col)
	draw_line(Vector2(x0, FL), Vector2(x1, FL), floor_col.lightened(0.25), 4)
	for k in 6:
		var y := FL + 18 + k * 22
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(0, 0, 0, 0.12), 2)


## Viga vertical entre zonas.
func beam(x: float) -> void:
	draw_rect(Rect2(x - 14, 0, 28, FL), Color("2a1a0e"))
	draw_rect(Rect2(x - 14, 0, 6, FL), Color(1, 1, 1, 0.05))


## Ventana con el cielo de fuera a la hora real (y la luna si es de noche).
func window(r: Rect2) -> void:
	var cols: Array = DayNight.sky({"id": "tierra"})
	var steps := 10
	for k in steps:
		var u := float(k) / steps
		var c: Color = (cols[0] as Color).lerp(cols[1], u * 2.0) if u < 0.5 else (cols[1] as Color).lerp(cols[2], (u - 0.5) * 2.0)
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * u, r.size.x, r.size.y / steps + 1), c)
	var n := DayNight.night()
	if n > 0.4 or Selene.is_night(Saves.now()):
		for k in 6:
			var sp := r.position + Vector2(fposmod(k * 37.0, r.size.x), fposmod(k * 23.0, r.size.y * 0.6))
			draw_circle(sp, 1.6, Color(1, 1, 1, 0.5 * n + 0.2 * sin(t * 2.0 + k)), true, -1, true)
		var mc := r.position + Vector2(r.size.x * 0.68, r.size.y * 0.32)
		if Selene.is_night(Saves.now()):
			glow(mc, 46.0, Color(0.8, 0.88, 1.0, 0.45))
		draw_circle(mc, 14.0, Color(0.92, 0.94, 1.0, 0.95), true, -1, true)
	draw_rect(r, Color("1e120a"), false, 8)
	draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color("1e120a"), 5)
	draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color("1e120a"), 5)
	draw_rect(Rect2(r.position.x - 10, r.end.y, r.size.x + 20, 10), Color("4a2e1a"))


func lamp(p: Vector2) -> void:  # farol colgado del techo
	draw_line(Vector2(p.x, 0), p - Vector2(0, 14), Color("1e120a"), 3)
	glow(p, 90.0, Color(1.0, 0.75, 0.4, 0.16 + 0.03 * sin(t * 3.0)))
	_rbox(Rect2(p - Vector2(10, 14), Vector2(20, 26)), Color("2a2026"), 5)
	draw_circle(p, 6.5, Color("ffe7a8"), true, -1, true)


# --- La cuadrilla (cuerpo común y lo que cambia con el nivel) ----------------------------
# Todas se dibujan con los pies en q (unidades de la figura: miden unos 100 de alto).

func crew_member(id: String, q: Vector2) -> void:
	var lv := Workshop.level(id)
	match id:
		"bram": bram(q, lv)
		"nita": nita(q, lv)
		"ada": ada(q, lv)
		"ferra": ferra(q, lv)


## Cuerpo de la cuadrilla: piernas, cuerpo del color de cada uno, cabeza y casco con linterna.
func body(q: Vector2, shirt: Color, helmet: Color, lamp_power: float) -> void:
	var bob := sin(t * 2.0 + q.x) * 1.5
	draw_rect(Rect2(q.x - 13, q.y - 22, 10, 22), Color("2a2026"))
	draw_rect(Rect2(q.x + 3, q.y - 22, 10, 22), Color("2a2026"))
	_rbox(Rect2(q.x - 18, q.y - 60 + bob, 36, 40), shirt, 8)
	draw_circle(q + Vector2(0, -72 + bob), 14, Color("e8b090"), true, -1, true)
	draw_circle(q + Vector2(0, -78 + bob), 16, helmet, true, -1, true)
	draw_rect(Rect2(q.x - 19, q.y - 79 + bob, 38, 6), helmet.darkened(0.25))
	if lamp_power > 0.0:
		glow(q + Vector2(0, -86 + bob), 14.0 + lamp_power * 16.0, Color(1.0, 0.92, 0.6, 0.3 + lamp_power * 0.35))
		draw_circle(q + Vector2(0, -86 + bob), 4.5, Color("fff6c0"), true, -1, true)


## Bram: el pico mejora de material con cada nivel (y su linterna alumbra más).
func bram(q: Vector2, lv: int) -> void:
	body(q, Color("3a6ab8"), Color("f0b030"), 0.3 + lv * 0.14)
	var metals := [Color("8a8a8a"), Color("5a5e66"), Color("c8d4e0"), Color("f2c040"), Color("8fe6ff"), Color("ff8a3a")]
	var head: Color = metals[clampi(lv, 0, 5)]
	var a := -1.0 + sin(t * 2.4) * 0.35
	var hand := q + Vector2(18, -42)
	var end := hand + Vector2(cos(a), sin(a)) * 46
	draw_line(hand, end, Color("8a5a34") if lv < 2 else Color("5a3a24"), 6, true)
	var perp := Vector2(-sin(a), cos(a)) * 18
	if lv >= 5:
		glow(end, 34.0, Color(1.0, 0.55, 0.2, 0.6))
	draw_polyline(PackedVector2Array([end - perp, end + Vector2(cos(a), sin(a)) * 4, end + perp]), head, 8, true)
	if lv >= 4:  # destello del diamante
		star(end - perp * 0.6, 5.0 + 2.0 * sin(t * 5.0))


## Nita: un cartucho por nivel en el cinturón; gafas al 3; mecha encendida al 5.
func nita(q: Vector2, lv: int) -> void:
	body(q, Color("c84a2a"), Color("e8e0d0"), 0.4)
	for k in lv:
		var x := q.x - 16 + k * 7
		draw_rect(Rect2(x, q.y - 32, 5, 14), Color("e02a20"))
		draw_rect(Rect2(x, q.y - 33, 5, 2), Color("f5ead6"))
	if lv >= 3:  # gafas de protección sobre el casco
		draw_circle(q + Vector2(-6, -84), 5, Color("8fe6ff"), true, -1, true)
		draw_circle(q + Vector2(6, -84), 5, Color("8fe6ff"), true, -1, true)
		draw_line(q + Vector2(-11, -84), q + Vector2(11, -84), Color("2a2026"), 2)
	var hand := q + Vector2(22, -40)
	draw_rect(Rect2(hand - Vector2(4, 12), Vector2(8, 22)), Color("e02a20"))
	if lv >= 5:  # la mecha, encendida
		var tip := hand + Vector2(4, -18)
		draw_line(hand + Vector2(0, -12), tip, Color("2a2026"), 2, true)
		glow(tip, 16.0, Color(1.0, 0.8, 0.3, 0.8))
		for k in 3:
			var u := fposmod(t * 3.0 + k * 0.33, 1.0)
			draw_circle(tip + Vector2(sin(k * 2.0 + t * 9.0) * 8.0 * u, -u * 14.0), 2.0 * (1.0 - u), Color("ffe080"), true, -1, true)


## Ada: llave inglesa; gafas al 2, mochila de engranajes al 3, brazo mecánico al 4, plano holográfico al 5.
func ada(q: Vector2, lv: int) -> void:
	if lv >= 3:  # mochila con un engranaje que gira
		_rbox(Rect2(q.x - 26, q.y - 58, 14, 32), Color("6a6a7a"), 4)
		gear(q + Vector2(-19, -62), 9.0, t * 2.0, Color("b8bec8"))
	body(q, Color("3a8a5a"), Color("f5f5f0"), 0.4)
	if lv >= 2:
		draw_rect(Rect2(q.x - 12, q.y - 76, 24, 7), Color("2a2026"))
		draw_rect(Rect2(q.x - 10, q.y - 75, 8, 5), Color("8fe6ff"))
		draw_rect(Rect2(q.x + 2, q.y - 75, 8, 5), Color("8fe6ff"))
	var hand := q + Vector2(-22, -40)
	draw_line(hand, hand + Vector2(-6, 22), Color("b8bec8"), 5, true)  # la llave inglesa
	draw_circle(hand + Vector2(-7, 25), 6, Color("b8bec8"), false, 3, true)
	if lv >= 4:  # brazo mecánico que ajusta algo
		var a := -0.6 + sin(t * 1.8) * 0.3
		var j := q + Vector2(18, -50)
		var e := j + Vector2(cos(a), sin(a)) * 30
		draw_line(j, e, Color("8a8a9a"), 6, true)
		draw_circle(j, 5, Color("5a5a6a"), true, -1, true)
		draw_line(e, e + Vector2(10, -6), Color("8a8a9a"), 3, true)
		draw_line(e, e + Vector2(10, 6), Color("8a8a9a"), 3, true)
	if lv >= 5:  # el plano de Elva, en luz
		var p := q + Vector2(30, -104)
		var r := Rect2(p - Vector2(22, 16), Vector2(44, 32))
		draw_rect(r, Color(0.55, 0.9, 1.0, 0.25 + 0.1 * sin(t * 4.0)))
		draw_rect(r, Color(0.6, 0.95, 1.0, 0.8), false, 2)
		draw_arc(p, 8, 0, TAU, 16, Color(0.7, 1.0, 1.0, 0.9), 2.0, true)


## Ferra: el martillo crece con el nivel; al 3, su cabeza al rojo; al 5, un aura de brasa. Con el yunque.
func ferra(q: Vector2, lv: int, with_anvil := true) -> void:
	var anvil := q + Vector2(36, 0)
	if with_anvil:
		draw_colored_polygon(PackedVector2Array([anvil + Vector2(-18, -30), anvil + Vector2(26, -30), anvil + Vector2(18, -20),
			anvil + Vector2(8, -20), anvil + Vector2(10, 0), anvil + Vector2(-8, 0), anvil + Vector2(-6, -20), anvil + Vector2(-14, -20)]), Color("2a2026"))
	if lv >= 5:
		glow(q + Vector2(0, -50), 60.0, Color(1.0, 0.5, 0.15, 0.35 + 0.1 * sin(t * 2.0)))
	body(q, Color("7a4a2a"), Color("4a3020"), 0.5)
	for k in 3:  # la trenza
		draw_circle(q + Vector2(-16, -70 + k * 9), 5, Color("3a2418"), true, -1, true)
	draw_rect(Rect2(q.x - 12, q.y - 52, 24, 30), Color("4a2a18"))  # el delantal
	var swing := maxf(0.0, sin(t * 2.6)) if with_anvil else 0.3
	var a := -1.9 + swing * 1.2
	var hand := q + Vector2(16, -44)
	var hlen := 30.0 + lv * 4.0
	var end := hand + Vector2(cos(a), sin(a)) * hlen
	draw_line(hand, end, Color("6a4a2a"), 5, true)
	var head := Color("5a5e66") if lv < 3 else Color("5a5e66").lerp(Color("ff7a2a"), 0.5 + 0.5 * swing)
	var hs := 9.0 + lv * 1.6
	var dir := Vector2(cos(a), sin(a))
	var perp := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([end + perp * hs - dir * 6, end + perp * hs + dir * 6,
		end - perp * hs + dir * 6, end - perp * hs - dir * 6]), head)
	if with_anvil and swing > 0.95:  # chispas al golpear
		for k in 4:
			draw_circle(anvil + Vector2(k * 6 - 6, -34 - k * 4), 2.5, Color("ffd060"), true, -1, true)


## Elva Soler, la capitana: abrigo granate, pelo blanco recogido, sin casco.
func elva(q: Vector2) -> void:
	var bob := sin(t * 1.4) * 1.2
	draw_rect(Rect2(q.x - 13, q.y - 22, 10, 22), Color("2a2026"))
	draw_rect(Rect2(q.x + 3, q.y - 22, 10, 22), Color("2a2026"))
	draw_colored_polygon(PackedVector2Array([q + Vector2(-20, -18), q + Vector2(-16, -62 + bob), q + Vector2(16, -62 + bob),
		q + Vector2(20, -18)]), Color("7a2030"))
	draw_line(q + Vector2(0, -60 + bob), q + Vector2(0, -22), Color("f2b134"), 2)
	draw_circle(q + Vector2(0, -74 + bob), 14, Color("e0a888"), true, -1, true)
	draw_circle(q + Vector2(0, -80 + bob), 13, Color("eeeae0"), true, -1, true)  # el pelo
	draw_circle(q + Vector2(9, -86 + bob), 6, Color("eeeae0"), true, -1, true)   # el moño
	draw_circle(q + Vector2(0, -72 + bob), 12, Color("e0a888"), true, -1, true)


## La perforadora de Ada: broca (largo y metal), blindaje (placas) y motor (tubos de escape y humo).
func drill(q: Vector2) -> void:
	var broca := Workshop.drill_level("broca")
	var blindaje := Workshop.drill_level("blindaje")
	var motor := Workshop.drill_level("motor")
	var bd := Rect2(q.x - 40, q.y - 56, 66, 40)
	for wx in [-26, 0, 18]:  # orugas
		draw_circle(q + Vector2(wx, -10), 10, Color("2a2026"), true, -1, true)
	_rbox(Rect2(q.x - 44, q.y - 22, 78, 16), Color("3a3036"), 8)
	_rbox(bd, Color("f2b134"), 8)
	draw_rect(Rect2(q.x - 30, q.y - 50, 20, 14), Color("8fe6ff"))  # la cabina
	for k in blindaje:  # placas de blindaje
		draw_rect(Rect2(q.x - 38 + k * 12, q.y - 30, 10, 10), Color("7a7a8a"))
		draw_rect(Rect2(q.x - 38 + k * 12, q.y - 30, 10, 10), Color("3a3a4a"), false, 1.5)
	var metals := [Color("8a8a8a"), Color("a8aeb8"), Color("c8d4e0"), Color("f2c040"), Color("8fe6ff"), Color("ff8a3a")]
	var col: Color = metals[clampi(broca, 0, 5)]
	var bx := bd.end.x
	var by := bd.get_center().y
	var blen := 22.0 + broca * 5.0
	draw_colored_polygon(PackedVector2Array([Vector2(bx, by - 13), Vector2(bx + blen, by), Vector2(bx, by + 13)]), col)
	for k in 3:
		var u := fposmod(t * 3.0 + k / 3.0, 1.0)
		var x := bx + u * blen * 0.8
		var hh := 13.0 * (1.0 - u)
		draw_line(Vector2(x, by - hh), Vector2(x + 4, by + hh), col.darkened(0.35), 2, true)
	if broca >= 5:
		glow(Vector2(bx + blen * 0.6, by), 26.0, Color(1.0, 0.55, 0.2, 0.5))
	for k in motor:  # tubos de escape y su humo
		var px := q.x - 34 + k * 8
		draw_rect(Rect2(px, q.y - 70, 5, 14), Color("5a5a6a"))
		var u := fposmod(t * 1.2 + k * 0.27, 1.0)
		draw_circle(Vector2(px + 2.5 + sin(t + k) * 3.0, q.y - 72 - u * 30.0), 3.0 + u * 4.0, Color(0.7, 0.7, 0.75, 0.5 * (1.0 - u)), true, -1, true)


# --- Utilidades de dibujo -----------------------------------------------------------------

func _rbox(r: Rect2, col: Color, radius: int) -> void:
	draw_style_box(Styles.box(col, Color.TRANSPARENT, radius), r)


func glow(pos: Vector2, r: float, col: Color) -> void:
	for k in 8:
		draw_circle(pos, r * (1.0 - k / 8.0 * 0.85), Color(col, col.a * 0.12), true, -1, true)


func star(p: Vector2, r: float) -> void:
	draw_line(p - Vector2(r, 0), p + Vector2(r, 0), Color.WHITE, 2, true)
	draw_line(p - Vector2(0, r), p + Vector2(0, r), Color.WHITE, 2, true)


func gear(c: Vector2, r: float, a: float, col: Color) -> void:
	for k in 6:
		var d := Vector2(cos(a + TAU * k / 6.0), sin(a + TAU * k / 6.0))
		draw_line(c + d * r * 0.6, c + d * r * 1.2, col, 4, true)
	draw_circle(c, r * 0.75, col, true, -1, true)
	draw_circle(c, r * 0.3, Color("3a2414"), true, -1, true)


func text_at(p: Vector2, s: String, fs: int, col: Color, width := -1.0) -> void:
	if width > 0.0:
		draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_CENTER, width, fs, col)
	else:
		draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
