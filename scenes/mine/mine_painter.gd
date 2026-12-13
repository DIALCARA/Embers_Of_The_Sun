class_name MinePainter
extends Node2D
## Utilidades de dibujo vectorial compartidas por el escenario y la cuadrilla de la mina.

const GOLD := Color("ffd23f")
const GOLD_D := Color("c88a1a")
const DARK := Color("140e14")

var p: Dictionary  # planeta (ver Planets)
var L: MineLayout


func setup(planet: Dictionary, layout: MineLayout) -> void:
	p = planet
	L = layout
	queue_redraw()


func pc(key: String, i := -1) -> Color:
	return Color(p[key] if i < 0 else p[key][i])


## Número pseudoaleatorio estable en [0, 1] (el mismo dibujo en cada fotograma).
static func hash01(x: int, y: int, s: int = 0) -> float:
	var n: int = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


func vgrad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func glow(pos: Vector2, r: float, col: Color, steps := 6) -> void:
	for i in steps:
		var t := float(i + 1) / steps
		draw_circle(pos, r * (1.0 - t * 0.85), Color(col, col.a * 0.16), true, -1, true)


func box(r: Rect2, fill: Color, radius := 16, border := Color.TRANSPARENT, bw := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	draw_style_box(sb, r)


func blob(pos: Vector2, r: float, col: Color, n := 7, seed := 0) -> void:
	var pts := PackedVector2Array()
	for k in n:
		var a := k * TAU / n
		pts.append(pos + Vector2(cos(a), sin(a)) * r * (0.75 + 0.35 * hash01(k, seed, 7)))
	draw_colored_polygon(pts, col)


func sparkle(pos: Vector2, r: float, col := Color(1, 1, 0.9, 0.9)) -> void:
	if r < 1.5:
		return
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -r), pos + Vector2(r * 0.22, 0), pos + Vector2(0, r), pos + Vector2(-r * 0.22, 0)]), col)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-r, 0), pos + Vector2(0, r * 0.22), pos + Vector2(r, 0), pos + Vector2(0, -r * 0.22)]), col)


func ellipse(center: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	draw_set_transform(center, rot, Vector2(rx / ry, 1.0))
	draw_circle(Vector2.ZERO, ry, col, true, -1, true)
	draw_set_transform(Vector2.ZERO)


func poly(pts: Array, col: Color, at := Vector2.ZERO, s := 1.0) -> void:
	var arr := PackedVector2Array()
	for q in pts:
		arr.append(at + q * s)
	draw_colored_polygon(arr, col)
