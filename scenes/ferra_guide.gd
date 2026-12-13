class_name FerraGuide
extends Control
## Ferra, la forjadora, como guía: asoma su retrato con un bocadillo que se va escribiendo y,
## si hace falta, señala con un brillo y una flecha el sitio de la pantalla del que habla.
## No tapa nada más: el resto de la pantalla sigue funcionando, y tocar el sitio señalado
## (o el bocadillo, ya escrito) la despide. Qué dice y cuándo lo decide main.gd (_check_guide).

signal dismissed

const CHARS_PER_SECOND := 48.0
const MARGIN := 20.0
const PORTRAIT := 132.0

var text: String
## Devuelve el rectángulo GLOBAL que se señala (Rect2() = no señala nada). Se consulta cada
## fotograma: si lo señalado se mueve (la lista se desplaza), el brillo lo sigue.
var target := Callable()

var _box: PanelContainer
var _label: Label
var _hint: Label
var _portrait: Portrait
var _typed := 0.0
var _t := 0.0
var _leaving := false
var _placed := false


static func create(p_text: String, p_target := Callable()) -> FerraGuide:
	var g := FerraGuide.new()
	g.text = p_text
	g.target = p_target
	return g


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var accent := Themes.color("accent")
	var txt := Themes.color("text")
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := Styles.box(Themes.color("panel").darkened(0.15), accent, 22, 3, 14)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 14
	_box.add_theme_stylebox_override("panel", style)
	add_child(_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	_portrait = Portrait.new()
	_portrait.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	var who := Label.new()
	who.text = tr("Ferra, la forjadora")
	who.add_theme_font_size_override("font_size", 20)
	who.add_theme_color_override("font_color", accent)
	col.add_child(who)
	_label = Label.new()
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = 100
	_label.visible_characters = 0
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # el bocadillo ya mide lo que medirá entero
	_label.add_theme_font_size_override("font_size", 23)
	_label.add_theme_color_override("font_color", txt)
	col.add_child(_label)
	_hint = Label.new()
	_hint.text = tr("Toca para seguir") + "  ▸"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", txt.darkened(0.35))
	_hint.modulate.a = 0.0
	col.add_child(_hint)
	_box.gui_input.connect(_on_box_input)
	_box.modulate.a = 0.0
	Feedback.page()
	_place.call_deferred()


## Dónde va el bocadillo: lejos de lo que señala (encima si está abajo, debajo si está arriba).
func _place() -> void:
	var w := size.x - MARGIN * 2.0
	_box.custom_minimum_size.x = w
	_box.size = Vector2(w, 0)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var h := _box.size.y
	var r := _target_rect()
	var y := size.y * 0.42 - h * 0.5
	if r.has_area():
		y = r.position.y - h - 90.0 if r.get_center().y > size.y * 0.5 else r.end.y + 90.0
	y = clampf(y, 150.0, size.y - h - 30.0)
	_box.position = Vector2(MARGIN, y + 40.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(_box, "position:y", y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_box, "modulate:a", 1.0, 0.3)
	_placed = true


func _target_rect() -> Rect2:
	if not target.is_valid():
		return Rect2()
	var r: Rect2 = target.call()
	if not r.has_area():
		return Rect2()
	return get_global_transform().affine_inverse() * r


## El rectángulo del bocadillo en pantalla (main no cuenta como golpe a la mina un toque aquí).
func box_global_rect() -> Rect2:
	return _box.get_global_rect() if _box else Rect2()


func typing() -> bool:
	return _label.visible_characters >= 0 and _label.visible_characters < _label.get_total_character_count()


func _process(delta: float) -> void:
	_t += delta
	if _placed and typing():
		_typed += delta * CHARS_PER_SECOND
		_label.visible_characters = int(_typed)
		if not typing():
			_label.visible_characters = -1
	_hint.modulate.a = 0.0 if typing() else 0.55 + 0.45 * sin(_t * 4.0)
	_portrait.talking = typing()
	_portrait.t = _t
	_portrait.queue_redraw()
	queue_redraw()


## Brillo alrededor de lo señalado y una flecha que bota desde el bocadillo hasta ello.
func _draw() -> void:
	if not _placed or _leaving:
		return
	var r := _target_rect()
	if not r.has_area():
		return
	var accent := Themes.color("accent")
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	var ring := r.grow(8.0 + pulse * 6.0)
	for k in 4:
		var g := ring.grow(k * 4.0)
		draw_rect(g, Color(accent, 0.28 - k * 0.06), false, 4.0)
	draw_rect(ring, Color(accent, 0.75 + pulse * 0.25), false, 4.0)
	var box := Rect2(_box.position, _box.size)
	var below := r.get_center().y > box.get_center().y
	var x := clampf(r.get_center().x, box.position.x + 40.0, box.end.x - 40.0)
	var from := Vector2(x, box.end.y + 8.0) if below else Vector2(x, box.position.y - 8.0)
	var to := Vector2(r.get_center().x, ring.position.y - 6.0) if below else Vector2(r.get_center().x, ring.end.y + 6.0)
	var dir := (to - from).normalized()
	if dir == Vector2.ZERO:
		return
	var bounce := sin(_t * 6.0) * 8.0
	var tip := to - dir * (4.0 + bounce)
	draw_line(from, tip - dir * 16.0, Color(accent, 0.8), 6.0, true)
	var side := dir.orthogonal() * 16.0
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 26.0 + side, tip - dir * 26.0 - side]), accent)


