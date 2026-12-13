class_name SeleneGame
extends Control
## "El reflejo": el minijuego de Selene (la Luna de la Tierra), solo en la Noche de Selene.
## Se juega en el charco de plata de la superficie. Es un puzle de luz en pixel art: el rayo de la
## luna entra por arriba y hay que girar los espejos (tocándolos) para que pase por todos los
## cristales. Cada noche hay 3 reflejos; cada uno da geodas y deja ver un trozo más del recuerdo
## que Selene no puede decir con palabras (está condenada al silencio). El tercero lo completa
## (Workshop.solve_selene_puzzle). Las lunas de cada planeta tendrán su propio minijuego.
## La lógica del tablero está en Board (sin dibujo, para poder probarla).

signal done

const PX := 16          ## píxeles de arte por casilla (el tablero se dibuja a baja resolución)
const HUD_H := 230.0

var board: Board
var _sv: SubViewport
var _art: BoardArt
var _view: TextureRect
var _scale := 1
var _title: Label
var _hint: Label
var _memory: Label
var _next: Button
var _solved_at := -1.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("0b1020")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_sv = SubViewport.new()
	_sv.disable_3d = true
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sv.size = Vector2i(Board.COLS * PX + 8, Board.ROWS * PX + 24)
	add_child(_sv)
	_art = BoardArt.new()
	_art.game = self
	_sv.add_child(_art)
	_view = TextureRect.new()
	_view.texture = _sv.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel art: sin suavizar
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)

	_title = _label(34, Color("eef2ff"))
	_title.position = Vector2(0, 40)
	_hint = _label(20, Color("aab6d8"))
	_hint.position = Vector2(0, 92)
	_hint.text = tr("Toca los espejos para llevar la luz de la luna a todos los cristales.")
	_memory = _label(22, Color("dfe6ff"))
	var exit := _button(tr("Salir"), false)
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit.position = Vector2(-120, 150)
	exit.size = Vector2(100, 48)
	SafeTap.connect_tap(exit, func(): done.emit())
	_next = _button(tr("Siguiente reflejo"), true)
	_next.visible = false
	SafeTap.connect_tap(_next, _advance)
	resized.connect(_fit)
	_load_board()
	_fit.call_deferred()


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	var fill := Color("c8d4f0") if primary else Color(1, 1, 1, 0.12)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Styles.box(fill, fill, 14, 0, 18))
	var font := Color("0b1020") if primary else Color("eef2ff")
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, font)
	add_child(b)
	return b


## El reflejo de ahora (o, si ya se resolvieron los de esta noche, el último en calma).
func _load_board() -> void:
	var n := Workshop.selene_game_solved()
	var ed := Selene.edition(Saves.now())
	board = Board.generate(ed * 7 + mini(n, Workshop.SELENE_PUZZLES - 1) + 1, 3 + mini(n, 2))
	if Workshop.selene_game_left() == 0:
		board.solve_all()  # noche completada: el último reflejo, resuelto
	_solved_at = -1.0
	_next.visible = false
	_refresh_texts()


func _refresh_texts() -> void:
	var n := Workshop.selene_game_solved()
	var left := Workshop.selene_game_left()
	_title.text = tr("El reflejo de Selene") + "  ·  %d/%d" % [n, Workshop.SELENE_PUZZLES]
	if left == 0:
		_hint.text = tr("Esta noche ya no quedan reflejos. Vuelve en la próxima luna llena.")
	_memory.text = _memory_text(n)


## El recuerdo de esta noche, revelado por partes (un tercio por reflejo resuelto).
func _memory_text(solved: int) -> String:
	var text: String = tr(Workshop.SELENE_NIGHT[Workshop.selene_night_index()])
	var words := text.split(" ")
	var show := int(ceil(words.size() * float(solved) / Workshop.SELENE_PUZZLES))
	if solved == 0:
		return tr("Selene no puede hablar. Su recuerdo aparecerá en el agua, trozo a trozo.")
	var out := PackedStringArray()
	for i in words.size():
		out.append(words[i] if i < show else "·".repeat(clampi(words[i].length() / 2, 1, 4)))
	return "«%s»" % " ".join(out)


func _fit() -> void:
	var avail := Vector2(size.x - 40.0, size.y - HUD_H - 260.0)
	_scale = maxi(1, int(floor(minf(avail.x / _sv.size.x, avail.y / _sv.size.y))))
	_view.size = Vector2(_sv.size) * _scale
	_view.position = Vector2((size.x - _view.size.x) / 2.0, HUD_H)
	for l in [_title, _hint]:
		l.size.x = size.x
	_memory.position = Vector2(30, _view.position.y + _view.size.y + 20)
	_memory.size = Vector2(size.x - 60, 120)
	_next.size = Vector2(320, 64)
	_next.position = Vector2((size.x - 320) / 2.0, size.y - 110)


