class_name StoryArt
extends MinePainter
## Base de los dibujos de las cinemáticas (Cinematic): siluetas oscuras sobre cielos de crepúsculo.
## Cada subclase dibuja sus escenas en _draw() según 'scene' y 't' (segundos desde que empezó la escena).

const INK := Color("1a0f0c")
const SNOW := Color("efe6e2")
const EMBER := Color("ff8a3a")
const LIGHT := Color("ffd98a")

var scene := 0
var t := 0.0
var size := Vector2(720, 1280)


func _process(_delta: float) -> void:
	size = get_viewport_rect().size

## Halo suave: muchos círculos muy transparentes (con pocos se ven los anillos).
func soft_glow(pos: Vector2, r: float, col: Color, steps := 20) -> void:
	for i in steps:
		var k := float(i + 1) / steps
		draw_circle(pos, r * (1.0 - k * 0.88), Color(col, col.a * 0.055), true, -1, true)


## Cielo en dos tramos hasta el horizonte (fracción de la altura).
func _sky(top: Color, mid: Color, low: Color, horizon: float) -> void:
	var hy := size.y * horizon
	vgrad(Rect2(0, 0, size.x, hy * 0.6), top, mid)
	vgrad(Rect2(0, hy * 0.6, size.x, hy * 0.4 + 2.0), mid, low)
	draw_rect(Rect2(0, hy, size.x, size.y - hy), low)


func _stars(n: int, alpha: float) -> void:
	for k in n:
		var a := alpha * (0.4 + 0.6 * hash01(k, 4)) * (0.75 + 0.25 * sin(t * 1.7 + k))
		draw_circle(Vector2(hash01(k, 1) * size.x, hash01(k, 2) * size.y * 0.4), 1.0 + hash01(k, 3) * 1.6,
			Color(1, 1, 1, a), true, -1, true)


## El Sol como una brasa: 'heat' 0 = casi apagado, 1 = ardiendo.
func _sun(pos: Vector2, r: float, heat: float) -> void:
	heat = clampf(heat, 0.0, 1.0)
	soft_glow(pos, r * 3.0, Color(1.0, 0.45, 0.18, 0.4 + heat * 0.6))
	draw_circle(pos, r, Color("4a1608").lerp(Color("ff9a40"), heat), true, -1, true)
	draw_circle(pos, r * 0.72, Color("8a2a10").lerp(Color("ffe0a0"), heat), true, -1, true)
	# la costra oscura que va cubriendo el Sol al enfriarse
	for k in 9:
		var a := k * TAU / 9.0 + 0.4
		var q := pos + Vector2(cos(a), sin(a)) * r * (0.35 + 0.45 * hash01(k, 9))
		blob(q, r * (0.16 + 0.14 * hash01(k, 10)), Color(0.16, 0.05, 0.03, (1.0 - heat) * 0.9), 12, k)
	draw_circle(pos, r, Color(0.2, 0.06, 0.03, 0.6), false, 4.0, true)


func _hills(y: float, col: Color, seed: int) -> void:
	var pts := PackedVector2Array()
	for x in range(0, int(size.x) + 25, 24):
		pts.append(Vector2(x, y + sin(x * 0.011 + seed) * 34.0 + sin(x * 0.031 + seed * 2.0) * 14.0))
	pts.append(Vector2(size.x, size.y))
	pts.append(Vector2(0, size.y))
	draw_colored_polygon(pts, col)


func _snow(n: int, speed: float, wind: float) -> void:
	for k in n:
		var x := fposmod(hash01(k, 1) * size.x + t * wind + sin(t * 0.9 + k) * 18.0, size.x)
		var y := fposmod(hash01(k, 2) * size.y + t * speed * (0.6 + hash01(k, 3) * 0.8), size.y)
		draw_circle(Vector2(x, y), 1.5 + hash01(k, 5) * 2.5, Color(1, 1, 1, 0.45 + hash01(k, 6) * 0.4), true, -1, true)


## Escarcha que crece desde los bordes de la pantalla (amount 0..1).
func _frost_edges(amount: float) -> void:
	for k in 28:
		var left := k % 2 == 0
		var y := hash01(k, 1) * size.y
		var base := Vector2(0.0 if left else size.x, y)
		var dir := Vector2(1.0 if left else -1.0, (hash01(k, 2) - 0.5) * 1.2).normalized()
		var length := amount * (50.0 + hash01(k, 3) * 130.0)
		var tip := base + dir * length
		var col := Color(0.92, 0.95, 1.0, 0.55)
		draw_line(base, tip, col, 3.0, true)
		for b in 3:
			var at := base.lerp(tip, 0.3 + b * 0.22)
			var side := dir.rotated(0.8 if b % 2 == 0 else -0.8)
			draw_line(at, at + side * length * 0.25, col, 2.0, true)


