extends Control
## Maqueta de arte VECTORIAL: la misma mina en corte, con formas, degradados y brillos a 720x1280.
## Solo es una muestra de estilo para elegir dirección de arte; no se usa en el juego.

const S := 4.0  # misma composición que la maqueta pixel (180x320) escalada
const LAYERS := [  # [y inicial (en unidades pixel), arriba, abajo, motas]
	[72, Color("7a5236"), Color("4e321f"), Color("8e6444")],
	[112, Color("5e5e70"), Color("3c3c4a"), Color("74748a")],
	[152, Color("3a2f66"), Color("1f1a3a"), Color("54469a")],
	[192, Color("6e2a1c"), Color("3e140e"), Color("8a3a22")],
]
const GOLD := Color("ffd23f")
const GOLD_D := Color("c88a1a")
const DARK := Color("140e14")
const TEXT := Color("fbf1dc")
const DIM := Color("b9ab98")

var font: SystemFont


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial"])
	font.font_weight = 800
	_label("12.5K", Vector2(88, 10), 64, GOLD)
	_label("oro  ·  +340 /s", Vector2(92, 86), 24, DIM)
	_label("120", Vector2(612, 22), 32, Color("8fe6ff"))
	_label("1.240 m", Vector2(588, 76), 26, DIM)
	_label("+12", Vector2(560, 300), 44, GOLD, 8)
	for t in [["Generadores", 28, true], ["Mejoras", 268, false], ["Logros", 448, false]]:
		_label(t[0], Vector2(t[1], 1030), 28, TEXT if t[2] else DIM)
	_row_labels(1092, "Pico", "x12", "+1,2 /s", "250")
	_row_labels(1192, "Taladro", "x3", "+24 /s", "4,1K")


func _label(text: String, pos: Vector2, size: int, color: Color, outline := 0) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = Color(0.1, 0.05, 0.02, 0.9)
	ls.shadow_size = 0 if outline else 4
	ls.shadow_color = Color(0, 0, 0, 0.35)
	ls.shadow_offset = Vector2(0, 3)
	l.label_settings = ls
	add_child(l)


func _row_labels(y: int, name: String, count: String, rate: String, price: String) -> void:
	_label(name, Vector2(146, y + 6), 32, TEXT)
	_label(count, Vector2(146 + 18 * name.length() + 14, y + 10), 28, GOLD)
	_label(rate, Vector2(146, y + 46), 24, DIM)
	_label(price, Vector2(600, y + 28), 30, Color.WHITE)


# --- utilidades --------------------------------------------------------------

func _h(x: int, y: int, s: int = 0) -> float:
	var n: int = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


func _vgrad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _glow(p: Vector2, r: float, c: Color, steps := 8) -> void:
	for i in steps:
		var t := float(i + 1) / steps
		draw_circle(p, r * (1.0 - t * 0.85), Color(c, c.a * 0.16), true, -1, true)


