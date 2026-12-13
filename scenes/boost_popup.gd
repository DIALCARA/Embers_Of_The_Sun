class_name BoostPopup
extends Modal
## Elegir boost cuando hay dos opciones (Sin anuncios VIP): gratis sin vídeo, o mejor viendo un vídeo.


func _build() -> void:
	var text := Themes.color("text")
	var hours := int(Shop.AD_BOOST_HOURS)
	add_label(34, text, tr("Boost de producción"))
	add_label(21, text.darkened(0.25), tr("Toda tu producción se multiplica durante %d h.") % hours)
	var video := Shop.boost_video_mult()
	add_button(tr("x%s durante %d h  (ver vídeo)") % [_m(video), hours], Themes.color("accent"), Themes.color("background")) \
		.pressed.connect(func():
			Shop.watch_boost_ad()
			close())
	add_button(tr("x%s durante %d h  (gratis)") % [_m(Shop.reward_free_mult()), hours], Themes.color("panel").lightened(0.12), text) \
		.pressed.connect(func():
			Shop.claim_free_boost()
			close())
	add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)


static func _m(mult: float) -> String:
	return str(int(mult)) if mult == int(mult) else str(mult)
