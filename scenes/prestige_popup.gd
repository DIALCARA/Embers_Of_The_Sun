class_name PrestigePopup
extends Modal
## Ventana de prestige: qué tienes, qué ganarías, qué se pierde y qué se conserva.


func _build() -> void:
	var prestige: Dictionary = Themes.current.get("prestige", {})
	var relic_name: String = prestige.get("currency", tr("Reliquias"))
	var currency_name: String = Themes.current.get("currency", {}).get("name", "")
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var gained := Game.pending_relics()
	var bonus_pct := int(round(Game.relic_bonus * 100.0))

	add_label(36, text, prestige.get("action", tr("Reiniciar")))
	add_label(21, text.darkened(0.25), prestige.get("description",
		tr("Empiezas de cero, pero tus %s se conservan y aumentan toda tu producción un %d%% por unidad, para siempre.")
		% [I18n.lower(relic_name), bonus_pct]))

	add_label(26, text, tr("Tienes %d %s  ·  producción +%s%%") % [
		Game.relics, relic_name, _pct(Game.relic_multiplier())])

	if gained > 0:
		add_label(44, accent, tr("+%d %s") % [gained, relic_name])
		if Themes.current.get("id", "") == "excavadora":  # las reliquias de la Tierra tienen nombre
			var names := PackedStringArray()
			for i in range(Game.relics, Game.relics + mini(gained, 3)):
				names.append(Workshop.relic_name(i))
			var more := tr(" y %d más") % (gained - 3) if gained > 3 else ""
			add_label(20, Color("e8d8b0"), tr("Te llevarás: %s") % ", ".join(names) + more)
		add_label(22, text.darkened(0.15), tr("Tu bonus pasaría de +%s%% a +%s%%") % [
			_pct(Game.relic_multiplier()), _pct(Game.relic_multiplier(Game.relics + gained))])
		# Consejo: reiniciar compensa más cuando la ganancia es al menos igual a lo que ya tienes
		if gained < Game.relics:
			add_label(19, text.darkened(0.4),
				tr("Consejo: suele convenir esperar a ganar al menos %d (tantas como tienes).") % Game.relics)
	else:
		var missing := Game.next_relic_at() - Game.all_time_earned
		add_label(24, text.darkened(0.15), tr("Gana %s %s más para conseguir %s") % [
			NumberFormat.format(missing, true), currency_name,
			tr("tu primera reliquia") if Game.relics == 0 else tr("la siguiente")])

	var cap := Game.generator_cap()
	var step := int(Game.cap_rules.get("per_prestige", 0))
	if cap > 0 and step > 0 and cap < Game.generator_cap_max():  # el pozo nuevo se apuntala mejor
		add_label(21, accent, tr("Tope de generadores: %d → %d") % [cap, mini(cap + step, Game.generator_cap_max())])
	if Combat.VEIN_GEODES.size() > 0 and Combat.completed.size() > 0:
		add_label(19, text.darkened(0.3), tr("En la mina nueva, cada expedición vuelve a tener su veta: geodas de más al ganarla."))
	add_label(19, text.darkened(0.4),
		tr("Se reinicia: %s, generadores y mejoras.  Se conserva: %s.") % [I18n.lower(currency_name), I18n.lower(relic_name)])

	var go := add_button(prestige.get("action", tr("Reiniciar")), accent, Themes.color("background"))
	go.disabled = gained < 1
	go.pressed.connect(func():
		Game.prestige()
		Saves.save_game()  # que un cierre inesperado justo ahora no deshaga el prestige
		close()
	)
	add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text).pressed.connect(close)


## Multiplicador -> porcentaje extra: 1.3 -> "30", 11.0 -> "1000"
static func _pct(multiplier: float) -> String:
	return NumberFormat.format_rate((multiplier - 1.0) * 100.0)
