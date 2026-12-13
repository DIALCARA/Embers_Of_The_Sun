extends TextureRect
## Maqueta de arte PIXEL: la mina en corte, dibujada píxel a píxel en 180x320 y ampliada x4 (720x1280).
## Solo es una muestra de estilo para elegir dirección de arte; no se usa en el juego.

const W := 180
const H := 320

# Paleta limitada (estilo 16 bits)
const C := {
	"hud": Color("1a1420"), "line": Color("5a4030"), "text": Color("f4e6c8"), "dim": Color("a89a88"),
	"gold": Color("ffd84a"), "gold_d": Color("c8901e"), "gold_l": Color("fff6c0"),
	"gem": Color("7fe0ff"), "gem_d": Color("3a8ab8"),
	"sky0": Color("0b0e24"), "sky1": Color("1b1d3f"), "sky2": Color("3a2c52"), "sky3": Color("6b3e4f"), "sky4": Color("a0574a"),
	"sun": Color("f0c27a"), "sun_d": Color("d08850"), "star": Color("c8d0ff"),
	"frost": Color("b8c8d8"), "frost_d": Color("7f93a8"),
	"dark": Color("120c10"), "floor": Color("2a1e18"), "wood": Color("7a5434"), "wood_d": Color("4e3420"),
	"rail": Color("6b5a4a"), "lamp": Color("ffe08a"),
	"panel": Color("2a1e1a"), "row": Color("3a2a22"), "btn": Color("3fae5a"), "btn_d": Color("2a7a40"),
	"eye": Color("ff3a3a"),
}
const LAYERS := [  # [y inicial, oscuro, medio, claro]
	[72, Color("47301e"), Color("5a3a24"), Color("6e4a2e")],   # tierra
	[112, Color("3a3a46"), Color("4a4a58"), Color("5c5c6c")],  # roca
	[152, Color("1e1a36"), Color("2a2348"), Color("3a3060")],  # cristal
	[192, Color("3a120e"), Color("4a1a14"), Color("6a2418")],  # magma
]
const BAYER := [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

# Sprites: '.' transparente; cada letra es un color de SPRITE_COLORS
const SPRITE_COLORS := {
	"y": Color("f0b030"), "l": Color("fff6c0"), "s": Color("e8b090"), "b": Color("3a6ab8"), "B": Color("27477e"),
	"k": Color("2a2026"), "g": Color("9aa0aa"), "w": Color("7a5434"), "o": Color("ffd84a"), "O": Color("fff6c0"),
	"d": Color("c8901e"), "C": Color("c8f4ff"), "c": Color("7fe0ff"), "x": Color("3a8ab8"), "v": Color("b38cff"),
	"r": Color("c84030"), "G": Color("5c5c6c"),
}
const MINER := [
	"...yyy...",
	"..yyyyl..",
	"...sss...",
	"...sss..g",
	"..bbbbbgg",
	".s.bBb.w.",
	"...bbb...",
	"...b.b...",
	"..kk.kk..",
]
const DRILL := [
	"....yyyy.......",
	"...ylllyy......",
	"..yyyyyyyyGG...",
	"..yyyyyyyyGgg..",
	"..yyyyyyyyGgggg",
	"..yyyyyyyyGgg..",
	".kkkkkkkkkGG...",
	"kgkkgkkgkkk....",
	".kkkkkkkkk.....",
]
const CART := [
	"..o.Oo.o.",
	".odoooddo",
	"GGGGGGGGG",
	".GgggggG.",
	"..k...k..",
]
const NUGGET := [".o.", "oOo", ".d."]
const CRYSTAL := ["..C..", ".CCc.", ".Ccc.", ".Ccx.", ".ccx.", "..x.."]
const GEM := [".c.", "cCc", ".x."]

# Fuente 3x5 propia
const FONT := {
	"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
	".": ["000", "000", "000", "000", "010"], "+": ["000", "010", "111", "010", "000"],
	"/": ["001", "001", "010", "100", "100"], "K": ["101", "101", "110", "101", "101"],
	"O": ["010", "101", "101", "101", "010"], "R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"], "P": ["110", "101", "110", "100", "100"],
	"F": ["111", "100", "110", "100", "100"], "M": ["101", "111", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"], "C": ["011", "100", "100", "100", "011"],
	"X": ["101", "101", "010", "101", "101"], "T": ["111", "010", "010", "010", "010"],
	"A": ["010", "101", "111", "101", "101"], "L": ["100", "100", "100", "100", "111"],
	"D": ["110", "101", "101", "101", "110"], "E": ["111", "100", "110", "100", "111"],
	"N": ["110", "101", "101", "101", "101"], "G": ["011", "100", "101", "101", "011"],
	"U": ["101", "101", "101", "101", "111"], "J": ["001", "001", "001", "101", "010"],
	" ": ["000", "000", "000", "000", "000"],
}

var img: Image


func _ready() -> void:
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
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
	texture = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stretch_mode = TextureRect.STRETCH_SCALE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- utilidades --------------------------------------------------------------

func _h(x: int, y: int, s: int = 0) -> float:
	var n: int = (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			_px(x + i, y + j, c)


func _line(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		_px(x0, y0, c)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


func _sprite(rows: Array, x: int, y: int, flip := false) -> void:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if ch != ".":
				_px(x + (row.length() - 1 - i if flip else i), y + j, SPRITE_COLORS[ch])


func _text(s: String, x: int, y: int, c: Color, scale := 1) -> int:
	for ch in s:
		var g: Array = FONT.get(ch, FONT[" "])
		for j in 5:
			for i in 3:
				if g[j][i] == "1":
					_rect(x + i * scale, y + j * scale, scale, scale, c)
		x += 4 * scale
	return x


func _text_w(s: String, scale := 1) -> int:
	return s.length() * 4 * scale - scale


func _dither(x: int, y: int, t: float) -> bool:
	return t * 16.0 > BAYER[y % 4][x % 4]


func _layer_top(i: int, x: int) -> int:
	return LAYERS[i][0] + int(round(2.0 * sin(x * 0.15 + i * 1.7)))


# --- escena ------------------------------------------------------------------

func _sky() -> void:
	var bands := [C.sky0, C.sky1, C.sky2, C.sky3, C.sky4]
	for y in range(24, 72):
		var t := float(y - 24) / 48.0 * (bands.size() - 1)
		var i := int(t)
		for x in W:
			var c: Color = bands[i]
			if i + 1 < bands.size() and _dither(x, y, t - i):
				c = bands[i + 1]
			_px(x, y, c)
	for k in 26:  # estrellas
		var sx := int(_h(k, 1) * W)
		var sy := 25 + int(_h(k, 2) * 26)
		_px(sx, sy, C.star if _h(k, 3) > 0.4 else C.sky2)
	# el Sol, débil y moribundo
	var cx := 138
	var cy := 50
	for y in range(cy - 14, cy + 15):
		for x in range(cx - 14, cx + 15):
			var d := Vector2(x - cx, y - cy).length()
			if d <= 6.5:
				_px(x, y, C.sun if d < 5 else C.sun_d)
			elif d < 13 and _dither(x, y, (13.0 - d) / 13.0 * 0.5):
				_px(x, y, C.sky4)


func _strata() -> void:
	for x in W:
		for y in range(72, 252):
			var li := 0
			for i in LAYERS.size():
				if y >= _layer_top(i, x):
					li = i
			var L: Array = LAYERS[li]
			var blot := _h(x / 5, y / 4, li) * 0.7 + _h(x, y, 9) * 0.3
			var c: Color = L[2]
			if blot > 0.68:
				c = L[3]
			elif blot < 0.3:
				c = L[1]
			if y == _layer_top(li, x) and li > 0:
				c = L[3]
			_px(x, y, c)
	# vetas de oro en tierra y roca
	for k in 22:
		var gx := 6 + int(_h(k, 11) * 165)
		var gy := 76 + int(_h(k, 12) * 72)
		_sprite(NUGGET, gx, gy)
		if _h(k, 13) > 0.6:
			_px(gx + 3, gy - 1, C.gold_l)
	# cristales
	for k in 12:
		var cx := 4 + int(_h(k, 21) * 168)
		var cy := 156 + int(_h(k, 22) * 28)
		_sprite(CRYSTAL, cx, cy, _h(k, 23) > 0.5)
	# grietas de magma
	for row in [200, 224]:
		var y: int = row
		for x in W:
			if _h(x, row, 3) > 0.7:
				y = clampi(y + (1 if _h(x, row, 4) > 0.5 else -1), row - 3, row + 3)
			_px(x, y, Color("ff7a2a"))
			if _h(x, y, 5) > 0.75:
				_px(x, y - 1, Color("ffd04a"))


func _core() -> void:
	# "la Brasa": el corazón del planeta asomando abajo
	var cx := 96
	var cy := 272
	for y in range(222, 252):
		for x in W:
			var d := Vector2((x - cx) * 0.8, y - cy).length()
			var t := clampf(1.0 - (d - 22.0) / 26.0, 0.0, 1.0)
			if t <= 0.0:
				continue
			var c := Color("ff7a2a")
			if t > 0.85:
				c = Color("fff3b0")
			elif t > 0.6:
				c = Color("ffd04a")
			elif t > 0.35:
				c = Color("ffb040")
			if _dither(x, y, minf(t * 1.6, 1.0)):
				_px(x, y, c)


func _surface() -> void:
	for x in W:
		var y := 70 + int(round(sin(x * 0.2)))
		_px(x, y, C.frost)
		_px(x, y + 1, C.frost_d)
		for yy in range(y + 2, 72):
			_px(x, yy, C.frost_d)
	# castillete (torre de la mina)
	var wood: Color = C.wood_d
	_line(26, 70, 34, 42, wood)
	_line(43, 70, 35, 42, wood)
	_line(28, 62, 41, 62, wood)
	_line(30, 54, 39, 54, wood)
	_line(29, 62, 39, 54, wood)
	for a in 16:  # rueda
		var ang := a * TAU / 16.0
		_px(34 + int(round(cos(ang) * 4)), 42 + int(round(sin(ang) * 4)), C.rail)
	_px(34, 42, C.lamp)
	# caseta con luz
	_rect(50, 61, 18, 9, Color("3a2a2e"))
	_line(48, 61, 58, 55, Color("5a3a3a"))
	_line(69, 61, 59, 55, Color("5a3a3a"))
	_rect(54, 64, 3, 3, C.lamp)
	_rect(61, 64, 3, 3, C.lamp)


func _tunnel(y: int, x1: int) -> void:
	_rect(40, y, x1 - 40, 11, C.dark)
	_rect(40, y + 10, x1 - 40, 1, C.floor)
	for x in range(40, x1, 2):  # raíles
		_px(x, y + 9, C.rail)
	for x in range(48, x1 - 4, 22):  # entibado de madera
		_rect(x, y, 1, 10, C.wood)
		_rect(x - 2, y, 5, 1, C.wood)
		# lámpara con halo
		_px(x + 10, y + 2, C.lamp)
		for d in [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, 2)]:
			_px(x + 10 + d.x, y + 2 + d.y, Color("3a2a1a"))


func _shaft_and_tunnels() -> void:
	_rect(30, 66, 10, 170, C.dark)
	for y in range(66, 236):
		_px(31, y, C.rail)
		_px(38, y, C.rail)
		if y % 6 == 0:
			_line(31, y, 38, y, C.wood_d)
	# ascensor
	_rect(30, 118, 10, 13, Color("8a6a4a"))
	_rect(31, 119, 8, 11, Color("2a2026"))
	_sprite(MINER.slice(0, 5), 31, 121)
	_line(34, 66, 34, 117, C.rail)

	_tunnel(92, 152)
	_sprite(MINER, 62, 92)
	_sprite(CART, 82, 96)
	_sprite(MINER, 140, 92)
	_tunnel(132, 132)
	_sprite(DRILL, 112, 132)
	_tunnel(172, 122)
	_sprite(MINER, 76, 172)
	_sprite(MINER, 104, 172, true)
	_tunnel(212, 98)
	_sprite(MINER, 84, 212)


func _creature() -> void:
	# algo vive en las profundidades...
	for y in range(204, 222):
		for x in range(128, 156):
			var d := Vector2((x - 142) / 14.0, (y - 213) / 9.0).length()
			if d < 1.0 and _dither(x, y, 1.2 - d):
				_px(x, y, C.dark)
	_px(138, 212, C.eye)
	_px(139, 212, C.eye)
	_px(145, 212, C.eye)
	_px(146, 212, C.eye)
	_px(138, 213, Color("7a1a1a"))
	_px(146, 213, Color("7a1a1a"))


func _tap_effect() -> void:
	# toque sobre la pared: esquirlas y "+12"
	for k in 7:
		var a := k * TAU / 7.0
		_px(153 + int(cos(a) * (4 + k % 3)), 96 + int(sin(a) * (3 + k % 2)), C.gold if k % 2 == 0 else C.text)
	_text("+12", 146, 83, C.hud)
	_text("+12", 145, 82, C.gold)


func _depth_gauge() -> void:
	_rect(174, 74, 2, 176, Color("2a1e1a"))
	_rect(174, 74, 2, 66, C.gold_d)
	_px(172, 140, C.gold)
	_px(173, 139, C.gold)
	_px(173, 140, C.gold)
	_px(173, 141, C.gold)


func _hud() -> void:
	_rect(0, 0, W, 24, C.hud)
	_rect(0, 23, W, 1, C.line)
	# moneda
	for y in 9:
		for x in 9:
			var d := Vector2(x - 4, y - 4).length()
			if d < 4.6:
				_px(4 + x, 5 + y, C.gold if d < 3.2 else C.gold_d)
	_px(7, 7, C.gold_l)
	_text("12.5K", 17, 4, C.gold, 2)
	_text("+340/S", 17, 16, C.dim)
	_sprite(GEM, 146, 4)
	_text("120", 152, 4, C.gem)
	_text("PROF 1240M", 136, 16, C.dim)


func _panel() -> void:
	_rect(0, 252, W, 68, C.panel)
	_rect(0, 252, W, 1, C.line)
	var x := 6
	for t in ["GENERADORES", "MEJORAS", "LOGROS"]:
		var active: bool = t == "GENERADORES"
		var end := _text(t, x, 256, C.text if active else C.dim)
		if active:
			_rect(x, 262, end - x - 1, 1, C.gold)
		x = end + 8
	_row(266, MINER, "PICO", "X12", "+1.2/S", "250")
	_row(292, DRILL, "TALADRO", "X3", "+24/S", "4.1K")


func _row(y: int, icon: Array, name: String, count: String, rate: String, price: String) -> void:
	_rect(4, y, 172, 24, C.line)
	_rect(5, y + 1, 170, 22, C.row)
	_rect(7, y + 3, 18, 18, C.panel)
	var iw: int = icon[0].length()
	_sprite(icon, 7 + (18 - iw) / 2, y + 3 + (18 - icon.size()) / 2)
	var end := _text(name, 29, y + 5, C.text)
	_text(count, end + 3, y + 5, C.gold)
	_text(rate, 29, y + 13, C.dim)
	_rect(132, y + 4, 40, 16, C.btn_d)
	_rect(132, y + 4, 40, 14, C.btn)
	for yy in 5:
		for xx in 5:
			if Vector2(xx - 2, yy - 2).length() < 2.6:
				_px(137 + xx, y + 8 + yy, C.gold)
	_text(price, 145, y + 8, C.text)
