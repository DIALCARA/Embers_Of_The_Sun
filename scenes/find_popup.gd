class_name FindPopup
extends Modal
## "¡Un cofre perdido!": cuando abrir el hallazgo requiere ver un vídeo
## (cuentas gratis, o Sin anuncios tras sus 3 de la hora).

var _on_open: Callable


static func create(on_open: Callable) -> FindPopup:
	var p := FindPopup.new()
	p._on_open = on_open
	return p


func _build() -> void:
	var text := Themes.color("text")
	add_label(36, text, tr("¡Un cofre perdido!"))
	var why := tr("Ábrelo viendo un vídeo: puede traer oro, gemas o un frenesí de producción.")
	if Shop.tier() == Shop.Tier.NO_ADS:
		why = tr("Ya abriste %d esta hora sin vídeo. Ábrelo viendo uno.") % Shop.FIND_FREE_PER_HOUR
	add_label(22, text.darkened(0.25), why)
	add_button(tr("Abrir  (ver vídeo)"), Themes.color("accent"), Themes.color("background")).pressed.connect(func():
		Shop.show_rewarded(_on_open)
		close())
	add_button(tr("Dejarlo"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)
