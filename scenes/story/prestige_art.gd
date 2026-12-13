class_name PrestigeArt
extends StoryArt
## Dibujos de "Volver a la superficie" (PrestigeCinematic), la mina en corte:
##   0. el ascensor sube con el cofre de reliquias y la cuadrilla sale a la superficie,
##   1. las galerías hondas se derrumban y el pozo se sella con el emblema de la Orden,
##   2. las galerías de arriba se llenan de plantas y luces: invernaderos y viviendas,
##   3. al lado se levanta un castillete nuevo y se empieza a cavar otro pozo.
## Cada escena parte del final de la anterior (el estado se acumula).

const LAYERS := 4
const ROCK := Color("6a5a50")

var _sy := 0.0          ## suelo
var _lh := 0.0          ## alto de cada capa
var _old := 0.0         ## x del pozo viejo
var _new := 0.0         ## x del pozo nuevo


func _draw() -> void:
	size = get_viewport_rect().size
	_sy = size.y * 0.22
	_lh = (size.y * 0.49 - _sy) / LAYERS  # deja sitio abajo para el título del final
	_old = size.x * 0.34
	_new = size.x * 0.76
	var shake := Vector2.ZERO
	if scene == 1:  # el derrumbe sacude la imagen
		var k := 1.0 - smoothstep(3.6, 4.2, t)
		shake = Vector2(sin(t * 47.0), cos(t * 39.0)) * 3.0 * k * smoothstep(0.3, 0.6, t)
	draw_set_transform(shake)
	_backdrop()
	var sealed := 1.0 if scene > 1 else (smoothstep(0.0, 1.0, (t - 0.4) / 3.2) if scene == 1 else 0.0)
	var green := 1.0 if scene > 2 else (smoothstep(0.3, 4.0, t) if scene == 2 else 0.0)
	_old_mine(sealed, green)
	if scene == 0:
		_lift_up()
	else:
		_crew_outside(1.0)
	if scene == 3:
		_new_shaft()
	_snow(40, 40.0, 14.0)
	draw_set_transform(Vector2.ZERO)


# --- piezas -----------------------------------------------------------------------

func _backdrop() -> void:
	var w := size.x
	_sky(Color("1e0c14"), Color("6a2c2a"), Color("d08a5a"), 0.22)
	_stars(24, 0.5)
	_sun(Vector2(w * 0.84, _sy * 0.5), 34.0, 0.32)
	var layer_cols := ["8a5a3a", "6e4a36", "5a4a5a", "6a2c1c"]  # tierra, roca, cristal, magma
	for i in LAYERS:
		var top := _sy + 14.0 + i * _lh
		vgrad(Rect2(0, top, w, _lh + 1.0), Color(layer_cols[i]), Color(layer_cols[i]).darkened(0.3))
	vgrad(Rect2(0, _sy + 14.0 + LAYERS * _lh, w, size.y), Color("2a120a"), Color.BLACK)
	draw_rect(Rect2(0, _sy - 4, w, 20), SNOW)
	# la caseta (el Taller) entre los dos pozos
	var hx := _new - 170.0
	draw_rect(Rect2(hx, _sy - 50, 80, 52), INK)
	poly([Vector2(-10, -46), Vector2(40, -76), Vector2(90, -46)], INK, Vector2(hx, _sy))
	poly([Vector2(-10, -46), Vector2(40, -76), Vector2(90, -46), Vector2(40, -66)], SNOW, Vector2(hx, _sy))
	for wx in [12, 50]:
		draw_rect(Rect2(hx + wx, _sy - 36, 16, 14), LIGHT)


func _tunnel(i: int) -> Rect2:
	var y := _sy + 14.0 + i * _lh + _lh * 0.5
	return Rect2(size.x * 0.05, y - 24.0, _old - size.x * 0.05, 48.0)


