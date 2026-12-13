extends Control
## Maqueta de los 5 niveles de combate de la Tierra (720x1280).
## Escenario y enemigos -> SubViewport con el filtro del planeta; cuadrilla, avisos de peligro e
## interfaz -> encima, sin filtro. Solo es una muestra para validar el diseño; no se usa en el juego.

const LEVELS := [
	{"n": 1, "name": "Descenso", "kind": "Arcade"},
	{"n": 2, "name": "Cavernas de raíces", "kind": "Combate RPG"},
	{"n": 3, "name": "Asedio a la mina", "kind": "Defensa"},
	{"n": 4, "name": "Ruinas enterradas", "kind": "Salas"},
	{"n": 5, "name": "La cámara de Gea", "kind": "Jefe"},
]

var level := 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var planet := Planets.by_id("tierra")
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1280)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var world := World.new()
	world.p = planet
	world.level = level
	sv.add_child(world)
	var tr := TextureRect.new()
	tr.texture = sv.get_texture()
	tr.material = PlanetShaders.make(planet.style, sv.get_texture())
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tr)
	var ov := Overlay.new()
	ov.p = planet
	ov.level = level
	ov.t = 0.42
	ov.set_process(false)
	add_child(ov)


# =============================================================================
# Escenario y enemigos (con filtro)

