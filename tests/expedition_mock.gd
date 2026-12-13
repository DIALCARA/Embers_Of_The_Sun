class_name ExpeditionMock
extends StoryArt
## MAQUETAS (no es código del juego): cómo se vería la entrada a las expediciones.
## La dibuja tests/screenshot.gd con las opciones maqueta1..maqueta4.
##   1. La Grieta en la mina (encima de la pantalla real)
##   2. El corte del planeta con los 5 lugares
##   3. La transición de entrada (3 viñetas)
##   4. El encargo de la cuadrilla al empezar un nivel (encima del nivel real)

var mode := 1
var main: Control
var font := ThemeDB.fallback_font


func _process(_delta: float) -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _draw() -> void:
	match mode:
		1: _grieta()
		2: _map()
		3: _transition()
		4: _briefing()


func _txt(pos: Vector2, s: String, sz: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string_outline(font, pos, s, align, width, sz, 6, Color(0.05, 0.03, 0.03, 0.9))
	draw_string(font, pos, s, align, width, sz, col)


# --- 1. La Grieta ------------------------------------------------------------------

func _grieta() -> void:
	var mine: MineView = main.mine
	var L := mine.layout
	var xf := mine.get_global_transform()
	var r: Rect2 = L.tunnels[L.depth - 1]
	var c := xf * Vector2(r.end.x - 30.0, r.get_center().y)
	soft_glow(c, 120.0, Color(1.0, 0.6, 0.2, 0.9))
	var pts := PackedVector2Array([c + Vector2(-6, -46), c + Vector2(8, -20), c + Vector2(-4, 0), c + Vector2(10, 22),
		c + Vector2(2, 44), c + Vector2(-10, 20), c + Vector2(-2, 0), c + Vector2(-14, -22)])
	draw_colored_polygon(pts, Color("120806"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("ffb040"), 3, true)
	for k in 5:
		draw_circle(c + Vector2((hash01(k, 1) - 0.5) * 14, -36 + k * 18), 2.5, Color("ffe080"), true, -1, true)
	# globo explicativo
	var box_pos := Vector2(30, c.y - 330)
	box(Rect2(box_pos, Vector2(size.x - 60, 130)), Color(0.08, 0.05, 0.05, 0.94), 18, Color("ffb040"), 3)
	draw_line(box_pos + Vector2(size.x * 0.6, 130), c + Vector2(0, -46), Color("ffb040"), 3, true)
	_txt(box_pos + Vector2(0, 42), "La Grieta", 30, Color("ffd060"), size.x - 60)
	draw_multiline_string(font, box_pos + Vector2(24, 80), "Aquí tu mina choca con los túneles de la primera expedición. Tócala para bajar.",
		HORIZONTAL_ALIGNMENT_CENTER, size.x - 108, 21, 2, Color("f5ead6"))
	_label_tag("MAQUETA 1 · LA GRIETA EN TU MINA")


# --- 2. El corte del planeta ----------------------------------------------------------

func _map() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.6))
	var panel := Rect2(40, 90, w - 80, h - 180)
	box(panel, Color("3a2819"), 28, Color("f2b134"), 4)
	_txt(Vector2(panel.position.x, panel.position.y + 56), "Expediciones · Tierra", 34, Color("f5ead6"), panel.size.x)
	_txt(Vector2(panel.position.x, panel.position.y + 90), "Intentos 4 / 5  ·  Geodas 12", 21, Color("f2b134"), panel.size.x)
	var top := panel.position.y + 130
	var bottom := panel.end.y - 40
	var area := Rect2(panel.position.x + 24, top, panel.size.x - 48, bottom - top)
	var layer_cols := ["8a5a3a", "6e4a36", "5a4a5a", "6a2c1c"]
	draw_rect(Rect2(area.position, Vector2(area.size.x, 40)), Color("e8c8a0"))  # superficie
	var lh := (area.size.y - 40 - 120) / 4.0
	for i in 4:
		var y := area.position.y + 40 + i * lh
		vgrad(Rect2(area.position.x, y, area.size.x, lh + 1), Color(layer_cols[i]), Color(layer_cols[i]).darkened(0.25))
	var core_y := area.position.y + 40 + 4 * lh
	vgrad(Rect2(area.position.x, core_y, area.size.x, 120), Color("8a2a10"), Color("3a0c04"))
	soft_glow(Vector2(area.get_center().x, area.end.y - 30), 160.0, Color(1.0, 0.5, 0.2, 0.8))
	# tu pozo, hasta la capa abierta (3 capas en la maqueta)
	var sx := area.position.x + 60
	_headframe(Vector2(sx, area.position.y + 40), 0.6)
	draw_rect(Rect2(sx - 10, area.position.y + 40, 20, lh * 3), Color("140e14"))
	_txt(Vector2(sx - 50, area.position.y + 30), "Tu mina", 17, Color("f5ead6"), 100)
	# los 5 lugares, unidos por el camino de la Grieta
	var sites := [
		[1, "Descenso", 0.55, 0.45, true, "Raíces y derrumbes"],
		[2, "Cavernas de los Hundidos", 1.45, 0.72, true, "Los Hundidos patrullan"],
		[3, "Vetas de cristal", 2.45, 0.40, true, "Muchas geodas"],
		[4, "Río de magma", 3.45, 0.70, false, "Abre la capa de magma"],
		[5, "La cámara de Gea", 4.55, 0.5, false, "Libera a 10 Hundidos"],
	]
	var prev := Vector2(sx + 10, area.position.y + 40 + lh * 0.55)
	for s in sites:
		var p := Vector2(area.position.x + area.size.x * s[3], area.position.y + 40 + lh * s[2])
		if s[0] == 5:
			p.y = core_y + 60
		for k in 10:  # camino punteado
			draw_circle(prev.lerp(p, (k + 0.5) / 10.0), 3, Color(1, 0.85, 0.5, 0.8 if s[4] else 0.3), true, -1, true)
		prev = p
	for s in sites:
		var p := Vector2(area.position.x + area.size.x * s[3], area.position.y + 40 + lh * s[2])
		if s[0] == 5:
			p.y = core_y + 60
		var open: bool = s[4]
		if open:
			soft_glow(p, 60, Color(1.0, 0.8, 0.4, 0.8))
		draw_circle(p, 30, Color("f2b134") if open else Color("2a2026"), true, -1, true)
		draw_circle(p, 30, Color("1a0f0c"), false, 3, true)
		_txt(p + Vector2(-30, 10), str(s[0]) if open else "×", 28, Color("22170f") if open else Color(1, 1, 1, 0.5), 60)
		var lx := p.x + 40 if p.x < area.get_center().x else p.x - 300
		var la := HORIZONTAL_ALIGNMENT_LEFT if p.x < area.get_center().x else HORIZONTAL_ALIGNMENT_RIGHT
		_txt(Vector2(lx, p.y - 4), s[1], 22, Color("f5ead6") if open else Color(1, 1, 1, 0.55), 260, la)
		_txt(Vector2(lx, p.y + 22), s[5], 17, Color("e8c890") if open else Color(1, 1, 1, 0.4), 260, la)
	_label_tag("MAQUETA 2 · EL CORTE DEL PLANETA")