func _box(r: Rect2, fill: Color, radius := 16, border := Color.TRANSPARENT, bw := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 12
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	draw_style_box(sb, r)


func _layer_top(i: int, x: float) -> float:
	return (LAYERS[i][0] + 2.5 * sin(x / S * 0.12 + i * 1.7)) * S


func _blob(p: Vector2, r: float, c: Color, n := 7, seed := 0) -> void:
	var pts := PackedVector2Array()
	for k in n:
		var a := k * TAU / n
		pts.append(p + Vector2(cos(a), sin(a)) * r * (0.75 + 0.35 * _h(k, seed, 7)))
	draw_colored_polygon(pts, c)


# --- escena ------------------------------------------------------------------

func _draw() -> void:
	_sky()
	_strata()
	_core()
	_surface()
	_shaft_and_tunnels()
	_creature()
	_tap_effect()
	_depth_gauge()
	_hud()
	_panel()


func _sky() -> void:
	draw_polygon(PackedVector2Array([Vector2(0, 96), Vector2(720, 96), Vector2(720, 290), Vector2(0, 290)]),
		PackedColorArray([Color("0b0e26"), Color("0b0e26"), Color("8a4a4a"), Color("8a4a4a")]))
	_vgrad(Rect2(0, 96, 720, 110), Color("0b0e26"), Color("2a2452"))
	_vgrad(Rect2(0, 206, 720, 84), Color("2a2452"), Color("9a5248"))
	for k in 40:
		draw_circle(Vector2(_h(k, 1) * 720, 100 + _h(k, 2) * 100), 1.0 + _h(k, 3) * 1.8, Color(0.85, 0.88, 1, 0.4 + _h(k, 4) * 0.5), true, -1, true)
	# el Sol moribundo
	var sun := Vector2(552, 200)
	_glow(sun, 120, Color("f0a060"))
	draw_circle(sun, 30, Color("f0c27a"), true, -1, true)
	draw_circle(sun, 30, Color("d08850"), false, 4, true)
	draw_circle(sun + Vector2(-9, -9), 9, Color(1, 0.95, 0.8, 0.5), true, -1, true)


func _strata() -> void:
	for i in LAYERS.size():
		var top := PackedVector2Array()
		for x in range(0, 721, 12):
			top.append(Vector2(x, _layer_top(i, x)))
		var pts := top.duplicate()
		pts.append(Vector2(720, 1010))
		pts.append(Vector2(0, 1010))
		var cols := PackedColorArray()
		var y0: float = LAYERS[i][0] * S
		var y1: float = (LAYERS[i + 1][0] * S + 10) if i + 1 < LAYERS.size() else 1010.0
		for p in pts:
			cols.append(LAYERS[i][1].lerp(LAYERS[i][2], clampf((p.y - y0) / (y1 - y0), 0, 1)))
		draw_polygon(pts, cols)
		if i > 0:
			draw_polyline(top, Color(LAYERS[i][3], 0.8), 4, true)
		for k in 60:  # motas / piedras
			var p := Vector2(_h(k, i, 1) * 720, y0 + 14 + _h(k, i, 2) * (minf(y1, 1000) - y0 - 20))
			_blob(p, 4 + _h(k, i, 3) * 12, Color(LAYERS[i][3] if k % 3 else LAYERS[i][2], 0.45), 6, k + i * 100)
	# vetas de oro
	for k in 22:
		var p := Vector2(24 + _h(k, 11) * 660, 304 + _h(k, 12) * 290)
		_blob(p, 11, GOLD_D, 6, k)
		_blob(p + Vector2(-2, -2), 8, GOLD, 6, k + 50)
		draw_circle(p + Vector2(-4, -4), 2.5, Color(1, 1, 0.85), true, -1, true)
		if _h(k, 13) > 0.6:
			_sparkle(p + Vector2(10, -10), 9)
	# cristales
	for k in 12:
		var p := Vector2(16 + _h(k, 21) * 672, 640 + _h(k, 22) * 110)
		_crystal(p, 14 + _h(k, 24) * 10, (_h(k, 23) - 0.5) * 0.8)
	# grietas de magma
	for row in [800, 896]:
		var line := PackedVector2Array()
		for x in range(0, 721, 24):
			line.append(Vector2(x, row + (_h(x, row) - 0.5) * 22))
		draw_polyline(line, Color(1, 0.45, 0.15, 0.25), 18, true)
		draw_polyline(line, Color("ff7a2a"), 6, true)
		draw_polyline(line, Color("ffd04a"), 2, true)


func _sparkle(p: Vector2, r: float) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.22, 0), p + Vector2(0, r), p + Vector2(-r * 0.22, 0)]), Color(1, 1, 0.9, 0.9))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-r, 0), p + Vector2(0, r * 0.22), p + Vector2(r, 0), p + Vector2(0, -r * 0.22)]), Color(1, 1, 0.9, 0.9))


