class_name GeaLevel
extends Control
## Pantalla del nivel 5 de la Tierra: la cámara de Gea. La lógica está en GeaRun.
## Gea se dibuja como en una vasija griega (figuras negras sobre barro), igual que la intro.
## Por turnos: tocar un carril mueve la excavadora uno hacia allí; tocar el suyo la deja quieta
## (abre la jaula o enfría). En el PC, flechas y espacio.

signal done  ## el jugador cerró los resultados (y, si ganó por primera vez, vio la cinemática)

const HUD_H := 150.0
const INK := Color("1a0f0c")
const CLAY := Color("c8743a")

var run: GeaRun
var gold_per_unit := 10.0
var paused := false
var lane_visual := 2.0
var _strikes: Array = []    ## golpes que acaban de caer (para dibujarlos): {kind, lanes, age}
var _line := ""             ## lo que dice Gea ahora
var _line_age := 0.0
var _flash := 0.0
var _shake := 0.0
var _sparks: Array = []     ## {p, v, life}
var _finished := false
var _art: GeaArena


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gold_per_unit = Combat.gold_per_nugget()
	if run == null:
		run = GeaRun.new(Combat.power(), Combat.hearts(), Combat.shields())
		run.setup_from_workshop()
	run.hit.connect(_on_hit)
	run.freed.connect(_on_freed)
	run.phase_changed.connect(_on_phase)
	run.attack_warned.connect(func(a: Dictionary):  # las raíces son continuas: solo avisan los golpes grandes
		if a.kind != "root":
			Feedback.warn())
	run.attack_struck.connect(func(a: Dictionary):
		_strikes.append({"kind": a.kind, "lanes": a.lanes, "age": 0.0})
		if a.kind != "root":
			_shake = maxf(_shake, 8.0))
	run.overheated.connect(func(): _say(tr("¡La perforadora se ha recalentado! Quédate quieta sin jaula para enfriar.")))
	run.finished.connect(_on_finished)
	lane_visual = run.lane
	_say(tr("Gea: «Otra vez venís a por el fuego.»"))
	_art = GeaArena.new()
	_art.lv = self
	add_child(_art)
	var exit := Button.new()
	exit.text = tr("Salir")
	exit.focus_mode = Control.FOCUS_NONE
	exit.add_theme_font_size_override("font_size", 22)
	exit.add_theme_stylebox_override("normal", Styles.box(Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.1), 14, 0, 16))
	exit.add_theme_stylebox_override("pressed", Styles.box(Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.2), 14, 0, 16))
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit.position = Vector2(-110, 96)
	exit.size = Vector2(94, 44)
	exit.pressed.connect(_ask_exit)
	add_child(exit)
	if Briefing.pending(5):  # la primera vez: el diario de Elva
		paused = true
		var b := Briefing.new()
		b.level = 5
		b.closed.connect(func():
			paused = false
			_say(tr("Gea: «Otra vez venís a por el fuego.»")))
		add_child(b)


func _say(text: String) -> void:
	_line = text
	_line_age = 0.0


## Centro de un carril en pantalla (x) y suelo de la cámara (y).
func lane_x(l: float) -> float:
	var w := minf(size.x, 720.0)
	var left := (size.x - w) / 2.0 + 40.0
	return left + (l + 0.5) * (w - 80.0) / GeaRun.LANES


func floor_y() -> float:
	return size.y - 230.0


func _process(delta: float) -> void:
	run.time += delta
	for s in _strikes:
		s.age += delta
	_strikes = _strikes.filter(func(s): return s.age < 0.5)
	lane_visual = lerpf(lane_visual, run.lane, 1.0 - exp(-18.0 * delta))
	_line_age += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	_shake = maxf(0.0, _shake - delta * 25.0)
	for sp in _sparks:
		sp.v = sp.v + Vector2(0, 900.0 * delta)
		sp.p = sp.p + sp.v * delta
		sp.life -= delta
	_sparks = _sparks.filter(func(sp): return sp.life > 0.0)
	_art.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_art.queue_redraw()


