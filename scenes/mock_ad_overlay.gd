class_name MockAdOverlay
extends Control
## Pantalla de "anuncio simulado" (solo desarrollo): ocupa todo, cuenta atrás y desaparece.
## Con AdMob real, esta pantalla no existe: el anuncio lo muestra el propio SDK.

var _seconds: float
var _title: String
var _label: Label


static func create(seconds: float, title := I18n.t("VÍDEO SIMULADO")) -> MockAdOverlay:
	var o := MockAdOverlay.new()
	o._seconds = seconds
	o._title = title
	return o


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 36)
	add_child(_label)


func _process(delta: float) -> void:
	_seconds -= delta
	_label.text = "%s\n\n%d" % [_title, ceili(maxf(_seconds, 0.0))]
	if _seconds <= 0.0:
		queue_free()
