class_name GeaCinematic
extends Cinematic
## Final de la Tierra (primera victoria sobre Gea; docs/lore.md → Gea y su culpa):
## Gea admite su culpa, retira la orden de atacar, suelta el anclaje de Elva, Ferra la libera con
## la última llave y se abre el Paso hacia Marte. Al terminar, Elva queda libre (Workshop.free_elva).

const LINES := [
	"Gea retira sus raíces. Por primera vez en trescientos años, la cámara queda en silencio.",
	"Gea: «Os vi detener la marcha por ellos. Tuve miedo del fuego… y castigué a quien no lo merecía.»",
	"Gea levanta la orden: los Hundidos dejan de atacar en toda la Tierra. En el fondo de la cámara se suelta un último anclaje.",
	"Ferra forja la última llave. La capitana Elva Soler abre los ojos después de trescientos años.",
	"Detrás de Gea se abre un camino antiguo, más viejo que la Orden: el Paso hacia Marte.",
]


func _lines() -> Array:
	return LINES


func _make_art() -> StoryArt:
	return GeaArt.new()


func _title_text() -> String:
	return tr("Tierra completada")


func _subtitle_text() -> String:
	return tr("Elva Soler se une al taller: +%d%% de producción") % roundi(Workshop.ELVA_BONUS * 100.0)


func _button_text() -> String:
	return tr("Volver a la mina")


func _on_finish() -> void:
	Workshop.free_elva()


