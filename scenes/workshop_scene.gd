class_name WorkshopScene
extends Control
## El taller por dentro, en la cabecera de WorkshopPopup: la cuadrilla y la perforadora de Ada, que
## CAMBIAN DE ASPECTO al mejorarlas (Workshop.crew / Workshop.drill), para que cada mejora se vea:
##   - Bram: el pico pasa de madera y hierro a acero, oro, diamante y, al nivel 5, brasa que brilla;
##     la linterna del casco alumbra más.
##   - Nita: un cartucho de dinamita más en el cinturón por nivel; gafas al 3; mecha encendida al 5.
##   - Ada: llave inglesa; gafas al 2, mochila de engranajes al 3, brazo mecánico al 4, plano holográfico al 5.
##   - Ferra: el martillo crece con el nivel; al 3 su cabeza se pone al rojo; al 5, un aura de brasa.
##   - La perforadora: broca más larga y de mejor metal, placas de blindaje y tubos de escape (motor).
## Se dibuja con formas, en el mismo estilo que la cuadrilla de la mina.

const H := 330.0
const NAMES := ["bram", "nita", "ada", "ferra"]

var t := 0.0
var _font := ThemeDB.fallback_font


func _init() -> void:
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var fl := H - 70.0  # el suelo
	# la pared de madera, la ventana con la luz roja de fuera y el resplandor de la fragua
	_rbox(Rect2(0, 0, w, H), Color("3a2414"), 18)
	for k in 7:
		draw_line(Vector2(0, 24 + k * 34), Vector2(w, 24 + k * 34), Color(0, 0, 0, 0.18), 2)
	draw_rect(Rect2(w * 0.08, 30, 70, 54), Color("d0703a"))
	draw_rect(Rect2(w * 0.08, 30, 70, 54), Color("1e120a"), false, 4)
	draw_line(Vector2(w * 0.08 + 35, 30), Vector2(w * 0.08 + 35, 84), Color("1e120a"), 3)
	_glow(Vector2(w * 0.7, fl - 40), 170.0, Color(1.0, 0.5, 0.2, 0.22 + 0.06 * sin(t * 3.0)))
	draw_rect(Rect2(0, fl, w, H - fl), Color("24160c"))
	draw_line(Vector2(0, fl), Vector2(w, fl), Color("5a3a22"), 3)
	var slot := w / 5.0
	for i in 4:
		var foot := Vector2(slot * (i + 0.5), fl)
		var lv := Workshop.level(NAMES[i])
		match i:
			0: _bram(foot, lv)
			1: _nita(foot, lv)
			2: _ada(foot, lv)
			3: _ferra(foot, lv)
		_caption(foot, Workshop.member_short(NAMES[i]), lv, Workshop.MAX_LEVEL)
	var dfoot := Vector2(slot * 4.5 - 14.0, fl)
	_drill(dfoot)
	var dl := Workshop.drill_level("broca") + Workshop.drill_level("blindaje") + Workshop.drill_level("motor")
	_caption(dfoot, tr("Perforadora"), dl, Workshop.DRILL_MAX * 3)


## Nombre y nivel bajo cada uno (puntos encendidos).
func _caption(foot: Vector2, label: String, lv: int, top: int) -> void:
	draw_string(_font, foot + Vector2(-70, 30), label, HORIZONTAL_ALIGNMENT_CENTER, 140, 19, Color("f5ead6"))
	var n := mini(top, 5)
	var filled := int(round(float(lv) / top * n)) if top > 5 else lv
	for k in n:
		var p := foot + Vector2((k - (n - 1) * 0.5) * 14.0, 46)
		draw_circle(p, 5, Color("f2b134") if k < filled else Color("5a4030"), true, -1, true)


# --- La cuadrilla (cuerpo común y lo que cambia con el nivel) ----------------------------