func _process(delta: float) -> void:
	_t += delta
	_art.t = _t
	_art.queue_redraw()
	if _solved_at >= 0.0 and _t - _solved_at > 0.8 and not _next.visible:
		_next.visible = true
		_next.text = tr("Siguiente reflejo") if Workshop.selene_game_left() > 0 else tr("Volver a la mina")


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION)
	if not pressed or board.solved() or Workshop.selene_game_left() == 0:
		return
	var local: Vector2 = (event.position - _view.position) / _scale - Vector2(4, 20)
	var c := Vector2i(int(floor(local.x / PX)), int(floor(local.y / PX)))
	if board.rotate(c):
		Feedback.tap()
		if board.solved():
			_on_solved()
		accept_event()


func _on_solved() -> void:
	var r := Workshop.solve_selene_puzzle()
	_solved_at = _t
	Feedback.achievement()
	_refresh_texts()
	if not r.is_empty():
		_hint.text = tr("¡Reflejo resuelto! +%d geodas") % int(r.geodes)
		if r.memory:
			_hint.text += "  ·  " + tr("Recuerdo de Selene completo")


func _advance() -> void:
	if Workshop.selene_game_left() > 0:
		_hint.text = tr("Toca los espejos para llevar la luz de la luna a todos los cristales.")
		_load_board()
	else:
		done.emit()


# =============================================================================

## El tablero: casillas vacías, rocas, espejos ("/" o "\") y cristales. El rayo entra por arriba
## en la columna 'entry' bajando, rebota en los espejos y se para en las rocas o en el borde.
class Board extends RefCounted:
	const COLS := 6
	const ROWS := 8
	enum { EMPTY, ROCK, SLASH, BACK, CRYSTAL }  ## SLASH = "/", BACK = "\"

	var cells: Array = []     ## ROWS x COLS
	var fixed: Dictionary = {}  ## espejos que no giran (decoración del charco)
	var entry := 2
	var _solution: Dictionary = {}

	static func generate(seed: int, mirrors: int) -> Board:
		var b := Board.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for attempt in 40:
			if b._try_build(rng, mirrors):
				return b
		b._fallback()
		return b

	func _blank() -> void:
		cells = []
		for y in ROWS:
			var row := []
			row.resize(COLS)
			row.fill(EMPTY)
			cells.append(row)
		_solution = {}
		fixed = {}

	## Construye un camino del rayo con 'mirrors' giros, pone espejos en los giros y cristales
	## por el camino; después desordena los espejos. Siempre tiene solución.
	func _try_build(rng: RandomNumberGenerator, mirrors: int) -> bool:
		_blank()
		entry = rng.randi_range(1, COLS - 2)
		var pos := Vector2i(entry, -1)
		var dir := Vector2i(0, 1)
		var path: Array = []
		var turns := 0
		var guard := 0
		while guard < 60:
			guard += 1
			var nxt := pos + dir
			if nxt.x < 0 or nxt.x >= COLS or nxt.y < 0 or nxt.y >= ROWS or path.has(nxt):
				break
			pos = nxt
			path.append(pos)
			var can_turn := turns < mirrors and path.size() >= 2 and rng.randf() < 0.45
			if can_turn:
				var options: Array = [Vector2i(dir.y, dir.x), Vector2i(-dir.y, -dir.x)]
				options.shuffle()
				for nd in options:
					var ahead: Vector2i = pos + nd
					if ahead.x >= 0 and ahead.x < COLS and ahead.y >= 0 and ahead.y < ROWS and not path.has(ahead):
						cells[pos.y][pos.x] = SLASH if Vector2i(-dir.y, -dir.x) == nd else BACK
						_solution[pos] = cells[pos.y][pos.x]
						dir = nd
						turns += 1
						break
		if turns < mirrors or path.size() < 6:
			return false
		# cristales: el final del camino y dos casillas sin espejo por el medio
		var free := path.filter(func(p): return not _solution.has(p))
		if free.size() < 3:
			return false
		var crystals: Array = [free[-1]]
		free.pop_back()
		free.shuffle()
		crystals.append(free[0])
		if mirrors >= 4:
			crystals.append(free[1])
		for c in crystals:
			cells[c.y][c.x] = CRYSTAL
		# rocas y espejos de adorno fuera del camino
		for k in 5 + mirrors:
			var p := Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, ROWS - 1))
			if not path.has(p) and cells[p.y][p.x] == EMPTY:
				cells[p.y][p.x] = ROCK if k % 3 != 0 else (SLASH if rng.randf() < 0.5 else BACK)
		# desordenar: al menos dos espejos del camino, girados
		var keys := _solution.keys()
		keys.shuffle()
		for i in keys.size():
			if i < 2 or rng.randf() < 0.5:
				var p: Vector2i = keys[i]
				cells[p.y][p.x] = BACK if cells[p.y][p.x] == SLASH else SLASH
		return not solved()

	func _fallback() -> void:  # por si acaso: un tablero mínimo, resoluble
		_blank()
		entry = 1
		cells[3][1] = SLASH
		cells[3][4] = BACK
		cells[7][4] = CRYSTAL
		_solution = {Vector2i(1, 3): BACK, Vector2i(4, 3): BACK}

	func kind(c: Vector2i) -> int:
		if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS:
			return ROCK
		return cells[c.y][c.x]

	## Gira un espejo. Devuelve false si ahí no hay espejo.
	func rotate(c: Vector2i) -> bool:
		var k := kind(c)
		if k != SLASH and k != BACK or fixed.has(c):
			return false
		cells[c.y][c.x] = BACK if k == SLASH else SLASH
		return true

	## Casillas por las que pasa el rayo, en orden.
	func trace() -> Array:
		var out: Array = []
		var pos := Vector2i(entry, -1)
		var dir := Vector2i(0, 1)
		for i in 80:
			pos += dir
			var k := kind(pos)
			if k == ROCK:
				break
			out.append(pos)
			if k == SLASH:
				dir = Vector2i(-dir.y, -dir.x)
			elif k == BACK:
				dir = Vector2i(dir.y, dir.x)
		return out

	func crystals() -> Array:
		var out: Array = []
		for y in ROWS:
			for x in COLS:
				if cells[y][x] == CRYSTAL:
					out.append(Vector2i(x, y))
		return out

	func lit() -> Array:
		var path := trace()
		return crystals().filter(func(c): return path.has(c))

	func solved() -> bool:
		return lit().size() == crystals().size()

	func solve_all() -> void:
		for p in _solution:
			cells[p.y][p.x] = _solution[p]


