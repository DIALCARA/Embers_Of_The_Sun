class_name MineLayout
extends RefCounted
## Dónde va cada cosa en la mina para un tamaño de pantalla dado:
## cielo arriba, 4 capas de roca con un túnel cada una y 3 generadores por túnel.

const LAYERS := 4
const PER_LAYER := 3

var size: Vector2
var surface_y: float          ## línea del suelo
var bottom_y: float           ## hasta dónde se ve la mina (empieza el panel de la tienda)
var depth: int                ## capas abiertas (1..4)
var layer_tops: Array[float] = []  ## LAYERS + 1 valores (el último es el fondo)
var tunnels: Array[Rect2] = []
var shaft: Rect2
var veins: Array[Vector2] = []
var boss_pos: Vector2


func _init(view_size: Vector2, surface: float, bottom: float, open_layers: int) -> void:
	size = view_size
	bottom_y = clampf(bottom, 400.0, view_size.y)
	surface_y = clampf(surface, 140.0, bottom_y - 280.0)
	depth = clampi(open_layers, 1, LAYERS)
	var top := surface_y + 18.0
	var lh := (bottom_y - 40.0 - top) / LAYERS
	for i in LAYERS + 1:
		layer_tops.append(top + i * lh)
	var th := clampf(lh * 0.6, 46.0, 64.0)
	var shaft_x := 56.0
	for i in LAYERS:
		var x1 := size.x - 46.0 if i < LAYERS - 1 else size.x * 0.66
		var cy := layer_tops[i] + lh * 0.54
		tunnels.append(Rect2(shaft_x + 20.0, cy - th / 2.0, x1 - shaft_x - 20.0, th))
	shaft = Rect2(shaft_x, surface_y - 12.0, 40.0, tunnels[depth - 1].end.y + 6.0 - (surface_y - 12.0))
	boss_pos = Vector2(size.x * 0.83, tunnels[LAYERS - 1].get_center().y)
	for k in 32:  # vetas de mineral, fuera de los túneles
		var li := k % LAYERS
		var x := lerpf(shaft_x + 60.0, size.x - 34.0, MinePainter.hash01(k, 11))
		var y := lerpf(layer_tops[li] + 10.0, layer_tops[li + 1] - 10.0, MinePainter.hash01(k, 12))
		var t := tunnels[li]
		if y > t.position.y - 14.0 and y < t.end.y + 14.0:
			y = t.position.y - 16.0 if MinePainter.hash01(k, 13) > 0.5 else t.end.y + 16.0
		veins.append(Vector2(x, y))


## La Grieta: al fondo de la galería más honda abierta, donde tu mina choca con los túneles
## de la primera expedición. Tocarla abre las expediciones (main._on_grieta_tapped).
func grieta_rect() -> Rect2:
	var t: Rect2 = tunnels[depth - 1]
	return Rect2(t.end.x - 34.0, t.position.y - 14.0, 44.0, t.size.y + 28.0)


## Las 3 casetas de la superficie, junto al castillete: 0 el barracón, 1 el taller, 2 la Junta.
## building_base: el centro de su suelo.
const BUILDINGS := ["barracon", "taller", "junta"]


func building_base(i: int) -> Vector2:
	var x0 := shaft.get_center().x + 58.0
	var span := size.x - x0 - 14.0
	return Vector2(x0 + span * [0.17, 0.5, 0.83][i], surface_y)


## Zona que se toca para entrar (la caseta entera, con el tejado).
func building_rect(i: int) -> Rect2:
	var b := building_base(i)
	match i:
		0:
			return Rect2(b.x - 66.0, b.y - 72.0, 132.0, 74.0)
		1:
			return Rect2(b.x - 54.0, b.y - 88.0, 108.0, 90.0)
		_:
			return Rect2(b.x - 46.0, b.y - 122.0, 100.0, 124.0)


## El taller de la Orden (la caseta del medio).
func house_rect() -> Rect2:
	return building_rect(1)


## Dónde está la luna en el cielo (o el sol, de día).
func moon_center() -> Vector2:
	return Vector2(size.x * 0.76, surface_y * 0.48)


## El charco de plata de la Noche de Selene: en la superficie, entre el taller y la Junta.
func pool_rect() -> Rect2:
	var x := (building_rect(1).end.x + building_rect(2).position.x) / 2.0
	return Rect2(x - 38.0, surface_y - 10.0, 76.0, 22.0)


func layer_height() -> float:
	return layer_tops[1] - layer_tops[0]


## Capa de roca a la altura y (-1 = cielo).
func layer_at(y: float) -> int:
	if y < layer_tops[0]:
		return -1
	for i in LAYERS:
		if y < layer_tops[i + 1]:
			return i
	return LAYERS - 1


## Pies del generador 'index' dentro de su túnel.
func station(index: int) -> Vector2:
	var t := tunnels[index / PER_LAYER]
	return Vector2(t.position.x + t.size.x * (0.2 + 0.3 * (index % PER_LAYER)), t.end.y - 6.0)


func station_width(index: int) -> float:
	return tunnels[index / PER_LAYER].size.x * 0.3


## Lámparas del túnel i (en el techo).
func lamps(i: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var t := tunnels[i]
	var x := t.position.x + 70.0
	while x < t.end.x - 30.0:
		out.append(Vector2(x, t.position.y + 12.0))
		x += 96.0
	return out