class World extends MinePainter:
	var level := 1

	func _draw() -> void:
		call("level_%d" % level)

	func _strata_bg(y0: float) -> void:
		var hs := (1280.0 - y0) / 4.0
		for i in 4:
			vgrad(Rect2(0, y0 + i * hs, 720, hs + 1), Color(p.layers[i][0]), Color(p.layers[i][1]))
			for k in 40:
				blob(Vector2(hash01(k, i, 1) * 720, y0 + i * hs + hash01(k, i, 2) * hs), 4 + hash01(k, i, 3) * 10,
					Color(Color(p.layers[i][2]), 0.45), 6, k + i * 50)

	func _hundido(q: Vector2, s := 1.0, flip := false) -> void:
		# Los Hundidos: excavadores de una expedición anterior que no volvió
		var d := -1.0 if flip else 1.0
		draw_set_transform(q, 0, Vector2(s * d, s))
		draw_circle(Vector2(0, -36), 24, Color("2a1a14"), true, -1, true)
		draw_rect(Rect2(-18, -36, 36, 36), Color("2a1a14"))
		draw_circle(Vector2(10, -66), 13, Color("2a1a14"), true, -1, true)
		draw_arc(Vector2(10, -70), 15, PI, TAU, 16, Color("4a3020"), 7, true)
		draw_line(Vector2(-14, -40), Vector2(-30, -6), Color("2a1a14"), 7, true)
		draw_line(Vector2(24, -42), Vector2(40, -16), Color("2a1a14"), 7, true)
		draw_circle(Vector2(42, -12), 7, Color("ffe8b0"), true, -1, true)
		draw_circle(Vector2(6, -66), 3, Color("fff0d0"), true, -1, true)
		draw_circle(Vector2(16, -66), 3, Color("fff0d0"), true, -1, true)
		for r in 4:
			draw_line(Vector2(-16 + r * 10, -2), Vector2(-20 + r * 12, 8), Color("2a1a14"), 4, true)
		draw_set_transform(Vector2.ZERO)

	func _root_worm(q: Vector2, len := 120.0, ph := 0.0) -> void:
		var pts := PackedVector2Array()
		for s in 9:
			pts.append(q + Vector2(-s * len / 8.0, sin(s * 0.9 + ph) * 12))
		draw_polyline(pts, Color("2a1a10"), 14, true)
		for s in range(1, 8, 2):
			draw_line(pts[s], pts[s] + Vector2(-6, -16), Color("2a1a10"), 4, true)
		draw_circle(q, 16, Color("2a1a10"), true, -1, true)
		draw_circle(q + Vector2(5, -4), 5, Color("fff0d0"), true, -1, true)

	func _golem(q: Vector2, s := 1.0) -> void:
		draw_set_transform(q, 0, Vector2(s, s))
		for b in [[Vector2(0, -60), 46], [Vector2(-30, -20), 30], [Vector2(30, -22), 32], [Vector2(0, -110), 30]]:
			draw_circle(b[0], b[1], Color("3a2418"), true, -1, true)
		for side in [-1, 1]:
			var pts := PackedVector2Array([Vector2(side * 40, -80), Vector2(side * 80, -60), Vector2(side * 96, -20), Vector2(side * 90, 10)])
			draw_polyline(pts, Color("2a1a10"), 14, true)
			for f in 3:
				draw_line(pts[3], pts[3] + Vector2(side * (f * 8 - 4), 18), Color("2a1a10"), 5, true)
		draw_circle(Vector2(-10, -114), 6, Color("fff0d0"), true, -1, true)
		draw_circle(Vector2(12, -114), 6, Color("fff0d0"), true, -1, true)
		draw_set_transform(Vector2.ZERO)

	func _column(x: float, y: float, h: float, broken := false) -> void:
		draw_rect(Rect2(x - 22, y - h, 44, h), Color("f0d8b0"))
		for f in 3:
			draw_line(Vector2(x - 11 + f * 11, y - h + 6), Vector2(x - 11 + f * 11, y - 6), Color("c8a070"), 3)
		if not broken:
			draw_rect(Rect2(x - 32, y - h - 16, 64, 16), Color("e8c8a0"))
		draw_rect(Rect2(x - 30, y - 12, 60, 12), Color("e8c8a0"))

	# --- 1. Descenso arcade --------------------------------------------------
	func level_1() -> void:
		_strata_bg(150)
		var cell := 60.0
		for row in 19:
			for col in 12:
				var c := Vector2(col * cell, 150 + row * cell)
				var path_x := 360.0 + sin(row * 0.45) * 130.0
				var carved := row <= 8 and absf(c.x + 30 - path_x) < 70
				var h := hash01(col, row, 3)
				if carved or h < 0.08:
					draw_rect(Rect2(c, Vector2(cell, cell)), Color("1a100c"))
					continue
				var li := clampi(row / 5, 0, 3)
				var base := Color(p.layers[li][0])
				if h > 0.86:
					base = Color("8a7060")
				draw_rect(Rect2(c + Vector2(1, 1), Vector2(cell - 2, cell - 2)), base)
				draw_line(c + Vector2(3, 3), c + Vector2(cell - 3, 3), base.lightened(0.25), 3)
				draw_line(c + Vector2(3, cell - 3), c + Vector2(cell - 3, cell - 3), base.darkened(0.3), 3)
				if h > 0.86:
					draw_polyline(PackedVector2Array([c + Vector2(14, 10), c + Vector2(28, 28), c + Vector2(22, 40), c + Vector2(40, 52)]), Color("3a2418"), 3, true)
				elif h > 0.78:
					blob(c + Vector2(30, 30), 13, GOLD_D, 6, col + row)
					blob(c + Vector2(28, 28), 9, GOLD, 6, col * row)
				elif h > 0.74 and row > 9:
					poly([Vector2(0, -16), Vector2(10, 0), Vector2(0, 16), Vector2(-10, 0)], Color("f8e0c0"), c + Vector2(30, 30))
		# derrumbe que cae
		draw_circle(Vector2(570, 330), 50, Color("3a2a22"), true, -1, true)
		draw_polyline(PackedVector2Array([Vector2(540, 300), Vector2(566, 330), Vector2(556, 360)]), Color("1a100c"), 4, true)
		for k in 6:
			draw_circle(Vector2(540 + k * 12, 250 - k * 14), 6 - k * 0.7, Color("3a2a22"), true, -1, true)
		_root_worm(Vector2(170, 900), 130)
		draw_rect(Rect2(420, 1020, 180, 120), Color("1a100c"))
		_hundido(Vector2(510, 1130), 1.0, true)

	# --- 2. Combate RPG -----------------------------------------------------
	func level_2() -> void:
		vgrad(Rect2(0, 0, 720, 1280), Color("4a2c1c"), Color("2a180e"))
		for k in 14:  # raíces del techo
			var x := hash01(k, 1) * 720
			var pts := PackedVector2Array()
			for s in 7:
				pts.append(Vector2(x + sin(s + k) * 18, 150 + s * (40 + hash01(k, 2) * 30)))
			draw_polyline(pts, Color("1e120a"), 10 - (k % 4) * 2, true)
		for k in 9:  # estalactitas
			var x := 30 + k * 80 + hash01(k, 3) * 30
			poly([Vector2(-18, 0), Vector2(18, 0), Vector2(0, 60 + hash01(k, 4) * 70)], Color("6a4a32"), Vector2(x, 150))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 790), Vector2(720, 770), Vector2(720, 1280), Vector2(0, 1280)]), Color("8a5a3a"))
		draw_polyline(PackedVector2Array([Vector2(0, 790), Vector2(720, 770)]), Color("c89a6a"), 5, true)
		for k in 30:
			blob(Vector2(hash01(k, 5) * 720, 800 + hash01(k, 6) * 120), 6 + hash01(k, 7) * 12, Color("6a4028", 0.6), 6, k)
		_golem(Vector2(560, 780), 1.25)
		_hundido(Vector2(430, 786), 1.2, true)
		_hundido(Vector2(650, 778), 0.95, true)

	# --- 3. Defensa de la mina ----------------------------------------------
	func level_3() -> void:
		_strata_bg(150)
		draw_rect(Rect2(330, 150, 60, 760), Color("140e10"))
		for i in 3:
			var y := 260.0 + i * 220.0
			box(Rect2(40, y, 640, 70), Color("140e10"), 26)
		# la grieta del fondo, de donde salen
		var crack := PackedVector2Array()
		for x in range(0, 721, 30):
			crack.append(Vector2(x, 990 + (hash01(x, 9) - 0.5) * 40))
		draw_polyline(crack, Color("fff0d0", 0.3), 40, true)
		draw_polyline(crack, Color("fff0d0"), 8, true)
		_root_worm(Vector2(130, 945), 100, 1.0)
		_root_worm(Vector2(560, 1050), 120, 2.0)
		_hundido(Vector2(150, 768), 0.8)
		_hundido(Vector2(560, 768), 0.8, true)
		_hundido(Vector2(620, 548), 0.8, true)
		_hundido(Vector2(250, 990), 0.9)

	# --- 4. Roguelite por salas (vista cenital) ----------------------------------
	func level_4() -> void:
		draw_rect(Rect2(0, 150, 720, 1130), Color("2a1a10"))
		var floor_r := Rect2(60, 300, 600, 760)
		draw_rect(floor_r, Color("d8b080"))
		for gx in range(int(floor_r.position.x), int(floor_r.end.x), 60):
			for gy in range(int(floor_r.position.y), int(floor_r.end.y), 60):
				if (gx / 60 + gy / 60) % 2 == 0:
					draw_rect(Rect2(gx, gy, 60, 60), Color("c8a070"))
		# cenefa griega alrededor
		var y := 270.0
		var line := PackedVector2Array()
		var x := 60.0
		while x < 660:
			for v in [Vector2(0, 24), Vector2(0, 4), Vector2(20, 4), Vector2(20, 18), Vector2(7, 18), Vector2(7, 11), Vector2(13, 11), Vector2(13, 24), Vector2(28, 24)]:
				line.append(Vector2(x, y) + v)
			x += 28.0
		draw_rect(Rect2(60, 270, 600, 30), Color("f0d0a0"))
		draw_polyline(line, Color("1a0e08"), 4, true)
		for dx in [150, 360, 570]:  # tres puertas
			draw_rect(Rect2(dx - 50, 190, 100, 110), Color("0e0806"))
			draw_arc(Vector2(dx, 196), 50, PI, TAU, 20, Color("e8c8a0"), 10, true)
		for c in [Vector2(140, 420), Vector2(580, 420), Vector2(140, 920), Vector2(580, 920)]:
			draw_circle(c, 34, Color("f0d8b0"), true, -1, true)
			draw_circle(c, 34, Color("a07850"), false, 5, true)
		# estatua rota y cofre
		draw_circle(Vector2(360, 1000), 40, Color("e8d0a8"), true, -1, true)
		poly([Vector2(-30, -10), Vector2(10, -40), Vector2(40, 0), Vector2(0, 30)], Color("c8a880"), Vector2(250, 1010))
		box(Rect2(520, 1000, 70, 46), Color("6a4020"), 6, Color("e0b040"), 4)
		_root_worm(Vector2(200, 700), 90, 0.5)

	# --- 5. Jefe: Gea ---------------------------------------------------------------
	func level_5() -> void:
		vgrad(Rect2(0, 0, 720, 1280), Color("e0a070"), Color("b87a4a"))
		var face := Vector2(360, 470)
		for k in 18:  # cabellera de raíces
			var a := PI + k * PI / 17.0
			var pts := PackedVector2Array()
			for s in 7:
				pts.append(face + Vector2(cos(a), sin(a)) * (150 + s * 60) + Vector2(sin(s + k) * 16, 0))
			draw_polyline(pts, Color("1e120a"), 16 - (k % 4) * 3, true)
		ellipse(face, 190, 240, Color("3a2418"))
		ellipse(face + Vector2(0, -20), 150, 190, Color("4a3020"))
		for ex in [-62, 62]:  # ojos abiertos
			poly([Vector2(-40, 0), Vector2(0, -22), Vector2(40, 0), Vector2(0, 22)], Color("fff0d0"), face + Vector2(ex, -40))
			draw_circle(face + Vector2(ex, -40), 12, Color("1a0e08"), true, -1, true)
		draw_line(face + Vector2(0, -10), face + Vector2(-10, 50), Color("1a0e08"), 6, true)
		ellipse(face + Vector2(0, 120), 60, 30, Color("140a06"))
		# manos de roca
		for h in [[Vector2(120, 760), -0.4], [Vector2(600, 900), 0.2]]:
			var c: Vector2 = h[0]
			blob(c, 80, Color("3a2418"), 9, 3)
			for f in 4:
				var a: float = -PI * 0.8 + f * 0.35 + h[1]
				draw_line(c, c + Vector2(cos(a), sin(a)) * 120, Color("3a2418"), 30, true)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 1040), Vector2(720, 1020), Vector2(720, 1280), Vector2(0, 1280)]), Color("8a5a3a"))
		for k in 7:
			_root_worm(Vector2(100 + k * 90, 1060 + (k % 2) * 30), 50, k)