func _input(event: InputEvent) -> void:
	if paused or _finished:
		return
	if event.is_action_pressed("ui_left"):
		run.act(run.lane - 1)
		return
	if event.is_action_pressed("ui_right"):
		run.act(run.lane + 1)
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_down"):
		run.act(run.lane)
		return
	var pos := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pos = event.position
	if pos.x < 0.0:
		return
	var local := get_global_transform().affine_inverse() * pos
	if local.y > HUD_H:
		run.act(lane_at(local.x))  # un toque = un turno


## Carril más cercano a una x de la pantalla.
func lane_at(x: float) -> int:
	var best := 0
	for l in GeaRun.LANES:
		if absf(lane_x(l) - x) < absf(lane_x(best) - x):
			best = l
	return best


func _ask_exit() -> void:
	paused = true
	var confirm := ConfirmPopup.create(tr("¿Abandonar la expedición?"), tr("Salir"), func():
		run.state = "lost"
		_on_finished(false))
	confirm.closed.connect(func(): paused = false)
	add_child(confirm)


func _on_hit(_lane: int, absorbed: bool) -> void:
	_flash = 0.3 if absorbed else 0.6
	_shake = 16.0
	Feedback.hurt(absorbed)


func _on_freed(l: int, count: int) -> void:
	Feedback.rescue()
	var at := Vector2(lane_x(l), floor_y() - 40.0)
	for i in 16:
		_sparks.append({"p": at, "v": Vector2(randf_range(-300, 300), randf_range(-600, -200)), "life": 0.8})
	if count == 1:
		_say(tr("Gea: «¿Por qué os paráis? ¿Qué buscáis en esas jaulas?»"))


func _on_phase(phase: int) -> void:
	_shake = 10.0
	Feedback.quake()
	if phase == 2:
		_say(tr("Gea: «Ellos tocaron mi fuego. Y vosotros… los estáis sacando.»"))
	elif phase == 3:
		_say(tr("Gea: «Dejad la Brasa. Llevaos a los vuestros. ¡Elegid!»"))


func _on_finished(won: bool) -> void:
	if _finished:
		return
	_finished = true
	if won:
		_say(tr("Gea: «Basta.»"))
	var r := run.rewards(gold_per_unit)
	r.selene = Selene.is_night(Saves.now())
	if r.selene:
		r.geodes *= Selene.GEODE_MULT
	r.title = tr("Gea cede") if won else tr("Expedición fallida")
	var first_win := won and not Workshop.elva_freed
	r.vein = Combat.finish(5, won, 0.0, r.geodes, 0)
	Saves.save_game()
	Feedback.result(won)
	await get_tree().create_timer(1.2 if won else 0.4).timeout
	var results := DescentLevel.DescentResults.new()
	results.data = r
	results.closed.connect(func():
		if first_win:
			_play_ending()
		else:
			done.emit())
	add_child(results)


## Primera victoria: la cinemática del final de la Tierra (Gea cede, Elva libre, el Paso a Marte).
func _play_ending() -> void:
	Feedback.music("historia")
	var c := GeaCinematic.new()
	c.finished.connect(func(): done.emit())
	add_child(c)


# =============================================================================
# La cámara, Gea, los ataques, las jaulas y el marcador