## La mina vieja: pozo y cuatro galerías a la izquierda. sealed: 0..1 derrumbe de las hondas;
## green: 0..1 la galería de arriba se convierte en invernadero.
func _old_mine(sealed: float, green: float) -> void:
	_headframe(Vector2(_old, _sy), 1.3)
	var bottom := _tunnel(LAYERS - 1).end.y
	draw_rect(Rect2(_old - 18, _sy, 36, bottom - _sy), Color("140e14"))
	for i in LAYERS:
		var r := _tunnel(i)
		box(r, Color("140e14"), 20)
		# derrumbe: las galerías se llenan de roca de la más honda a la de arriba (la de arriba no)
		var fill := 0.0
		if i > 0:
			fill = clampf(sealed * 3.0 - (LAYERS - 1 - i), 0.0, 1.0)
		var lit := 1.0 - fill
		if i == 0 and green > 0.0:
			_greenhouse(r, green)
		else:
			for k in 3:
				var lamp := Vector2(r.position.x + 40 + k * (r.size.x - 80) / 2.0, r.position.y + 12)
				glow(lamp, 22 * lit, Color(1.0, 0.8, 0.45, 0.6 * lit), 4)
				draw_circle(lamp, 4, Color(LIGHT, lit), true, -1, true)
		if fill > 0.0:
			_rubble(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), i)
			if fill < 1.0:  # polvo en el frente del derrumbe
				var front := Vector2(r.position.x + r.size.x * fill, r.get_center().y)
				for d in 6:
					var a := fposmod(t * 1.7 + d * 0.31, 1.0)
					draw_circle(front + Vector2(hash01(d, i) * 30.0 - 10.0, -a * 40.0), 6.0 + a * 10.0,
						Color(0.8, 0.7, 0.6, 0.35 * (1.0 - a)), true, -1, true)
	# el pozo se llena por debajo de la primera galería y se tapa con un sello de piedra
	var deep_top := _tunnel(1).position.y - 10.0
	var shaft_fill := clampf(sealed * 1.15, 0.0, 1.0)
	if shaft_fill > 0.0:
		var h := (bottom - deep_top) * shaft_fill
		_rubble(Rect2(_old - 18, bottom - h, 36, h), 9)
	if sealed >= 1.0 or (scene == 1 and t > 3.4):
		var a := 1.0 if scene > 1 else smoothstep(3.4, 4.2, t)
		var seal := Vector2(_old, deep_top)
		box(Rect2(seal.x - 34, seal.y - 12, 68, 24), Color(ROCK.lightened(0.15), a), 6)
		glow(seal, 30, Color(1.0, 0.75, 0.3, 0.7 * a), 4)
		draw_circle(seal, 9, Color(LIGHT, a), false, 3, true)  # el emblema de la Orden
		draw_line(seal + Vector2(-6, 6), seal + Vector2(6, -6), Color(LIGHT, a), 3, true)


func _rubble(r: Rect2, seed: int) -> void:
	box(r, ROCK.darkened(0.2), 10)
	var n := int(r.size.x * r.size.y / 500.0)
	for k in n:
		var q := r.position + Vector2(hash01(k, seed, 1) * r.size.x, hash01(k, seed, 2) * r.size.y)
		blob(q, 7.0 + hash01(k, seed, 3) * 8.0, ROCK.lerp(Color("8a7a6a"), hash01(k, seed, 4)), 6, k + seed)


