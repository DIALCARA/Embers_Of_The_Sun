class_name JuntaPopup
extends Modal
## La oficina de la Junta (caseta de la superficie): volver a la superficie (sellar la mina y abrir
## otra, el prestige) con las reliquias que llevas, y los logros.


## ¿Ya se enseña lo de volver a la superficie? (desde el 10% del camino a la primera reliquia)
static func prestige_known() -> bool:
	return Game.relics > 0 or Game.all_time_earned >= Game.prestige_threshold * 0.1


## "!" en la caseta: volver a la superficie ya daría reliquias.
static func has_news() -> bool:
	return prestige_known() and Game.pending_relics() > 0


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var prestige: Dictionary = Themes.current.get("prestige", {})
	var relic_name: String = prestige.get("currency", tr("Reliquias"))
	add_label(36, text, tr("Oficina de la Junta"))
	add_label(28, accent, prestige.get("action", tr("Volver a la superficie")))
	if prestige_known():
		add_label(22, text, tr("Tienes %d %s  ·  producción +%s%%") % [Game.relics, I18n.lower(relic_name),
			NumberFormat.format_rate((Game.relic_multiplier() - 1.0) * 100.0)])
		var pending := Game.pending_relics()
		if pending > 0:
			add_label(22, accent, tr("Si vuelves ahora: +%d %s") % [pending, I18n.lower(relic_name)])
		add_button(tr("Ver qué pasaría") + "  ›", accent if pending > 0 else Themes.color("panel").lightened(0.12),
			Themes.color("background") if pending > 0 else text).pressed.connect(func(): switch_to.emit(PrestigePopup.new()))
	else:
		add_label(20, text.darkened(0.25), tr("Aún es pronto: la Junta te llamará cuando esta mina pueda dar su primera reliquia."))
	add_label(28, accent, tr("Logros"))
	add_label(20, text, tr("%d / %d logros  ·  +%s%% de producción") % [Game.achievements_unlocked_count(), Game.achievements.size(),
		NumberFormat.format_rate((Game.achievement_multiplier() - 1.0) * 100.0)])
	add_button(tr("Ver los logros") + "  ›", Themes.color("panel").lightened(0.12), text).pressed.connect(func(): switch_to.emit(AchievementsPopup.new()))
	add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)
