class_name ExpeditionPopup
extends Modal
## Ventana de Expediciones (se abre tocando la Grieta de la mina): tus estadísticas, intentos y geodas,
## y el corte del planeta con los 5 niveles a su profundidad real (ExpeditionMap). Tocar un lugar
## lo selecciona; abajo sale su ficha con "Jugar" o lo que falta para abrirlo.

signal start_level(level: int)

const LEVELS := [
	{"n": 1, "name": "Descenso", "kind": "Raíces vivas y derrumbes"},
	{"n": 2, "name": "Cavernas de los Hundidos", "kind": "Los Hundidos patrullan las galerías"},
	{"n": 3, "name": "Vetas de cristal", "kind": "Lluvia de cristal y muchas geodas"},
	{"n": 4, "name": "Río de magma", "kind": "Magma que quema y más Hundidos"},
	{"n": 5, "name": "La cámara de Gea", "kind": "Jefe: rescata bajo su furia"},
]
const UNLOCK_TEXT := {2: "Abre la capa de roca en tu mina", 3: "Abre la capa de cristal en tu mina", 4: "Abre la capa de magma en tu mina"}

## Nombre de un nivel (en español; se traduce al mostrarlo).
static func level_name(n: int) -> String:
	for lv in LEVELS:
		if lv.n == n:
			return lv.name
	return ""


var _attempts_label: Label
var _map: ExpeditionMap
var _detail: VBoxContainer
var selected := 1
var _reserve: Button
var _reserve_note: Label
var _video: Button
var _sweep_result: Dictionary = {}  ## último barrido (se enseña bajo la ficha)
var _crew_box: VBoxContainer        ## la cuadrilla de expedición
var _pick := ""                     ## miembro elegido para mandar
var _trip_labels: Array = []        ## [Label, salida] para ir contando el tiempo


func _init() -> void:
	scrollable = true  # mapa, ficha y cuadrilla no caben en una pantalla


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var planet := Planets.by_id(Themes.current.get("planet", ""))
	add_label(36, text, tr("Expediciones") + ("  ·  " + tr(planet.name) if planet.name != "" else ""))
	add_label(21, text.darkened(0.2), tr("Potencia %d  ·  Armadura %d  ·  Escudos %d  ·  Corazones %d") % [
		Combat.power(), Combat.armor(), Combat.shields(), Combat.hearts()])
	add_label(17, text.darkened(0.45), tr("Generadores → potencia  ·  Mejoras → armadura  ·  Reliquias → corazones"))
	_attempts_label = add_label(24, accent)
	_reserve = add_button("", accent, Themes.color("background"))
	_reserve.custom_minimum_size.y = 64
	SafeTap.connect_tap(_reserve, Combat.use_reserve)
	_reserve_note = add_label(18, text.darkened(0.35))
	_video = add_button(tr("+1 intento  (ver vídeo)"), Themes.color("panel").lightened(0.12), text)
	_video.custom_minimum_size.y = 64
	SafeTap.connect_tap(_video, Combat.video_refill)
	if Selene.is_night(Saves.now()):
		add_label(22, Color("c8d4f0"), tr("Noche de Selene: geodas x%d durante %s más") % [
			Selene.GEODE_MULT, NumberFormat.format_duration(Selene.night_left(Saves.now()))])
	if Combat.geodes > 0:
		add_label(22, Color("8fe6ff"), tr("Geodas: %d") % Combat.geodes)
	_map = ExpeditionMap.new()
	_map.popup = self
	content.add_child(_map)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	content.add_child(_detail)
	selected = 1
	for lv in LEVELS:  # por defecto, el nivel abierto más hondo
		if Combat.is_playable(lv.n):
			selected = lv.n
	select(selected)
	_crew_box = VBoxContainer.new()
	_crew_box.add_theme_constant_override("separation", 10)
	content.add_child(_crew_box)
	_build_crew()
	SafeTap.connect_tap(add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text), close)
	Combat.changed.connect(_refresh_attempts)
	_refresh_attempts()