# =============================================================================
# Cuadrilla, avisos e interfaz (sin filtro)

class Overlay extends MineActors:
	var level := 1
	var font := SystemFont.new()

	func _init() -> void:
		font.font_names = PackedStringArray(["Segoe UI", "Arial"])
		font.font_weight = 800

	func txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
		if outline > 0:
			draw_string_outline(font, pos, s, align, width, size, outline, Color(0.06, 0.03, 0.03, 0.9))
		draw_string(font, pos, s, align, width, size, col)

	func heart(c: Vector2, r: float, full: bool) -> void:
		var col := Color("e8403a") if full else Color(1, 1, 1, 0.18)
		draw_circle(c + Vector2(-r * 0.48, -r * 0.2), r * 0.55, col, true, -1, true)
		draw_circle(c + Vector2(r * 0.48, -r * 0.2), r * 0.55, col, true, -1, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.02, -r * 0.05), c + Vector2(r * 1.02, -r * 0.05), c + Vector2(0, r * 1.0)]), col)
		if full:
			draw_circle(c + Vector2(-r * 0.55, -r * 0.35), r * 0.16, Color(1, 1, 1, 0.6), true, -1, true)

	func warn_zone(r: Rect2) -> void:
		box(r, Color(1, 0.15, 0.1, 0.22), 16, Color(1, 0.25, 0.2, 0.9), 4)
		txt(r.get_center() + Vector2(-20, 22), "!", 64, Color("ff3a2a"), HORIZONTAL_ALIGNMENT_CENTER, 40, 8)

	func hp_bar(pos: Vector2, w: float, frac: float, col: Color) -> void:
		box(Rect2(pos, Vector2(w, 12)), Color(0, 0, 0, 0.6), 6)
		box(Rect2(pos + Vector2(2, 2), Vector2((w - 4) * frac, 8)), col, 4)

	func chip(pos: Vector2, icon: String, label: String, col: Color) -> float:
		var w := 26.0 + label.length() * 12.0 + 20.0
		box(Rect2(pos, Vector2(w, 34)), Color(1, 1, 1, 0.08), 17)
		var c := pos + Vector2(20, 17)
		match icon:
			"pick":
				draw_line(c + Vector2(-6, 8), c + Vector2(4, -6), Color("c89a6a"), 3, true)
				draw_arc(c + Vector2(4, -6), 9, PI * 0.9, PI * 1.9, 8, Color("d8dce4"), 3, true)
			"shield":
				poly([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 1), Vector2(0, 10), Vector2(-8, 1)], Color("7ab0e8"), c)
			"gem":
				poly([Vector2(0, -9), Vector2(8, -2), Vector2(0, 9), Vector2(-8, -2)], Color("7fe0ff"), c)
		txt(pos + Vector2(36, 25), label, 20, col)
		return w

	func _draw() -> void:
		var lv: Dictionary = LEVELS[level - 1]
		call("level_%d" % level)
		# marcador común: corazones, intentos y estadísticas que vienen de la mina
		box(Rect2(0, -24, 720, 174), Color("1a1420", 0.94), 28)
		txt(Vector2(24, 34), "TIERRA  ·  NIVEL %d  ·  %s" % [lv.n, lv.kind.to_upper()], 18, Color("b9ab98"))
		txt(Vector2(24, 76), lv.name, 36, Color("fbf1dc"))
		for i in 5:
			heart(Vector2(470 + i * 46, 46), 17, i < 3)
		txt(Vector2(452, 92), "Intentos 4/5  ·  +1 en 12:30", 18, Color("b9ab98"))
		var x := 24.0
		x += chip(Vector2(x, 104), "pick", "Potencia 340", Color("fbf1dc")) + 10
		x += chip(Vector2(x, 104), "shield", "Armadura 120", Color("fbf1dc")) + 10
		chip(Vector2(x, 104), "gem", "Botín 46", Color("8fe6ff"))

	func _button(r: Rect2, title: String, sub: String, col: Color, selected := false) -> void:
		box(r, Color("33262a"), 20, Color("ffd23f") if selected else Color("4a3630"), 4 if selected else 2)
		box(Rect2(r.position + Vector2(10, 10), Vector2(r.size.y - 20, r.size.y - 20)), col, 14)
		txt(r.position + Vector2(r.size.y + 4, r.size.y * 0.45), title, 24, Color("fbf1dc"))
		txt(r.position + Vector2(r.size.y + 4, r.size.y * 0.78), sub, 18, Color("b9ab98"))

	# --- 1 ------------------------------------------------------------------
	func level_1() -> void:
		warn_zone(Rect2(520, 150, 100, 420))
		var q := Vector2(380, 640)
		glow(q + Vector2(0, 90), 120, Color(1, 0.9, 0.5, 0.6), 5)
		box(Rect2(q.x - 34, q.y - 58, 68, 70), Color("f0b030"), 14)
		box(Rect2(q.x - 22, q.y - 48, 44, 26), Color("bfe6ff"), 8)
		draw_circle(q + Vector2(0, -36), 8, Color("e8b090"), true, -1, true)
		draw_circle(q + Vector2(0, -40), 9, Color("f0b030"), true, -1, true)
		for s in [-1, 1]:
			box(Rect2(q.x + s * 40 - 9, q.y - 60, 18, 74), Color("2a2026"), 8)
		draw_colored_polygon(PackedVector2Array([q + Vector2(-30, 12), q + Vector2(30, 12), q + Vector2(0, 70)]), Color("9aa0aa"))
		for s in 3:
			var y := 22.0 + s * 14.0
			var hw := 30.0 * (1.0 - (y - 12.0) / 58.0)
			draw_line(q + Vector2(-hw, y), q + Vector2(hw, y + 6), Color("6c7080"), 4, true)
		for s in 8:
			var a := PI * 0.5 + (s - 3.5) * 0.25
			draw_line(q + Vector2(0, 72), q + Vector2(0, 72) + Vector2(cos(a), sin(a)) * (18 + (s % 3) * 8), Color("ffd060"), 3, true)
		txt(Vector2(440, 560), "+50", 40, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		txt(Vector2(60, 470), "x3 COMBO", 34, Color("ffffff"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		box(Rect2(690, 190, 12, 1000), Color(0, 0, 0, 0.4), 6)
		box(Rect2(690, 190, 12, 380), GOLD_D, 6)
		txt(Vector2(560, 1236), "-240 m", 32, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 130, 8)
		for s in [-1, 1]:
			var c := Vector2(360 + s * 250, 1180)
			draw_circle(c, 52, Color(0, 0, 0, 0.35), true, -1, true)
			poly([Vector2(-s * 16, -24), Vector2(s * 20, 0), Vector2(-s * 16, 24)], Color(1, 1, 1, 0.8), c)
		txt(Vector2(160, 1192), "Desliza para girar", 26, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 400, 6)

	# --- 2 ------------------------------------------------------------------
	func level_2() -> void:
		var crew := [[Vector2(90, 790), null, "Minero"], [Vector2(190, 790), -0.6, "Dinamitero"], [Vector2(290, 790), null, "Ingeniero"]]
		for i in crew.size():
			var c: Vector2 = crew[i][0]
			draw_set_transform(c, 0, Vector2(1.6, 1.6))
			var pick = null
			if i == 0:
				pick = -1.2
			_miner(Vector2.ZERO, 1.0, pick)
			if i == 1:
				box(Rect2(10, -40, 10, 22), Color("b02a1a"), 3)
				draw_line(Vector2(15, -40), Vector2(20, -50), Color("ffd060"), 2, true)
			if i == 2:
				draw_line(Vector2(12, -24), Vector2(26, -40), Color("9aa0aa"), 5, true)
				draw_circle(Vector2(27, -42), 6, Color("9aa0aa"), false, 3, true)
			draw_set_transform(Vector2.ZERO)
			hp_bar(c + Vector2(-40, -120), 80, [0.9, 0.55, 0.75][i], Color("5ad06a"))
		poly([Vector2(-14, -16), Vector2(14, -16), Vector2(0, 0)], GOLD, Vector2(90, 646))
		txt(Vector2(30, 620), "Tu turno", 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		for e in [[Vector2(430, 640), 0.6], [Vector2(560, 560), 0.85], [Vector2(650, 660), 0.3]]:
			hp_bar(e[0] + Vector2(-45, 0), 90, e[1], Color("e8403a"))
		txt(Vector2(500, 500), "-48", 46, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		box(Rect2(0, 960, 720, 330), Color("231a1e"), 32)
		for i in 4:
			var col := i % 2
			var row := i / 2
			var names := [["Golpe de pico", "1 energía · 48 daño"], ["Dinamita", "3 energía · daño en área"], ["Reparar", "2 energía · +30 vida"], ["Taladro", "4 energía · ignora armadura"]]
			_button(Rect2(16 + col * 352, 990 + row * 112, 336, 96), names[i][0], names[i][1],
				[Color("c89a6a"), Color("b02a1a"), Color("5ad06a"), Color("f0b030")][i], i == 0)
		for e in 5:
			draw_circle(Vector2(560 + e * 30, 1240), 10, Color("ffd23f") if e < 3 else Color(1, 1, 1, 0.2), true, -1, true)
		txt(Vector2(380, 1248), "Energía", 22, Color("b9ab98"))

	# --- 3 ------------------------------------------------------------------
	func level_3() -> void:
		# torretas y barricadas de tu cuadrilla
		for tp in [Vector2(250, 330), Vector2(470, 550), Vector2(250, 770)]:
			box(Rect2(tp.x - 22, tp.y - 30, 44, 30), Color("6c6c7c"), 6)
			draw_circle(tp + Vector2(0, -34), 14, Color("8a8a9a"), true, -1, true)
			draw_line(tp + Vector2(0, -34), tp + Vector2(34, -40), Color("4a4a58"), 8, true)
			glow(tp + Vector2(40, -40), 20, Color(1, 0.9, 0.5), 4)
		for bp in [Vector2(430, 770), Vector2(260, 550)]:
			for s in 3:
				draw_line(bp + Vector2(-20 + s * 14, 0), bp + Vector2(-10 + s * 14, -56), Color("8c6440"), 9, true)
			draw_line(bp + Vector2(-26, -20), bp + Vector2(26, -36), Color("7a5434"), 8, true)
		for pr in [[Vector2(284, 296), Vector2(420, 290)], [Vector2(504, 516), Vector2(600, 520)], [Vector2(284, 736), Vector2(380, 738)]]:
			draw_line(pr[0], pr[1], Color(1, 0.9, 0.5, 0.8), 4, true)
		# ascensor: lo que hay que defender
		box(Rect2(334, 180, 52, 64), Color("8a6a4a"), 6, Color("c09060"), 3)
		hp_bar(Vector2(300, 254), 120, 0.8, Color("5ad06a"))
		box(Rect2(470, 170, 230, 44), Color(0, 0, 0, 0.55), 22)
		txt(Vector2(470, 202), "Oleada 3 / 10", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 230)
		for slot in [Vector2(560, 300), Vector2(150, 520), Vector2(560, 740)]:
			box(Rect2(slot.x - 30, slot.y - 30, 60, 56), Color(1, 1, 1, 0.08), 10, Color(1, 1, 1, 0.5), 2)
			txt(slot + Vector2(-30, 10), "+", 34, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, 60)
		box(Rect2(0, 1080, 720, 220), Color("231a1e"), 32)
		var cards := [["Torreta", "150", Color("8a8a9a")], ["Barricada", "60", Color("8c6440")], ["Lámpara", "220", Color("ffe08a")]]
		for i in 3:
			var r := Rect2(16 + i * 234, 1104, 222, 150)
			box(r, Color("33262a"), 20, Color("ffd23f") if i == 0 else Color("4a3630"), 4 if i == 0 else 2)
			box(Rect2(r.position + Vector2(76, 14), Vector2(70, 60)), cards[i][2], 12)
			txt(r.position + Vector2(0, 104), cards[i][0], 24, Color("fbf1dc"), HORIZONTAL_ALIGNMENT_CENTER, 222)
			draw_circle(r.position + Vector2(86, 130), 10, GOLD, true, -1, true)
			txt(r.position + Vector2(102, 139), cards[i][1], 22, GOLD)

	# --- 4 ------------------------------------------------------------------
	func level_4() -> void:
		var q := Vector2(360, 680)
		draw_polygon(PackedVector2Array([q, q + Vector2(-90, -230), q + Vector2(90, -230)]),
			PackedColorArray([Color(1, 0.9, 0.5, 0.45), Color(1, 0.9, 0.5, 0), Color(1, 0.9, 0.5, 0)]))
		draw_circle(q, 30, Color("3a6ab8"), true, -1, true)
		draw_circle(q, 22, Color("f0b030"), true, -1, true)
		draw_circle(q + Vector2(0, -16), 6, Color("fff6c0"), true, -1, true)
		draw_line(q + Vector2(24, 4), q + Vector2(50, -24), Color("7a5434"), 5, true)
		var icons := [["Combate", Color("e8403a")], ["Tesoro", GOLD], ["Evento", Color("8fe6ff")]]
		for i in 3:
			var c := Vector2([150, 360, 570][i], 320)
			draw_circle(c, 34, Color(0, 0, 0, 0.7), true, -1, true)
			draw_circle(c, 34, icons[i][1], false, 4, true)
			match i:
				0:
					draw_circle(c + Vector2(0, -4), 14, Color.WHITE, true, -1, true)
					draw_rect(Rect2(c.x - 8, c.y + 6, 16, 10), Color.WHITE)
					draw_circle(c + Vector2(-5, -4), 4, Color.BLACK, true, -1, true)
					draw_circle(c + Vector2(5, -4), 4, Color.BLACK, true, -1, true)
				1:
					box(Rect2(c.x - 16, c.y - 10, 32, 22), GOLD, 4)
					draw_line(c + Vector2(-16, -2), c + Vector2(16, -2), Color("8a5a10"), 3)
				2:
					txt(c + Vector2(-20, 16), "?", 40, Color("8fe6ff"), HORIZONTAL_ALIGNMENT_CENTER, 40)
			txt(c + Vector2(-60, 62), icons[i][0], 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120, 6)
		txt(Vector2(0, 470), "Elige tu camino", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 720, 8)
		# minimapa
		box(Rect2(540, 164, 164, 110), Color(0, 0, 0, 0.6), 14)
		var rooms := [Vector2(0, 2), Vector2(1, 2), Vector2(1, 1), Vector2(2, 1), Vector2(3, 1), Vector2(3, 0), Vector2(4, 1)]
		for i in rooms.size():
			var rp: Vector2 = Vector2(556, 178) + rooms[i] * 28
			if i > 0:
				draw_line(Vector2(556, 178) + rooms[i - 1] * 28 + Vector2(9, 9), rp + Vector2(9, 9), Color(1, 1, 1, 0.4), 2)
			draw_rect(Rect2(rp, Vector2(18, 18)), GOLD if i == 3 else (Color(1, 1, 1, 0.7) if i < 3 else Color(1, 1, 1, 0.25)))
		txt(Vector2(540, 300), "Sala 4 / 8", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 164, 6)
		box(Rect2(0, 1100, 720, 200), Color("231a1e"), 32)
		txt(Vector2(24, 1140), "Mejoras de esta expedición", 22, Color("b9ab98"))
		var buffs := [["Pico afilado", "+20% daño"], ["Casco reforzado", "+1 corazón"], ["Botas ligeras", "+15% velocidad"]]
		for i in 3:
			var r := Rect2(16 + i * 234, 1156, 222, 96)
			box(r, Color("33262a"), 18, Color("4a3630"), 2)
			txt(r.position + Vector2(0, 42), buffs[i][0], 22, Color("fbf1dc"), HORIZONTAL_ALIGNMENT_CENTER, 222)
			txt(r.position + Vector2(0, 74), buffs[i][1], 20, Color("5ad06a"), HORIZONTAL_ALIGNMENT_CENTER, 222)

	# --- 5 ------------------------------------------------------------------
	func level_5() -> void:
		box(Rect2(16, 168, 688, 70), Color(0, 0, 0, 0.6), 18)
		txt(Vector2(16, 198), "GEA  ·  MADRE TITÁNICA", 24, Color("fff0d0"), HORIZONTAL_ALIGNMENT_CENTER, 688)
		box(Rect2(40, 210, 640, 18), Color(0.2, 0.05, 0.05, 0.9), 9)
		box(Rect2(42, 212, 636 * 0.62, 14), Color("e8403a"), 7)
		for f in [0.33, 0.66]:
			draw_line(Vector2(40 + 640 * f, 206), Vector2(40 + 640 * f, 232), Color.WHITE, 3)
		txt(Vector2(40, 262), "Fase 2: las raíces despiertan", 20, Color("b9ab98"))
		# avisos: dónde caerá la mano y la línea de raíces
		draw_circle(Vector2(470, 940), 110, Color(1, 0.15, 0.1, 0.22), true, -1, true)
		draw_circle(Vector2(470, 940), 110, Color(1, 0.25, 0.2, 0.9), false, 4, true)
		txt(Vector2(450, 962), "!", 64, Color("ff3a2a"), HORIZONTAL_ALIGNMENT_CENTER, 40, 8)
		warn_zone(Rect2(40, 990, 300, 60))
		var q := Vector2(220, 930)
		draw_set_transform(q, 0, Vector2(1.3, 1.3))
		_miner(Vector2.ZERO, 1.0, -0.6)
		draw_set_transform(Vector2.ZERO)
		txt(Vector2(300, 560), "-1.2K", 48, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		for b in [[Vector2(150, 1190), "Esquivar", Color("3a6ab8")], [Vector2(570, 1190), "Golpear", Color("e07030")]]:
			draw_circle(b[0], 70, Color(0, 0, 0, 0.45), true, -1, true)
			draw_circle(b[0], 62, b[2], true, -1, true)
			txt(b[0] + Vector2(-70, 10), b[1], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 140, 6)
		box(Rect2(280, 1150, 160, 80), Color(0, 0, 0, 0.45), 40)
		txt(Vector2(280, 1200), "Especial 80%", 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 160)