## Invernadero y viviendas en una galería: luz cálida, plantas que crecen y ventanas.
func _greenhouse(r: Rect2, g: float) -> void:
	box(r, Color("1e2a14").lerp(Color("3a4a1c"), g * 0.6), 20)
	glow(r.get_center(), r.size.x * 0.5, Color(1.0, 0.85, 0.45, 0.5 * g), 5)
	var floor_y := r.end.y - 6.0
	for k in 9:
		var x := r.position.x + 24.0 + k * (r.size.x - 48.0) / 8.0
		var grow := clampf(g * 1.6 - k * 0.07, 0.0, 1.0)
		if grow <= 0.0:
			continue
		var top := Vector2(x, floor_y - 30.0 * grow)
		draw_line(Vector2(x, floor_y), top, Color("6aa040"), 3, true)
		for leaf in 2:
			var at := Vector2(x, floor_y).lerp(top, 0.45 + leaf * 0.35)
			ellipse(at + Vector2(6 if leaf == 0 else -6, 0), 7.0 * grow, 3.5 * grow, Color("8ccf50"), 0.5 if leaf == 0 else -0.5)
	# una vivienda al fondo, con la ventana encendida
	var hx := r.position.x + 14.0
	draw_rect(Rect2(hx, r.position.y + 10, 30, r.size.y - 16), Color(INK, g))
	draw_rect(Rect2(hx + 9, r.position.y + 18, 12, 10), Color(LIGHT, g))


func _lift_up() -> void:
	var deepest := _tunnel(LAYERS - 1).get_center().y
	var u := smoothstep(0.2, 3.6, t)
	var y := lerpf(deepest, _sy - 26.0, u)
	draw_line(Vector2(_old, _sy - 146.0), Vector2(_old, y - 18), Color("2a2026"), 2, true)  # el cable
	box(Rect2(_old - 16, y - 18, 32, 34), Color("3a2a30"), 4)
	# el cofre con las reliquias, brillando
	glow(Vector2(_old, y + 4), 40.0, Color(1.0, 0.8, 0.3, 0.9), 5)
	box(Rect2(_old - 10, y - 4, 20, 14), Color("c88a1a"), 3)
	draw_rect(Rect2(_old - 10, y + 1, 20, 3), Color("7a5426"))
	_crew_outside(smoothstep(3.6, 6.0, t))


## La cuadrilla en la superficie, saliendo del pozo hacia la derecha (out: 0..1).
func _crew_outside(out: float) -> void:
	if out <= 0.0:
		return
	for i in 3:
		var x := _old + 34.0 + out * (24.0 + i * 30.0)
		_person(Vector2(x, _sy + 2.0), 0.7, i == 0)


## El pozo nuevo: el castillete se levanta, se cava hacia abajo y se abre la primera galería.
func _new_shaft() -> void:
	var rise := smoothstep(0.2, 1.6, t)
	if rise > 0.0:
		draw_set_transform(Vector2(0.0, _sy * (1.0 - rise)), 0.0, Vector2(1.0, rise))  # crece desde el suelo
		_headframe(Vector2(_new, _sy), 1.3)
		draw_set_transform(Vector2.ZERO)
	var target := _tunnel(0).get_center().y + 24.0
	var dig := smoothstep(1.6, 4.0, t)
	var bottom := lerpf(_sy + 10.0, target, dig)
	if dig > 0.0:
		draw_rect(Rect2(_new - 18, _sy + 10, 36, bottom - _sy - 10), Color("140e14"))
		if dig < 1.0:
			for k in 4:  # chispas del pico al fondo
				var a := fposmod(t * 3.0 + k * 0.25, 1.0)
				draw_circle(Vector2(_new + (hash01(k, 3) - 0.5) * 30.0, bottom - a * 26.0), 3.0 * (1.0 - a),
					Color(1.0, 0.85, 0.4, 1.0 - a), true, -1, true)
	var open := smoothstep(4.0, 6.0, t)
	if open > 0.0:  # la primera galería nueva, hacia la derecha
		var r := _tunnel(0)
		var nr := Rect2(_new, r.position.y, (size.x * 0.97 - _new) * open, r.size.y)
		box(nr, Color("140e14"), 20)
		var lamp := Vector2(nr.end.x - 16.0, nr.position.y + 12)
		glow(lamp, 22, Color(1.0, 0.8, 0.45, 0.6), 4)
		draw_circle(lamp, 4, LIGHT, true, -1, true)
	# la persona del pico, junto al pozo nuevo
	_person(Vector2(_new - 40.0, _sy + 2.0), 0.7, true)
