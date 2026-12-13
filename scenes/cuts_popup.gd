class_name CutsPopup
extends Modal
## Tallas del pico: los tres huecos que Ferra abre en el pico y las ocho tallas de los Hundidos.
## Cada talla se mejora con gemas (+ unas geodas) y solo hace efecto engarzada; cada nivel
## desbloquea un capítulo de la historia de su Hundido (Workshop.CHAPTERS, animado con LoreMoment).
## Se abre desde el taller y desde el inventario.

var _slot := -1  ## hueco elegido para engarzar (-1 = el primero libre)
var _open := -1  ## talla con los capítulos desplegados


func _init() -> void:
	scrollable = true


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.35)
	var accent := Themes.color("accent")
	add_label(38, text, tr("Tallas del pico"))
	add_label(19, dim, tr("Ferra abre huecos en tu pico, pero no sabe tallar la luz. Cada Hundido liberado recuerda un oficio y sabe hacer una talla. Solo hacen efecto engarzadas, y cada nivel trae un capítulo de su historia."))

	# Los tres huecos
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)
	for k in Workshop.SOCKET_AT.size():
		var s := Socket.new()
		s.slot = k
		s.selected = k == _target_slot()
		s.custom_minimum_size = Vector2(150, 150)
		row.add_child(s)
		var slot := k
		SafeTap.connect_tap(s, func():
			if slot < Workshop.sockets_open():
				_slot = slot
				Feedback.tap()
				rebuild())
	var open := Workshop.sockets_open()
	if open < Workshop.SOCKET_AT.size():
		add_label(18, dim, tr("El siguiente hueco se abre con %d Hundidos liberados (tienes %d).") % [Workshop.SOCKET_AT[open], Workshop.rescued])
	elif open > 0:
		add_label(18, dim, tr("Toca un hueco para elegir dónde engarzar."))
	add_label(21, text, tr("Tienes %d gemas  ·  %d geodas") % [Shop.gems, Combat.geodes])

	for i in Workshop.CUTS.size():
		_cut_card(i, text, dim, accent)

	SafeTap.connect_tap(add_button(tr("Cerrar"), accent, Themes.color("background")), close)


## Hueco donde va la próxima talla: el elegido, o el primero libre, o el primero.
func _target_slot() -> int:
	var open := Workshop.sockets_open()
	if open == 0:
		return -1
	if _slot >= 0 and _slot < open:
		return _slot
	for k in open:
		if Workshop.sockets[k] == "":
			return k
	return 0


func _cut_card(i: int, text: Color, dim: Color, accent: Color) -> void:
	var c: Dictionary = Workshop.CUTS[i]
	var id: String = c.id
	var col := Workshop.cut_color(i)
	var available := Workshop.cut_available(i)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var panel := Themes.color("panel")
	var on := Workshop.is_socketed(id)
	var box := Styles.box(panel.lightened(0.05) if available else panel.darkened(0.1), col if on else panel.lightened(0.2), 16, 3 if on else 1)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", box)
	content.add_child(card)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var gem := InventoryPopup.MineralIcon.new()
	gem.color = col if available else Color(0.3, 0.26, 0.24)
	gem.custom_minimum_size = Vector2(44, 44)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(gem)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_PASS
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	head.add_child(names)
	var lv := Workshop.cut_level(id)
	if not available:
		_text(names, 23, dim, "???")
		_text(names, 18, dim, tr("Libera a más Hundidos en el taller para conocer esta talla."))
		return
	_text(names, 24, text, Workshop.cut_name(i))
	_text(names, 18, col, Workshop.sunken_name(i) + ("  ·  " + tr("engarzada") if on else ""))
	var pips := Pips.new()
	pips.level = lv
	pips.color = col
	pips.custom_minimum_size = Vector2(110, 24)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pips)

	if lv > 0:
		_text(v, 20, text, tr("Nivel %d: %s") % [lv, Workshop.cut_effect(i, lv)] + ("" if on else "  " + tr("(sin engarzar)")))
	if lv < Workshop.CUT_MAX:
		_text(v, 18, dim, tr("Siguiente: %s") % Workshop.cut_effect(i, lv + 1))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	if lv < Workshop.CUT_MAX:
		var price := Workshop.cut_price(id)
		var ok := Workshop.can_cut(id)
		var b := _button(tr("Tallar: %d gemas + %d geodas") % [int(price.gems), int(price.geodes)], ok, true)
		b.disabled = not ok
		buttons.add_child(b)
		SafeTap.connect_tap(b, func():
			if Workshop.upgrade_cut(id):
				Feedback.buy()
				_open = i
				rebuild())
	if lv > 0 and Workshop.sockets_open() > 0:
		var sb := _button(tr("Quitar") if on else tr("Engarzar"), false, lv >= Workshop.CUT_MAX)
		buttons.add_child(sb)
		SafeTap.connect_tap(sb, func():
			if on:
				Workshop.socket(Workshop.sockets.find(id), "")
			else:
				Workshop.socket(_target_slot(), id)
			Feedback.tap()
			rebuild())

	# La historia: un capítulo por nivel
	var told := Workshop.chapters_told(i)
	if told > 0:
		var read := Button.new()
		read.flat = true
		read.focus_mode = Control.FOCUS_NONE
		read.alignment = HORIZONTAL_ALIGNMENT_LEFT
		read.text = (tr("Su historia: %d/%d capítulos") % [told, Workshop.CUT_MAX]) + ("  ▾" if _open == i else "  ›")
		read.add_theme_font_size_override("font_size", 19)
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			read.add_theme_color_override(st, accent)
		v.add_child(read)
		SafeTap.connect_tap(read, func():
			_open = -1 if _open == i else i
			rebuild())
		if _open == i:
			for n in told:
				_text(v, 19, col.lightened(0.2), "%d. %s" % [n + 1, Workshop.chapter_title(i, n)])
				_text(v, 19, text, Workshop.chapter_text(i, n))
	elif lv == 0:
		_text(v, 17, dim, tr("Al tallarla, %s empezará a contar su historia.") % Workshop.sunken_name(i))