func _crystal(p: Vector2, h: float, rot: float) -> void:
	_glow(p, h * 2.2, Color("8fd8ff"), 5)
	var w := h * 0.45
	var t := Transform2D(rot, p)
	var left := PackedVector2Array([t * Vector2(0, -h), t * Vector2(0, h * 0.8), t * Vector2(-w, h * 0.5), t * Vector2(-w, -h * 0.5)])
	var right := PackedVector2Array([t * Vector2(0, -h), t * Vector2(w, -h * 0.5), t * Vector2(w, h * 0.5), t * Vector2(0, h * 0.8)])
	draw_colored_polygon(left, Color("c8f4ff"))
	draw_colored_polygon(right, Color("6fb8e8"))
	draw_polyline(PackedVector2Array([t * Vector2(-w * 0.5, -h * 0.4), t * Vector2(-w * 0.5, h * 0.3)]), Color(1, 1, 1, 0.7), 2, true)


func _core() -> void:
	var c := Vector2(384, 1090)
	for i in 14:
		var t := float(i) / 13.0
		draw_circle(c, 210 - t * 150, Color("ff7a2a").lerp(Color("fff3b0"), t) * Color(1, 1, 1, 0.22 + t * 0.2), true, -1, true)


func _surface() -> void:
	var line := PackedVector2Array()
	for x in range(0, 721, 12):
		line.append(Vector2(x, 282 + sin(x * 0.05) * 3))
	var fill := line.duplicate()
	fill.append(Vector2(720, 296))
	fill.append(Vector2(0, 296))
	draw_colored_polygon(fill, Color("8fa4ba"))
	draw_polyline(line, Color("dbe6f2"), 5, true)
	# castillete
	var wood := Color("2c1e18")
	for seg in [[Vector2(104, 284), Vector2(136, 168)], [Vector2(172, 284), Vector2(140, 168)],
			[Vector2(112, 248), Vector2(164, 248)], [Vector2(120, 216), Vector2(156, 216)], [Vector2(116, 248), Vector2(156, 216)]]:
		draw_line(seg[0], seg[1], wood, 8, true)
	draw_circle(Vector2(138, 166), 20, wood, false, 6, true)
	draw_circle(Vector2(138, 166), 6, Color("ffe08a"), true, -1, true)
	_glow(Vector2(138, 166), 40, Color("ffe08a", 0.5), 4)
	# caseta
	_box(Rect2(200, 236, 76, 48), Color("3a2a30"), 6)
	draw_colored_polygon(PackedVector2Array([Vector2(192, 240), Vector2(238, 214), Vector2(284, 240)]), Color("5a3a3e"))
	for wx in [214, 246]:
		_box(Rect2(wx, 250, 16, 16), Color("ffe08a"), 3)
		_glow(Vector2(wx + 8, 258), 30, Color("ffe08a", 0.5), 4)


func _tunnel(y: float, x1: float) -> void:
	var r := Rect2(150, y, x1 - 150, 46)
	_box(r.grow(4), Color(0, 0, 0, 0.3), 24)
	_box(r, DARK, 22)
	_vgrad(Rect2(r.position.x + 10, r.end.y - 12, r.size.x - 20, 10), Color(0, 0, 0, 0), Color("3a2a20"))
	draw_line(Vector2(r.position.x, r.end.y - 8), Vector2(r.end.x - 14, r.end.y - 8), Color("6b5a4a"), 3, true)
	var x := 196.0
	while x < x1 - 30:
		draw_rect(Rect2(x, y + 2, 7, 40), Color("7a5434"))
		draw_rect(Rect2(x - 10, y + 2, 27, 6), Color("8c6440"))
		_glow(Vector2(x + 44, y + 12), 36, Color("ffd27a", 0.45), 4)
		draw_circle(Vector2(x + 44, y + 12), 5, Color("ffe7a8"), true, -1, true)
		x += 88.0


func _shaft_and_tunnels() -> void:
	_box(Rect2(118, 268, 44, 680), DARK, 8)
	for rx in [126, 154]:
		draw_line(Vector2(rx, 270), Vector2(rx, 944), Color("6b5a4a"), 3, true)
	for y in range(276, 944, 24):
		draw_line(Vector2(126, y), Vector2(154, y), Color("3e2a1c"), 3, true)
	draw_line(Vector2(140, 170), Vector2(140, 470), Color("9a8a7a"), 2, true)
	_box(Rect2(120, 470, 40, 54), Color("8a6a4a"), 6, Color("c09060"), 3)
	_box(Rect2(127, 478, 26, 38), Color("2a2026"), 4)

	_tunnel(368, 610)
	_miner(Vector2(268, 412), 1.0)
	_cart(Vector2(358, 412))
	_miner(Vector2(578, 412), 1.0)
	_tunnel(528, 530)
	_drill(Vector2(452, 572))
	_tunnel(688, 490)
	_miner(Vector2(326, 732), 1.0)
	_miner(Vector2(436, 732), -1.0)
	_tunnel(848, 394)
	_miner(Vector2(354, 892), 1.0)