class GeaArena extends StoryArt:
	var lv: GeaLevel
	var font := ThemeDB.fallback_font

	func _draw() -> void:
		var run := lv.run
		size = lv.size
		var w := size.x
		var h := size.y
		var fy := lv.floor_y()
		# la cámara: barro de vasija con grecas arriba y abajo
		vgrad(Rect2(0, 0, w, h), Color("b8622e"), Color("7a3a1a"))
		_meander(GeaLevel.HUD_H + 40.0)
		_meander(fy + 70.0)
		_gea(Vector2(w * 0.5, GeaLevel.HUD_H + 230.0), run)
		# carriles
		for l in GeaRun.LANES:
			var x := lv.lane_x(l)
			draw_line(Vector2(x, fy - 260), Vector2(x, fy + 30), Color(0, 0, 0, 0.12), 2, true)
		for c in run.cages:
			_cage(Vector2(lv.lane_x(c.lane), fy), c.progress, run.time)
		for l in GeaRun.LANES:  # un aviso por carril: el que cae antes
			var first: Dictionary = {}
			for a in run.attacks:
				if a.lanes.has(l) and (first.is_empty() or a.t < first.t):
					first = a
			if not first.is_empty():
				_warning(l, first, fy)
		for s in lv._strikes:
			for l in s.lanes:
				_strike(l, s, fy)
		if lv.run.state == "playing":
			_lane_hints(fy)
		_player(Vector2(lv.lane_x(lv.lane_visual), fy), run)
		for sp in lv._sparks:
			draw_circle(sp.p, 5, Color(1.0, 0.85, 0.4, clampf(sp.life * 1.5, 0.0, 1.0)), true, -1, true)
		if lv._flash > 0.0:
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.05, lv._flash * 0.35))
		_line(run)
		_hud(run)

	## Gea: una cabeza enorme de figura negra, con melena de raíces y brazos de roca.
	func _gea(c: Vector2, run: GeaRun) -> void:
		var fury := run.fury()
		var breathe := sin(run.time * 1.6) * 4.0
		for k in 14:  # melena de raíces
			var a := PI + k * PI / 13.0
			var from := c + Vector2(cos(a), sin(a)) * 120.0
			var to := from + Vector2(cos(a), sin(a)) * (60.0 + 30.0 * sin(run.time * 2.0 + k)) * (0.5 + fury * 0.5)
			draw_line(from, to, INK, 10.0, true)
		draw_circle(c + Vector2(0, breathe), 130.0, INK, true, -1, true)
		# rostro en el color del barro (como en las vasijas): ojos, nariz y boca
		var eye_open := 0.35 + fury * 0.65
		for s in [-1.0, 1.0]:
			ellipse(c + Vector2(s * 46.0, -20.0 + breathe), 26.0, 12.0 * eye_open + 2.0, Color("e8a060"))
			draw_circle(c + Vector2(s * 46.0, -20.0 + breathe), 6.0 * eye_open + 1.0, Color("ffd060").lerp(INK, 1.0 - fury), true, -1, true)
		draw_line(c + Vector2(0, -6 + breathe), c + Vector2(-8, 30 + breathe), Color("e8a060"), 4, true)
		var mouth := 10.0 + fury * 18.0
		if fury < 0.35:  # casi calmada: la boca se suaviza
			draw_arc(c + Vector2(0, 40 + breathe), 34.0, PI * 0.25, PI * 0.75, 12, Color("e8a060"), 5, true)
		else:
			draw_line(c + Vector2(-34, 60 + breathe), c + Vector2(34, 60 + breathe + mouth * 0.2), Color("e8a060"), 5, true)
		for s in [-1.0, 1.0]:  # brazos de roca
			var shoulder := c + Vector2(s * 120.0, 60.0)
			var hand := shoulder + Vector2(s * (60.0 + 20.0 * sin(run.time * 1.3)), 120.0)
			draw_line(shoulder, hand, INK, 34.0, true)
			draw_circle(hand, 26.0, INK, true, -1, true)

	## Aviso: el carril se pone rojo con los turnos que faltan (1 = cae después de tu próximo toque).
	func _warning(l: int, a: Dictionary, fy: float) -> void:
		var x := lv.lane_x(l)
		var wl := (lv.lane_x(1) - lv.lane_x(0)) * 0.86
		var top := GeaLevel.HUD_H + 380.0
		var urgent: bool = a.t <= 1
		var pulse := 0.5 + 0.5 * sin(lv.run.time * (18.0 if urgent else 6.0))
		box(Rect2(x - wl / 2.0, top, wl, fy - top + 40.0), Color(1, 0.15, 0.1, (0.2 if urgent else 0.08) + 0.12 * pulse), 14,
			Color(1, 0.25, 0.2, 0.95 if urgent else 0.5), 3)
		_txt(Vector2(x - 40, top + 70), str(a.t), 56, Color("ff3a2a") if urgent else Color("ffb070"), 80)

	## Los carriles a los que se puede ir (uno a cada lado) y el tuyo, con lo que hace tocarlo.
	func _lane_hints(fy: float) -> void:
		var run := lv.run
		for d in [-1, 1]:
			var l: int = run.lane + d
			if l >= 0 and l < GeaRun.LANES:
				poly([Vector2(-14 * d, -16), Vector2(14 * d, 0), Vector2(-14 * d, 16)], Color(1, 1, 1, 0.55), Vector2(lv.lane_x(l), fy + 46))
		var here := tr("Abrir") if run.cage_at(run.lane) >= 0 else tr("Enfriar")
		_txt(Vector2(lv.lane_x(run.lane) - 60, fy + 56), here, 20, Color(1, 1, 1, 0.8), 120)

	## El golpe que acaba de caer.
	func _strike(l: int, a: Dictionary, fy: float) -> void:
		var x := lv.lane_x(l)
		var wl := (lv.lane_x(1) - lv.lane_x(0)) * 0.86
		var top := GeaLevel.HUD_H + 380.0
		var k: float = clampf(a.age / 0.5, 0.0, 1.0)
		match a.kind:
			"root":
				var end := lerpf(top, fy + 30.0, minf(1.0, k * 3.0))
				draw_line(Vector2(x, top - 40), Vector2(x, end), INK, wl * 0.45, true)
				for j in 4:
					var y := lerpf(top, end, (j + 0.5) / 4.0)
					draw_line(Vector2(x, y), Vector2(x + (12 if j % 2 == 0 else -12), y + 18), Color("e8a060"), 3, true)
			"quake":
				for j in 3:
					var q := Vector2(x + (hash01(l, j) - 0.5) * wl, lerpf(top, fy, fposmod(k * 2.0 + j * 0.33, 1.0)))
					blob(q, 22.0, INK, 7, l * 3 + j)
			"arm":
				box(Rect2(x - wl / 2.0, fy - 70.0, wl, 90.0), INK, 20)

	## Jaula de raíces con un Hundido dentro; el anillo muestra cuánto falta para liberarlo.
	func _cage(c: Vector2, progress: float, t: float) -> void:
		var top := c + Vector2(0, -150)
		glow(c + Vector2(0, -60), 90, Color(1.0, 0.8, 0.4, 0.25 + 0.25 * progress), 5)
		# el Hundido
		draw_rect(Rect2(c.x - 14, c.y - 50, 28, 46), Color("5a5048"))
		draw_circle(c + Vector2(0, -64), 13, Color("8a7a6a"), true, -1, true)
		draw_circle(c + Vector2(0, -70), 15, Color("a87838"), true, -1, true)
		draw_rect(Rect2(c.x - 17, c.y - 70, 34, 5), Color("7a5426"))
		# barrotes de raíz (se abren al liberarlo)
		for j in 5:
			var off := (j - 2) * 16.0 * (1.0 + progress * 1.6)
			draw_line(top + Vector2(off * 0.4, 0), c + Vector2(off, 10), INK, 7.0 * (1.0 - progress * 0.6), true)
		draw_arc(c + Vector2(0, -60), 62, -PI / 2.0, -PI / 2.0 + TAU * progress, 40, Color("ffd060"), 6, true)

	func _player(q: Vector2, run: GeaRun) -> void:
		glow(q + Vector2(0, -30), 70, Color(1, 0.9, 0.5, 0.4), 5)
		box(Rect2(q.x - 34, q.y - 64, 68, 60), Color("f0b030"), 12)
		box(Rect2(q.x - 21, q.y - 56, 42, 22), Color("bfe6ff"), 7)
		draw_circle(q + Vector2(0, -46), 7, Color("e8b090"), true, -1, true)
		draw_circle(q + Vector2(0, -50), 8, Color("f0b030"), true, -1, true)
		for s in [-1, 1]:
			box(Rect2(q.x + s * 40 - 9, q.y - 66, 18, 66), Color("2a2026"), 7)
		draw_colored_polygon(PackedVector2Array([q + Vector2(-26, -64), q + Vector2(26, -64), q + Vector2(0, -92)]), Color("9aa0aa"))

	func _line(run: GeaRun) -> void:
		if lv._line == "" or lv._line_age > 4.5:
			return
		var a := clampf(4.5 - lv._line_age, 0.0, 1.0)
		var y := GeaLevel.HUD_H + 380.0
		box(Rect2(30, y - 40, size.x - 60, 96), Color(0.08, 0.04, 0.03, 0.75 * a), 18)
		draw_multiline_string(font, Vector2(50, y), lv._line, HORIZONTAL_ALIGNMENT_CENTER, size.x - 100, 24, 3, Color(1.0, 0.92, 0.8, a))

	func _txt(pos: Vector2, s: String, sz: int, col: Color, width := -1.0) -> void:
		draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, sz, 6, Color(0.06, 0.03, 0.03, col.a * 0.9))
		draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, sz, col)

	func _hud(run: GeaRun) -> void:
		var w := size.x
		box(Rect2(0, -24, w, GeaLevel.HUD_H + 24), Color(0.1, 0.08, 0.125, 1.0), 28)
		draw_string(font, Vector2(24, 34), (tr("Nivel %d") % 5 + "  ·  " + tr(ExpeditionPopup.level_name(5))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("b9ab98"))
		draw_string(font, Vector2(24, 78), tr("Liberados %d / %d") % [run.freed_count, GeaRun.TO_FREE], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("fbf1dc"))
		var x := w - 30.0
		for i in run.max_hearts:
			var hc := Vector2(x - (run.max_hearts - 1 - i) * 44 - 10, 40)
			var col := Color("e8403a") if i < run.hearts else Color(1, 1, 1, 0.18)
			draw_circle(hc + Vector2(-7.7, -3.2), 8.8, col, true, -1, true)
			draw_circle(hc + Vector2(7.7, -3.2), 8.8, col, true, -1, true)
			draw_colored_polygon(PackedVector2Array([hc + Vector2(-16.3, -0.8), hc + Vector2(16.3, -0.8), hc + Vector2(0, 16)]), col)
		for i in run.shields:
			poly([Vector2(-12, -14), Vector2(12, -14), Vector2(12, 2), Vector2(0, 15), Vector2(-12, 2)], Color("7ab0e8"),
				Vector2(x - run.max_hearts * 44 - 20 - i * 34, 40))
		# furia de Gea y calor de la perforadora
		draw_string(font, Vector2(24, 120), tr("Furia de Gea"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("e8a060"))
		box(Rect2(170, 106, w - 320, 14), Color(0, 0, 0, 0.4), 7)
		box(Rect2(170, 106, (w - 320) * run.fury(), 14), Color("e05a2a"), 7)
		var hf := run.heat_frac()
		draw_string(font, Vector2(24, 144), tr("Calor"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffb070"))
		box(Rect2(170, 130, w - 320, 14), Color(0, 0, 0, 0.4), 7)
		box(Rect2(170, 130, (w - 320) * hf, 14), Color("ffb040").lerp(Color("ff3a1a"), hf), 7)
		if run.turn < 3:  # pista al empezar
			_txt(Vector2(0, size.y - 110), tr("Por turnos: toca un carril para moverte y el tuyo para abrir la jaula."), 19, Color(1, 1, 1, 0.9), size.x)
		elif hf >= 0.7:
			_txt(Vector2(0, size.y - 110), tr("¡Mucho calor! Toca tu carril sin jaula para enfriar."), 22, Color("ffb070"), size.x)