func _text(parent: Control, size: int, color: Color, s: String) -> Label:
	var l := add_label(size, color, s)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.remove_child(l)
	parent.add_child(l)
	return l


func _button(label: String, primary: bool, wide: bool) -> Button:
	var accent := Themes.color("accent")
	var fill := accent if primary else Themes.color("panel").lightened(0.15)
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide or primary else Control.SIZE_SHRINK_END
	b.add_theme_font_size_override("font_size", 19)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Styles.box(fill, fill, 14, 0, 16))
	b.add_theme_stylebox_override("disabled", Styles.box(Themes.color("panel").darkened(0.2), Themes.color("panel"), 14, 0, 16))
	var font := Themes.color("background") if primary else Themes.color("text")
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, font)
	b.add_theme_color_override("font_disabled_color", Themes.color("text").darkened(0.45))
	return b


## Un hueco del pico: cerrado (candado), vacío o con su gema tallada, que late.
class Socket extends Button:
	var slot := 0
	var selected := false
	var _t := 0.0

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.4
		var open := slot < Workshop.sockets_open()
		var id: String = Workshop.sockets[slot] if open else ""
		draw_circle(c, r + 8, Color("2a1c14"), true, -1, true)
		draw_arc(c, r + 8, 0, TAU, 40, Themes.color("accent") if selected else Color("6a5040"), 5.0 if selected else 3.0, true)
		draw_circle(c, r - 4, Color("140c08"), true, -1, true)
		var font := ThemeDB.fallback_font
		if not open:
			draw_rect(Rect2(c + Vector2(-14, -4), Vector2(28, 22)), Color("6a5040"))
			draw_arc(c + Vector2(0, -4), 10, PI, TAU, 12, Color("6a5040"), 4.0, true)
			draw_string(font, c + Vector2(-r, r + 2), tr("%d liberados") % Workshop.SOCKET_AT[slot], HORIZONTAL_ALIGNMENT_CENTER, r * 2, 16, Color("8a7060"))
			return
		if id == "":
			draw_string(font, c + Vector2(-r, 8), tr("Vacío"), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 18, Color("8a7060"))
			return
		var i := Workshop.cut_index(id)
		var col := Workshop.cut_color(i)
		for k in 6:  # brillo que late
			draw_circle(c, r * (0.95 - k * 0.1) * (1.0 + 0.04 * sin(_t * 3.0)), Color(col, 0.08), true, -1, true)
		var g := r * 0.55
		var pts := PackedVector2Array([c + Vector2(0, -g), c + Vector2(g * 0.75, -g * 0.25), c + Vector2(g * 0.5, g * 0.8),
			c + Vector2(-g * 0.5, g * 0.8), c + Vector2(-g * 0.75, -g * 0.25)])
		draw_colored_polygon(pts, col)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g * 0.75, -g * 0.25), c]), col.lightened(0.4))
		draw_polyline(pts + PackedVector2Array([pts[0]]), col.darkened(0.5), 2.0, true)
		draw_string(font, c + Vector2(-r, r + 2), "%d/%d" % [Workshop.cut_level(id), Workshop.CUT_MAX], HORIZONTAL_ALIGNMENT_CENTER, r * 2, 16, col.lightened(0.3))


## Cinco puntos: el nivel de la talla.
class Pips extends Control:
	var level := 0
	var color := Color.WHITE

	func _draw() -> void:
		for k in Workshop.CUT_MAX:
			var p := Vector2(11 + k * 22, size.y * 0.5)
			draw_circle(p, 8, color if k < level else Color("3a2a22"), true, -1, true)
