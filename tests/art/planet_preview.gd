extends Control
## Maqueta vectorial de la mina de un planeta, con el estilo de su guardián.
## El escenario se dibuja en un SubViewport y pasa por el filtro del planeta;
## la cuadrilla, la interfaz y los textos van encima, iguales en todos los planetas.
## Solo es una muestra de estilo; no se usa en el juego.


const PLANETS := Planets.ALL

var planet: Dictionary


static func by_id(id: String) -> Dictionary:
	for p in PLANETS:
		if p.id == id:
			return p
	return PLANETS[0]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if planet.is_empty():
		planet = PLANETS[0]
	var sv := SubViewport.new()
	sv.size = Vector2i(720, 1280)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var world := World.new()
	world.p = planet
	sv.add_child(world)
	var tr := TextureRect.new()
	tr.texture = sv.get_texture()
	tr.material = PlanetShaders.make(planet.style, sv.get_texture())
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tr)
	var ov := Overlay.new()
	ov.p = planet
	add_child(ov)

	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Segoe UI", "Arial"])
	_font.font_weight = 800
	_label("12.5K", Vector2(88, 10), 64, Painter.GOLD)
	_label("oro  ·  +340 /s", Vector2(92, 86), 24, Painter.DIM)
	_label("120", Vector2(612, 22), 32, Color("8fe6ff"))
	_label("1.240 m", Vector2(588, 76), 26, Painter.DIM)
	_label(planet.name.to_upper(), Vector2(34, 128), 30, Color.WHITE)
	_label("Guardián: %s  ·  %s" % [planet.boss, planet.style_name], Vector2(36, 166), 22, Color(1, 1, 1, 0.85))
	_label("+12", Vector2(560, 300), 44, Painter.GOLD, 8)
	for t in [["Generadores", 28, true], ["Mejoras", 268, false], ["Logros", 448, false]]:
		_label(t[0], Vector2(t[1], 1030), 28, Painter.TEXT if t[2] else Painter.DIM)
	for r in [[1092, "Pico", "x12", "+1,2 /s", "250"], [1192, "Taladro", "x3", "+24 /s", "4,1K"]]:
		var y: int = r[0]
		_label(r[1], Vector2(146, y + 6), 32, Painter.TEXT)
		_label(r[2], Vector2(146 + 18 * r[1].length() + 14, y + 10), 28, Painter.GOLD)
		_label(r[3], Vector2(146, y + 46), 24, Painter.DIM)
		_label(r[4], Vector2(600, y + 28), 30, Color.WHITE)


var _font: SystemFont


func _label(text: String, pos: Vector2, size: int, color: Color, outline := 0) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	var ls := LabelSettings.new()
	ls.font = _font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = Color(0.1, 0.05, 0.02, 0.9)
	ls.shadow_size = 4
	ls.shadow_color = Color(0, 0, 0, 0.35)
	ls.shadow_offset = Vector2(0, 3)
	l.label_settings = ls
	add_child(l)


# =============================================================================

