class_name BarracksPopup
extends Modal
## El barracón (caseta de la superficie): donde descansa la cuadrilla. De momento, el turno extra
## (el multiplicador de producción: gratis según el nivel de cuenta o con un vídeo). Más adelante,
## la cuadrilla y los Hundidos liberados vivirán aquí.


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	add_label(36, text, tr("Barracón"))
	add_label(20, text.darkened(0.25), tr("Aquí descansa la cuadrilla. Si le pides un turno extra, la mina entera produce más durante unas horas."))
	add_label(28, accent, tr("Turno extra"))
	var hours := int(Shop.AD_BOOST_HOURS)
	if Shop.boost_active():
		add_label(24, Color("8ee06a"), tr("En marcha: producción x%d · quedan %s") % [int(Shop.boost_mult), NumberFormat.format_duration(Shop.boost_remaining())])
	var free_ok := Shop.can_claim_free_boost()
	var video := Shop.boost_video_mult()
	if free_ok:
		var b := add_button(tr("Turno extra gratis: x%d · %d h") % [int(Shop.reward_free_mult()), hours], accent, Themes.color("background"))
		b.pressed.connect(func():
			if Shop.boost_video_mult() > Shop.reward_free_mult():
				switch_to.emit(BoostPopup.new())
			else:
				Shop.claim_free_boost()
				close())
	elif video > 1.0 and Shop.can_watch_boost_ad():
		var b := add_button(tr("Ver un vídeo: x%d · %d h") % [int(video), hours], accent, Themes.color("background"))
		b.pressed.connect(func():
			close()
			Shop.watch_boost_ad())
	elif not Shop.boost_active():
		add_label(19, text.darkened(0.3), tr("La cuadrilla está descansando. Vuelve más tarde."))
	else:
		add_label(19, text.darkened(0.3), tr("No se pueden acumular más horas por ahora."))
	add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)
