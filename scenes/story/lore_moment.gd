class_name LoreMoment
extends Cinematic
## Momento corto de historia: una sola escena animada con su frase, título y "Continuar".
## Todo lo que toca el lore tiene su animación (docs/lore.md → Cómo se revela la historia):
## liberar a un Hundido, una página del diario, una capa nueva, un reflejo de Selene,
## la apertura del taller y la llegada de la carta de la Junta.
## Las escenas largas (intro, primer rescate, prestige, Gea) son cinemáticas propias.
## main.queue_lore() las pone en fila: nunca dos a la vez ni durante un nivel.

enum { RESCUE, PAGE, LAYER, SELENE, TALLER, LETTER, CHAPTER, BRIDA, CROWD }

var chapter_n := 0        ## capítulo de la historia de un Hundido (CHAPTER)

var kind := RESCUE
var which := 0            ## Hundido, página o capa
var line := ""            ## frase (ya traducida)
var title := ""
var subtitle := ""


static func rescue(i: int) -> LoreMoment:
	return _make(RESCUE, i, Workshop.sunken_line(i), I18n.t("Libre: %s") % Workshop.sunken_name(i),
		I18n.t("+%d%% de producción para siempre") % roundi(Workshop.SUNKEN_BONUS * 100.0))


static func page(i: int) -> LoreMoment:
	return _make(PAGE, i, "«%s»" % I18n.t(Workshop.PAGES[i]), I18n.t("Diario de Elva · página %d") % (i + 1), "")


static func layer(depth: int, news_title: String, news_text: String) -> LoreMoment:
	return _make(LAYER, depth, news_text, news_title, "")


static func selene(text: String) -> LoreMoment:
	return _make(SELENE, 0, "«%s»" % text, I18n.t("Reflejo de Selene"), "")


static func taller() -> LoreMoment:
	return _make(TALLER, 0, I18n.t("Ferra, la forjadora, ha abierto por fin el viejo taller de la primera expedición. En un cajón olvidado estaban las tapas del diario de Elva Soler, la fundadora de la Orden, y su primera hoja. Las demás se perdieron bajo tierra con la expedición."),
		I18n.t("El Taller de la Orden"), I18n.t("Toca la caseta de la superficie para entrar"))


static func letter() -> LoreMoment:
	return _make(LETTER, 0, I18n.t("Un mensajero baja hasta la mina con un sobre lacrado: el sello de la Junta de la Orden."),
		I18n.t("Carta de la Junta"), "")


## Un capítulo de la historia de un Hundido (al subir su talla del pico).
static func chapter(i: int, n: int) -> LoreMoment:
	var m := _make(CHAPTER, i, Workshop.chapter_text(i, n),
		I18n.t("%s · capítulo %d") % [Workshop.sunken_name(i), n + 1], Workshop.chapter_title(i, n))
	m.chapter_n = n
	return m


## La Brida de Elva: 0 = Ada encuentra el plano (primer mineral); 1 = Ferra forja el bocado.
static func brida(stage: int) -> LoreMoment:
	if stage == 0:
		return _make(BRIDA, 0, I18n.t("Ada desenrolla un plano de Elva que llevaba trescientos años en el taller sin que nadie lo entendiera: una brida y unas riendas para sujetar el fuego, con ocho marcas en el margen. Una tiene el color de tu nuevo mineral."),
			I18n.t("El plano de la Brida"), I18n.t("Reúne los %d minerales de la Tierra") % Workshop.MINERALS.size())
	return _make(BRIDA, 1, I18n.t("Con los ocho minerales como guía, Ferra forja el bocado que Elva dibujó hace trescientos años. El metal sale tibio y late como una brasa. Ada repasa el plano y frunce el ceño: faltan piezas, y no son de este mundo."),
		I18n.t("El bocado de la Brida"), I18n.t("+%d%% de producción para siempre") % roundi(Workshop.BRIDA_BONUS * 100.0))


