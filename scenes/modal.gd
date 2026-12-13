class_name Modal
extends Control
## Base para ventanas emergentes: fondo oscurecido, panel centrado con los colores del tema
## y utilidades para añadir textos y botones. Las subclases rellenan 'content' en _build().

signal closed
## Pide a la pantalla que cierre esta ventana y abra otra (p. ej. Tienda -> Pase de temporada).
signal switch_to(modal: Modal)

var content: VBoxContainer
## true: el contenido va dentro de una lista desplazable (ventanas largas como la Tienda).
var scrollable := false
var _scroll: ScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # bloquea los toques al juego de detrás

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel",
		Styles.box(Themes.color("panel"), Themes.color("accent"), 28, 4))
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(margin)

	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 18)
	if scrollable:
		panel.custom_minimum_size.x = 660
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.scroll_deadzone = 12
		_scroll.custom_minimum_size = Vector2(0, minf(1150.0, get_viewport_rect().size.y * 0.78))
		margin.add_child(_scroll)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_scroll.add_child(content)
	else:
		margin.add_child(content)

	_build()

	# Entrada suave: el panel aparece con un pequeño "pop"
	panel.pivot_offset = panel.size / 2.0
	panel.resized.connect(func(): panel.pivot_offset = panel.size / 2.0)
	panel.scale = Vector2.ONE * 0.85
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.15)
	t.tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Las subclases añaden aquí su contenido.
func _build() -> void:
	pass


## Vuelve a construir el contenido (tras una compra, por ejemplo) sin perder la posición de la lista.
func rebuild() -> void:
	var keep := _scroll.scroll_vertical if _scroll else 0
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_build()
	if _scroll:
		await get_tree().process_frame
		_scroll.scroll_vertical = keep


func close() -> void:
	closed.emit()
	queue_free()


func add_label(size: int, color: Color, text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	content.add_child(l)
	return l


func add_button(text: String, fill: Color, text_color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 84)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_stylebox_override("normal", Styles.box(fill, fill, 18))
	b.add_theme_stylebox_override("hover", Styles.box(fill.lightened(0.08), fill, 18))
	b.add_theme_stylebox_override("pressed", Styles.box(fill.darkened(0.15), fill, 18))
	var off := Themes.color("panel").darkened(0.25)
	b.add_theme_stylebox_override("disabled", Styles.box(off, off, 18))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, text_color)
	b.add_theme_color_override("font_disabled_color", Themes.color("text").darkened(0.5))
	content.add_child(b)
	return b


## Fila "Texto ........ [Sí/No]". (El CheckButton de Godot es diminuto en móvil y no usa el tema.)
func add_toggle(text: String, value: bool, on_toggled: Callable) -> Button:
	var row := HBoxContainer.new()
	content.add_child(row)

	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Themes.color("text"))
	row.add_child(label)

	var accent := Themes.color("accent")
	var off := Themes.color("panel").darkened(0.3)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 72)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_stylebox_override("normal", Styles.box(off, off, 36))
	b.add_theme_stylebox_override("hover", Styles.box(off, off, 36))
	b.add_theme_stylebox_override("pressed", Styles.box(accent, accent, 36))
	b.add_theme_stylebox_override("hover_pressed", Styles.box(accent, accent, 36))
	b.add_theme_color_override("font_color", Themes.color("text").darkened(0.3))
	b.add_theme_color_override("font_hover_color", Themes.color("text").darkened(0.3))
	b.add_theme_color_override("font_pressed_color", Themes.color("background"))
	b.add_theme_color_override("font_hover_pressed_color", Themes.color("background"))
	b.text = tr("Sí") if value else tr("No")
	b.toggled.connect(func(on: bool):
		b.text = tr("Sí") if on else tr("No")
		on_toggled.call(on)
	)
	row.add_child(b)
	return b
