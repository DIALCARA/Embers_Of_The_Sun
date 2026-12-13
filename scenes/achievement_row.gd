class_name AchievementRow
extends PanelContainer
## Fila de la pestaña Logros: nombre, descripción y progreso (o "Hecho").

var achievement: Achievement
var _status: Label
var _bar: ProgressBar
var _was_unlocked := false


func _init(a: Achievement) -> void:
	achievement = a
	custom_minimum_size = Vector2(0, 96)
	mouse_filter = Control.MOUSE_FILTER_PASS

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 14)
	margin.add_child(hbox)

	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(texts)

	var title := Label.new()
	title.text = a.name
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Themes.color("text"))
	texts.add_child(title)

	var desc := Label.new()
	desc.text = a.description
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.add_theme_font_size_override("font_size", 20)
	desc.add_theme_color_override("font_color", Themes.color("text").darkened(0.35))
	texts.add_child(desc)

	var right := VBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.custom_minimum_size = Vector2(170, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(right)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 22)
	right.add_child(_status)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.max_value = 1.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", Styles.box(Themes.color("background"), Color.TRANSPARENT, 5))
	_bar.add_theme_stylebox_override("fill", Styles.box(Themes.color("accent"), Color.TRANSPARENT, 5))
	right.add_child(_bar)

	_apply_state(true)


func refresh() -> void:
	if achievement.unlocked != _was_unlocked:
		_apply_state(true)
	if not achievement.unlocked:
		var text := "%s / %s" % [NumberFormat.format(achievement.current(Game)), NumberFormat.format(achievement.target)]
		if _status.text != text:
			_status.text = text
		_bar.value = achievement.progress(Game)


func _apply_state(_force: bool) -> void:
	_was_unlocked = achievement.unlocked
	var accent := Themes.color("accent")
	var panel := Themes.color("panel")
	if achievement.unlocked:
		add_theme_stylebox_override("panel", Styles.box(panel, accent, 18, 3))
		_status.text = tr("Hecho")
		_status.add_theme_color_override("font_color", accent)
		_bar.visible = false
		modulate = Color.WHITE
	else:
		add_theme_stylebox_override("panel", Styles.box(panel.darkened(0.15), Color.TRANSPARENT, 18))
		_status.add_theme_color_override("font_color", Themes.color("text").darkened(0.3))
		_bar.visible = true
		modulate = Color(1, 1, 1, 0.75)