func _process(_delta: float) -> void:
	if _attempts_label:
		_refresh_attempts()
	var rebuild_crew := false
	for pair in _trip_labels:
		var t: Dictionary = pair[1]
		var left := Workshop.trip_left(t)
		if left <= 0.0:
			rebuild_crew = true
		else:
			var txt := tr("%s · vuelve en %s · trae %d geodas") % [Workshop.member_short(t.member), NumberFormat.format_duration(left), int(t.geodes)]
			if pair[0].text != txt:
				pair[0].text = txt
	if rebuild_crew:
		_build_crew()


func _refresh_attempts() -> void:
	var t := tr("Intentos %d / %d") % [Combat.attempts, Combat.MAX_ATTEMPTS]
	var wait := Combat.next_attempt_in()
	if wait > 0.0:
		t += "  ·  " + tr("+1 en %s") % NumberFormat.format_duration(wait)
	if _attempts_label.text != t:
		_attempts_label.text = t
	# Reserva gratis (cuentas de pago) y vídeos (+1, siempre, sin límite)
	var size := Combat.reserve_size()
	var left := Combat.reserve_left()
	var r := tr("Usar reserva gratis  (%d de %d)") % [left, size]
	if _reserve.text != r:
		_reserve.text = r
	_reserve.visible = Combat.can_use_reserve()
	var note := ""
	if size > 0 and left < size:
		note = tr("La reserva se llena en %s") % NumberFormat.format_duration(Combat.reserve_refills_in())
	if _reserve_note.text != note:
		_reserve_note.text = note
	_reserve_note.visible = note != ""
	_video.visible = Combat.can_video_refill()


## Status de un nivel: qué es y, si está cerrado, qué falta.
func _status(n: int) -> String:
	var lv: Dictionary = LEVELS[n - 1]
	if not Combat.is_unlocked(n):
		return tr(UNLOCK_TEXT.get(Combat.UNLOCK_DEPTH[n], "?"))
	if not Combat.PLAYABLE.has(n):
		return tr("Próximamente")
	if not Combat.previous_done(n):
		return tr("Supera antes «%s»") % tr(LEVELS[n - 2].name)
	if n == 5 and not Combat.gea_ready():
		var how := tr("En el taller (la caseta), Ferra forja llaves de brasa con geodas: cada una libera a un Hundido.")
		if not Workshop.keys_unlocked():
			how = tr("Las llaves de brasa llegan con la página %d del diario de Elva: cada reliquia trae una página.") % Workshop.KEY_PAGE
		return tr("Libera a %d Hundidos en el taller (%d/%d)") % [Combat.GEA_RESCUES, Workshop.rescued, Combat.GEA_RESCUES] + "\n" + how
	var t := tr(lv.kind)
	if Combat.completed.has(n):
		t += "  ·  " + tr("Superado")
	if Combat.best_depth.has(n) and n != 5:
		t += "  ·  " + tr("Récord %d m") % Combat.best_depth[n]
	if Workshop.elva_freed and n != 5 and Workshop.rescued < Workshop.SUNKEN_MAX:
		t += "\n" + tr("Gea te dice dónde hay Hundidos atrapados: %d/%d liberados") % [Workshop.rescued, Workshop.SUNKEN_MAX]
	if Combat.is_playable(n) and Combat.vein_bonus(n) > 0:
		t += "\n" + tr("Veta nueva en esta mina: +%d geodas al ganar") % Combat.vein_bonus(n)
	return t


