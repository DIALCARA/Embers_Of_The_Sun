class_name EarthEndCinematic
extends Cinematic
## El final completo de la Tierra (docs/lore.md → Completar los 99): con los 99 Hundidos liberados
## y Elva libre, los cien de la primera expedición vuelven a estar juntos en la superficie.
## Elva da su primer paso hacia lo que aprende en la saga: el fuego no lo sostiene una sola persona.
## Cierra el capítulo 1; el Paso hacia Marte espera. Sale una vez (Workshop.take_lore_moments → "final").

const LINES := [
	"El último Hundido sale a la luz roja de la superficie. Detrás de él ya no queda nadie atrapado en la Tierra.",
	"Los cien de la primera expedición, con Elva al frente, están juntos otra vez. Hugo empieza la canción de la Orden y esta vez la cantan entera.",
	"Elva los mira uno por uno. «Bajé a por el fuego sola, y os arrastré conmigo. Habéis vuelto porque alguien no quiso hacer esto solo.»",
	"Ferra se cuelga a la espalda el farol con la Brasa de la Tierra. Al fondo de la mina, el Paso hacia Marte brilla en rojo. Esta vez bajarán todos juntos.",
]


func _lines() -> Array:
	return LINES


func _make_art() -> StoryArt:
	return EndArt.new()


func _title_text() -> String:
	return tr("Fin del capítulo 1")


func _subtitle_text() -> String:
	return tr("La Tierra · Los cien han vuelto. Próximamente: Marte.")


func _caption_size() -> int:
	return 30


func _button_text() -> String:
	return tr("Volver a la mina")


## Siluetas sobre el crepúsculo rojo: la multitud, Elva al frente y el Paso hacia Marte.
class EndArt extends StoryArt:
	func floor_y() -> float:
		return size.y * 0.5

	func _draw() -> void:
		size = get_viewport_rect().size
		var w := size.x
		var h := size.y
		_sky(Color("2a1420"), Color("8a3424"), Color("e08040"), 0.5)
		_sun(Vector2(w * 0.78, h * 0.16), 46.0, 0.3 + 0.1 * scene)
		_stars(30, 0.5)
		var fl := floor_y()
		_hills(fl - 30.0, Color("2a1410"), 3)
		draw_rect(Rect2(0, fl, w, h - fl), INK)
		match scene:
			0: _last(w, fl)
			1, 2: _hundred(w, fl, scene == 2)
			_: _paso(w, fl)

	## El último sale del pozo: el castillete y una silueta que asciende.
	func _last(w: float, fl: float) -> void:
		var x := w * 0.35
		draw_line(Vector2(x - 40, fl), Vector2(x, fl - 220), INK, 10.0, true)
		draw_line(Vector2(x + 40, fl), Vector2(x, fl - 220), INK, 10.0, true)
		draw_arc(Vector2(x, fl - 220), 26, 0, TAU, 20, INK, 8.0, true)
		var rise := smoothstep(0.3, 3.0, t)
		_person(Vector2(x + 90, fl + 60 - rise * 60), 1.3, true)
		soft_glow(Vector2(x + 90, fl - 110), 90.0 * rise, Color(1.0, 0.8, 0.5, 0.35))

	## Los cien, en filas (los de atrás más pequeños). En la escena 2, Elva al frente, iluminada.
	func _hundred(w: float, fl: float, elva: bool) -> void:
		for row in 4:
			var s := 0.55 + row * 0.18
			var y := fl - 70.0 + row * 26.0
			var count := 14 - row * 2
			for k in count:
				var x := w * (0.06 + 0.88 * (k + 0.5 * (row % 2)) / count)
				var appear := smoothstep(0.1 + (row * 0.3) + k * 0.05, 0.7 + row * 0.3 + k * 0.05, t)
				if appear > 0.0:
					_person(Vector2(x, y + (1.0 - appear) * 20.0), s, (k + row) % 5 == 0)
		if elva:
			var e := Vector2(w * 0.5, fl + 70.0)
			soft_glow(e + Vector2(0, -90), 140.0, Color(1.0, 0.7, 0.4, 0.45))
			_person(e, 1.6, false)

	## El Paso hacia Marte: un arco antiguo con luz roja; la cuadrilla y Ferra con el farol.
	func _paso(w: float, fl: float) -> void:
		var c := Vector2(w * 0.62, fl)
		var glow_a := 0.5 + 0.2 * sin(t * 2.0)
		soft_glow(c + Vector2(0, -150), 200.0, Color(1.0, 0.25, 0.15, glow_a))
		draw_arc(c + Vector2(0, -120), 120, PI, TAU, 32, INK, 26.0, true)
		draw_rect(Rect2(c + Vector2(-133, -120), Vector2(26, 120)), INK)
		draw_rect(Rect2(c + Vector2(107, -120), Vector2(26, 120)), INK)
		for k in 4:
			_person(Vector2(w * (0.12 + k * 0.07), fl), 1.1, k == 1)
		var ferra := Vector2(w * 0.4, fl)
		_person(ferra, 1.25, false)
		var lamp := ferra + Vector2(30, -70)
		soft_glow(lamp, 50.0, Color(1.0, 0.6, 0.25, 0.8))
		draw_rect(Rect2(lamp - Vector2(9, 12), Vector2(18, 24)), Color("ffb050"))
		draw_rect(Rect2(lamp - Vector2(9, 12), Vector2(18, 24)), INK, false, 3.0)