func _miner(feet: Vector2, dir: float) -> void:
	var p := feet
	# haz de la linterna
	draw_polygon(PackedVector2Array([p + Vector2(8 * dir, -40), p + Vector2(70 * dir, -58), p + Vector2(70 * dir, -14)]),
		PackedColorArray([Color(1, 0.9, 0.5, 0.45), Color(1, 0.9, 0.5, 0), Color(1, 0.9, 0.5, 0)]))
	draw_rect(Rect2(p.x - 9, p.y - 12, 7, 12), Color("2a2026"))
	draw_rect(Rect2(p.x + 2, p.y - 12, 7, 12), Color("2a2026"))
	_box(Rect2(p.x - 12, p.y - 32, 24, 24), Color("3a6ab8"), 6)
	draw_rect(Rect2(p.x - 6, p.y - 30, 12, 8), Color("27477e"))
	draw_circle(p + Vector2(0, -38), 9, Color("e8b090"), true, -1, true)
	draw_circle(p + Vector2(0, -42), 11, Color("f0b030"), true, -1, true)
	draw_rect(Rect2(p.x - 13, p.y - 42, 26, 4), Color("d09020"))
	draw_circle(p + Vector2(8 * dir, -44), 3.5, Color("fff6c0"), true, -1, true)
	# pico
	var hand := p + Vector2(14 * dir, -22)
	draw_line(hand, hand + Vector2(10 * dir, -26), Color("7a5434"), 4, true)
	var head := hand + Vector2(10 * dir, -26)
	draw_polyline(PackedVector2Array([head + Vector2(-12 * dir, 4), head + Vector2(0, -3), head + Vector2(14 * dir, 6)]), Color("b8bec8"), 5, true)


func _cart(p: Vector2) -> void:
	for k in 5:
		_blob(p + Vector2(10 + k * 9, -32 - (k % 2) * 5), 8, GOLD if k % 2 else GOLD_D, 6, k)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -30), p + Vector2(64, -30), p + Vector2(58, -8), p + Vector2(6, -8)]), Color("6c6c7c"))
	draw_rect(Rect2(p.x, p.y - 31, 64, 5), Color("8c8ca0"))
	for wx in [16, 48]:
		draw_circle(p + Vector2(wx, -5), 6, Color("2a2026"), true, -1, true)


func _drill(p: Vector2) -> void:
	_box(Rect2(p.x - 4, p.y - 16, 64, 16), Color("2a2026"), 8)
	for wx in [8, 26, 44]:
		draw_circle(p + Vector2(wx, -8), 5, Color("6c6c7c"), true, -1, true)
	_box(Rect2(p.x, p.y - 44, 56, 30), Color("f0b030"), 8)
	_box(Rect2(p.x + 6, p.y - 56, 26, 18), Color("d09020"), 6)
	_box(Rect2(p.x + 10, p.y - 53, 18, 11), Color("bfe6ff"), 3)
	draw_rect(Rect2(p.x + 4, p.y - 30, 48, 4), Color("2a2026"))
	var tip := p + Vector2(94, -29)
	draw_colored_polygon(PackedVector2Array([p + Vector2(56, -42), tip, p + Vector2(56, -16)]), Color("9aa0aa"))
	for k in 3:
		var x := 62.0 + k * 10.0
		var hh := 12.0 * (1.0 - (x - 56.0) / 38.0)
		draw_line(p + Vector2(x, -29 - hh), p + Vector2(x + 5, -29 + hh), Color("6c7080"), 3, true)
	for k in 6:
		draw_circle(tip + Vector2(4 + _h(k, 1) * 16, (_h(k, 2) - 0.5) * 20), 2 + _h(k, 3) * 3, Color("8a8a9a"), true, -1, true)