## Selecciona un lugar del mapa y muestra su ficha.
func select(n: int) -> void:
	selected = n
	_map.queue_redraw()
	for c in _detail.get_children():
		c.queue_free()
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var title := Label.new()
	title.text = "%d. %s" % [n, tr(LEVELS[n - 1].name)]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", text)
	_detail.add_child(title)
	var status := Label.new()
	status.text = _status(n)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 19)
	status.add_theme_color_override("font_color", text.darkened(0.2))
	_detail.add_child(status)
	var play := add_button(tr("Jugar") if Combat.is_playable(n) else tr("Cerrado"), accent, Themes.color("background"))
	content.remove_child(play)
	_detail.add_child(play)
	play.disabled = not Combat.is_playable(n)
	SafeTap.connect_tap(play, func():
		if Combat.consume_attempt():
			Saves.save_game()
			start_level.emit(n)
			close()
		else:
			_attempts_label.text = tr("Sin intentos: espera a que se recarguen"))
	# Barrido: un nivel ya superado lo puede repetir Ada sola (gasta un intento, sin jugar)
	if Combat.SWEEP_GEODES.has(n) and Combat.completed.has(n):
		var ok := Combat.can_sweep(n) and Combat.attempts > 0
		var sw := add_button(tr("Mandar a Ada  ·  +%d geodas  (1 intento)") % Combat.sweep_geodes(n),
			Themes.color("panel").lightened(0.12), text)
		sw.custom_minimum_size.y = 70
		sw.add_theme_font_size_override("font_size", 23)
		sw.disabled = not ok
		content.remove_child(sw)
		_detail.add_child(sw)
		SafeTap.connect_tap(sw, func():
			var r := Combat.sweep(n)
			if r.is_empty():
				_attempts_label.text = tr("Sin intentos: espera a que se recarguen")
				return
			Feedback.collect()
			_sweep_result = r
			select(n))
		var how := Label.new()
		how.text = tr("Ada baja sola por un camino que ya conoces: trae el botín sin jugar. La veta nueva solo la cobras bajando tú.")
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.add_theme_font_size_override("font_size", 16)
		how.add_theme_color_override("font_color", text.darkened(0.4))
		_detail.add_child(how)
	if not _sweep_result.is_empty() and int(_sweep_result.level) == n:
		_detail.add_child(_result_card(_sweep_result))


## Lo que trajo Ada del barrido.
func _result_card(r: Dictionary) -> Control:
	var lines := PackedStringArray([tr("Ada ha vuelto: +%d geodas  ·  +%s de oro") % [int(r.geodes) + int(r.get("rumbo", 0)), NumberFormat.format(r.gold)]])
	if r.get("selene", false):
		lines.append(tr("Noche de Selene: geodas x%d") % Selene.GEODE_MULT)
	if int(r.get("credit", 0)) > 0:
		lines.append(tr("Rompió una jaula: la próxima llave, %d geodas más barata.") % int(r.credit))
	if int(r.get("found", 0)) > 0:
		lines.append(tr("Encontró a un Hundido y lo liberó (%d/%d).") % [Workshop.rescued, Workshop.SUNKEN_MAX])
	if str(r.get("mineral", "")) != "":
		lines.append(tr("¡Mineral nuevo para la colección: %s!") % Workshop.mineral_name(r.mineral))
	var l := Label.new()
	l.text = "\n".join(lines)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("8fe6ff"))
	return l


