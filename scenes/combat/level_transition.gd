class_name LevelTransition
extends StoryArt
## Transición de ~1,5 s entre la mina y un nivel (sin texto):
##   "down": la Grieta se acerca, la perforadora de Ada entra y baja entre las capas;
##   "up":   la perforadora sube por el pozo con el botín.
## A mitad emite 'midpoint' (main añade o quita el nivel por debajo) y al final se desvanece.

signal midpoint
signal finished

const DOWN_MID := 1.25
const UP_MID := 0.85
const FADE := 0.4

var down := true
var _mid_done := false


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	t += delta
	var mid := DOWN_MID if down else UP_MID
	if not _mid_done and t >= mid:
		_mid_done = true
		midpoint.emit()
	modulate.a = 1.0 - smoothstep(mid, mid + FADE, t)
	if t >= mid + FADE:
		finished.emit()
		queue_free()
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color("140c0a"))
	if down:
		if t < 0.55:
			_zoom(smoothstep(0.0, 0.55, t))
		else:
			_shaft(t - 0.55, 1.0)
	else:
		_shaft(t, -1.0)


## La cámara se acerca a la Grieta: la pared de la galería crece hasta llenar la pantalla.
func _zoom(k: float) -> void:
	var w := size.x
	var h := size.y
	var c := Vector2(w * 0.5, h * 0.45)
	var s := 1.0 + k * 5.0
	vgrad(Rect2(0, 0, w, h), Color("6e4a36"), Color("3a2418"))
	draw_set_transform(c, 0.0, Vector2(s, s))
	box(Rect2(-260, -30, 240, 60), Color("140e14"), 26)  # tu galería
	soft_glow(Vector2.ZERO, 80.0, Color(1.0, 0.6, 0.2, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(-4, -40), Vector2(8, -18), Vector2(-3, 0), Vector2(9, 18), Vector2(1, 40),
		Vector2(-8, 18), Vector2(-1, 0), Vector2(-11, -18)]), Color("120806"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, w, h), Color(0.07, 0.03, 0.02, smoothstep(0.6, 1.0, k)))


## La perforadora en el pozo; dir 1 = baja (las capas suben), -1 = sube (las capas bajan).
func _shaft(u: float, dir: float) -> void:
	var w := size.x
	var h := size.y
	var layer_cols := [Color("8a5a3a"), Color("6e4a36"), Color("5a4a5a"), Color("6a2c1c")]
	var scroll := u * 1400.0 * dir
	for i in 6:
		var y := fposmod(i * h / 3.0 - scroll, h * 2.0) - h * 0.5
		vgrad(Rect2(0, y, w, h / 3.0 + 2), layer_cols[i % 4], layer_cols[i % 4].darkened(0.3))
	draw_rect(Rect2(w * 0.5 - 60, 0, 120, h), Color(0, 0, 0, 0.55))
	for k in 18:  # líneas de velocidad
		var x := hash01(k, 3) * w
		var y := fposmod(hash01(k, 4) * h - scroll * 1.6, h)
		draw_line(Vector2(x, y), Vector2(x, y - dir * (50.0 + hash01(k, 5) * 60.0)), Color(1, 1, 1, 0.22), 3, true)
	var c := Vector2(w * 0.5, h * 0.5 + sin(u * 30.0) * 3.0)
	draw_set_transform(c, PI if dir < 0.0 else 0.0, Vector2.ONE * 1.6)
	soft_glow(Vector2(0, 40), 80.0, Color(1.0, 0.85, 0.5, 0.7))
	box(Rect2(-30, -44, 60, 60), Color("f0b030"), 12)
	box(Rect2(-19, -36, 38, 22), Color("bfe6ff"), 7)
	for s in [-1, 1]:
		box(Rect2(s * 35 - 8, -46, 16, 64), Color("2a2026"), 7)
	draw_colored_polygon(PackedVector2Array([Vector2(-26, 16), Vector2(26, 16), Vector2(0, 40)]), Color("9aa0aa"))
	if dir < 0.0:  # de vuelta, con el botín
		box(Rect2(-14, -70, 28, 20), Color("c88a1a"), 4)
	draw_set_transform(Vector2.ZERO)
	for k in 6:  # chispas
		var a := hash01(int(u * 40.0), k)
		draw_circle(c + Vector2((a - 0.5) * 80.0, dir * (70.0 + hash01(k, int(u * 50.0)) * 30.0)), 4, Color("ffd060"), true, -1, true)