## La Orden que vuelve: con 25, 50 y 75 Hundidos liberados.
static func crowd(n: int) -> LoreMoment:
	var title := I18n.t("Veinticinco nombres")
	var text := I18n.t("Veinticinco de la primera expedición ya trabajan en tu mina. Por la noche encienden una hoguera en la superficie y dicen nombres en voz alta: los que han vuelto y los que faltan.")
	if n == 50:
		title = I18n.t("Cincuenta voces")
		text = I18n.t("La mitad de la expedición de Elva ha vuelto. Hugo enseña a tu cuadrilla la canción de los túneles, entera, con la estrofa de volver. Bram finge que no se la sabe y la canta el que más alto.")
	elif n == 75:
		title = I18n.t("La mesa larga")
		text = I18n.t("Setenta y cinco. Gaspar ya no pone un plato de más: pone una mesa entera. Hasta Gea abre una galería nueva para que lleguen antes los que faltan.")
	return _make(CROWD, n, text, title, I18n.t("%d de %d Hundidos liberados") % [n, Workshop.SUNKEN_MAX])


static func _make(k: int, w: int, l: String, t: String, s: String) -> LoreMoment:
	var m := LoreMoment.new()
	m.kind = k
	m.which = w
	m.line = l
	m.title = t
	m.subtitle = s
	return m


func _ready() -> void:
	super()
	# Una sola escena: el dibujo arriba (hasta ~42% de alto), el título en medio y la frase debajo
	_title.add_theme_font_size_override("font_size", 52)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_title.offset_top = 500
	_title.offset_bottom = 650
	_subtitle.add_theme_font_size_override("font_size", 24)
	_subtitle.offset_top = 652
	_subtitle.offset_bottom = 690
	_caption.offset_top = -570
	_caption.offset_bottom = -190
	match kind:
		RESCUE: Feedback.rescue()
		BRIDA: Feedback.rescue() if which == 1 else Feedback.page()
		CROWD: Feedback.rescue()
		PAGE, LETTER, CHAPTER: Feedback.page()
		LAYER: Feedback.quake()
		_: Feedback.achievement()


func _lines() -> Array:
	return [line]


func _make_art() -> StoryArt:
	var a := MomentArt.new()
	a.kind = kind
	a.which = which
	a.chapter_n = chapter_n
	return a


func _title_text() -> String:
	return title


func _subtitle_text() -> String:
	return subtitle


func _caption_size() -> int:
	return 36 if line.length() < 110 else (30 if line.length() < 180 else 27)