## Cuerpo de la cuadrilla: piernas, cuerpo del color de cada uno, cabeza y casco con linterna.
func _body(q: Vector2, shirt: Color, helmet: Color, lamp: float) -> void:
	var bob := sin(t * 2.0 + q.x) * 1.5
	draw_rect(Rect2(q.x - 13, q.y - 22, 10, 22), Color("2a2026"))
	draw_rect(Rect2(q.x + 3, q.y - 22, 10, 22), Color("2a2026"))
	_rbox(Rect2(q.x - 18, q.y - 60 + bob, 36, 40), shirt, 8)
	draw_circle(q + Vector2(0, -72 + bob), 14, Color("e8b090"), true, -1, true)
	draw_circle(q + Vector2(0, -78 + bob), 16, helmet, true, -1, true)
	draw_rect(Rect2(q.x - 19, q.y - 79 + bob, 38, 6), helmet.darkened(0.25))
	if lamp > 0.0:
		_glow(q + Vector2(0, -86 + bob), 14.0 + lamp * 16.0, Color(1.0, 0.92, 0.6, 0.3 + lamp * 0.35))
		draw_circle(q + Vector2(0, -86 + bob), 4.5, Color("fff6c0"), true, -1, true)


## Bram: el pico mejora de material con cada nivel (y su linterna alumbra más).
func _bram(q: Vector2, lv: int) -> void:
	_body(q, Color("3a6ab8"), Color("f0b030"), 0.3 + lv * 0.14)
	var metals := [Color("8a8a8a"), Color("5a5e66"), Color("c8d4e0"), Color("f2c040"), Color("8fe6ff"), Color("ff8a3a")]
	var head: Color = metals[clampi(lv, 0, 5)]
	var a := -1.0 + sin(t * 2.4) * 0.35
	var hand := q + Vector2(18, -42)
	var end := hand + Vector2(cos(a), sin(a)) * 46
	draw_line(hand, end, Color("8a5a34") if lv < 2 else Color("5a3a24"), 6, true)
	var perp := Vector2(-sin(a), cos(a)) * 18
	if lv >= 5:
		_glow(end, 34.0, Color(1.0, 0.55, 0.2, 0.6))
	draw_polyline(PackedVector2Array([end - perp, end + Vector2(cos(a), sin(a)) * 4, end + perp]), head, 8, true)
	if lv >= 4:  # destello del diamante
		_star(end - perp * 0.6, 5.0 + 2.0 * sin(t * 5.0))


## Nita: un cartucho por nivel en el cinturón; gafas al 3; mecha encendida al 5.
func _nita(q: Vector2, lv: int) -> void:
	_body(q, Color("c84a2a"), Color("e8e0d0"), 0.4)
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
		_glow(tip, 16.0, Color(1.0, 0.8, 0.3, 0.8))
		for k in 3:
			var s := fposmod(t * 3.0 + k * 0.33, 1.0)
			draw_circle(tip + Vector2(sin(k * 2.0 + t * 9.0) * 8.0 * s, -s * 14.0), 2.0 * (1.0 - s), Color("ffe080"), true, -1, true)


## Ada: llave inglesa; gafas al 2, mochila de engranajes al 3, brazo mecánico al 4, plano holográfico al 5.
func _ada(q: Vector2, lv: int) -> void:
	if lv >= 3:  # mochila con un engranaje que gira
		_rbox(Rect2(q.x - 26, q.y - 58, 14, 32), Color("6a6a7a"), 4)
		_gear(q + Vector2(-19, -62), 9.0, t * 2.0, Color("b8bec8"))
	_body(q, Color("3a8a5a"), Color("f5f5f0"), 0.4)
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
func _ferra(q: Vector2, lv: int) -> void:
	var anvil := q + Vector2(36, 0)
	draw_colored_polygon(PackedVector2Array([anvil + Vector2(-18, -30), anvil + Vector2(26, -30), anvil + Vector2(18, -20),
		anvil + Vector2(8, -20), anvil + Vector2(10, 0), anvil + Vector2(-8, 0), anvil + Vector2(-6, -20), anvil + Vector2(-14, -20)]), Color("2a2026"))
	if lv >= 5:
		_glow(q + Vector2(0, -50), 60.0, Color(1.0, 0.5, 0.15, 0.35 + 0.1 * sin(t * 2.0)))
	_body(q, Color("7a4a2a"), Color("4a3020"), 0.5)
	for k in 3:  # la trenza
		draw_circle(q + Vector2(-16, -70 + k * 9), 5, Color("3a2418"), true, -1, true)
	draw_rect(Rect2(q.x - 12, q.y - 52, 24, 30), Color("4a2a18"))  # el delantal
	var swing := maxf(0.0, sin(t * 2.6))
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
	if swing > 0.95:  # chispas al golpear
		for k in 4:
			draw_circle(anvil + Vector2(k * 6 - 6, -34 - k * 4), 2.5, Color("ffd060"), true, -1, true)