class Painter extends Node2D:
	const GOLD := Color("ffd23f")
	const GOLD_D := Color("c88a1a")
	const DARK := Color("140e14")
	const TEXT := Color("fbf1dc")
	const DIM := Color("b9ab98")
	var p: Dictionary

	func c(key: String, i := -1) -> Color:
		return Color(p[key] if i < 0 else p[key][i])

	func _h(x: int, y: int, s: int = 0) -> float:
		var n: int = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
		n = (n ^ (n >> 13)) * 1274126177
		n = n ^ (n >> 16)
		return float(n & 0xFFFF) / 65535.0

	func vgrad(r: Rect2, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([top, top, bottom, bottom]))

	func glow(pos: Vector2, r: float, col: Color, steps := 8) -> void:
		for i in steps:
			var t := float(i + 1) / steps
			draw_circle(pos, r * (1.0 - t * 0.85), Color(col, col.a * 0.16), true, -1, true)

	func box(r: Rect2, fill: Color, radius := 16, border := Color.TRANSPARENT, bw := 0) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(radius)
		sb.corner_detail = 12
		sb.anti_aliasing = true
		if bw > 0:
			sb.border_color = border
			sb.set_border_width_all(bw)
		draw_style_box(sb, r)

	func blob(pos: Vector2, r: float, col: Color, n := 7, seed := 0) -> void:
		var pts := PackedVector2Array()
		for k in n:
			var a := k * TAU / n
			pts.append(pos + Vector2(cos(a), sin(a)) * r * (0.75 + 0.35 * _h(k, seed, 7)))
		draw_colored_polygon(pts, col)

	func sparkle(pos: Vector2, r: float) -> void:
		draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -r), pos + Vector2(r * 0.22, 0), pos + Vector2(0, r), pos + Vector2(-r * 0.22, 0)]), Color(1, 1, 0.9, 0.9))
		draw_colored_polygon(PackedVector2Array([pos + Vector2(-r, 0), pos + Vector2(0, r * 0.22), pos + Vector2(r, 0), pos + Vector2(0, -r * 0.22)]), Color(1, 1, 0.9, 0.9))

	func ellipse(center: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
		draw_set_transform(center, rot, Vector2(rx / ry, 1.0))
		draw_circle(Vector2.ZERO, ry, col, true, -1, true)
		draw_set_transform(Vector2.ZERO)

	func poly(pts: Array, col: Color, at := Vector2.ZERO, s := 1.0) -> void:
		var arr := PackedVector2Array()
		for q in pts:
			arr.append(at + q * s)
		draw_colored_polygon(arr, col)


# =============================================================================
# Escenario: lo que pasa por el filtro del planeta

class World extends Painter:
	const B := Vector2(568, 852)  # guarida del guardián

	func layer_top(i: int, x: float) -> float:
		return ([72, 112, 152, 192][i] + 2.5 * sin(x / 4.0 * 0.12 + i * 1.7)) * 4.0

	func _draw() -> void:
		vgrad(Rect2(0, 0, 720, 190), c("sky", 0), c("sky", 1))
		vgrad(Rect2(0, 190, 720, 110), c("sky", 1), c("sky", 2))
		call("sky_" + p.sky_fx)
		_strata()
		if p.decor != "":
			call("decor_" + p.decor)
		_core()
		_surface()
		_shaft_and_tunnels()
		draw_set_transform(B, 0, Vector2(1.7, 1.0))
		for i in 6:
			draw_circle(Vector2.ZERO, 46 - i * 5, Color(0.03, 0.01, 0.02, 0.3), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		call("boss_" + p.boss_fx)

	func _strata() -> void:
		for i in 4:
			var top := PackedVector2Array()
			for x in range(0, 721, 12):
				top.append(Vector2(x, layer_top(i, x)))
			var pts := top.duplicate()
			pts.append(Vector2(720, 1010))
			pts.append(Vector2(0, 1010))
			var cols := PackedColorArray()
			var y0: float = [72, 112, 152, 192][i] * 4.0
			var y1: float = ([112, 152, 192][i] * 4.0 + 10) if i < 3 else 1010.0
			for q in pts:
				cols.append(Color(p.layers[i][0]).lerp(Color(p.layers[i][1]), clampf((q.y - y0) / (y1 - y0), 0, 1)))
			draw_polygon(pts, cols)
			if i > 0:
				draw_polyline(top, Color(Color(p.layers[i][2]), 0.8), 4, true)
			for k in 60:
				var q := Vector2(_h(k, i, 1) * 720, y0 + 14 + _h(k, i, 2) * (minf(y1, 1000) - y0 - 20))
				blob(q, 4 + _h(k, i, 3) * 12, Color(Color(p.layers[i][2] if k % 3 else p.layers[i][1]), 0.45), 6, k + i * 100)
		for k in 22:  # vetas de mineral
			var q := Vector2(24 + _h(k, 11) * 660, 304 + _h(k, 12) * 290)
			blob(q, 11, GOLD_D, 6, k)
			blob(q + Vector2(-2, -2), 8, GOLD, 6, k + 50)
			draw_circle(q + Vector2(-4, -4), 2.5, Color(1, 1, 0.85), true, -1, true)
			if _h(k, 13) > 0.6:
				sparkle(q + Vector2(10, -10), 9)
		for k in 12:  # cristales
			var q := Vector2(16 + _h(k, 21) * 672, 640 + _h(k, 22) * 110)
			_crystal(q, 14 + _h(k, 24) * 10, (_h(k, 23) - 0.5) * 0.8)
		for row in [800, 896]:  # grietas
			var line := PackedVector2Array()
			for x in range(0, 721, 24):
				line.append(Vector2(x, row + (_h(x, row) - 0.5) * 22))
			draw_polyline(line, Color(c("crack"), 0.25), 18, true)
			draw_polyline(line, c("crack").darkened(0.15), 6, true)
			draw_polyline(line, c("crack").lightened(0.4), 2, true)

	func _crystal(q: Vector2, h: float, rot: float) -> void:
		glow(q, h * 2.2, c("crystal"), 5)
		var w := h * 0.45
		var t := Transform2D(rot, q)
		draw_colored_polygon(PackedVector2Array([t * Vector2(0, -h), t * Vector2(0, h * 0.8), t * Vector2(-w, h * 0.5), t * Vector2(-w, -h * 0.5)]), c("crystal").lightened(0.3))
		draw_colored_polygon(PackedVector2Array([t * Vector2(0, -h), t * Vector2(w, -h * 0.5), t * Vector2(w, h * 0.5), t * Vector2(0, h * 0.8)]), c("crystal").darkened(0.3))

	func _core() -> void:
		for i in 14:
			var t := float(i) / 13.0
			draw_circle(Vector2(384, 1090), 210 - t * 150, Color(c("core", 0).lerp(c("core", 1), t), 0.22 + t * 0.2), true, -1, true)

	func _surface() -> void:
		var line := PackedVector2Array()
		for x in range(0, 721, 12):
			line.append(Vector2(x, 282 + sin(x * 0.05) * 3))
		var fill := line.duplicate()
		fill.append(Vector2(720, 296))
		fill.append(Vector2(0, 296))
		draw_colored_polygon(fill, c("surface", 0))
		draw_polyline(line, c("surface", 1), 5, true)
		var wood := Color("2c1e18")
		for seg in [[Vector2(104, 284), Vector2(136, 168)], [Vector2(172, 284), Vector2(140, 168)],
				[Vector2(112, 248), Vector2(164, 248)], [Vector2(120, 216), Vector2(156, 216)], [Vector2(116, 248), Vector2(156, 216)]]:
			draw_line(seg[0], seg[1], wood, 8, true)
		draw_circle(Vector2(138, 166), 20, wood, false, 6, true)
		draw_circle(Vector2(138, 166), 6, Color("ffe08a"), true, -1, true)
		box(Rect2(200, 236, 76, 48), Color("3a2a30"), 6)
		draw_colored_polygon(PackedVector2Array([Vector2(192, 240), Vector2(238, 214), Vector2(284, 240)]), Color("5a3a3e"))
		for wx in [214, 246]:
			box(Rect2(wx, 250, 16, 16), Color("ffe08a"), 3)

	func _tunnel(y: float, x1: float) -> void:
		var r := Rect2(150, y, x1 - 150, 46)
		box(r.grow(4), Color(0, 0, 0, 0.3), 24)
		box(r, DARK, 22)
		draw_line(Vector2(r.position.x, r.end.y - 8), Vector2(r.end.x - 14, r.end.y - 8), Color("6b5a4a"), 3, true)
		var x := 196.0
		while x < x1 - 30:
			draw_rect(Rect2(x, y + 2, 7, 40), Color("7a5434"))
			draw_rect(Rect2(x - 10, y + 2, 27, 6), Color("8c6440"))
			glow(Vector2(x + 44, y + 12), 36, Color("ffd27a", 0.45), 4)
			draw_circle(Vector2(x + 44, y + 12), 5, Color("ffe7a8"), true, -1, true)
			x += 88.0

	func _shaft_and_tunnels() -> void:
		box(Rect2(118, 268, 44, 680), DARK, 8)
		for rx in [126, 154]:
			draw_line(Vector2(rx, 270), Vector2(rx, 944), Color("6b5a4a"), 3, true)
		for y in range(276, 944, 24):
			draw_line(Vector2(126, y), Vector2(154, y), Color("3e2a1c"), 3, true)
		draw_line(Vector2(140, 170), Vector2(140, 470), Color("9a8a7a"), 2, true)
		box(Rect2(120, 470, 40, 54), Color("8a6a4a"), 6, Color("c09060"), 3)
		box(Rect2(127, 478, 26, 38), Color("2a2026"), 4)
		_tunnel(368, 610)
		_tunnel(528, 530)
		_tunnel(688, 490)
		_tunnel(848, 394)

	# --- cielos ---------------------------------------------------------------

	func _stars(n: int, alpha := 0.8) -> void:
		for k in n:
			draw_circle(Vector2(_h(k, 1) * 720, 4 + _h(k, 2) * 200), 1.0 + _h(k, 3) * 1.8, Color(1, 1, 1, alpha * (0.4 + _h(k, 4) * 0.6)), true, -1, true)

	func sky_dying_sun() -> void:
		var sun := Vector2(552, 200)
		glow(sun, 120, Color("fff0d0"))
		draw_circle(sun, 32, Color("fff4e0"), true, -1, true)
		draw_circle(sun, 32, Color("6a3a20"), false, 4, true)
		for k in 5:  # aves / ceniza
			var q := Vector2(240 + k * 50, 140 + _h(k, 9) * 50)
			draw_polyline(PackedVector2Array([q + Vector2(-10, -4), q, q + Vector2(10, -4)]), Color("3a2418"), 3, true)

	func sky_two_moons() -> void:
		for k in 5:
			vgrad(Rect2(0, 150 + k * 26, 720, 14), Color(1, 0.7, 0.5, 0.0), Color(1, 0.7, 0.5, 0.08))
		blob(Vector2(520, 150), 26, Color("c8a088"), 9, 3)
		blob(Vector2(514, 144), 10, Color("a07a64"), 6, 4)
		blob(Vector2(626, 214), 12, Color("b89078"), 7, 5)
		for k in 8:
			var y := 210.0 + _h(k, 3) * 70
			draw_line(Vector2(_h(k, 1) * 600, y), Vector2(_h(k, 1) * 600 + 120, y - 6), Color(1, 0.8, 0.6, 0.25), 3, true)

	func sky_storm() -> void:
		var cols := ["b8784a", "e8d4b0", "c8946a", "f0e4cc", "a86a40", "e0c8a0"]
		for i in 6:
			var pts := PackedVector2Array()
			var y := 96.0 + i * 32.0
			for x in range(0, 721, 24):
				pts.append(Vector2(x, y + sin(x * 0.02 + i) * 8))
			pts.append(Vector2(720, y + 40))
			pts.append(Vector2(0, y + 40))
			draw_colored_polygon(pts, Color(cols[i]))
		ellipse(Vector2(520, 200), 70, 34, Color("b8402a"))
		ellipse(Vector2(520, 200), 44, 20, Color("d86a40"))
		ellipse(Vector2(520, 200), 18, 9, Color("f0a070"))
		var bolt := PackedVector2Array([Vector2(240, 96), Vector2(212, 170), Vector2(236, 170), Vector2(204, 262)])
		draw_polyline(bolt, Color(1, 1, 0.8, 0.35), 16, true)
		draw_polyline(bolt, Color("fffbe0"), 5, true)

	func sky_rings() -> void:
		_stars(30, 0.5)
		glow(Vector2(600, 130), 50, Color("fff0c0"))
		draw_circle(Vector2(600, 130), 12, Color("fff8e0"), true, -1, true)
		draw_set_transform(Vector2(360, 330), -0.12, Vector2(1.0, 0.24))
		var ring_cols := ["e8d8b0", "c8b088", "f0e4c4", "a8946c", "e0d0a8"]
		for i in 5:
			draw_arc(Vector2.ZERO, 430.0 + i * 34.0, PI, TAU, 96, Color(ring_cols[i]), 22.0 - i * 2.0, true)
		draw_set_transform(Vector2.ZERO)

	func sky_constellations() -> void:
		_stars(50)
		var groups := [[Vector2(80, 40), Vector2(150, 80), Vector2(230, 60), Vector2(300, 110), Vector2(260, 160)],
			[Vector2(430, 50), Vector2(500, 110), Vector2(600, 90), Vector2(660, 160)]]
		for g in groups:
			draw_polyline(PackedVector2Array(g), Color(0.8, 0.95, 1, 0.5), 2, true)
			for s in g:
				glow(s, 16, Color("e0ffff"), 4)
				draw_circle(s, 4, Color.WHITE, true, -1, true)
		var aur := PackedVector2Array()
		for x in range(0, 721, 20):
			aur.append(Vector2(x, 220 + sin(x * 0.015) * 30))
		draw_polyline(aur, Color(0.4, 1.0, 0.8, 0.25), 40, true)
		draw_polyline(aur, Color(0.6, 1.0, 0.9, 0.5), 8, true)

	func sky_diamond_rain() -> void:
		_stars(25, 0.4)
		for k in 22:
			var q := Vector2(_h(k, 1) * 720, 110 + _h(k, 2) * 160)
			draw_line(q, q + Vector2(-8, -34), Color(0.8, 1, 1, 0.3), 2, true)
			poly([Vector2(0, -8), Vector2(5, 0), Vector2(0, 8), Vector2(-5, 0)], Color("e8ffff"), q)

	func sky_clouds() -> void:
		for i in 4:
			var y := 110.0 + i * 46.0
			var col := Color(["f8e8a0", "e8c060", "f0d888", "d8a840"][i])
			for k in 14:
				draw_circle(Vector2(k * 56 + (i % 2) * 28 - 20, y + _h(k, i) * 14), 34 + _h(k, i, 2) * 12, col, true, -1, true)

	func sky_huge_sun() -> void:
		_stars(30, 0.6)
		glow(Vector2(-40, 210), 520, Color("fff8e0"), 10)
		draw_circle(Vector2(-40, 210), 250, Color("fffbf0"), true, -1, true)
		for k in 6:
			var a := -0.9 + k * 0.32
			var q := Vector2(-40, 210) + Vector2(cos(a), sin(a)) * 250
			draw_line(q, q + Vector2(cos(a), sin(a)) * (40 + _h(k, 4) * 50), Color(1, 1, 0.9, 0.6), 6, true)

	func sky_corona() -> void:
		_stars(40, 0.6)
		for k in 4:
			var cx := 140.0 + k * 150.0
			draw_arc(Vector2(cx, 290), 60 + _h(k, 1) * 40, PI, TAU, 40, Color(1, 0.7, 0.2, 0.3), 24, true)
			draw_arc(Vector2(cx, 290), 60 + _h(k, 1) * 40, PI, TAU, 40, Color("ffe080"), 6, true)

	# --- decorados ------------------------------------------------------------

	func decor_meander() -> void:
		draw_rect(Rect2(0, 300, 720, 30), Color("f0c090"))
		var line := PackedVector2Array()
		var u := 30.0
		var x := -10.0
		while x < 740:
			for v in [Vector2(0, 26), Vector2(0, 4), Vector2(22, 4), Vector2(22, 20), Vector2(8, 20), Vector2(8, 12), Vector2(14, 12), Vector2(14, 26), Vector2(30, 26)]:
				line.append(Vector2(x, 300) + v)
			x += u
		draw_polyline(line, Color("1a0e08"), 4, true)
		draw_rect(Rect2(0, 300, 720, 3), Color("1a0e08"))
		draw_rect(Rect2(0, 328, 720, 3), Color("1a0e08"))

	func decor_columns() -> void:
		for cx in [330, 392, 454]:
			draw_rect(Rect2(cx, 186, 30, 96), Color("f4f0e8"))
			for f in 3:
				draw_line(Vector2(cx + 7 + f * 8, 190), Vector2(cx + 7 + f * 8, 278), Color("c8c0b0"), 2)
			draw_rect(Rect2(cx - 6, 178, 42, 10), Color("e8e0d0"))
		draw_colored_polygon(PackedVector2Array([Vector2(316, 178), Vector2(400, 140), Vector2(498, 178)]), Color("f4f0e8"))

	func _gear(q: Vector2, r: float, col: Color) -> void:
		for k in 10:
			var a := k * TAU / 10.0
			draw_set_transform(q + Vector2(cos(a), sin(a)) * r, a, Vector2.ONE)
			draw_rect(Rect2(-5, -6, 12, 12), col)
		draw_set_transform(Vector2.ZERO)
		draw_circle(q, r, col, true, -1, true)
		draw_circle(q, r * 0.4, Color(0, 0, 0, 0.5), true, -1, true)

	func decor_gears() -> void:
		_gear(Vector2(640, 470), 30, Color("c8b088"))
		_gear(Vector2(600, 520), 20, Color("a8946c"))
		_gear(Vector2(60, 640), 36, Color("8a7458"))
		_gear(Vector2(660, 700), 24, Color("8a7458"))

	func decor_bubbles() -> void:
		for k in 30:
			var q := Vector2(_h(k, 31) * 720, 320 + _h(k, 32) * 600)
			draw_circle(q, 3 + _h(k, 33) * 7, Color(0.8, 1, 1, 0.6), false, 2, true)

	func decor_vines() -> void:
		for side in [0, 1]:
			var pts := PackedVector2Array()
			for t in 40:
				var y := 96.0 + t * 22.0
				var x := 18.0 + sin(t * 0.5) * 14.0
				pts.append(Vector2(720 - x if side else x, y))
			draw_polyline(pts, Color("3a5a1e"), 6, true)
			for t in range(2, 40, 4):
				var q := pts[t]
				ellipse(q + Vector2(-14 if side else 14, 0), 14, 6, Color("6a8a3a"), 0.5 if side else -0.5)
			for t in range(4, 40, 9):
				draw_circle(pts[t] + Vector2(-6 if side else 6, -8), 9, Color("c05aa0"), true, -1, true)

	func decor_craters() -> void:
		for k in 16:
			var q := Vector2(_h(k, 41) * 720, 320 + _h(k, 42) * 600)
			var r := 10 + _h(k, 43) * 22
			ellipse(q, r, r * 0.5, Color(0, 0, 0, 0.3))
			draw_arc(q, r, PI * 1.1, PI * 1.9, 16, Color(1, 1, 1, 0.25), 3, true)

	# --- guardianes -----------------------------------------------------------

	func boss_gea() -> void:
		for k in 9:  # raíces
			var a := k * TAU / 9.0
			var pts := PackedVector2Array()
			for s in 6:
				pts.append(B + Vector2(cos(a), sin(a) * 0.6) * (40 + s * 26) + Vector2(sin(s + k) * 8, 0))
			draw_polyline(pts, Color("2a1a10"), 7 - k % 3, true)
		ellipse(B, 46, 58, Color("3a2418"))
		var ec := c("boss_color")
		for ex in [-18, 18]:
			draw_arc(B + Vector2(ex, -8), 11, 0.2, PI - 0.2, 12, ec, 4, true)
		draw_line(B + Vector2(0, -2), B + Vector2(-4, 16), ec, 3, true)
		draw_arc(B + Vector2(0, 30), 14, PI + 0.4, TAU - 0.4, 12, ec, 3, true)

	func boss_mars() -> void:
		var col := Color("c8863a")
		glow(B, 110, Color("ff6a2a"), 5)
		draw_circle(B + Vector2(0, 6), 44, col, true, -1, true)
		draw_rect(Rect2(B.x - 44, B.y + 6, 88, 46), col)
		poly([Vector2(-50, -30), Vector2(-20, -80), Vector2(20, -84), Vector2(56, -50), Vector2(30, -40), Vector2(0, -50), Vector2(-30, -38)], Color("a01a10"), B)
		draw_rect(Rect2(B.x - 30, B.y + 4, 60, 10), Color("1a0806"))
		draw_rect(Rect2(B.x - 22, B.y + 7, 14, 4), Color("ffe040"))
		draw_rect(Rect2(B.x + 8, B.y + 7, 14, 4), Color("ffe040"))
		draw_rect(Rect2(B.x - 5, B.y + 14, 10, 38), Color("1a0806"))

	func boss_jupiter() -> void:
		var bolt := [Vector2(10, -90), Vector2(-30, 0), Vector2(0, 0), Vector2(-20, 90), Vector2(40, -10), Vector2(8, -10), Vector2(30, -90)]
		poly(bolt, Color("ffd040"), B + Vector2(80, 0), 0.8)
		poly(bolt, Color("ffd040"), B + Vector2(-90, 0), 0.8)
		poly([Vector2(-60, 0), Vector2(0, -30), Vector2(60, 0), Vector2(0, 30)], Color("f8f0e0"), B)
		draw_circle(B, 22, Color("c89a30"), true, -1, true)
		draw_circle(B, 10, Color("1a1008"), true, -1, true)
		glow(B, 90, Color("ffd040"), 5)

	func boss_saturn() -> void:
		var col := Color("1e140c")
		poly([Vector2(-34, -54), Vector2(34, -54), Vector2(0, 0)], col, B)
		poly([Vector2(-34, 54), Vector2(34, 54), Vector2(0, 0)], col, B)
		poly([Vector2(-18, 46), Vector2(18, 46), Vector2(0, 20)], c("boss_color"), B)
		draw_rect(Rect2(B.x - 40, B.y - 60, 80, 8), col)
		draw_rect(Rect2(B.x - 40, B.y + 52, 80, 8), col)
		draw_arc(B + Vector2(70, -20), 70, PI * 0.9, PI * 1.6, 24, Color("e8e0d0"), 9, true)
		draw_line(B + Vector2(70, -20) + Vector2(cos(PI * 1.6), sin(PI * 1.6)) * 70, B + Vector2(80, 70), col, 7, true)

	func boss_uranus() -> void:
		for k in 8:
			var a := k * TAU / 8.0
			poly([Vector2(cos(a - 0.15), sin(a - 0.15)) * 30, Vector2(cos(a), sin(a)) * (90 if k % 2 == 0 else 60), Vector2(cos(a + 0.15), sin(a + 0.15)) * 30], Color("fff0a0"), B)
		poly([Vector2(-44, 0), Vector2(0, -24), Vector2(44, 0), Vector2(0, 24)], Color("e0f8ff"), B)
		draw_circle(B, 16, Color("2a50c0"), true, -1, true)
		draw_circle(B, 7, Color("060a20"), true, -1, true)

	func boss_neptune() -> void:
		var col := c("boss_color")
		glow(B, 100, col, 5)
		draw_rect(Rect2(B.x - 5, B.y - 30, 10, 110), col)
		draw_rect(Rect2(B.x - 46, B.y - 34, 92, 10), col)
		for dx in [-42, 0, 42]:
			draw_rect(Rect2(B.x + dx - 5, B.y - 84, 10, 54), col)
			poly([Vector2(-12, 0), Vector2(0, -22), Vector2(12, 0)], col, B + Vector2(dx, -84))

	func boss_venus() -> void:
		var col := c("boss_color")
		glow(B + Vector2(0, -20), 90, col, 5)
		draw_circle(B + Vector2(0, -26), 34, col, false, 10, true)
		draw_circle(B + Vector2(0, -26), 22, Color("fff0ff", 0.6), true, -1, true)
		draw_rect(Rect2(B.x - 5, B.y + 8, 10, 56), col)
		draw_rect(Rect2(B.x - 24, B.y + 30, 48, 10), col)
		for k in 6:
			var a := k * TAU / 6.0
			poly([Vector2(0, -6), Vector2(14, 0), Vector2(0, 6)], Color("3a5a1e"), B + Vector2(0, -26) + Vector2(cos(a), sin(a)) * 46, 1.0)

	func boss_mercury() -> void:
		var col := Color("e8e8f0")
		draw_circle(B, 36, col, true, -1, true)
		draw_rect(Rect2(B.x - 38, B.y, 76, 30), col)
		draw_rect(Rect2(B.x - 26, B.y + 6, 52, 8), Color("101018"))
		for s in [-1, 1]:
			for f in 4:
				poly([Vector2(0, 0), Vector2(s * (40 + f * 14), -50 + f * 12), Vector2(s * (30 + f * 12), -30 + f * 12)], col, B + Vector2(s * 34, -8))

	func boss_sun() -> void:
		var col := c("boss_color")
		for k in 16:
			var a := k * TAU / 16.0
			poly([Vector2(cos(a - 0.12), sin(a - 0.12)) * 46, Vector2(cos(a), sin(a)) * (96 if k % 2 == 0 else 72), Vector2(cos(a + 0.12), sin(a + 0.12)) * 46], col, B)
		draw_circle(B, 50, Color("ffd040"), true, -1, true)
		for ex in [-18, 18]:
			draw_arc(B + Vector2(ex, -6), 10, 0.2, PI - 0.2, 12, Color("701004"), 4, true)
		draw_arc(B + Vector2(0, 18), 12, 0.3, PI - 0.3, 12, Color("701004"), 3, true)


# =============================================================================
# Capa común: cuadrilla, efectos e interfaz (igual en todos los planetas)

class Overlay extends Painter:
	func _draw() -> void:
		_miner(Vector2(268, 412), 1.0)
		_cart(Vector2(358, 412))
		_miner(Vector2(578, 412), 1.0)
		_drill(Vector2(452, 572))
		_miner(Vector2(326, 732), 1.0)
		_miner(Vector2(436, 732), -1.0)
		_miner(Vector2(354, 892), 1.0)
		_tap_effect()
		box(Rect2(694, 300, 10, 700), Color(0, 0, 0, 0.35), 5)
		box(Rect2(694, 300, 10, 262), GOLD_D, 5)
		draw_colored_polygon(PackedVector2Array([Vector2(684, 548), Vector2(700, 560), Vector2(684, 572)]), GOLD)
		_hud()
		box(Rect2(20, 124, 430, 76), Color(0.05, 0.03, 0.06, 0.72), 18)
		_panel()

	func _miner(feet: Vector2, dir: float) -> void:
		var q := feet
		draw_polygon(PackedVector2Array([q + Vector2(8 * dir, -40), q + Vector2(70 * dir, -58), q + Vector2(70 * dir, -14)]),
			PackedColorArray([Color(1, 0.9, 0.5, 0.45), Color(1, 0.9, 0.5, 0), Color(1, 0.9, 0.5, 0)]))
		draw_rect(Rect2(q.x - 9, q.y - 12, 7, 12), Color("2a2026"))
		draw_rect(Rect2(q.x + 2, q.y - 12, 7, 12), Color("2a2026"))
		box(Rect2(q.x - 12, q.y - 32, 24, 24), Color("3a6ab8"), 6)
		draw_rect(Rect2(q.x - 6, q.y - 30, 12, 8), Color("27477e"))
		draw_circle(q + Vector2(0, -38), 9, Color("e8b090"), true, -1, true)
		draw_circle(q + Vector2(0, -42), 11, Color("f0b030"), true, -1, true)
		draw_rect(Rect2(q.x - 13, q.y - 42, 26, 4), Color("d09020"))
		draw_circle(q + Vector2(8 * dir, -44), 3.5, Color("fff6c0"), true, -1, true)
		var hand := q + Vector2(14 * dir, -22)
		draw_line(hand, hand + Vector2(10 * dir, -26), Color("7a5434"), 4, true)
		var head := hand + Vector2(10 * dir, -26)
		draw_polyline(PackedVector2Array([head + Vector2(-12 * dir, 4), head + Vector2(0, -3), head + Vector2(14 * dir, 6)]), Color("b8bec8"), 5, true)

	func _cart(q: Vector2) -> void:
		for k in 5:
			blob(q + Vector2(10 + k * 9, -32 - (k % 2) * 5), 8, GOLD if k % 2 else GOLD_D, 6, k)
		draw_colored_polygon(PackedVector2Array([q + Vector2(0, -30), q + Vector2(64, -30), q + Vector2(58, -8), q + Vector2(6, -8)]), Color("6c6c7c"))
		draw_rect(Rect2(q.x, q.y - 31, 64, 5), Color("8c8ca0"))
		for wx in [16, 48]:
			draw_circle(q + Vector2(wx, -5), 6, Color("2a2026"), true, -1, true)

	func _drill(q: Vector2) -> void:
		box(Rect2(q.x - 4, q.y - 16, 64, 16), Color("2a2026"), 8)
		for wx in [8, 26, 44]:
			draw_circle(q + Vector2(wx, -8), 5, Color("6c6c7c"), true, -1, true)
		box(Rect2(q.x, q.y - 44, 56, 30), Color("f0b030"), 8)
		box(Rect2(q.x + 6, q.y - 56, 26, 18), Color("d09020"), 6)
		box(Rect2(q.x + 10, q.y - 53, 18, 11), Color("bfe6ff"), 3)
		draw_rect(Rect2(q.x + 4, q.y - 30, 48, 4), Color("2a2026"))
		draw_colored_polygon(PackedVector2Array([q + Vector2(56, -42), q + Vector2(94, -29), q + Vector2(56, -16)]), Color("9aa0aa"))
		for k in 3:
			var x := 62.0 + k * 10.0
			var hh := 12.0 * (1.0 - (x - 56.0) / 38.0)
			draw_line(q + Vector2(x, -29 - hh), q + Vector2(x + 5, -29 + hh), Color("6c7080"), 3, true)

	func _tap_effect() -> void:
		var q := Vector2(616, 390)
		draw_circle(q, 34, Color(1, 0.9, 0.5, 0.6), false, 4, true)
		draw_circle(q, 52, Color(1, 0.9, 0.5, 0.25), false, 3, true)
		for k in 8:
			var a := k * TAU / 8.0 + 0.3
			blob(q + Vector2(cos(a), sin(a)) * (26 + _h(k, 5) * 24), 4 + _h(k, 6) * 4, GOLD if k % 2 else Color("8e6444"), 5, k)

	func _hud() -> void:
		box(Rect2(0, -20, 720, 136), Color("1a1420", 0.94), 28)
		draw_circle(Vector2(50, 58), 28, GOLD_D, true, -1, true)
		draw_circle(Vector2(50, 56), 23, GOLD, true, -1, true)
		draw_circle(Vector2(50, 56), 15, GOLD_D, false, 3, true)
		draw_circle(Vector2(42, 48), 5, Color(1, 1, 0.85, 0.8), true, -1, true)
		box(Rect2(560, 18, 136, 50), Color(1, 1, 1, 0.06), 25)
		var g := Vector2(586, 43)
		draw_colored_polygon(PackedVector2Array([g + Vector2(0, -14), g + Vector2(12, -4), g + Vector2(0, 14), g + Vector2(-12, -4)]), Color("7fe0ff"))

	func _panel() -> void:
		box(Rect2(0, 1008, 720, 300), Color("231a1e"), 32)
		box(Rect2(16, 1022, 208, 52), Color(1, 1, 1, 0.08), 26)
		draw_rect(Rect2(40, 1068, 160, 4), GOLD)
		for row in [[1088, "miner"], [1188, "drill"]]:
			var y: float = row[0]
			box(Rect2(16, y, 688, 90), Color("33262a"), 22, Color("4a3630"), 2)
			box(Rect2(30, y + 12, 66, 66), Color("1c1418"), 16)
			if row[1] == "miner":
				_miner(Vector2(62, y + 72), 1.0)
			else:
				draw_set_transform(Vector2(28, y + 70), 0, Vector2(0.62, 0.62))
				_drill(Vector2.ZERO)
				draw_set_transform(Vector2.ZERO)
			box(Rect2(540, y + 16, 150, 62), Color("2a7a40"), 31)
			box(Rect2(540, y + 14, 150, 58), Color("3fae5a"), 29)
			draw_circle(Vector2(578, y + 43), 13, GOLD_D, true, -1, true)
			draw_circle(Vector2(578, y + 42), 10, GOLD, true, -1, true)