## Los dibujos (siluetas sobre fondos cálidos, como el resto de la historia).
class MomentArt extends RescueCinematic.RescueArt:
	var kind := 0
	var which := 0
	var chapter_n := 0

	func floor_y() -> float:
		return size.y * 0.4

	func _draw() -> void:
		size = get_viewport_rect().size
		var w := size.x
		var h := size.y
		match kind:
			RESCUE: _gallery(w, h, smoothstep(0.4, 2.6, t))
			PAGE: _diary(w, h)
			LAYER: _layer(w, h)
			SELENE: _moon(w, h)
			TALLER: _workshop(w, h)
			CHAPTER: _memory(w, h)
			BRIDA: _brida(w, h)
			CROWD: _crowd(w, h)
			_: _letter(w, h)

	## El diario sobre la mesa: una hoja que se pasa y la tinta que aparece.
	func _diary(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("4a2c1a"), Color("1e120a"))
		var c := Vector2(w * 0.5, h * 0.27)
		soft_glow(c + Vector2(-220, -60), 120.0, Color(1.0, 0.75, 0.4, 0.4 + 0.08 * sin(t * 7.0)))  # vela
		draw_rect(Rect2(c.x - 228, c.y - 20, 12, 70), Color("e8dcc0"))
		draw_circle(c + Vector2(-222, -30), 7.0, Color("ffd060"), true, -1, true)
		var pw := 200.0
		var ph := 270.0
		draw_rect(Rect2(c.x - pw - 8, c.y - ph * 0.5 - 8, pw * 2 + 16, ph + 16), Color("5a3018"))  # tapas
		draw_rect(Rect2(c.x - pw, c.y - ph * 0.5, pw, ph), Color("e0d2b0"))
		draw_rect(Rect2(c.x, c.y - ph * 0.5, pw, ph), Color("e8dcc0"))
		var ink := smoothstep(1.0, 3.0, t)
		for r in 9:  # líneas de tinta que se escriben
			var y := c.y - ph * 0.5 + 34 + r * 26
			var len := (pw - 50) * clampf(ink * 9.0 - r, 0.0, 1.0) * (0.6 + 0.4 * hash01(r, which))
			draw_line(Vector2(c.x + 24, y), Vector2(c.x + 24 + len, y), Color("4a3020"), 3.0, true)
		draw_string(ThemeDB.fallback_font, Vector2(c.x + pw - 60, c.y + ph * 0.5 - 18), str(which + 1),
			HORIZONTAL_ALIGNMENT_RIGHT, 40, 22, Color("6a4a30"))
		var flip := smoothstep(0.0, 1.0, t)  # la hoja que pasa de derecha a izquierda
		if flip < 1.0:
			var x := c.x + pw * cos(flip * PI)
			var lift := sin(flip * PI) * 30.0
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, c.y - ph * 0.5), Vector2(x, c.y - ph * 0.5 - lift),
				Vector2(x, c.y + ph * 0.5 - lift), Vector2(c.x, c.y + ph * 0.5)]), Color("f2e8d0"))

	## Corte de la mina: la capa nueva se ilumina (2 roca, 3 cristal, 4 magma).
	func _layer(w: float, h: float) -> void:
		var cols := [Color("8a5a34"), Color("6a5a50"), Color("4a3a5e"), Color("5a2418")]
		var top := h * 0.1
		var band := h * 0.075
		vgrad(Rect2(0, 0, w, top), Color("c8743a"), Color("e8a060"))
		_headframe(Vector2(w * 0.3, top), 0.9)
		for i in 4:
			var r := Rect2(0, top + i * band, w, band)
			var lit := i == which - 1
			var col: Color = cols[i]
			if i > which - 1:
				col = col.darkened(0.6)
			draw_rect(r, col)
			if lit:
				var pulse := 0.5 + 0.5 * sin(t * 3.0)
				draw_rect(r, Color(1.0, 0.85, 0.5, 0.12 + 0.1 * pulse))
				for k in 7:
					var p := Vector2(w * (0.1 + 0.13 * k), r.position.y + band * (0.3 + 0.4 * hash01(k, i)))
					var appear := smoothstep(0.3 + k * 0.2, 0.8 + k * 0.2, t)
					match which:
						2:  # cascos de la Orden
							draw_rect(Rect2(p - Vector2(14, 6) * appear, Vector2(28, 10) * appear), Color("a87838"))
						3:  # gemas con luz del Sol antiguo
							soft_glow(p, 26.0 * appear, Color(1.0, 0.8, 0.4, 0.5))
							draw_circle(p, 7.0 * appear, Color("ffe6a0"), true, -1, true)
						_:  # magma y el latido de la Brasa
							soft_glow(p, 30.0 * appear, Color(1.0, 0.4, 0.1, 0.5 * pulse))
		draw_line(Vector2(w * 0.3, top), Vector2(w * 0.3, top + band * which), INK, 8.0, true)  # el pozo
		if which >= 4:
			soft_glow(Vector2(w * 0.5, top + band * 4.6), 120.0, Color(1.0, 0.5, 0.15, 0.4 + 0.2 * sin(t * 2.5)))

	## El agua quieta de la mina con la Luna reflejada (arriba no se ve).
	func _moon(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("0e1424"), Color("1e2a40"))
		var water := h * 0.26
		draw_rect(Rect2(0, water, w, h - water), Color("101a2e"))
		var m := Vector2(w * 0.5, water + 100)
		var show := smoothstep(0.2, 2.5, t)
		soft_glow(m, 160.0, Color(0.8, 0.85, 1.0, 0.35 * show))
		for k in 7:  # reflejo partido por las ondas
			var y := m.y - 60 + k * 20
			var off := sin(t * 2.0 + k) * 10.0
			var half := sqrt(maxf(0.0, 3600.0 - pow(y - m.y, 2)))
			draw_line(Vector2(m.x - half + off, y), Vector2(m.x + half + off, y), Color(0.9, 0.92, 1.0, 0.8 * show), 12.0, true)
		_person(Vector2(w * 0.22, water), 1.2, false)
		for k in 3:  # ondas
			var rr := fposmod(t * 40.0 + k * 50.0, 150.0)
			draw_arc(Vector2(w * 0.3, water + 30), rr, PI * 0.05, PI * 0.95, 24, Color(0.8, 0.85, 1.0, 0.3 * (1.0 - rr / 150.0)), 2.0, true)

	## La caseta: Ferra abre la puerta y sale luz de dentro.
	func _workshop(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("c8743a"), Color("7a3a1a"))
		_snow(40, 30.0, 10.0)
		var fl := h * 0.38
		draw_rect(Rect2(0, fl, w, 12), INK)
		var house := Rect2(w * 0.3, fl - 220, w * 0.4, 220)
		draw_rect(house, INK)
		draw_colored_polygon(PackedVector2Array([house.position + Vector2(-30, 0), Vector2(house.get_center().x, fl - 320),
			house.position + Vector2(house.size.x + 30, 0)]), INK)
		var open := smoothstep(0.3, 2.0, t)
		var door := Rect2(house.get_center().x - 45, fl - 150, 90, 150)
		draw_rect(door, Color("ffd890").lerp(Color("ffb050"), 0.3))
		soft_glow(door.get_center(), 160.0 * open, Color(1.0, 0.8, 0.4, 0.5 * open))
		draw_rect(Rect2(door.position, Vector2(door.size.x * (1.0 - open), door.size.y)), Color("3a2010"))
		draw_rect(Rect2(house.position + Vector2(30, 50), Vector2(50, 40)), Color("ffd890", 0.4 + 0.6 * open))
		_person(Vector2(door.position.x + door.size.x + 50, fl), 1.4, false)  # Ferra

	## Un Hundido cuenta su historia: su lámpara (del color de su talla) alumbra el recuerdo de la
	## primera expedición, que aparece detrás como siluetas que bajan en fila por la galería.
	func _memory(w: float, h: float) -> void:
		var col := Workshop.cut_color(which)
		vgrad(Rect2(0, 0, w, h), Color("5a3a28"), Color("2a1a10"))
		var fl := floor_y()
		var show := smoothstep(0.3, 2.4, t)
		soft_glow(Vector2(w * 0.62, fl - 130), 260.0, Color(col, 0.35 * show))
		soft_glow(Vector2(w * 0.3, fl - 120), 200.0, Color(col.lerp(Color("ffd890"), 0.5), 0.55))  # contraluz del narrador
		# el recuerdo: la fila de la Orden bajando (tantas como capítulos contados)
		for k in 6:
			var appear := smoothstep(0.6 + k * 0.25, 1.4 + k * 0.25, t)
			var x := w * (0.95 - k * 0.12) - fmod(t * 10.0, 40.0)
			var foot := Vector2(x, fl - 40 - k * 10)
			var c := Color(col.lerp(Color.WHITE, 0.3), 0.18 * appear * (1.0 if k <= chapter_n + 1 else 0.4))
			poly([Vector2(-9, 0), Vector2(-7, -26), Vector2(-11, -52), Vector2(11, -52), Vector2(7, -26), Vector2(9, 0)], c, foot, 0.9)
			draw_circle(foot + Vector2(0, -62) * 0.9, 9.0, c, true, -1, true)
		draw_rect(Rect2(0, fl, w, h - fl), Color("1a100a"))
		# el Hundido, sentado sobre una roca, con la lámpara en alto
		var p := Vector2(w * 0.3, fl)
		draw_rect(Rect2(p.x - 50, fl - 40, 100, 40), Color("3a2a22"))
		_person(p + Vector2(0, -40), 1.25, false)
		var lamp := p + Vector2(46, -150 + sin(t * 1.6) * 4.0)
		draw_line(p + Vector2(14, -110), lamp + Vector2(0, -12), INK, 4.0, true)
		soft_glow(lamp, 90.0, Color(col, 0.7))
		draw_rect(Rect2(lamp - Vector2(10, 14), Vector2(20, 26)), col.lightened(0.3))
		draw_rect(Rect2(lamp - Vector2(10, 14), Vector2(20, 26)), INK, false, 3.0)
		for k in 8:  # chispas de luz de gema
			var ph := fposmod(t * 0.35 + k * 0.13, 1.0)
			var q := lamp + Vector2(sin(k * 2.3 + t) * 30.0, -ph * 160.0)
			draw_circle(q, 3.0 * (1.0 - ph), Color(col, 1.0 - ph), true, -1, true)
		# marcas del capítulo: cinco piedras, las contadas encendidas
		for k in Workshop.CUT_MAX:
			var s := Vector2(w * 0.5 - 80 + k * 40, fl + 40)
			draw_circle(s, 10.0, col if k <= chapter_n else Color("3a2a22"), true, -1, true)

	## La superficie al anochecer: una hoguera y los liberados alrededor (más cuantos más son).
	func _crowd(w: float, h: float) -> void:
		_sky(Color("3a1a20"), Color("8a3a24"), Color("d8743a"), 0.4)
		_sun(Vector2(w * 0.8, h * 0.12), 40.0, 0.35)
		var fl := floor_y()
		draw_rect(Rect2(0, fl, w, h - fl), INK)
		var fire := Vector2(w * 0.5, fl)
		soft_glow(fire + Vector2(0, -20), 170.0, Color(1.0, 0.55, 0.2, 0.55 + 0.1 * sin(t * 6.0)))
		for k in 5:  # llamas
			var fx := fire + Vector2((k - 2) * 9.0, 0)
			var fh := 40.0 + 18.0 * sin(t * 7.0 + k * 1.7)
			draw_colored_polygon(PackedVector2Array([fx + Vector2(-8, 0), fx + Vector2(0, -fh), fx + Vector2(8, 0)]), Color("ffb040"))
		var n := 6 + which / 5  # 25 → 11, 50 → 16, 75 → 21
		for k in n:
			var side := -1.0 if k % 2 == 0 else 1.0
			var d := 70.0 + (k / 2) * 34.0
			var appear := smoothstep(0.2 + k * 0.08, 0.8 + k * 0.08, t)
			var foot := Vector2(fire.x + side * d, fl - (k % 3) * 6.0)
			if appear > 0.0 and foot.x > 10.0 and foot.x < w - 10.0:
				_person(foot + Vector2(0, (1.0 - appear) * 30.0), 0.9 + 0.1 * hash01(k, 3), k % 4 == 0)

	## El plano de la Brida sobre la mesa (las marcas de los minerales que tienes se encienden) o,
	## forjado, el bocado al rojo sobre el yunque.
	func _brida(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("4a2c1a"), Color("1e120a"))
		var c := Vector2(w * 0.5, h * 0.25)
		if which == 0:
			var paper := Rect2(c - Vector2(250, 170), Vector2(500, 340))
			draw_rect(paper.grow(6), Color("5a3018"))
			draw_rect(paper, Color("e8dcc0"))
			var ink := Color("5a3a24")
			var draw_t := smoothstep(0.2, 2.2, t)
			# el bocado (un aro con su barra) y las riendas que salen de él
			draw_arc(c + Vector2(-90, -10), 46, 0, TAU * draw_t, 32, ink, 4.0, true)
			draw_arc(c + Vector2(90, -10), 46, 0, TAU * draw_t, 32, ink, 4.0, true)
			draw_line(c + Vector2(-44, -10), c + Vector2(-44 + 88 * draw_t, -10), ink, 5.0, true)
			for s in [-1.0, 1.0]:
				var a := c + Vector2(90 * s, 36)
				draw_polyline(PackedVector2Array([a, a + Vector2(30 * s, 50) * draw_t, a + Vector2(10 * s, 110) * draw_t]), ink, 3.0, true)
			var ids := Workshop.MINERALS.keys()
			for k in ids.size():  # las ocho marcas del margen
				var p := Vector2(paper.position.x + 40 + k * 60, paper.end.y - 36)
				var have: bool = Workshop.minerals.has(ids[k])
				var col := Color(Workshop.MINERALS[ids[k]].color) if have else Color("b8a888")
				if have:
					soft_glow(p, 30.0, Color(col, 0.6 * smoothstep(1.0, 2.5, t)))
				draw_circle(p, 12.0, col, true, -1, true)
				draw_arc(p, 12.0, 0, TAU, 16, ink, 2.0, true)
		else:
			var fl := floor_y()
			draw_rect(Rect2(0, fl, w, h - fl), Color("1f120a"))
			var anvil := Vector2(w * 0.5, fl)
			draw_colored_polygon(PackedVector2Array([anvil + Vector2(-120, -90), anvil + Vector2(120, -90), anvil + Vector2(80, -60),
				anvil + Vector2(40, -60), anvil + Vector2(50, 0), anvil + Vector2(-50, 0), anvil + Vector2(-40, -60), anvil + Vector2(-110, -60)]), INK)
			var heat := 0.6 + 0.4 * sin(t * 2.4)
			var bit := anvil + Vector2(0, -120)
			soft_glow(bit, 150.0, Color(1.0, 0.55, 0.2, 0.55 * heat))
			draw_arc(bit + Vector2(-50, 0), 26, 0, TAU, 28, Color("ff9a40").lerp(Color("ffe0a0"), heat), 7.0, true)
			draw_arc(bit + Vector2(50, 0), 26, 0, TAU, 28, Color("ff9a40").lerp(Color("ffe0a0"), heat), 7.0, true)
			draw_line(bit + Vector2(-24, 0), bit + Vector2(24, 0), Color("ffd080"), 8.0, true)
			var ids := Workshop.MINERALS.keys()
			for k in ids.size():  # los ocho minerales, en corro, prestan su luz
				var a := TAU * k / ids.size() + t * 0.3
				var p := bit + Vector2(cos(a) * 190, sin(a) * 70 - 40)
				draw_circle(p, 9.0, Color(Workshop.MINERALS[ids[k]].color), true, -1, true)
			_person(Vector2(w * 0.18, fl), 1.4, false)  # Ferra
			_person(Vector2(w * 0.84, fl), 1.3, false)  # Ada

	## Un sobre con el lacre rojo de la Junta que se abre.
	func _letter(w: float, h: float) -> void:
		vgrad(Rect2(0, 0, w, h), Color("5a3420"), Color("2a160c"))
		var c := Vector2(w * 0.5, h * 0.27)
		var e := Rect2(c - Vector2(200, 120), Vector2(400, 240))
		var open := smoothstep(0.8, 2.2, t)
		var paper := Rect2(e.position + Vector2(30, 20 - 140 * open), Vector2(340, 200))
		draw_rect(paper, Color("e8dcc0"))
		for r in 4:
			draw_line(paper.position + Vector2(30, 40 + r * 30), paper.position + Vector2(300, 40 + r * 30), Color("8a7a60"), 3.0, true)
		draw_rect(e, Color("c8b48a"))
		draw_colored_polygon(PackedVector2Array([e.position, e.position + Vector2(e.size.x, 0), c + Vector2(0, 20)]), Color("b8a47a"))
		var flap := c.y - 120 + (140.0 - 280.0 * open)
		draw_colored_polygon(PackedVector2Array([e.position, e.position + Vector2(e.size.x, 0), Vector2(c.x, flap)]), Color("d8c49a"))
		if open < 0.5:
			draw_circle(c + Vector2(0, 20), 26.0, Color("a02818"), true, -1, true)  # el lacre
			draw_circle(c + Vector2(0, 20), 16.0, Color("c03a28"), false, 3.0, true)