## La perforadora de Ada: broca (largo y metal), blindaje (placas) y motor (tubos de escape y humo).
func _drill(q: Vector2) -> void:
	var broca := Workshop.drill_level("broca")
	var blindaje := Workshop.drill_level("blindaje")
	var motor := Workshop.drill_level("motor")
	var body := Rect2(q.x - 40, q.y - 56, 66, 40)
	for wx in [-26, 0, 18]:  # orugas
		draw_circle(q + Vector2(wx, -10), 10, Color("2a2026"), true, -1, true)
	_rbox(Rect2(q.x - 44, q.y - 22, 78, 16), Color("3a3036"), 8)
	_rbox(body, Color("f2b134"), 8)
	draw_rect(Rect2(q.x - 30, q.y - 50, 20, 14), Color("8fe6ff"))  # la cabina
	for k in blindaje:  # placas de blindaje
		draw_rect(Rect2(q.x - 38 + k * 12, q.y - 30, 10, 10), Color("7a7a8a"))
		draw_rect(Rect2(q.x - 38 + k * 12, q.y - 30, 10, 10), Color("3a3a4a"), false, 1.5)
	# la broca: más larga y de mejor metal con cada nivel; gira
	var metals := [Color("8a8a8a"), Color("a8aeb8"), Color("c8d4e0"), Color("f2c040"), Color("8fe6ff"), Color("ff8a3a")]
	var col: Color = metals[clampi(broca, 0, 5)]
	var bx := body.end.x
	var by := body.get_center().y
	var blen := 22.0 + broca * 5.0
	draw_colored_polygon(PackedVector2Array([Vector2(bx, by - 13), Vector2(bx + blen, by), Vector2(bx, by + 13)]), col)
	for k in 3:
		var u := fposmod(t * 3.0 + k / 3.0, 1.0)
		var x := bx + u * blen * 0.8
		var hh := 13.0 * (1.0 - u)
		draw_line(Vector2(x, by - hh), Vector2(x + 4, by + hh), col.darkened(0.35), 2, true)
	if broca >= 5:
		_glow(Vector2(bx + blen * 0.6, by), 26.0, Color(1.0, 0.55, 0.2, 0.5))
	for k in motor:  # tubos de escape y su humo
		var px := q.x - 34 + k * 8
		draw_rect(Rect2(px, q.y - 70, 5, 14), Color("5a5a6a"))
		var s := fposmod(t * 1.2 + k * 0.27, 1.0)
		draw_circle(Vector2(px + 2.5 + sin(t + k) * 3.0, q.y - 72 - s * 30.0), 3.0 + s * 4.0, Color(0.7, 0.7, 0.75, 0.5 * (1.0 - s)), true, -1, true)


# --- Utilidades de dibujo -----------------------------------------------------------------

func _rbox(r: Rect2, col: Color, radius: int) -> void:
	draw_style_box(Styles.box(col, Color.TRANSPARENT, radius), r)


func _glow(pos: Vector2, r: float, col: Color) -> void:
	for k in 8:
		draw_circle(pos, r * (1.0 - k / 8.0 * 0.85), Color(col, col.a * 0.12), true, -1, true)


func _star(p: Vector2, r: float) -> void:
	draw_line(p - Vector2(r, 0), p + Vector2(r, 0), Color.WHITE, 2, true)
	draw_line(p - Vector2(0, r), p + Vector2(0, r), Color.WHITE, 2, true)


func _gear(c: Vector2, r: float, a: float, col: Color) -> void:
	for k in 6:
		var d := Vector2(cos(a + TAU * k / 6.0), sin(a + TAU * k / 6.0))
		draw_line(c + d * r * 0.6, c + d * r * 1.2, col, 4, true)
	draw_circle(c, r * 0.75, col, true, -1, true)
	draw_circle(c, r * 0.3, Color("3a2414"), true, -1, true)
