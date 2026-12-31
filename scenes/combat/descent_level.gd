class_name DescentLevel
extends Control
## Pantalla de la bajada (niveles 1 a 4). La lógica está en DescentRun; aquí se dibuja y se controla.
##   - Mapa de rutas: tocas la siguiente sala.
##   - Sala por turnos: tocas una casilla y la excavadora cava o se mueve una hacia allí. Nada se mueve
##     hasta que tocas. Abajo, el calor y las herramientas (esperar, el pico de Bram, la dinamita de Nita).
##   - Bloques y fondo: SubViewport + filtro del planeta. Tesoros, peligros, excavadora e interfaz: encima.
## En el PC: flechas para cavar/moverse y espacio para esperar.

signal done  ## el jugador cerró los resultados: volver a la mina

const HUD_H := 150.0
const BAR_H := 212.0

var level := 1
var run: DescentRun
var planet: Dictionary
var gold_per_unit := 10.0
var paused := false
var cell_size := 90.0
var _particles: Array = []   ## {p, v, life, c}
var _floaters: Array = []    ## {p, text, age, c}
var _flash := 0.0
var _shake := 0.0
var _bump := 0.0             ## la excavadora da un empujón al golpear
var _sv: SubViewport
var _world: DescentWorld
var _view: TextureRect
var _over: DescentOverlay
var _wait_btn: Button
var _pick_btn: Button
var _dyn_btn: Button
var _finished := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	planet = Planets.by_id(Themes.current.get("planet", ""))
	gold_per_unit = Combat.gold_per_nugget()
	if run == null:
		run = DescentRun.new(Combat.power(), Combat.hearts(), Combat.shields(), 0, level)
		run.setup_from_workshop()
	run.collected.connect(_on_collected)
	run.dug.connect(_on_dug)
	run.tapped.connect(func(c: Vector2i, _k: int):
		_bump = 1.0
		_burst(c, Color("8a7060"), 3)
		Feedback.dig())
	run.hit.connect(_on_hit)
	run.finished.connect(_on_finished)
	run.cage_freed.connect(func(c: Vector2i):
		_float(c, tr("¡Liberado!"), Color("ffd060"))
		_burst(c, Color("ffd060"), 14)
		Feedback.rescue())
	run.geode_lost.connect(func(c: Vector2i):
		_float(c, tr("-1 geoda"), Color("ff7a6a"))
		_burst(c, Color("8fe6ff"), 8))
	run.geode_cracked.connect(func(c: Vector2i):
		_float(c, tr("¡Agrietada por el calor!"), Color("ff9a6a"))
		_burst(c, Color("8fe6ff"), 6))
	run.overheated.connect(func(c: Vector2i):
		_float(c, tr("¡Recalentada!"), Color("ff5a3a"))
		_burst(c, Color("ff8a20"), 14))
	run.root_killed.connect(func(c: Vector2i):
		_float(c, tr("¡Raíz cortada!"), Color("c8e6a0"))
		_burst(c, Color("2a1a10"), 8)
		Feedback.dig())
	run.blast.connect(func(c: Vector2i):
		_shake = 18.0
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				_burst(c + Vector2i(dx, dy), Color("ffb040"), 6)
		Feedback.quake())
	run.fall_landed.connect(func(c: Vector2i):
		_shake = maxf(_shake, 6.0)
		_burst(c, Color("a8e0f8") if level == 3 else Color("8a7060"), 6))
	run.forged.connect(func():
		_float_at(Vector2(size.x / 2.0, size.y / 2.0), tr("Fragua: calor a cero y +1 corazón"), Color("ffb070"))
		Feedback.rescue())
	run.room_started.connect(func(_k: String):
		_floaters.clear()
		_particles.clear())
	run.room_cleared.connect(func(kind: String):
		_floaters.clear()
		_particles.clear()
		if kind != "camara":
			_float_at(Vector2(size.x / 2.0, size.y / 2.0), tr("¡Sala superada!"), Color("ffd060")))

	var bg := ColorRect.new()
	bg.color = Color("1a100c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_sv = SubViewport.new()
	_sv.disable_3d = true
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	_world = DescentWorld.new()
	_world.lv = self
	_world.p = planet
	_sv.add_child(_world)
	_view = TextureRect.new()
	_view.texture = _sv.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.material = PlanetShaders.make(planet.style, _sv.get_texture())
	add_child(_view)
	_over = DescentOverlay.new()
	_over.lv = self
	_over.p = planet
	add_child(_over)

	var exit := _small_button(tr("Salir"))
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit.position = Vector2(-110, 96)
	exit.size = Vector2(94, 44)
	exit.pressed.connect(_ask_exit)
	add_child(exit)
	_wait_btn = _tool_button(Color("4a6a8a"))
	_wait_btn.pressed.connect(func(): _act(func(): return run.wait()))
	_pick_btn = _tool_button(Color("8a6a3a"))
	_pick_btn.pressed.connect(func():
		if run.pick_armed:
			run.pick_armed = false
		else:
			run.arm_pick())
	_dyn_btn = _tool_button(Color("8a3a2a"))
	_dyn_btn.pressed.connect(func(): _act(func(): return run.dynamite()))
	resized.connect(_fit)
	_fit()
	if Briefing.pending(level):  # la primera vez: el encargo de la cuadrilla (el nivel espera)
		paused = true
		var b := Briefing.new()
		b.level = level
		b.closed.connect(func(): paused = false)
		add_child(b)


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", Styles.box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.1), 14, 0, 16))
	b.add_theme_stylebox_override("pressed", Styles.box(Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.2), 14, 0, 16))
	return b


func _tool_button(col: Color) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	for st in ["normal", "hover"]:
		b.add_theme_stylebox_override(st, Styles.box(col, col.lightened(0.25), 16, 2, 10))
	b.add_theme_stylebox_override("pressed", Styles.box(col.lightened(0.2), Color.WHITE, 16, 2, 10))
	b.add_theme_stylebox_override("disabled", Styles.box(col.darkened(0.5), col.darkened(0.3), 16, 2, 10))
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, Color("fbf1dc"))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	add_child(b)
	return b


