class_name OfflinePopup
extends Modal
## Ventana "¡Bienvenido de vuelta!": muestra lo ganado offline y lo cobra.

var _detail: Label
var _amount: Label
var _note: Label


func _build() -> void:
	var text := Themes.color("text")
	add_label(40, text, tr("¡Bienvenido de vuelta!"))
	_detail = add_label(24, text.darkened(0.2))
	_amount = add_label(64, Themes.color("accent"))
	_note = add_label(20, text.darkened(0.35))

	# Recompensa según el nivel de cuenta: sin vídeo (x1 gratis, x2 sin anuncios, x4 VIP)
	# y, si un vídeo la mejora, la opción de verlo (x2 gratis, x3 sin anuncios VIP).
	var free := Shop.reward_free_mult()
	var video := Shop.reward_video_mult()
	if video > free:
		var better := add_button(tr("Cobrar x%s  (ver vídeo)") % _m(video), Themes.color("accent"), Themes.color("background"))
		better.pressed.connect(func():
			better.disabled = true
			if not Shop.show_rewarded(_on_collect.bind(video)):
				better.disabled = false)
	var label := tr("Cobrar") if free <= 1.0 else tr("Cobrar x%s") % _m(free)
	var fill := Themes.color("accent") if video <= free else Themes.color("panel").lightened(0.12)
	add_button(label, fill, Themes.color("background") if video <= free else text).pressed.connect(_on_collect.bind(free))


static func _m(mult: float) -> String:
	return str(int(mult)) if mult == int(mult) else str(mult)


func show_earnings(amount: float, counted: float, away: float) -> void:
	var currency_name: String = Themes.current.get("currency", {}).get("name", "")
	_detail.text = tr("Estuviste fuera %s") % NumberFormat.format_duration(away)
	_amount.text = tr("+%s %s") % [NumberFormat.format(amount), currency_name]
	_note.text = (tr("Se cuentan como máximo %s fuera") % NumberFormat.format_duration(Game.offline_limit_seconds())) \
		if counted < away else tr("Fuera se produce al %d%%") % int(Game.offline_efficiency * 100.0)


func _on_collect(multiplier: float) -> void:
	Game.collect_offline(multiplier)
	Feedback.collect()
	close()
