class_name RescueCinematic
extends Cinematic
## El primer rescate (docs/lore.md → Los Hundidos): la primera llave de brasa, un Hundido que guarda
## una galería sin oro, la roca que se le cae y Tomás que vuelve. Sale una vez, al forjar la primera llave.

const LINES := [
	"Ferra vierte el mineral de brasa en el molde. Por primera vez en trescientos años, alguien forja una llave del plano de Elva.",
	"El Hundido guarda una galería vacía: ni oro ni gemas, nada que sacar. La cuadrilla baja igualmente.",
	"La llave gira. La roca se le cae a trozos: debajo hay un casco de la Orden y un hombre que tiembla.",
	"Tomás mira la luz de tu casco y se ríe por primera vez en tres siglos.",
]


func _lines() -> Array:
	return LINES


func _make_art() -> StoryArt:
	return RescueArt.new()


func _title_text() -> String:
	return tr("Tomás es libre")


func _subtitle_text() -> String:
	return tr("«Vale. No era el viento.»")


func _button_text() -> String:
	return tr("Volver al taller")


## Siluetas negras sobre barro, como el resto de escenas de la historia.
class RescueArt extends StoryArt:
	func _draw() -> void:
		size = get_viewport_rect().size
		var w := size.x
		var h := size.y
		match scene:
			0: _forge(w, h)
			1: _gallery(w, h, 0.0)
			2: _gallery(w, h, smoothstep(0.3, 3.0, t))
			_: _free(w, h)

	func floor_y() -> float:
		return size.y * 0.6

	## El taller: yunque, molde al rojo y Ferra con el plano.
	func _forge(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("5a3420"), Color("2a160c"))
		var fl := floor_y()
		draw_rect(Rect2(0, fl, w, h - fl), Color("1f120a"))
		var anvil := Vector2(w * 0.55, fl)
		var heat := 0.6 + 0.4 * sin(t * 4.0)
		soft_glow(anvil + Vector2(0, -90), 150.0, Color(1.0, 0.55, 0.2, 0.55 * heat))
		poly([Vector2(-70, 0), Vector2(-40, -40), Vector2(-90, -70), Vector2(90, -70), Vector2(60, -40), Vector2(70, 0)], INK, anvil, 1.0)
		# la llave en el molde, al rojo
		var key := anvil + Vector2(-20, -82)
		var hot := Color("ffb040").lerp(Color("ffe6a0"), smoothstep(0.0, 3.0, t))
		draw_circle(key, 12.0, hot, false, 5.0, true)
		draw_line(key + Vector2(12, 0), key + Vector2(52, 0), hot, 5.0, true)
		draw_line(key + Vector2(40, 0), key + Vector2(40, 10), hot, 4.0, true)
		draw_line(key + Vector2(50, 0), key + Vector2(50, 12), hot, 4.0, true)
		for j in 8:  # chispas
			var life := fposmod(t * 1.3 + j * 0.13, 1.0)
			var p := key + Vector2((hash01(j, 3) - 0.5) * 160.0 * life, -140.0 * life + 120.0 * life * life)
			draw_circle(p, 3.0 * (1.0 - life), Color(1.0, 0.8, 0.4, 1.0 - life), true, -1, true)
		_person(Vector2(w * 0.25, fl), 1.5, false)  # Ferra
		# el plano de Elva en la pared
		var paper := Rect2(w * 0.68, h * 0.18, 150, 110)
		draw_rect(paper, Color("d8c8a0"))
		draw_circle(paper.position + Vector2(50, 55), 18.0, INK, false, 3.0, true)
		draw_line(paper.position + Vector2(68, 55), paper.position + Vector2(125, 55), INK, 3.0, true)

	## La galería de roca sin oro y el Hundido que la guarda; free = 0..1, la roca se le cae.
	func _gallery(w: float, h: float, free: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("6a5040"), Color("3a281c"))
		var fl := floor_y()
		var top := h * 0.24
		draw_rect(Rect2(0, 0, w, top), Color("4a3428"))
		draw_rect(Rect2(0, fl, w, h - fl), Color("2a1c14"))
		for j in 10:  # vetas sin nada: roca gris
			blob(Vector2(hash01(j, 1) * w, top * hash01(j, 2)), 16.0 + 10.0 * hash01(j, 4), Color("5a4a40"), 7, j)
			blob(Vector2(hash01(j, 5) * w, fl + (h - fl) * hash01(j, 6)), 14.0, Color("3a2a20"), 7, j + 20)
		for x in [w * 0.1, w * 0.9]:  # entibos
			draw_rect(Rect2(x - 10, top, 20, fl - top), Color("2a1a10"))
		draw_rect(Rect2(0, top, w, 18), Color("2a1a10"))
		# la cuadrilla con sus linternas
		_person(Vector2(w * 0.2, fl), 1.2, true)
		_person(Vector2(w * 0.32, fl), 1.1, false)
		var x := w * 0.66
		var col := Color("5a5048").lerp(INK, free)
		if free > 0.0:
			soft_glow(Vector2(x, fl - 100), 140.0, Color(1.0, 0.8, 0.45, 0.6 * free))
			var key := Vector2(x - 60, fl - 90)  # la llave girando
			var a := free * PI
			draw_circle(key, 10.0, Color("ffd060"), false, 4.0, true)
			draw_line(key + Vector2(cos(a), sin(a)) * 10.0, key + Vector2(cos(a), sin(a)) * 40.0, Color("ffd060"), 4.0, true)
		# el Hundido: roca con forma de persona y un casco de la Orden asomando
		poly([Vector2(-26, 0), Vector2(-22, -60), Vector2(-30, -120), Vector2(30, -120), Vector2(22, -60), Vector2(26, 0)], col, Vector2(x, fl), 1.2)
		draw_circle(Vector2(x, fl - 166), 22.0, col, true, -1, true)
		draw_rect(Rect2(x - 26, fl - 192, 52, 10), Color("a87838"))
		if free < 1.0:  # raíces que lo atan
			for k in 4:
				var y := fl - 30.0 - k * 38.0
				draw_line(Vector2(x - 40, y), Vector2(x + 40, y - 12), Color("3a2a18", 1.0 - free), 7.0, true)
		for j in 8:  # la roca cayendo
			var fall := fposmod(t * 0.7 + j * 0.13, 1.0) * free
			blob(Vector2(x + (hash01(j, 7) - 0.5) * 70.0, fl - 170.0 + fall * 170.0), 8.0, Color("8a7a6a", 1.0 - fall), 6, j)
		var eye := Color("ffb040").lerp(Color("fff0d0"), free)
		draw_circle(Vector2(x + 6, fl - 168), 4.0, eye, true, -1, true)

	## Tomás de pie, con su casco, junto a la cuadrilla. Arriba, la luz del pozo.
	func _free(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("c8743a"), Color("7a3a1a"))
		_meander(h * 0.08)
		var fl := size.y * 0.44  # más arriba que en las otras escenas: abajo va el título
		soft_glow(Vector2(w * 0.5, fl - 120), 220.0, Color(1.0, 0.85, 0.5, 0.45 + 0.1 * sin(t * 2.0)))
		draw_rect(Rect2(0, fl, w, 10), INK)
		_person(Vector2(w * 0.24, fl), 1.3, true)
		_person(Vector2(w * 0.36, fl), 1.2, false)
		var x := w * 0.6
		var shake := sin(t * 18.0) * 2.0 * (1.0 - smoothstep(0.0, 2.0, t))  # tiembla y luego se calma
		_person(Vector2(x + shake, fl), 1.45, false)
		for j in 6:  # restos de roca a sus pies
			blob(Vector2(x - 50 + j * 20, fl - 6), 8.0, Color("5a5048"), 6, j)