func _exit_tree() -> void:
	if _view:
		_view.material = null


func _fit() -> void:
	if _sv == null:
		return
	var f := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.5)
	_sv.size = Vector2i(ceili(size.x * f), ceili(size.y * f))
	_world.scale = Vector2(f, f)
	_view.size = size
	cell_size = floorf(minf((size.x - 24.0) / DescentRun.COLS, (size.y - HUD_H - BAR_H - 24.0) / DescentRun.ROWS))
	var bw := (size.x - 40.0 - 24.0) / 3.0
	var y := size.y - 92.0
	for i in 3:
		var b: Button = [_wait_btn, _pick_btn, _dyn_btn][i]
		b.position = Vector2(20.0 + i * (bw + 12.0), y)
		b.size = Vector2(bw, 76)


# --- Geometría ------------------------------------------------------------------------

func grid_origin() -> Vector2:
	var avail := size.y - HUD_H - BAR_H
	return Vector2((size.x - DescentRun.COLS * cell_size) / 2.0, HUD_H + (avail - DescentRun.ROWS * cell_size) / 2.0)


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(grid_origin() + Vector2(c) * cell_size, Vector2(cell_size, cell_size))


func cell_center(c: Vector2) -> Vector2:
	return grid_origin() + (c + Vector2(0.5, 0.5)) * cell_size


func cell_at(pos: Vector2) -> Vector2i:
	var q := (pos - grid_origin()) / cell_size
	var c := Vector2i(floori(q.x), floori(q.y))
	return c if run.in_room(c) else Vector2i(-1, -1)


func bar_top() -> float:
	return size.y - BAR_H


## Centro de una sala del mapa (paso i, sala k). El paso -1 es la entrada.
func node_pos(i: int, k: int) -> Vector2:
	var top := HUD_H + 70.0
	var bottom := bar_top() - 70.0
	var dy := (bottom - top) / maxf(1.0, run.steps())
	var y := top + (i + 1) * dy
	if i < 0:
		return Vector2(size.x / 2.0, top)
	var m: int = run.layers[i].size()
	var spacing := minf(220.0, (size.x - 140.0) / maxf(1.0, m - 1))
	return Vector2(size.x / 2.0 + (k - (m - 1) / 2.0) * spacing, y)


func node_at(pos: Vector2) -> int:
	if run.step_i >= run.steps():
		return -1
	for k in run.layers[run.step_i].size():
		if node_pos(run.step_i, k).distance_to(pos) < 80.0:
			return k
	return -1


# --- Bucle -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	run.time += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	_shake = maxf(0.0, _shake - delta * 25.0)
	_bump = maxf(0.0, _bump - delta * 6.0)
	var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_view.position = off
	_over.position = off
	for pt in _particles:
		pt.v = pt.v + Vector2(0, 1400.0 * delta)
		pt.p = pt.p + pt.v * delta
		pt.life -= delta
	_particles = _particles.filter(func(pt): return pt.life > 0.0)
	for f in _floaters:
		f.age += delta
		f.p = f.p + Vector2(0, -60.0 * delta)
	_floaters = _floaters.filter(func(f): return f.age < 1.4)
	var in_room := run.state == "room" and not _finished
	for b in [_wait_btn, _pick_btn, _dyn_btn]:
		b.visible = in_room
	if in_room:
		_wait_btn.text = tr("Esperar") + "\n" + tr("enfría %d") % roundi(run.wait_cool() + DescentRun.COOL_TURN)
		_pick_btn.text = (tr("¡Pico listo!") if run.pick_armed else tr("Pico de Bram")) + "\n×%d" % run.pick_uses
		_pick_btn.disabled = run.pick_uses <= 0 and not run.pick_armed
		_dyn_btn.text = tr("Dinamita de Nita") + "\n×%d" % run.dyn_uses
		_dyn_btn.disabled = run.dyn_uses <= 0
	_world.queue_redraw()
	_over.queue_redraw()


# --- Controles ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if paused or _finished:
		return
	if run.state == "room":
		for pair in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_down", Vector2i.DOWN], ["ui_up", Vector2i.UP]]:
			if event.is_action_pressed(pair[0]):
				var to: Vector2i = run.player + pair[1]
				_act(func(): return run.act(to))
				return
		if event.is_action_pressed("ui_accept"):
			_act(func(): return run.wait())
			return
	var pos := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = event.position
	if pos.x < 0.0:
		return
	tap(get_global_transform().affine_inverse() * pos)


## Un toque en la pantalla (en coordenadas locales): elige sala en el mapa o actúa en la sala.
func tap(local: Vector2) -> void:
	if paused or _finished or local.y < HUD_H or local.y > bar_top():
		return
	if run.state == "map":
		var k := node_at(local)
		if k >= 0 and run.choose(k):
			Feedback.tap()
		return
	if run.state == "room":
		var c := cell_at(local)
		if c.x >= 0:
			_act(func(): return run.act(c))


func _act(f: Callable) -> void:
	if paused or _finished:
		return
	f.call()


func _ask_exit() -> void:
	paused = true
	var confirm := ConfirmPopup.create(tr("¿Volver a la superficie? Te llevas lo que hayas encontrado."), tr("Salir"), _abandon)
	confirm.closed.connect(func(): paused = false)
	add_child(confirm)


## Volver por tu cuenta (no cuenta como superado, pero te llevas el botín).
func _abandon() -> void:
	run.retreat()


# --- Efectos -----------------------------------------------------------------------------

func _burst(c: Vector2i, col: Color, n := 8) -> void:
	var at := cell_center(Vector2(c))
	for i in n:
		_particles.append({"p": at, "v": Vector2(randf_range(-260, 260), randf_range(-520, -120)), "life": 0.6, "c": col})


func _float(c: Vector2i, text: String, col: Color) -> void:
	_float_at(cell_center(Vector2(c)) - Vector2(0, cell_size * 0.4), text, col)


func _float_at(p: Vector2, text: String, col: Color) -> void:
	_floaters.append({"p": p, "text": text, "age": 0.0, "c": col})