func _creature() -> void:
	draw_set_transform(Vector2(568, 852), 0, Vector2(1.7, 1.0))
	for i in 6:
		draw_circle(Vector2.ZERO, 34 - i * 4, Color(0.03, 0.01, 0.02, 0.25), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	for e in [Vector2(548, 850), Vector2(584, 850)]:
		_glow(e, 26, Color("ff3a3a"), 5)
		draw_colored_polygon(PackedVector2Array([e + Vector2(-9, 0), e + Vector2(0, -4), e + Vector2(9, 0), e + Vector2(0, 4)]), Color("ff5a4a"))


func _tap_effect() -> void:
	var p := Vector2(616, 390)
	draw_circle(p, 34, Color(1, 0.9, 0.5, 0.6), false, 4, true)
	draw_circle(p, 52, Color(1, 0.9, 0.5, 0.25), false, 3, true)
	for k in 8:
		var a := k * TAU / 8.0 + 0.3
		_blob(p + Vector2(cos(a), sin(a)) * (26 + _h(k, 5) * 24), 4 + _h(k, 6) * 4, GOLD if k % 2 else Color("8e6444"), 5, k)


func _depth_gauge() -> void:
	_box(Rect2(694, 300, 10, 700), Color(0, 0, 0, 0.35), 5)
	_box(Rect2(694, 300, 10, 262), GOLD_D, 5)
	draw_colored_polygon(PackedVector2Array([Vector2(684, 548), Vector2(700, 560), Vector2(684, 572)]), GOLD)


func _hud() -> void:
	_vgrad(Rect2(0, 0, 720, 134), Color("1c1424"), Color("1c1424", 0.0))
	_box(Rect2(0, -20, 720, 136), Color("1a1420", 0.92), 28)
	draw_circle(Vector2(50, 58), 28, GOLD_D, true, -1, true)
	draw_circle(Vector2(50, 56), 23, GOLD, true, -1, true)
	draw_circle(Vector2(50, 56), 15, GOLD_D, false, 3, true)
	draw_circle(Vector2(42, 48), 5, Color(1, 1, 0.85, 0.8), true, -1, true)
	_box(Rect2(560, 18, 136, 50), Color(1, 1, 1, 0.06), 25)
	var g := Vector2(586, 43)
	draw_colored_polygon(PackedVector2Array([g + Vector2(0, -14), g + Vector2(12, -4), g + Vector2(0, 14), g + Vector2(-12, -4)]), Color("7fe0ff"))
	draw_colored_polygon(PackedVector2Array([g + Vector2(0, -14), g + Vector2(12, -4), g + Vector2(0, -2)]), Color("c8f4ff"))


func _panel() -> void:
	_box(Rect2(0, 1008, 720, 300), Color("231a1e"), 32)
	draw_rect(Rect2(0, 1060, 720, 4), Color(0, 0, 0, 0.25))
	_box(Rect2(16, 1022, 208, 52), Color(1, 1, 1, 0.08), 26)
	draw_rect(Rect2(40, 1068, 160, 4), GOLD)
	_row(1088, "miner")
	_row(1188, "drill")


func _row(y: float, icon: String) -> void:
	_box(Rect2(16, y, 688, 90), Color("33262a"), 22, Color("4a3630"), 2)
	_box(Rect2(30, y + 12, 66, 66), Color("1c1418"), 16)
	if icon == "miner":
		_miner(Vector2(62, y + 72), 1.0)
	else:
		draw_set_transform(Vector2(28, y + 70), 0, Vector2(0.62, 0.62))
		_drill(Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)
	_box(Rect2(540, y + 16, 150, 62), Color("2a7a40"), 31)
	_box(Rect2(540, y + 14, 150, 58), Color("3fae5a"), 29)
	draw_circle(Vector2(578, y + 43), 13, GOLD_D, true, -1, true)
	draw_circle(Vector2(578, y + 42), 10, GOLD, true, -1, true)