func _dead_tree(foot: Vector2, height: float, seed: int) -> void:
	_branch(foot, -PI * 0.5, height * 0.45, 9.0, 3, seed)


func _branch(from: Vector2, angle: float, length: float, width: float, depth: int, seed: int) -> void:
	var to := from + Vector2(cos(angle), sin(angle)) * length
	draw_line(from, to, INK, width, true)
	if depth == 0:
		return
	for s in [-1.0, 1.0]:
		var spread := 0.35 + hash01(seed, depth, int(s + 2.0)) * 0.4
		_branch(to, angle + s * spread, length * 0.68, width * 0.62, depth - 1, seed + 7)


## Una persona de la Orden (silueta), de pie en 'foot'. 'pick' le pone el pico al hombro.
func _person(foot: Vector2, s: float, pick := false) -> void:
	var col := INK
	poly([Vector2(-11, 0), Vector2(-9, -30), Vector2(-14, -62), Vector2(14, -62), Vector2(9, -30), Vector2(11, 0)], col, foot, s)
	draw_circle(foot + Vector2(0, -74) * s, 11.0 * s, col, true, -1, true)
	draw_rect(Rect2(foot + Vector2(-14, -86) * s, Vector2(28, 7) * s), col)  # el casco
	glow(foot + Vector2(0, -84) * s, 10.0 * s, Color(1.0, 0.85, 0.5))  # la linterna del casco
	if pick:  # apoyado en el hombro, por detrás de la cabeza
		draw_line(foot + Vector2(14, -30) * s, foot + Vector2(30, -108) * s, Color("5a3a24"), 4.0 * s, true)
		poly([Vector2(6, -102), Vector2(30, -112), Vector2(56, -108), Vector2(30, -104)], Color("7a6a5a"), foot, s)


## Un dios en estilo de vasija: túnica, cabeza y brazos levantados hacia el centro.
func _god(foot: Vector2, side: float, s: float) -> void:
	var inward := -side
	poly([Vector2(-34, 0), Vector2(-20, -120), Vector2(20, -120), Vector2(34, 0)], INK, foot, s)
	draw_circle(foot + Vector2(0, -140) * s, 20.0 * s, INK, true, -1, true)
	var lift := sin(t * 1.2) * 4.0
	draw_line(foot + Vector2(inward * 12, -116) * s, foot + Vector2(inward * 58, -190 - lift) * s, INK, 10.0 * s, true)
	draw_line(foot + Vector2(-inward * 12, -116) * s, foot + Vector2(inward * 30, -200 - lift) * s, INK, 10.0 * s, true)
	# pliegues de la túnica, en el color del barro
	for k in 3:
		var x := -14.0 + k * 14.0
		draw_line(foot + Vector2(x, -10) * s, foot + Vector2(x * 0.6, -110) * s, Color("c07040"), 2.0 * s, true)


## Greca griega (meandro) de lado a lado.
func _meander(y: float) -> void:
	draw_rect(Rect2(0, y - 26, size.x, 6), INK)
	draw_rect(Rect2(0, y + 26, size.x, 6), INK)
	var step := 40.0
	var x := 6.0
	while x < size.x:
		var pts := PackedVector2Array([Vector2(x, y + 18), Vector2(x, y - 16), Vector2(x + 28, y - 16),
			Vector2(x + 28, y + 8), Vector2(x + 12, y + 8), Vector2(x + 12, y - 4)])
		draw_polyline(pts, INK, 5.0, true)
		x += step


## Castillete de madera sobre un pozo (como el de la mina).
func _headframe(base: Vector2, s: float) -> void:
	var top := base + Vector2(0, -112) * s
	draw_line(base + Vector2(-34, 2) * s, top + Vector2(-3, 0) * s, INK, 8 * s, true)
	draw_line(base + Vector2(34, 2) * s, top + Vector2(3, 0) * s, INK, 8 * s, true)
	draw_line(base + Vector2(-26, -34) * s, base + Vector2(26, -34) * s, INK, 7 * s, true)
	draw_line(base + Vector2(-18, -66) * s, base + Vector2(18, -66) * s, INK, 7 * s, true)
	draw_line(base + Vector2(-24, -34) * s, base + Vector2(16, -66) * s, INK, 6 * s, true)
	draw_circle(top, 16.0 * s, INK, false, 5.0 * s, true)