func _on_dug(c: Vector2i, kind: int) -> void:
	_bump = 1.0
	_burst(c, Color(planet.layers[run.layer_now()][2]) if kind != DescentRun.ROCK else Color("8a7060"), 6)
	Feedback.dig()


func _on_collected(c: Vector2i, kind: int, units: float) -> void:
	Feedback.pickup(kind == DescentRun.GEODE)
	if kind == DescentRun.GEODE:
		_float(c, tr("+1 geoda"), Color("8fe6ff"))
		_burst(c, Color("8fe6ff"), 10)
	else:
		_float(c, "+" + NumberFormat.format(units * gold_per_unit), MinePainter.GOLD)
		_burst(c, MinePainter.GOLD, 10)


func _on_hit(_c: Vector2i, absorbed: bool) -> void:
	_flash = 0.6 if not absorbed else 0.3
	_shake = 14.0
	Feedback.hurt(absorbed)


## Pista de abajo: lo más urgente primero.
func hint() -> String:
	if run.state == "map":
		if run.step_i == 0:
			return tr("Elige por dónde bajar. Cada sala tiene su premio; la fragua enfría y cura.")
		return tr("Elige la siguiente sala. Las líneas marcan por dónde se puede seguir.")
	if run.state != "room":
		return ""
	var hf := run.heat_frac()
	if hf >= 0.85:
		return tr("¡Casi se atasca! Pulsa Esperar o muévete por el túnel para enfriar.")
	if run.pick_armed:
		return tr("Pico listo: el próximo bloque se rompe de un golpe y sin calor.")
	if run.heat >= run.hot_at():
		return tr("Muy caliente: una geoda cavada ahora se agrieta. Enfría antes.")
	if run.step_i == 0 and run.turn < 4:
		match level:
			1:
				return tr("Toca a los lados o debajo de la excavadora para cavar. No se puede subir: elige bien. Nada se mueve hasta que tocas.")
			2:
				return tr("Los Hundidos patrullan su galería: la flecha dice hacia dónde irán. Que no te toquen.")
			3:
				return tr("Los cristales caen por la columna marcada cuando su número llega a 0. Apártate.")
			4:
				return tr("El magma se extiende por tus túneles y calienta lo que toca.")
	if not run.roots.is_empty() and run.turns_total < 16:
		return tr("Las raíces avanzan hacia ti: el número son los turnos que les faltan. Tócalas para cortarlas.")
	if not run.falls.is_empty() and run.falls.any(func(f): return f.col == run.player.x):
		return tr("¡Va a caer algo por tu columna! Apártate antes de que llegue a 0.")
	return tr("Cada golpe calienta (la roca más). Llega a la última fila para salir.")


func _on_finished(_won: bool) -> void:
	if _finished:
		return
	_finished = true
	var r := run.rewards(gold_per_unit)
	if Workshop.elva_freed:  # tras Gea, los que encuentras se liberan allí mismo
		r.found = Workshop.free_found(r.cages)
	else:
		Workshop.add_key_credit(r.cages * DescentRun.CAGE_CREDIT)  # nivel 2: rescates que adelantan la llave
	r.selene = Selene.is_night(Saves.now())
	if r.selene:  # Noche de Selene: geodas x2
		r.geodes *= Selene.GEODE_MULT
	var record: int = Combat.best_depth.get(level, 0)
	r.vein = Combat.finish(level, r.won, 0.0, r.geodes, r.depth)  # el oro se cobra en los resultados (x1/x2/x4)
	var rumbo := Workshop.rumbo_geodes(level, r.won)  # Irene: con los minerales de aquí ya encontrados, vetas
	r.mineral = Workshop.roll_mineral(level, r.won)  # colección: quizá un mineral nuevo
	if rumbo > 0:
		Combat.geodes += rumbo
		Combat.changed.emit()
		r.rumbo = rumbo
	Saves.save_game()
	Feedback.result(r.won)
	var results := DescentResults.new()
	results.data = r
	results.previous_record = record
	results.closed.connect(func(): done.emit())
	add_child(results)


# =============================================================================
# Bloques y fondo (pasan por el filtro del planeta)

class DescentWorld extends MinePainter:
	var lv: DescentLevel

	func _draw() -> void:
		var run := lv.run
		var li := run.layer_now()
		vgrad(Rect2(0, 0, lv.size.x, lv.size.y), Color(p.layers[li][1]).darkened(0.45), Color(p.layers[mini(3, li + 1)][1]).darkened(0.6))
		if run.state == "map" or run.grid.is_empty():
			return
		var o := lv.grid_origin()
		var cs := lv.cell_size
		draw_rect(Rect2(o - Vector2(8, 8), Vector2(DescentRun.COLS, DescentRun.ROWS) * cs + Vector2(16, 16)), Color("120a08"))
		for y in DescentRun.ROWS:
			for x in DescentRun.COLS:
				var c := Vector2i(x, y)
				var r := lv.cell_rect(c)
				if y == DescentRun.ROWS - 1:
					_exit_cell(r, run.is_last_room())
					continue
				if not run.visible(c):
					_fog(r, x, y, li)
					continue
				_block(r, run.cell(c), x, y, li)

	func _fog(r: Rect2, col: int, row: int, li: int) -> void:
		var base := Color(p.layers[li][0]).darkened(0.65)
		draw_rect(r.grow(-2), base)
		draw_circle(r.position + Vector2(r.size.x * (0.3 + hash01(col, row) * 0.4), r.size.y * 0.5), 4, base.darkened(0.3), true, -1, true)

	func _exit_cell(r: Rect2, chamber: bool) -> void:
		if chamber:  # la cámara: grecas de la Orden
			draw_rect(r, Color("f0c090"))
			draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.42, r.size.x, 5), Color("1a0e08"))
			return
		draw_rect(r, Color("1a100c"))
		poly([Vector2(-12, -8), Vector2(12, -8), Vector2(0, 8)], Color(1, 0.85, 0.5, 0.35), r.get_center())

	func _block(r: Rect2, kind: int, col: int, row: int, li: int) -> void:
		if kind == DescentRun.EMPTY or kind == DescentRun.LAVA or kind == DescentRun.CAGE:
			draw_rect(r, Color("1a100c"))  # el magma y las jaulas se dibujan encima, sin filtro
			return
		var base := Color(p.layers[li][0])
		match kind:
			DescentRun.ROCK:
				base = Color("8a7060")
			DescentRun.BASALT:
				base = Color("2a2228")
			DescentRun.GEODE:
				base = Color("7a6a70")
		var inner := r.grow(-2)
		var s := r.size.x / 80.0
		draw_rect(inner, base)
		draw_line(inner.position + Vector2(2, 2), Vector2(inner.end.x - 2, inner.position.y + 2), base.lightened(0.25), 4)
		draw_line(Vector2(inner.position.x + 2, inner.end.y - 2), inner.end - Vector2(2, 2), base.darkened(0.3), 4)
		var c := r.get_center()
		match kind:
			DescentRun.DIRT:
				for k in 3:
					draw_circle(r.position + Vector2(14 + hash01(col, row, k) * 52, 14 + hash01(row, col, k) * 52) * s, (3 + k) * s, base.darkened(0.2), true, -1, true)
			DescentRun.ROCK:
				draw_polyline(PackedVector2Array([c + Vector2(-20, -24) * s, c, c + Vector2(-8, 16) * s, c + Vector2(16, 28) * s]), Color("3a2418"), 4, true)
			DescentRun.GOLD, DescentRun.GEODE, DescentRun.CRYSTAL:
				draw_circle(c, 24 * s, base.darkened(0.45), true, -1, true)  # hueco: el tesoro lo dibuja DescentOverlay
			DescentRun.BASALT:
				for k in 3:
					draw_arc(c, (10 + k * 9) * s, 0, TAU, 6, Color("4a3a40"), 3)


