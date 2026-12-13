class_name LuckyFind
extends Control
## Hallazgo: un cofre perdido que aparece en la mina cada pocos minutos, flota, brilla y
## se esconde a los Shop.FIND_LIFETIME segundos si no se toca. Qué da y cómo se abre: Shop (Hallazgos).

signal tapped

const SIZE := 150.0

var _age := 0.0
var _done := false


func _ready() -> void:
	size = Vector2(SIZE, SIZE)
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_age += delta
	if _age >= Shop.FIND_LIFETIME and not _done:
		_done = true
		var t := create_tween()
		t.tween_property(self, "scale", Vector2.ZERO, 0.25)
		t.tween_callback(queue_free)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if pressed and not _done:
		_done = true
		accept_event()
		tapped.emit()


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, sin(_age * 3.0) * 6.0)
	# en los últimos 4 segundos parpadea para avisar de que se va
	var a := 1.0
	if Shop.FIND_LIFETIME - _age < 4.0:
		a = 0.55 + 0.45 * sin(_age * 14.0)
	for i in 6:  # halo
		var t := float(i + 1) / 6.0
		draw_circle(c, 74.0 * (1.0 - t * 0.8), Color(1, 0.85, 0.3, 0.12 * a), true, -1, true)
	for k in 8:  # rayos girando
		var ang := _age * 0.8 + k * TAU / 8.0
		draw_line(c + Vector2(cos(ang), sin(ang)) * 44, c + Vector2(cos(ang), sin(ang)) * 72, Color(1, 0.95, 0.6, 0.35 * a), 4, true)
	draw_set_transform(c, sin(_age * 5.0) * 0.08, Vector2(1.4, 1.4))
	var ink := Color(0.12, 0.06, 0.03, a)
	draw_rect(Rect2(-35, -30, 70, 61), ink)  # contorno: que no se confunda con el oro de la mina
	draw_rect(Rect2(-30, -10, 60, 36), Color(0.42, 0.25, 0.12, a))
	draw_rect(Rect2(-32, -26, 64, 18), Color(0.55, 0.33, 0.15, a))
	for x in [-30, -4, 22]:
		draw_rect(Rect2(x, -26, 8, 52), Color(1, 0.8, 0.25, a))
	draw_rect(Rect2(-7, -7, 14, 14), Color(1, 0.95, 0.6, a))
	draw_rect(Rect2(-3, -3, 6, 8), ink)
	draw_set_transform(Vector2.ZERO)
	var s := c + Vector2(40, -42)
	var r := 10.0 + 4.0 * sin(_age * 6.0)
	draw_colored_polygon(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r * 0.25, 0), s + Vector2(0, r), s + Vector2(-r * 0.25, 0)]), Color(1, 1, 0.9, a))
	draw_colored_polygon(PackedVector2Array([s + Vector2(-r, 0), s + Vector2(0, r * 0.25), s + Vector2(r, 0), s + Vector2(0, -r * 0.25)]), Color(1, 1, 0.9, a))