## La cuadrilla de expedición: quién está fuera, qué trae y a quién mandar.
func _build_crew() -> void:
	for c in _crew_box.get_children():
		_crew_box.remove_child(c)
		c.queue_free()
	_trip_labels.clear()
	if not Workshop.trips_unlocked():
		return
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var dim := text.darkened(0.3)
	_crew_lbl(28, accent, tr("Cuadrilla de expedición"))
	var next_at := -1
	for at: int in Workshop.TRIP_SLOT_AT:
		if Workshop.rescued < at:
			next_at = at
			break
	var slots := tr("Fuera: %d de %d.") % [Workshop.trips.size(), Workshop.trip_slots()]
	if next_at > 0:
		slots += " " + tr("Con %d liberados podrás mandar a uno más.") % next_at
	_crew_lbl(18, dim, tr("Manda a alguien de la cuadrilla: baja solo y vuelve con geodas, aunque no juegues. Cuanto más nivel tiene, más trae.") + " " + slots)
	for t in Workshop.trips:
		if Workshop.trip_left(t) <= 0.0:
			_crew_lbl(21, Color("8ee06a"), tr("%s ha vuelto con %d geodas") % [Workshop.member_short(t.member), int(t.geodes)])
		else:
			_trip_labels.append([_crew_lbl(21, text, ""), t])
	var ready := 0
	for t in Workshop.trips:
		if Workshop.trip_left(t) <= 0.0:
			ready += int(t.geodes)
	if ready > 0:
		var cb := _crew_btn(tr("Recoger %d geodas") % ready, accent, Themes.color("background"), _crew_box)
		SafeTap.connect_tap(cb, func():
			if Workshop.collect_trips() > 0:
				Feedback.collect()
				_build_crew())
	if Workshop.trips.size() >= Workshop.trip_slots():
		return
	var free: Array = Workshop.CREW.keys().filter(func(m): return not Workshop.is_away(m))
	if free.is_empty():
		return
	if not free.has(_pick):
		_pick = free[0]
	_crew_lbl(19, text, tr("¿Quién baja?"))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	_crew_box.add_child(who)
	for m: String in free:
		var sel := m == _pick
		var mb := _crew_btn("%s\n%s" % [Workshop.member_short(m), tr("Nivel %d") % Workshop.level(m)],
			accent if sel else Themes.color("panel").lightened(0.12), Themes.color("background") if sel else text, who)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SafeTap.connect_tap(mb, func():
			_pick = m
			_build_crew())
	_crew_lbl(19, text, tr("¿Cuánto tiempo?"))
	var how_long := HBoxContainer.new()
	how_long.add_theme_constant_override("separation", 8)
	_crew_box.add_child(how_long)
	for h: int in Workshop.TRIP_GEODES:
		var db := _crew_btn(tr("%d h") % h + "\n" + tr("+%d geodas") % Workshop.trip_geodes(_pick, h),
			Themes.color("panel").lightened(0.2), text, how_long)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SafeTap.connect_tap(db, func():
			if Workshop.send_trip(_pick, h):
				Feedback.buy()
				_pick = ""
				_build_crew())


func _crew_lbl(size: int, color: Color, txt: String) -> Label:
	var l := add_label(size, color, txt)
	content.remove_child(l)
	_crew_box.add_child(l)
	return l


func _crew_btn(txt: String, fill: Color, color: Color, parent: Control) -> Button:
	var b := add_button(txt, fill, color)
	b.custom_minimum_size.y = 76
	b.add_theme_font_size_override("font_size", 21)
	content.remove_child(b)
	parent.add_child(b)
	return b


