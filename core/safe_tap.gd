class_name SafeTap
extends RefCounted
## Botones dentro de listas deslizables: solo cuentan como "toque" si el dedo
## NO se movió entre apoyarse y levantarse. Así deslizar la lista nunca compra nada sin querer.

## Distancia máxima (en unidades del juego) que puede moverse el dedo para que cuente como toque.
const MAX_MOVE := 24.0


## Conecta 'callback' al botón con la protección. Además deja pasar el gesto a la lista
## (MOUSE_FILTER_PASS), para que se pueda deslizar empezando encima del botón.
static func connect_tap(button: BaseButton, callback: Callable) -> void:
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var state := {"start": Vector2.ZERO}  # diccionario: las lambdas lo comparten por referencia
	button.button_down.connect(func(): state.start = button.get_global_mouse_position())
	button.pressed.connect(func():
		if button.get_global_mouse_position().distance_to(state.start) <= MAX_MOVE:
			callback.call()
	)
