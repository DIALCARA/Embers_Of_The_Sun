class_name Toast
extends PanelContainer
## Aviso que baja desde arriba unos segundos ("¡Logro desbloqueado!") y se va solo.
## Varios avisos seguidos se muestran uno detrás de otro (ver ToastQueue en main).

signal finished

const SHOW_SECONDS := 2.6


static func create(title: String, subtitle: String) -> Toast:
	var t := Toast.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_stylebox_override("panel",
		Styles.box(Themes.color("panel"), Themes.color("accent"), 20, 3, 24))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(box)
	for pair in [[title, 26, Themes.color("accent")], [subtitle, 22, Themes.color("text")]]:
		var l := Label.new()
		l.text = pair[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", pair[2])
		box.add_child(l)
	return t


## Llamar después de add_child(): entra desde arriba, espera y sale.
## 'top' es la altura a la que se para, o un Callable que la da (se mide ya con todo colocado).
func play(top) -> void:
	await get_tree().process_frame  # para conocer su tamaño
	var top_y: float = top.call() if top is Callable else float(top)
	var parent_w: float = get_parent().size.x
	position = Vector2((parent_w - size.x) / 2.0, -size.y - 10.0)
	var t := create_tween()
	t.tween_property(self, "position:y", top_y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(SHOW_SECONDS)
	t.tween_property(self, "position:y", -size.y - 10.0, 0.3).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		finished.emit()
		queue_free()
	)