## El corte del planeta: superficie, las 4 capas, el núcleo, tu pozo y los 5 lugares unidos por
## el camino de la Grieta. Los abiertos brillan; los cerrados salen en sombra.
class ExpeditionMap extends Control:
	var popup: ExpeditionPopup
	var font := ThemeDB.fallback_font
	## Posición de cada lugar: [capa (0..3, 4 = núcleo) + fracción, x (0..1)]
	const SITES := {1: [0.55, 0.42], 2: [1.5, 0.72], 3: [2.5, 0.4], 4: [3.5, 0.7], 5: [4.45, 0.5]}

	func _init() -> void:
		custom_minimum_size = Vector2(0, 640)
		mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar encima del mapa mueve la ventana

	func _site_pos(n: int) -> Vector2:
		var lh := (size.y - 40.0 - 110.0) / 4.0
		var y: float = 40.0 + lh * float(SITES[n][0])
		if n == 5:
			y = 40.0 + lh * 4.0 + 55.0
		return Vector2(size.x * SITES[n][1], y)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for n in SITES:
				if _site_pos(n).distance_to(event.position) < 48.0:
					accept_event()
					popup.select(n)
					return

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var t := Time.get_ticks_msec() / 1000.0
		var planet := Planets.by_id(Themes.current.get("planet", ""))
		var lh := (size.y - 40.0 - 110.0) / 4.0
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(18)
		draw_rect(Rect2(0, 0, w, 40), Color(planet.surface[0]))
		for i in 4:
			var y := 40.0 + i * lh
			var col := Color(planet.layers[i][0]).darkened(0.25)
			draw_rect(Rect2(0, y, w, lh + 1), col if i < Game.mine_depth() else col.darkened(0.45))
		var core_y := 40.0 + 4.0 * lh
		draw_rect(Rect2(0, core_y, w, 110), Color("6a1c08"))
		for k in 6:
			draw_circle(Vector2(w * 0.5, size.y), 200.0 - k * 30.0, Color(1.0, 0.45, 0.15, 0.08), true, -1, true)
		# tu pozo hasta la capa abierta, con la Grieta al fondo
		var sx := 46.0
		var depth := Game.mine_depth()
		draw_rect(Rect2(sx - 9, 40, 18, lh * depth - lh * 0.4), Color("140e14"))
		draw_line(Vector2(sx - 22, 40), Vector2(sx, 6), Color("2c1e18"), 5, true)
		draw_line(Vector2(sx + 22, 40), Vector2(sx, 6), Color("2c1e18"), 5, true)
		draw_string(font, Vector2(sx + 20, 30), tr("Tu mina"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("22170f"))
		var grieta := Vector2(sx + 14, 40 + lh * depth - lh * 0.5)
		if MineView.grieta_visible():
			for k in 4:
				draw_circle(grieta, 22.0 - k * 5.0, Color(1.0, 0.6, 0.2, 0.15), true, -1, true)
		# el camino de la Grieta hasta el núcleo
		var prev := grieta
		for n in SITES:
			var p: Vector2 = _site_pos(n)
			var open := Combat.is_unlocked(n)
			for k in 9:
				draw_circle(prev.lerp(p, (k + 0.5) / 9.0), 3.0, Color(1, 0.85, 0.5, 0.85 if open else 0.25), true, -1, true)
			prev = p
		for n in SITES:
			var p: Vector2 = _site_pos(n)
			var playable := Combat.is_playable(n)
			var unlocked := Combat.is_unlocked(n)
			var sel: bool = n == popup.selected
			if playable:
				for k in 5:
					draw_circle(p, 50.0 + 6.0 * sin(t * 3.0) - k * 7.0, Color(1.0, 0.8, 0.4, 0.1), true, -1, true)
			var fill := Color("f2b134") if playable else (Color("8a6a3a") if unlocked else Color("2a2026"))
			draw_circle(p, 30, fill, true, -1, true)
			draw_circle(p, 30, Color.WHITE if sel else Color("1a0f0c"), false, 4 if sel else 3, true)
			var mark: String = str(n) if unlocked else "×"
			draw_string(font, p + Vector2(-30, 10), mark, HORIZONTAL_ALIGNMENT_CENTER, 60, 28, Color("22170f") if unlocked else Color(1, 1, 1, 0.5))
			if Combat.completed.has(n):
				draw_string(font, p + Vector2(14, -18), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("8ee06a"))
			if playable and Combat.vein_bonus(n) > 0:  # veta sin cobrar en esta mina: un cristal que late
				var g := p + Vector2(-30, -26)
				var k := 1.0 + 0.12 * sin(t * 4.0)
				draw_colored_polygon(PackedVector2Array([g + Vector2(0, -11) * k, g + Vector2(8, 0) * k,
					g + Vector2(0, 11) * k, g + Vector2(-8, 0) * k]), Color("ffb070"))
				draw_polyline(PackedVector2Array([g + Vector2(0, -11) * k, g + Vector2(8, 0) * k,
					g + Vector2(0, 11) * k, g + Vector2(-8, 0) * k, g + Vector2(0, -11) * k]), Color("1a0f0c"), 2.0, true)
			var left := p.x > w * 0.5
			var lw := p.x - 50.0 if left else w - p.x - 50.0  # todo el hueco hasta el borde
			var lx := p.x - 42.0 - lw if left else p.x + 42.0
			var align := HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
			var name_col := Color("f5ead6") if unlocked else Color(1, 1, 1, 0.5)
			var label: String = tr(ExpeditionPopup.LEVELS[n - 1].name)
			var fs := 21 if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x <= lw else 17
			draw_string_outline(font, Vector2(lx, p.y + 7), label, align, lw, fs, 5, Color(0.05, 0.03, 0.03, 0.8))
			draw_string(font, Vector2(lx, p.y + 7), label, align, lw, fs, name_col)