# --- 3. La transición ----------------------------------------------------------------

func _transition() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color("140c0a"))
	var fw := w - 80
	var fh := (h - 260) / 3.0
	var titles := ["a) La cámara se acerca a la Grieta", "b) La perforadora entra y baja", "c) Empieza el nivel"]
	for i in 3:
		var f := Rect2(40, 120 + i * (fh + 20), fw, fh - 30)
		draw_set_transform(Vector2.ZERO)
		box(f.grow(4), Color("f2b134"), 14)
		match i:
			0: _frame_zoom(f)
			1: _frame_descent(f)
			2: _frame_level(f)
		draw_set_transform(Vector2.ZERO)
		_txt(Vector2(f.position.x, f.end.y + 26), titles[i], 21, Color("f5ead6"), f.size.x)
	_label_tag("MAQUETA 3 · LA TRANSICIÓN (2 s, sin texto)")


func _frame_zoom(f: Rect2) -> void:
	vgrad(f, Color("6e4a36"), Color("4a2e20"))
	var c := f.get_center()
	box(Rect2(f.position.x + 10, c.y - 40, f.size.x * 0.7, 80), Color("140e14"), 30)  # tu galería
	soft_glow(c + Vector2(f.size.x * 0.3, 0), 110, Color(1.0, 0.6, 0.2, 0.9))
	var g := c + Vector2(f.size.x * 0.3, 0)
	draw_colored_polygon(PackedVector2Array([g + Vector2(-10, -70), g + Vector2(14, -30), g + Vector2(-6, 0), g + Vector2(16, 34),
		g + Vector2(2, 70), g + Vector2(-16, 30), g + Vector2(-4, 0), g + Vector2(-22, -34)]), Color("120806"))
	for k in 4:  # marco de zoom que se cierra sobre la Grieta
		var s := 1.0 - k * 0.18
		draw_rect(Rect2(g - Vector2(150, 90) * s, Vector2(300, 180) * s), Color(1, 1, 1, 0.15 + k * 0.1), false, 2)


