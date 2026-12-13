class_name UpgradeRow
extends PanelContainer
## Una fila de la pestaña Mejoras: nombre, efecto y botón con el precio.

signal buy_requested(upgrade: Upgrade)

var upgrade: Upgrade
var _button: Button


func _init(u: Upgrade) -> void:
	upgrade = u
	custom_minimum_size = Vector2(0, 112)
	mouse_filter = Control.MOUSE_FILTER_PASS  # deja deslizar la lista empezando sobre la fila

	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var panel := Themes.color("panel")
	add_theme_stylebox_override("panel", Styles.box(panel, Color.TRANSPARENT, 18))

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 16)
	margin.add_child(hbox)

	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(texts)

	var title := Label.new()
	title.text = u.name
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", text)
	texts.add_child(title)

	var desc := Label.new()
	desc.text = u.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 21)
	desc.add_theme_color_override("font_color", accent.lerp(text, 0.4))
	texts.add_child(desc)

	_button = Button.new()
	_button.custom_minimum_size = Vector2(190, 0)
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_size_override("font_size", 26)
	_button.add_theme_stylebox_override("normal", Styles.box(accent, accent, 14))
	_button.add_theme_stylebox_override("hover", Styles.box(accent.lightened(0.1), accent, 14))
	_button.add_theme_stylebox_override("pressed", Styles.box(accent.darkened(0.2), accent, 14))
	_button.add_theme_stylebox_override("disabled", Styles.box(panel.darkened(0.25), panel, 14))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_button.add_theme_color_override(state, Themes.color("background"))
	_button.add_theme_color_override("font_disabled_color", text.darkened(0.5))
	_button.text = NumberFormat.format(u.cost, true)
	SafeTap.connect_tap(_button, func(): buy_requested.emit(upgrade))
	hbox.add_child(_button)


func refresh() -> void:
	var disabled := not Game.can_afford(upgrade.cost)
	if _button.disabled != disabled:
		_button.disabled = disabled