# =============================================================================
# Mapa, tesoros, peligros, excavadora e interfaz (sin filtro)

class DescentOverlay extends MinePainter:
	var lv: DescentLevel
	var font := ThemeDB.fallback_font

	func txt(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
		if outline > 0:
			draw_string_outline(font, pos, s, align, width, size, outline, Color(0.06, 0.03, 0.03, 0.9))
		draw_string(font, pos, s, align, width, size, col)

	func heart(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c + Vector2(-r * 0.48, -r * 0.2), r * 0.55, col, true, -1, true)
		draw_circle(c + Vector2(r * 0.48, -r * 0.2), r * 0.55, col, true, -1, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.02, -r * 0.05), c + Vector2(r * 1.02, -r * 0.05), c + Vector2(0, r)]), col)

	func _draw() -> void:
		var run := lv.run
		var w := lv.size.x
		var h := lv.size.y
		if run.state == "map":
			_map()
		elif not run.grid.is_empty():
			_room()
		for pt in lv._particles:
			draw_rect(Rect2(pt.p - Vector2(4, 4), Vector2(8, 8)), Color(pt.c, clampf(pt.life * 2.0, 0.0, 1.0)))
		for f in lv._floaters:
			var a: float = clampf(1.4 - f.age, 0.0, 1.0)
			txt(f.p - Vector2(200, 0), f.text, 28, Color(f.c, a), HORIZONTAL_ALIGNMENT_CENTER, 400, 6)
		if lv._flash > 0.0:
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.05, lv._flash * 0.35))
		_hud()
		_bar()

	# --- Mapa de rutas ------------------------------------------------------------

	func _map() -> void:
		var run := lv.run
		# líneas: las ya recorridas en oro; las posibles, tenues
		for i in run.steps():
			for k in run.layers[i].size():
				var to := lv.node_pos(i, k)
				var prev_n: int = 1 if i == 0 else run.layers[i - 1].size()
				for j in prev_n:
					if i > 0 and not run.linked(i, j, k):
						continue
					var from := lv.node_pos(i - 1, j)
					var walked: bool = i < run.path.size() and run.path[i] == k and (i == 0 or run.path[i - 1] == j)
					var open: bool = i == run.step_i and run.reachable(k) and (i == 0 or j == run.node)
					var col := Color(1.0, 0.82, 0.4, 0.95) if walked else Color(1, 1, 1, 0.55) if open else Color(1, 1, 1, 0.14)
					draw_line(from, to, col, 6.0 if walked or open else 3.0, true)
		_map_node(lv.node_pos(-1, 0), "entrada", false, true, false)
		for i in run.steps():
			for k in run.layers[i].size():
				var done: bool = i < run.path.size() and run.path[i] == k
				var can: bool = i == run.step_i and run.reachable(k)
				_map_node(lv.node_pos(i, k), run.layers[i][k], can, done, i < run.step_i and not done)
		# la excavadora, donde estás
		var here := lv.node_pos(-1, 0) if run.node < 0 else lv.node_pos(run.step_i - 1, run.node)
		_drill(here + Vector2(56, -30), Vector2(0, 1), 0.55, false)

	func _map_node(c: Vector2, kind: String, can: bool, done: bool, past: bool) -> void:
		var r := 44.0
		var col := Color("ffd060") if done else Color.WHITE
		if can:
			var pulse := 0.5 + 0.5 * sin(lv.run.time * 5.0)
			glow(c, 80 + 10 * pulse, Color(1.0, 0.85, 0.4, 0.35), 4)
		draw_circle(c, r, Color("2a1c14") if not past else Color("1a1410"), true, -1, true)
		draw_arc(c, r, 0, TAU, 40, col if (can or done) else Color(1, 1, 1, 0.25), 4 if can else 3, true)
		_icon(kind, c, 1.0 if not past else 0.4)
		if kind == "entrada":
			return
		var info: Dictionary = DescentRun.ROOMS.get(kind, {})
		var a := 1.0 if (can or done) else 0.5 if not past else 0.3
		txt(Vector2(c.x - 110, c.y + r + 24), tr(info.get("name", kind)), 20, Color(1, 0.95, 0.85, a), HORIZONTAL_ALIGNMENT_CENTER, 220, 5)
		if can:
			txt(Vector2(c.x - 110, c.y + r + 46), tr(info.get("desc", "")), 16, Color(0.85, 0.8, 0.7, a), HORIZONTAL_ALIGNMENT_CENTER, 220, 4)

	func _icon(kind: String, c: Vector2, a: float) -> void:
		match kind:
			"geodas":
				draw_circle(c, 18, Color(0.23, 0.16, 0.28, a), true, -1, true)
				for k in 6:
					var an := k * TAU / 6.0
					poly([Vector2.ZERO, Vector2(cos(an - 0.4), sin(an - 0.4)) * 16, Vector2(cos(an + 0.4), sin(an + 0.4)) * 16], Color(0.56, 0.9, 1.0, a), c)
			"veta":
				blob(c + Vector2(-6, 4), 14, Color(GOLD_D, a), 6, 3)
				blob(c + Vector2(-8, 2), 10, Color(GOLD, a), 6, 7)
				blob(c + Vector2(12, -10), 7, Color(GOLD, a), 5, 1)
			"derrumbe":
				draw_circle(c + Vector2(0, -6), 16, Color(0.55, 0.44, 0.38, a), true, -1, true)
				for k in 3:
					draw_line(c + Vector2(-12 + k * 12, 14), c + Vector2(-12 + k * 12, 24), Color(1, 0.4, 0.3, a), 3, true)
			"fragua":
				poly([Vector2(-14, 14), Vector2(14, 14), Vector2(10, 0), Vector2(0, -20), Vector2(-10, 0)], Color(1.0, 0.55, 0.15, a), c)
				poly([Vector2(-6, 14), Vector2(6, 14), Vector2(0, -6)], Color(1.0, 0.85, 0.4, a), c)
			"jaula":
				draw_circle(c + Vector2(0, -6), 9, Color(0.66, 0.47, 0.22, a), true, -1, true)
				draw_rect(Rect2(c.x - 8, c.y + 2, 16, 16), Color(0.35, 0.31, 0.28, a))
				for k in 4:
					draw_line(c + Vector2(-15 + k * 10, -20), c + Vector2(-15 + k * 10, 20), Color(0.23, 0.16, 0.06, a), 4, true)
			"camara":
				draw_rect(Rect2(c.x - 22, c.y - 16, 44, 32), Color(0.94, 0.75, 0.56, a))
				draw_polyline(PackedVector2Array([c + Vector2(-18, 8), c + Vector2(-18, -8), c + Vector2(-4, -8), c + Vector2(-4, 4), c + Vector2(6, 4), c + Vector2(6, -8), c + Vector2(18, -8)]), Color(0.1, 0.05, 0.03, a), 3, true)
			"entrada":
				poly([Vector2(-14, -8), Vector2(14, -8), Vector2(0, 12)], Color(1, 1, 1, 0.8 * a), c)

	# --- Sala --------------------------------------------------------------------------

	func _room() -> void:
		var run := lv.run
		var cs := lv.cell_size
		var s := cs / 80.0
		# avisos de caída: la columna entera
		for f in run.falls:
			var top := lv.cell_rect(Vector2i(f.col, 0))
			var urgent: bool = f.t <= 1
			var pulse := 0.5 + 0.5 * sin(run.time * (16.0 if urgent else 5.0))
			box(Rect2(top.position.x + 3, top.position.y, cs - 6, cs * (DescentRun.ROWS - 1)), Color(1, 0.15, 0.1, (0.16 if urgent else 0.07) + 0.1 * pulse), 12,
				Color(1, 0.3, 0.2, 0.9 if urgent else 0.45), 3)
			_badge(top.get_center() + Vector2(0, -cs * 0.1), str(f.t), Color("ff3a2a") if urgent else Color("ff9a5a"), 1.3 * s)
		for y in DescentRun.ROWS - 1:
			for x in DescentRun.COLS:
				var c := Vector2i(x, y)
				if not run.visible(c):
					continue
				var k := run.cell(c)
				var q := lv.cell_center(Vector2(c))
				match k:
					DescentRun.LAVA:
						_lava(c, run.time)
					DescentRun.CAGE:
						_cage(q, run.time, s)
					DescentRun.GOLD:
						var tw := 0.5 + 0.5 * sin(run.time * 3.0 + x * 1.7 + y)
						blob(q + Vector2(-6, 4) * s, 14 * s, GOLD_D, 6, x + y)
						blob(q + Vector2(-8, 2) * s, 10 * s, GOLD, 6, x * 7 + y)
						blob(q + Vector2(14, -12) * s, 7 * s, GOLD, 5, y)
						sparkle(q + Vector2(10, -14) * s, 10 * s * tw)
					DescentRun.CRYSTAL:
						glow(q, 34 * s, Color(0.6, 0.9, 1.0, 0.5), 4)
						poly([Vector2(0, -24), Vector2(13, 0), Vector2(0, 24), Vector2(-13, 0)], Color("c8f4ff"), q, s)
						poly([Vector2(0, -24), Vector2(13, 0), Vector2(0, 24)], Color("6fb8e8"), q, s)
					DescentRun.GEODE:
						var hot := run.heat >= run.hot_at()
						var tw2 := 0.5 + 0.5 * sin(run.time * 3.0 + x + y)
						glow(q, 36 * s, Color(1.0, 0.5, 0.3, 0.5) if hot else Color(0.6, 1.0, 1.0, 0.4 + 0.3 * tw2), 4)
						draw_circle(q, 20 * s, Color("3a2a48"), true, -1, true)
						for kk in 6:
							var an := kk * TAU / 6.0
							poly([Vector2.ZERO, Vector2(cos(an - 0.4), sin(an - 0.4)) * 17, Vector2(cos(an + 0.4), sin(an + 0.4)) * 17], Color("8fe6ff"), q, s)
				# golpes que faltan: en los bloques duros (o ya empezados)
				if DescentRun.HP.has(k) and k != DescentRun.DIRT and k != DescentRun.GOLD:
					var left := run.taps_left(c)
					if left > 1 or run._hp.has(c):
						_cracks(lv.cell_rect(c), c, k, left)
		for c: Vector2i in run.lava_next:
			var rr := lv.cell_rect(c).grow(-6)
			box(rr, Color(1, 0.4, 0.1, 0.12 + 0.1 * sin(run.time * 8.0)), 10, Color("ff7a20"), 3)
		_actionable()
		for rt in run.roots:
			if run.visible(rt.pos):
				_root(rt)
		for k in run.sunken:
			if run.visible(k.pos):
				_sunken(k)
		_drill(lv.cell_center(Vector2(run.player)) + Vector2(run.facing) * lv._bump * 8.0 * s, Vector2(run.facing), s, true)

	## Las casillas que se pueden tocar (junto a la excavadora): un marco suave.
	func _actionable() -> void:
		var run := lv.run
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
			var n: Vector2i = run.player + d
			if run.can_act(n):
				var r := lv.cell_rect(n).grow(-4)
				box(r, Color(1, 1, 1, 0.06), 12, Color(1, 0.95, 0.75, 0.55 + 0.2 * sin(run.time * 4.0)), 3)

	func _cracks(r: Rect2, c: Vector2i, _kind: int, left: int) -> void:
		var started := lv.run._hp.has(c)
		if started:
			for k in 4:
				var a := r.position + Vector2(hash01(k, c.x, 1) * 0.6 + 0.2, hash01(k, c.y, 2) * 0.6 + 0.2) * r.size
				draw_polyline(PackedVector2Array([a, a + Vector2(14, 10), a + Vector2(8, 24)]), Color("1a100c"), 3, true)
		var at := r.position + Vector2(r.size.x - 16, 18)
		draw_circle(at, 13, Color(0, 0, 0, 0.55), true, -1, true)
		txt(at + Vector2(-13, 7), str(left), 18, Color("fbf1dc"), HORIZONTAL_ALIGNMENT_CENTER, 26)

	func _badge(c: Vector2, text: String, col: Color, s := 1.0) -> void:
		draw_circle(c, 18 * s, Color(0.08, 0.04, 0.03, 0.85), true, -1, true)
		draw_arc(c, 18 * s, 0, TAU, 24, col, 3, true)
		txt(c + Vector2(-20 * s, 9 * s), text, int(26 * s), col, HORIZONTAL_ALIGNMENT_CENTER, 40 * s)

	func _arrow(from: Vector2, dir: Vector2, col: Color) -> void:
		var tip := from + dir * 30.0
		draw_line(from, tip, col, 4, true)
		draw_set_transform(tip, dir.angle(), Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(14, 0), Vector2(0, 9)]), col)
		draw_set_transform(Vector2.ZERO)

	## Raíz viva (nivel 1): se enrosca; la flecha dice a dónde irá y el número, en cuántos turnos.
	func _root(rt: Dictionary) -> void:
		var run := lv.run
		var s := lv.cell_size / 80.0
		var q := lv.cell_center(Vector2(rt.pos))
		var pts := PackedVector2Array()
		for k in 8:
			var a := run.time * 3.0 + k * 0.8
			pts.append(q + Vector2(cos(a) * (6 + k * 3), sin(a) * (6 + k * 3)) * s)
		draw_polyline(pts, Color("2a1a10"), 11 * s, true)
		draw_circle(q, 15 * s, Color("3a2414"), true, -1, true)
		draw_circle(q + Vector2(4, -4) * s, 5 * s, Color("fff0d0"), true, -1, true)
		var next := run.root_next(rt)
		if next != rt.pos:
			_arrow(q + Vector2(next - Vector2i(rt.pos)) * 18.0 * s, Vector2(next - Vector2i(rt.pos)), Color("ff7a4a"))
		_badge(q + Vector2(-24, -24) * s, str(rt.wait), Color("ff7a4a") if rt.wait <= 1 else Color("ffd0a0"), 0.8 * s)

	## Un Hundido: excavador de la primera expedición, con el casco de la Orden. Tras Gea, camina tranquilo.
	func _sunken(k: Dictionary) -> void:
		var run := lv.run
		var s := lv.cell_size / 80.0
		var q := lv.cell_center(Vector2(k.pos)) + Vector2(0, 10) * s
		var calm := DescentRun.sunken_calm()
		var stp := sin(run.time * 4.0) * 3.0
		var body := Color("5a5048") if not calm else Color("7a6a58")
		draw_rect(Rect2(q.x + (-14 + stp) * s, q.y + 6 * s, 10 * s, 22 * s), body.darkened(0.3))
		draw_rect(Rect2(q.x + (4 - stp) * s, q.y + 6 * s, 10 * s, 22 * s), body.darkened(0.3))
		box(Rect2(q.x - 18 * s, q.y - 22 * s, 36 * s, 32 * s), body, 8)
		draw_line(q + Vector2(-14, -10) * s, q + Vector2(10, 6) * s, Color("3a4a20"), 4, true)
		draw_circle(q + Vector2(0, -30) * s, 12 * s, Color("8a7a6a"), true, -1, true)
		draw_circle(q + Vector2(0, -35) * s, 14 * s, Color("a87838"), true, -1, true)
		var eye := Color("ffb040") if not calm else Color("fff0d0")
		draw_circle(q + Vector2(k.dir * 5, -28) * s, 3.5 * s, eye, true, -1, true)
		_arrow(q + Vector2(k.dir * 22, -6) * s, Vector2(k.dir, 0), Color("ffb040") if not calm else Color(1, 1, 1, 0.6))

	## Hundido atrapado en una jaula de raíces (sin filtro, para que se vea que es un rescate).
	func _cage(c: Vector2, t: float, s: float) -> void:
		glow(c, 50 * s, Color(1.0, 0.8, 0.4, 0.5 + 0.2 * sin(t * 3.0)), 4)
		draw_rect(Rect2(c.x - 12 * s, c.y - 14 * s, 24 * s, 36 * s), Color("5a5048"))
		draw_circle(c + Vector2(0, -20) * s, 11 * s, Color("8a7a6a"), true, -1, true)
		draw_circle(c + Vector2(0, -25) * s, 13 * s, Color("a87838"), true, -1, true)
		for k in 5:
			var x := (k - 2) * 13.0
			draw_line(c + Vector2(x * 0.5, -38) * s, c + Vector2(x, 36) * s, Color("3a2a10"), 6, true)

	## Magma: rojo vivo con burbujas que suben (sin filtro: tiene que verse que quema).
	func _lava(cell: Vector2i, t: float) -> void:
		var r := lv.cell_rect(cell).grow(-2)
		var c := r.get_center()
		box(r, Color("c02a0a"), 10)
		glow(c, 60, Color(1.0, 0.4, 0.1, 0.5), 4)
		for k in 3:
			var q := r.position + Vector2(10 + hash01(cell.x, cell.y, k) * (r.size.x - 20), 8 + fposmod(hash01(cell.y, cell.x, k) * 60 - t * 18.0, r.size.y - 16))
			draw_circle(q, 6 + k * 3, Color("ff8a20").lerp(Color("ffd060"), 0.5 + 0.5 * sin(t * 4.0 + k)), true, -1, true)

	## La excavadora (también en el mapa, pequeña). Con calor, el cuerpo enrojece.
	func _drill(q: Vector2, dir: Vector2, s: float, live: bool) -> void:
		var run := lv.run
		var hf := run.heat_frac() if live else 0.0
		var rot := dir.angle() - PI / 2.0
		if hf > 0.5:
			glow(q, 80 * s, Color(1.0, 0.3, 0.1, (hf - 0.5) * 1.2), 5)
		if live and run.pick_armed:
			glow(q + dir * 40 * s, 60 * s, Color(1.0, 0.85, 0.3, 0.7), 4)
		draw_set_transform(q, rot, Vector2(s, s))
		var body := Color("f0b030").lerp(Color("ff4a20"), clampf((hf - 0.4) * 1.6, 0.0, 1.0))
		box(Rect2(-30, -44, 60, 60), body, 12)
		box(Rect2(-19, -36, 38, 22), Color("bfe6ff"), 7)
		draw_circle(Vector2(0, -26), 7, Color("e8b090"), true, -1, true)
		draw_circle(Vector2(0, -30), 8, Color("f0b030"), true, -1, true)
		for sd in [-1, 1]:
			box(Rect2(sd * 35 - 8, -46, 16, 64), Color("2a2026"), 7)
		draw_colored_polygon(PackedVector2Array([Vector2(-26, 16), Vector2(26, 16), Vector2(0, 40)]), Color("9aa0aa") if not (live and run.pick_armed) else Color("ffd060"))
		for k in 2:
			var y := 20.0 + k * 9.0 + fmod(run.time * 6.0, 1.0) * 8.0
			var hw := 26.0 * (1.0 - (y - 16.0) / 24.0)
			draw_line(Vector2(-hw, y), Vector2(hw, y + 4), Color("6c7080"), 3, true)
		draw_set_transform(Vector2.ZERO)

	# --- Marcador y barra de abajo --------------------------------------------------------

	func _hud() -> void:
		var run := lv.run
		var w := lv.size.x
		box(Rect2(0, -24, w, DescentLevel.HUD_H + 24), Color(0.1, 0.08, 0.125, 1.0), 28)
		var title := tr("Nivel %d") % lv.level + "  ·  " + tr(ExpeditionPopup.level_name(lv.level))
		txt(Vector2(24, 34), title.to_upper(), 18, Color("b9ab98"))
		var room_n := mini(run.step_i + 1, run.steps())
		txt(Vector2(24, 78), tr("Sala %d / %d") % [room_n, run.steps()], 34, Color("fbf1dc"))
		txt(Vector2(230, 78), "-%d m" % run.depth_m(), 22, Color("b9ab98"))
		var x := w - 30.0
		for i in run.max_hearts:
			heart(Vector2(x - (run.max_hearts - 1 - i) * 44 - 10, 40), 16, Color("e8403a") if i < run.hearts else Color(1, 1, 1, 0.18))
		for i in run.shields:
			poly([Vector2(-12, -14), Vector2(12, -14), Vector2(12, 2), Vector2(0, 15), Vector2(-12, 2)], Color("7ab0e8"),
				Vector2(x - run.max_hearts * 44 - 20 - i * 34, 40))
		draw_circle(Vector2(36, 118), 13, GOLD_D, true, -1, true)
		draw_circle(Vector2(36, 117), 10, GOLD, true, -1, true)
		txt(Vector2(58, 127), NumberFormat.format(run.units * lv.gold_per_unit), 26, GOLD)
		poly([Vector2(0, -12), Vector2(10, -2), Vector2(0, 12), Vector2(-10, -2)], Color("7fe0ff"), Vector2(250, 117))
		var goal := run.geode_goal()
		txt(Vector2(268, 127), str(run.geodes) + (" / %d" % goal if goal > 0 else ""), 26,
			Color("8ee06a") if goal > 0 and run.geodes >= goal else Color("8fe6ff"))
		if goal > 0:
			txt(Vector2(360, 127), tr("Encargo de Ferra"), 18, Color("b9ab98"))
		elif run.level == 2 or run.after_gea:
			txt(Vector2(360, 127), tr("Rescatados: %d") % run.cages_freed, 20, Color("ffd060"))

	func _bar() -> void:
		var run := lv.run
		var w := lv.size.x
		var top := lv.bar_top()
		box(Rect2(0, top, w, DescentLevel.BAR_H + 24), Color(0.1, 0.08, 0.125, 0.96), 24)
		# calor
		var hf := run.heat_frac()
		txt(Vector2(24, top + 36), tr("Calor"), 20, Color("ffb070"))
		var bx := 110.0
		var bw := w - bx - 130.0
		box(Rect2(bx, top + 18, bw, 22), Color(0, 0, 0, 0.45), 11)
		if hf > 0.0:
			box(Rect2(bx, top + 18, maxf(22.0, bw * hf), 22), Color("ffb040").lerp(Color("ff2a10"), hf), 11)
		var hot := bx + bw * run.hot_at() / run.max_heat()  # a partir de aquí, las geodas se agrietan
		draw_line(Vector2(hot, top + 12), Vector2(hot, top + 46), Color("8fe6ff"), 3, true)
		txt(Vector2(w - 116, top + 37), "%d / %d" % [roundi(run.heat), roundi(run.max_heat())], 20, Color("fbf1dc"))
		var hint := lv.hint()
		if hint != "":
			# entre el calor y los botones: si la frase es larga en algún idioma, la letra se encoge
			var room := Rect2(24, top + 48, w - 48, DescentLevel.BAR_H - 92.0 - 52.0)
			var fs := 20
			var hs := font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, fs)
			while hs.y > room.size.y and fs > 12:
				fs -= 1
				hs = font.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, fs)
			var hy := room.position.y + (room.size.y - hs.y) / 2.0 + font.get_ascent(fs)
			draw_multiline_string(font, Vector2(room.position.x, hy), hint, HORIZONTAL_ALIGNMENT_CENTER, room.size.x, fs, -1,
				Color("ffb070") if hf >= 0.85 else Color(0.95, 0.9, 0.8))