## El dibujo del tablero, a baja resolución (se escala sin suavizar): agua oscura, la luna arriba,
## rocas, espejos de plata, cristales y el rayo.
class BoardArt extends Node2D:
	var game: SeleneGame
	var t := 0.0

	func _draw() -> void:
		var b := game.board
		var px := SeleneGame.PX
		var o := Vector2(4, 20)
		var w := Board.COLS * px
		var h := Board.ROWS * px
		# la luna llena arriba, sobre la entrada del rayo
		var mx := o.x + (b.entry + 0.5) * px
		draw_rect(Rect2(mx - 6, 2, 12, 12), Color("eef2ff"))
		draw_rect(Rect2(mx - 8, 4, 16, 8), Color("eef2ff"))
		draw_rect(Rect2(mx - 3, 5, 3, 3), Color("c8d0e8"))
		# el agua (con ondas pixeladas)
		draw_rect(Rect2(o - Vector2(2, 2), Vector2(w + 4, h + 4)), Color("1a2440"))
		for y in Board.ROWS:
			for x in Board.COLS:
				var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
				var shade := 0.04 * sin(t * 1.5 + x * 0.9 + y * 1.3)
				draw_rect(r, Color(0.12 + shade, 0.16 + shade, 0.28 + shade))
				if (x + y + int(t * 2.0)) % 7 == 0:
					draw_rect(Rect2(r.position + Vector2(4, 9), Vector2(6, 1)), Color(0.5, 0.6, 0.8, 0.5))
		# el rayo
		var path := b.trace()
		var beam := Color(0.85, 0.9, 1.0, 0.75 + 0.2 * sin(t * 6.0))
		var prev := Vector2(mx, 14)
		for c in path:
			var p := o + (Vector2(c) + Vector2(0.5, 0.5)) * px
			_pixel_line(prev, p, beam)
			prev = p
		# casillas
		var lit := b.lit()
		for y in Board.ROWS:
			for x in Board.COLS:
				var c := Vector2i(x, y)
				var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
				match b.cells[y][x]:
					Board.ROCK:
						draw_rect(r.grow(-1), Color("3a3446"))
						draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(6, 3)), Color("5a5266"))
					Board.SLASH, Board.BACK:
						_mirror(r, b.cells[y][x] == Board.SLASH)
					Board.CRYSTAL:
						var on := lit.has(c)
						var col := Color("bfe8ff") if on else Color("7a8ab0")
						if on:
							draw_rect(r.grow(1), Color(0.75, 0.9, 1.0, 0.35 + 0.25 * sin(t * 5.0 + x)))
						draw_rect(Rect2(r.position + Vector2(6, 2), Vector2(4, 12)), col)
						draw_rect(Rect2(r.position + Vector2(4, 5), Vector2(8, 6)), col)
						draw_rect(Rect2(r.position + Vector2(7, 3), Vector2(1, 4)), Color.WHITE if on else Color("6a7a98"))

	## Espejo de plata en diagonal ("/" o "\"), hecho de píxeles.
	func _mirror(r: Rect2, slash: bool) -> void:
		draw_rect(r.grow(-1), Color(0.2, 0.24, 0.36))
		for i in 12:
			var x := 2 + i
			var y := (13 - i) if slash else (2 + i)
			draw_rect(Rect2(r.position + Vector2(x, y), Vector2(2, 2)), Color("dfe6ff"))

	## Línea de píxeles (sin antialiasing) para el rayo.
	func _pixel_line(a: Vector2, b: Vector2, col: Color) -> void:
		var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for i in steps + 1:
			var p := a.lerp(b, float(i) / maxf(steps, 1))
			draw_rect(Rect2(p.floor() - Vector2(1, 1), Vector2(2, 2)), col)