func _frame_descent(f: Rect2) -> void:
	vgrad(f, Color("5a4a5a"), Color("2a1a20"))
	var c := f.get_center()
	for k in 14:  # líneas de velocidad hacia arriba
		var x := f.position.x + hash01(k, 3) * f.size.x
		var y := f.position.y + hash01(k, 4) * f.size.y
		draw_line(Vector2(x, y), Vector2(x, y - 40 - hash01(k, 5) * 40), Color(1, 1, 1, 0.25), 3, true)
	draw_rect(Rect2(c.x - 50, f.position.y, 100, f.size.y), Color(0, 0, 0, 0.5))
	box(Rect2(c.x - 34, c.y - 50, 68, 68), Color("f0b030"), 12)
	box(Rect2(c.x - 21, c.y - 40, 42, 24), Color("bfe6ff"), 7)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-28, 18), c + Vector2(28, 18), c + Vector2(0, 50)]), Color("9aa0aa"))
	for k in 5:
		draw_circle(c + Vector2((hash01(k, 7) - 0.5) * 60, 60 + k * 6), 4, Color("ffd060"), true, -1, true)


func _frame_level(f: Rect2) -> void:
	draw_rect(f, Color("1a100c"))
	var cell := f.size.y / 4.0
	var cols := int(f.size.x / cell)
	for row in 4:
		for col in cols:
			if col == cols / 2 and row < 2:
				continue
			var r := Rect2(f.position.x + col * cell, f.position.y + row * cell, cell, cell).grow(-2)
			draw_rect(r, Color("c08050") if (col + row) % 3 else Color("8a7060"))
	var c := Vector2(f.position.x + (cols / 2 + 0.5) * cell, f.position.y + cell * 1.5)
	box(Rect2(c.x - 24, c.y - 30, 48, 48), Color("f0b030"), 10)
	_txt(Vector2(f.position.x, f.position.y + 40), "NIVEL 1 · DESCENSO", 22, Color("fbf1dc"), f.size.x)


# --- 4. El encargo -------------------------------------------------------------------

func _briefing() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.45))
	var card := Rect2(30, h - 420, w - 60, 330)
	box(card, Color("2a1c14"), 26, Color("f2b134"), 4)
	var face := card.position + Vector2(90, 100)
	draw_circle(face, 62, Color("3a2a30"), true, -1, true)
	draw_circle(face + Vector2(0, 8), 34, Color("e8b090"), true, -1, true)
	draw_circle(face + Vector2(0, -12), 38, Color("f0b030"), true, -1, true)
	draw_rect(Rect2(face.x - 40, face.y - 14, 80, 8), Color("d09020"))
	draw_circle(face + Vector2(-12, 10), 4, Color("2a2026"), true, -1, true)
	draw_circle(face + Vector2(12, 10), 4, Color("2a2026"), true, -1, true)
	draw_line(face + Vector2(-14, 28), face + Vector2(14, 28), Color("7a4a30"), 4, true)
	_txt(card.position + Vector2(180, 74), "Bram, el minero", 28, Color("ffd060"), 400, HORIZONTAL_ALIGNMENT_LEFT)
	draw_multiline_string(font, card.position + Vector2(180, 118), "«Bajo la roca hay un hueco que no hicimos nosotros. Vamos a ver quién cavó.»",
		HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 210, 24, 4, Color("f5ead6"))
	box(Rect2(card.position.x + 150, card.end.y - 96, card.size.x - 300, 70), Color("f2b134"), 18)
	_txt(Vector2(card.position.x + 150, card.end.y - 50), "¡Vamos!", 30, Color("22170f"), card.size.x - 300)
	_txt(Vector2(0, card.position.y - 24), "Solo la primera vez que entras a cada nivel", 20, Color(1, 1, 1, 0.8), w)
	_label_tag("MAQUETA 4 · EL ENCARGO DE LA CUADRILLA")


func _label_tag(s: String) -> void:
	box(Rect2(20, 20, size.x - 40, 48), Color(0.9, 0.15, 0.4, 0.9), 12)
	_txt(Vector2(20, 54), s, 22, Color.WHITE, size.x - 40)