## Los dibujos: figuras negras sobre barro, como la escena de la leyenda en la intro.
class GeaArt extends StoryArt:
	func _draw() -> void:
		size = get_viewport_rect().size
		var w := size.x
		var h := size.y
		vgrad(Rect2(0, 0, w, h), Color("c8743a"), Color("7a3a1a"))
		_meander(h * 0.08)
		_meander(h * 0.66)
		var c := Vector2(w * 0.5, h * 0.3)
		match scene:
			0: _gea_calm(c, 1.0 - smoothstep(0.0, 3.0, t))
			1: _gea_calm(c, 0.0)
			2: _anchor(c)
			3: _elva(c)
			_: _paso(c)

	## Gea con las raíces recogiéndose (roots: 1 = extendidas, 0 = recogidas).
	func _gea_calm(c: Vector2, roots: float) -> void:
		for k in 14:
			var a := PI + k * PI / 13.0
			var from := c + Vector2(cos(a), sin(a)) * 110.0
			draw_line(from, from + Vector2(cos(a), sin(a)) * (30.0 + 90.0 * roots), INK, 9.0, true)
		draw_circle(c, 115.0, INK, true, -1, true)
		for s in [-1.0, 1.0]:  # ojos cerrados: arcos
			draw_arc(c + Vector2(s * 40.0, -14.0), 20.0, 0.2, PI - 0.2, 10, Color("e8a060"), 4, true)
		draw_arc(c + Vector2(0, 40), 28.0, PI * 0.25, PI * 0.75, 10, Color("e8a060"), 4, true)
		if scene == 1:  # una lágrima de barro
			var y := c.y + 4.0 + fposmod(t * 30.0, 60.0)
			draw_circle(Vector2(c.x + 40.0, y), 6.0, Color("e8a060"), true, -1, true)
		_sunken_row(h_floor(), 0.0)

	## La orden se levanta: los Hundidos se quedan quietos y se suelta el anclaje de Elva.
	func _anchor(c: Vector2) -> void:
		_gea_calm_small(c)
		var a := smoothstep(0.5, 3.0, t)
		var bottom := Vector2(size.x * 0.5, h_floor() - 20.0)
		for j in 6:  # raíces del anclaje que se sueltan
			var ang := -PI * 0.5 + (j - 2.5) * 0.35
			var from := bottom + Vector2(cos(ang), sin(ang)) * (60.0 + a * 80.0)
			draw_line(from, from + Vector2(cos(ang), sin(ang)) * 80.0 * (1.0 - a), INK, 10.0, true)
		soft_glow(bottom + Vector2(0, -40), 120.0, Color(1.0, 0.85, 0.5, 0.6 * a))
		_figure(bottom, 1.4, Color("5a5048"), true)
		_sunken_row(h_floor(), 1.0)

	## Ferra con la última llave y Elva despertando.
	func _elva(c: Vector2) -> void:
		_gea_calm_small(c)
		var fl := h_floor()
		var k := smoothstep(0.3, 3.0, t)
		soft_glow(Vector2(size.x * 0.5, fl - 60.0), 160.0, Color(1.0, 0.8, 0.4, 0.4 + 0.4 * k))
		_figure(Vector2(size.x * 0.36, fl), 1.4, INK, false)  # Ferra
		var key := Vector2(size.x * 0.36 + 40.0, fl - 70.0)
		draw_circle(key, 10.0, Color("ffd060"), false, 4.0, true)
		draw_line(key + Vector2(10, 0), key + Vector2(40, 0), Color("ffd060"), 4.0, true)
		# Elva: la roca se le cae a trozos mientras despierta
		_figure(Vector2(size.x * 0.62, fl), 1.5, Color("5a5048").lerp(INK, k), false)
		for j in 6:
			var fall := fposmod(t * 0.8 + j * 0.17, 1.0) * k
			blob(Vector2(size.x * 0.62 + (hash01(j, 1) - 0.5) * 50.0, fl - 120.0 + fall * 120.0), 7.0, Color("8a7a6a", 1.0 - fall), 6, j)

	## Detrás de Gea se abre el Paso: un arco antiguo con luz roja (Marte).
	func _paso(c: Vector2) -> void:
		var open := smoothstep(0.2, 3.0, t)
		var fl := size.y * 0.47  # más arriba que en las otras escenas: abajo va el título
		var arch := Vector2(size.x * 0.5, fl)
		soft_glow(arch + Vector2(0, -150), 220.0 * (0.4 + open), Color(1.0, 0.35, 0.2, 0.8))
		draw_rect(Rect2(arch.x - 110, fl - 300, 30, 300), INK)
		draw_rect(Rect2(arch.x + 80, fl - 300, 30, 300), INK)
		draw_rect(Rect2(arch.x - 130, fl - 330, 260, 34), INK)
		draw_rect(Rect2(arch.x - 80, fl - 296, 160, 296), Color("e05a2a").lerp(Color("ffb060"), open * 0.6))
		for j in 3:  # la cuadrilla y Elva, mirando el Paso
			_figure(Vector2(size.x * (0.2 + j * 0.08), fl), 0.9, INK, j == 0)
		_figure(Vector2(size.x * 0.8, fl), 1.0, INK, false)

	func h_floor() -> float:
		return size.y * 0.62

	func _gea_calm_small(c: Vector2) -> void:
		draw_circle(c, 80.0, INK, true, -1, true)
		for s in [-1.0, 1.0]:
			draw_arc(c + Vector2(s * 28.0, -10.0), 14.0, 0.2, PI - 0.2, 10, Color("e8a060"), 3, true)

	## Fila de Hundidos al fondo; calm = 1: ya no atacan (ojos apagados, de pie y quietos).
	func _sunken_row(fl: float, calm: float) -> void:
		for j in 5:
			var x := size.x * (0.12 + j * 0.19)
			if absf(x - size.x * 0.5) < 60.0:
				continue
			_figure(Vector2(x, fl), 0.8, Color("5a5048"), true)
			draw_circle(Vector2(x + 4, fl - 60), 3.0, Color("ffb040").lerp(Color("fff0d0"), calm), true, -1, true)

	## Figura de la Orden en silueta (cuerpo, cabeza y casco).
	func _figure(foot: Vector2, s: float, col: Color, helmet: bool) -> void:
		poly([Vector2(-14, 0), Vector2(-12, -40), Vector2(-18, -80), Vector2(18, -80), Vector2(12, -40), Vector2(14, 0)], col, foot, s)
		draw_circle(foot + Vector2(0, -94) * s, 14.0 * s, col, true, -1, true)
		if helmet:
			draw_rect(Rect2(foot + Vector2(-18, -108) * s, Vector2(36, 8) * s), Color("a87838"))