func _on_box_input(event: InputEvent) -> void:
	if _pressed(event):
		accept_event()
		if typing():
			_label.visible_characters = -1
		else:
			dismiss()


## Tocar lo señalado también la despide (y el toque sigue su camino: compra, abre, cava…).
func _input(event: InputEvent) -> void:
	if _placed and _pressed(event):
		var r := _target_rect()
		if r.has_area() and r.grow(16.0).has_point(get_global_transform().affine_inverse() * event.position):
			dismiss()


static func _pressed(event: InputEvent) -> bool:
	return (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION)


func dismiss() -> void:
	if _leaving:
		return
	_leaving = true
	queue_redraw()
	var tw := create_tween().set_parallel()
	tw.tween_property(_box, "modulate:a", 0.0, 0.25)
	tw.tween_property(_box, "position:y", _box.position.y + 30.0, 0.25)
	tw.chain().tween_callback(func():
		dismissed.emit()
		queue_free())


## El retrato: Ferra a contraluz de la fragua, con la linterna del casco encendida.
## Parpadea y, mientras el texto se escribe, mueve la boca.
class Portrait extends Control:
	var t := 0.0
	var talking := false

	func _draw() -> void:
		var s := size.x / 132.0
		var c := size * 0.5
		var r := size.x * 0.5
		# fondo: la fragua, una brasa que respira
		var heat := 0.85 + 0.15 * sin(t * 2.3)
		for k in 14:
			var f := 1.0 - k / 14.0
			draw_circle(c, r * f, Color("3a160a").lerp(Color("ff8a3a"), (1.0 - f) * heat), true, -1, true)
		# chispas que suben
		for k in 6:
			var ph := fposmod(t * 0.5 + k * 0.17, 1.0)
			var p := c + Vector2((k - 2.5) * 16.0 + sin(t * 2.0 + k) * 5.0, 50.0 - ph * 110.0) * s
			draw_circle(p, 2.2 * s * (1.0 - ph), Color(1.0, 0.8, 0.4, 1.0 - ph), true, -1, true)
		var ink := Color("1a0f0c")
		var rim := Color(1.0, 0.62, 0.3, 0.9)
		# hombros y delantal de cuero
		var body := PackedVector2Array()
		for p in [Vector2(-60, 66), Vector2(-50, 30), Vector2(-24, 16), Vector2(24, 16), Vector2(50, 30), Vector2(60, 66)]:
			body.append(c + p * s)
		draw_colored_polygon(body, ink)
		draw_polyline(PackedVector2Array([body[1], body[2], body[3], body[4]]), rim, 2.0 * s, true)
		draw_rect(Rect2(c + Vector2(-16, 26) * s, Vector2(32, 40) * s), Color("3a2418"))
		# trenza sobre el hombro
		for k in 4:
			draw_circle(c + Vector2(22 + k * 3, -2 + k * 10) * s, 6.0 * s, ink, true, -1, true)
		# cabeza y cuello
		draw_rect(Rect2(c + Vector2(-8, 6) * s, Vector2(16, 14) * s), ink)
		var head := c + Vector2(0, -12) * s
		draw_circle(head, 24.0 * s, ink, true, -1, true)
		draw_arc(head, 24.0 * s, PI * 0.15, PI * 0.85, 16, rim, 2.0 * s, true)  # luz de la fragua por debajo
		# casco y linterna
		draw_colored_polygon(PackedVector2Array([head + Vector2(-28, -8) * s, head + Vector2(-22, -30) * s,
			head + Vector2(22, -30) * s, head + Vector2(28, -8) * s]), Color("2a1c14"))
		draw_rect(Rect2(head + Vector2(-32, -10) * s, Vector2(64, 6) * s), Color("2a1c14"))
		var lamp := head + Vector2(0, -24) * s
		for k in 6:
			draw_circle(lamp, (16.0 - k * 2.4) * s, Color(1.0, 0.85, 0.5, 0.07 + k * 0.03), true, -1, true)
		draw_circle(lamp, 4.5 * s, Color("fff2c8"), true, -1, true)
		# ojos: parpadean cada pocos segundos
		var blink := fposmod(t, 3.7) < 0.12
		var eye := Color("ffd98a")
		for x in [-9.0, 9.0]:
			if blink:
				draw_line(head + Vector2(x - 4, 0) * s, head + Vector2(x + 4, 0) * s, eye, 2.0 * s, true)
			else:
				draw_circle(head + Vector2(x, 0) * s, 3.0 * s, eye, true, -1, true)
		# boca: se abre y se cierra mientras habla
		var open := (0.5 + 0.5 * sin(t * 18.0)) * 5.0 if talking else 0.0
		draw_rect(Rect2(head + Vector2(-6, 10 - open * 0.3) * s, Vector2(12, 2.0 + open) * s), Color(0.95, 0.55, 0.3, 0.85))
		# marco
		draw_arc(c, r - 2.0, 0, TAU, 48, Themes.color("accent"), 3.0, true)
