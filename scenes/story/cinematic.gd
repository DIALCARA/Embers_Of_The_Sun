class_name Cinematic
extends Control
## Base de las cinemáticas: escenas dibujadas (StoryArt) con una frase cada una.
## Tocar completa el texto o pasa a la siguiente escena; cada una pasa sola tras unos segundos.
## La última muestra un título y un botón para terminar; "Saltar" termina en cualquier momento.
## Subclases: IntroCinematic (al empezar) y PrestigeCinematic (al volver a la superficie).
## Se muestran con main.play_cinematic(), en su propia capa por encima de todo.

signal finished

const CPS := 32.0  ## letras por segundo al escribir
const TEXT_DELAY := 0.6  ## espera antes de empezar a escribir
const HOLD := 3.5  ## segundos con el texto entero antes de pasar sola
const TEXT_COLOR := Color("f5ead6")
const ACCENT := Color("f2b134")

var index := -1
var _t := 0.0
var _changing := false
var _done := false
var _art: StoryArt
var _caption: Label
var _hint: Label
var _skip: Button
var _title: Label
var _subtitle: Label
var _start: Button
var _fade: ColorRect


# --- Lo que define cada subclase -------------------------------------------------------

## Frases en español, una por escena (se traducen al mostrarse).
func _lines() -> Array:
	return []


func _make_art() -> StoryArt:
	return StoryArt.new()


## Título grande de la última escena ("" = sin título).
func _title_text() -> String:
	return ""


## Texto pequeño bajo el título.
func _subtitle_text() -> String:
	return ""


func _button_text() -> String:
	return tr("Continuar")


## Tamaño de letra de las frases (los textos largos usan una más pequeña).
func _caption_size() -> int:
	return 36


## Al terminar (antes de desaparecer).
func _on_finish() -> void:
	pass


# --- Funcionamiento --------------------------------------------------------------------

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_art = _make_art()
	add_child(_art)

	# franja oscura abajo para que el texto se lea sobre cualquier dibujo
	var shade := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color(0, 0, 0, 0))
	grad.gradient.set_color(1, Color(0, 0, 0, 0.92))
	grad.fill_from = Vector2(0, 0)
	grad.fill_to = Vector2(0, 0.55)
	shade.texture = grad
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_bottom(shade, -520, 0, 0)
	add_child(shade)

	_caption = _label(_caption_size(), TEXT_COLOR)
	_anchor_bottom(_caption, -400, -150, 56)
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint = _label(22, TEXT_COLOR.darkened(0.4), tr("Toca para continuar"))
	_anchor_bottom(_hint, -130, -80, 56)

	_title = _label(72, ACCENT, _title_text())
	_title.add_theme_color_override("font_outline_color", Color("2a0c06"))
	_title.add_theme_constant_override("outline_size", 14)
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 650
	_title.offset_bottom = 760
	_subtitle = _label(28, TEXT_COLOR, _subtitle_text())
	_subtitle.add_theme_color_override("font_outline_color", Color("2a0c06"))
	_subtitle.add_theme_constant_override("outline_size", 8)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_subtitle.offset_top = 760
	_subtitle.offset_bottom = 810
	_start = _button(_button_text(), ACCENT, Color("22170f"), 30)
	_anchor_bottom(_start, -170, -76, 150)
	_start.pressed.connect(finish)

	_skip = _button(tr("Saltar") + "  ›", Color(0, 0, 0, 0.35), TEXT_COLOR.darkened(0.15), 24)
	_skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip.offset_left = -200
	_skip.offset_right = -24
	_skip.offset_top = _top_inset() + 24
	_skip.offset_bottom = _skip.offset_top + 64
	_skip.pressed.connect(finish)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	go_to(0)


func _process(delta: float) -> void:
	_t += delta
	_art.t = _t
	_art.queue_redraw()
	var shown := int(maxf(0.0, _t - TEXT_DELAY) * CPS)
	if not _changing and _caption.visible_characters != -1:
		if shown >= _caption.get_total_character_count():
			_caption.visible_characters = -1
		else:
			_caption.visible_characters = shown
	var complete := _caption.visible_characters == -1
	_hint.visible = complete and not is_last() and not _changing
	if is_last():
		_title.modulate.a = smoothstep(0.3, 2.0, _t)
		_subtitle.modulate.a = smoothstep(0.8, 2.4, _t)
		_start.modulate.a = smoothstep(2.0, 3.0, _t)
		_start.visible = _t > 2.0
	elif complete and not _changing and _t > _text_end() + HOLD:
		go_to(index + 1)


func is_last() -> bool:
	return index == _lines().size() - 1


## Toque en cualquier parte: si el texto aún se escribe, se completa; si no, siguiente escena.
## (Solo el evento de ratón: en el móvil cada toque llega también como ratón y contaría doble.)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance()


func advance() -> void:
	if _changing or _done:
		return
	if _caption.visible_characters != -1:
		_caption.visible_characters = -1
		_t = maxf(_t, _text_end())
	elif not is_last():
		go_to(index + 1)


## Cambia de escena con un fundido a negro (la primera aparece desde negro).
func go_to(i: int) -> void:
	_changing = true
	var t := create_tween()
	if index >= 0:
		Feedback.page()
		t.tween_property(_fade, "color:a", 1.0, 0.45)
	t.tween_callback(_show_scene.bind(i, 0.0))
	t.tween_property(_fade, "color:a", 0.0, 0.7)
	t.tween_callback(func(): _changing = false)


func _show_scene(i: int, at: float) -> void:
	index = i
	_t = at
	_art.scene = i
	_art.t = at
	_caption.text = tr(_lines()[i])
	_caption.visible_characters = 0
	_title.visible = is_last() and _title.text != ""
	_title.modulate.a = 0.0
	_subtitle.visible = is_last() and _subtitle.text != ""
	_subtitle.modulate.a = 0.0
	_start.visible = false
	_skip.visible = not is_last()


## Para capturas y pruebas: salta a un momento de una escena, sin fundidos.
func show_at(i: int, at: float) -> void:
	_show_scene(i, at)
	_fade.color.a = 0.0
	_changing = false
	_process(0.0)


func finish() -> void:
	if _done:
		return
	_done = true
	_on_finish()
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(func():
		finished.emit()
		queue_free())


## Momento en que el texto de la escena termina de escribirse.
func _text_end() -> float:
	return TEXT_DELAY + _caption.get_total_character_count() / CPS


func _top_inset() -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var screen := DisplayServer.screen_get_size()
	if screen.y <= 0:
		return 0.0
	return DisplayServer.get_display_safe_area().position.y * get_viewport_rect().size.y / float(screen.y)


func _label(font_size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


func _button(text: String, fill: Color, text_color: Color, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", Styles.box(fill, fill, 18))
	b.add_theme_stylebox_override("hover", Styles.box(fill.lightened(0.08), fill, 18))
	b.add_theme_stylebox_override("pressed", Styles.box(fill.darkened(0.15), fill, 18))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, text_color)
	add_child(b)
	return b


## Ancla un control al borde de abajo, a lo ancho, con márgenes laterales.
static func _anchor_bottom(c: Control, top: float, bottom: float, side: float) -> void:
	c.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	c.offset_top = top
	c.offset_bottom = bottom
	c.offset_left = side
	c.offset_right = -side