# =============================================================================
# Resultados

class DescentResults extends Modal:
	var data: Dictionary
	var previous_record := 0

	func _build() -> void:
		var text := Themes.color("text")
		var accent := Themes.color("accent")
		var title: String = data.get("title", tr("¡Llegaste a la cámara!") if data.won
			else tr("Volviste a la superficie") if data.get("left", false) else tr("Expedición fallida"))
		add_label(38, accent if data.won or data.get("left", false) else Color("e8403a"), title)
		if data.has("freed"):  # la cámara de Gea: se cuentan los rescatados
			add_label(26, text, tr("Hundidos liberados en la cámara: %d") % data.freed)
		else:
			var depth_text := tr("Profundidad: %d m") % data.depth
			if data.depth > previous_record:
				depth_text += "  ·  " + tr("¡récord!")
			add_label(26, text, depth_text)
		var currency: String = I18n.lower(Themes.current.get("currency", {}).get("name", ""))
		add_label(40, MinePainter.GOLD, "+" + NumberFormat.format(data.gold) + " " + currency)
		if data.geodes > 0:
			add_label(30, Color("8fe6ff"), tr("Geodas +%d") % data.geodes)
			if data.get("selene", false):
				add_label(19, Color("c8d4f0"), tr("Noche de Selene: geodas x%d") % Selene.GEODE_MULT)
		if data.get("vein", 0) > 0:  # primera victoria en este nivel en esta mina
			add_label(24, Color("ffb070"), tr("¡Veta nueva! +%d geodas") % data.vein)
			add_label(18, text.darkened(0.3), tr("La primera victoria en cada expedición de cada mina nueva da geodas de más."))
		if data.get("mineral", "") != "":
			add_label(24, Color(Workshop.MINERALS[data.mineral].color), tr("¡Mineral nuevo para la colección: %s!") % Workshop.mineral_name(data.mineral))
			add_label(18, text.darkened(0.3), tr("+%d%% de producción para siempre. Míralo en el inventario.") % roundi(Workshop.MINERAL_BONUS * 100.0))
		if data.get("rumbo", 0) > 0:
			add_label(22, Workshop.cut_color(1), tr("Irene conoce estas vetas: +%d geodas") % data.rumbo)
		if data.get("found", 0) > 0:
			add_label(22, Color("ffd060"), tr("Hundidos liberados en la expedición: %d  (%d/%d)") % [data.found, Workshop.rescued, Workshop.SUNKEN_MAX])
		elif data.get("cages", 0) > 0 and not Workshop.elva_freed:
			add_label(22, Color("ffd060"), tr("Hundidos rescatados: %d  ·  llave adelantada: %d geodas") % [data.cages, data.cages * DescentRun.CAGE_CREDIT])
		if Workshop.keys_unlocked() and not Workshop.elva_freed and Workshop.rescued < Workshop.SUNKEN_MAX:
			var have := Combat.geodes
			var price := Workshop.key_price()
			add_label(20, Color("8fe6ff"), tr("¡Ya puedes forjar la próxima llave en el taller!") if have >= price
				else tr("Próxima llave: tienes %d de %d geodas.") % [have, price])
		if data.get("goal_bonus", 0) > 0:
			add_label(22, Color("8ee06a"), tr("Encargo de Ferra cumplido: +%d geodas") % data.goal_bonus)
		if data.get("geodes_lost", 0) > 0:
			add_label(19, Color("ff7a6a"), tr("Geodas rotas por los cristales: %d") % data.geodes_lost)
		if data.get("cracked", 0) > 0:
			add_label(19, Color("ff9a6a"), tr("Geodas agrietadas por el calor: %d") % data.cracked)
		if data.get("left", false):
			add_label(20, text.darkened(0.35), tr("Te llevas todo lo que encontraste, pero el nivel no cuenta como superado."))
		elif not data.won:
			add_label(20, text.darkened(0.35), tr("Te quedas con la mitad del oro y todas las geodas."))
			add_label(19, Color("ffd060"), tr("Consejo: mejora la perforadora de Ada en el taller y vuelve a intentarlo."))
		# Cobrar según el nivel de cuenta; si un vídeo mejora el premio, se ofrece
		var free := Shop.reward_free_mult()
		var video := Shop.reward_video_mult()
		if video > free:
			var better := add_button(tr("Cobrar x%s: +%s  (ver vídeo)") % [_m(video), NumberFormat.format(data.gold * video)], accent, Themes.color("background"))
			better.pressed.connect(func():
				better.disabled = true
				if not Shop.show_rewarded(_collect.bind(video)):
					better.disabled = false)
		var basic := tr("Volver a la mina") if free <= 1.0 else tr("Cobrar x%s: +%s") % [_m(free), NumberFormat.format(data.gold * free)]
		var primary := video <= free
		add_button(basic, accent if primary else Themes.color("panel").lightened(0.12),
			Themes.color("background") if primary else text).pressed.connect(_collect.bind(free))

	func _collect(mult: float) -> void:
		if data.gold > 0.0:
			Game.earn(data.gold * mult)
		Saves.save_game()
		close()

	static func _m(mult: float) -> String:
		return str(int(mult)) if mult == int(mult) else str(mult)
