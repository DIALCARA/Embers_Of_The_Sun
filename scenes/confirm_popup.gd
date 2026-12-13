class_name ConfirmPopup
extends Modal
## Ventana "¿Seguro?" para acciones que no se pueden deshacer.

var _question: String
var _confirm_text: String
var _on_confirm: Callable


static func create(question: String, confirm_text: String, on_confirm: Callable) -> ConfirmPopup:
	var p := ConfirmPopup.new()
	p._question = question
	p._confirm_text = confirm_text
	p._on_confirm = on_confirm
	return p


func _build() -> void:
	var text := Themes.color("text")
	add_label(32, text, _question)
	add_label(22, text.darkened(0.35), tr("No se puede deshacer."))
	add_button(_confirm_text, Color("#c0392b"), Color.WHITE).pressed.connect(func():
		_on_confirm.call()
		close()
	)
	add_button(tr("Cancelar"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)
