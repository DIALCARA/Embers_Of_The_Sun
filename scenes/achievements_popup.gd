class_name AchievementsPopup
extends Modal
## Los logros (se abren desde la oficina de la Junta): resumen, acceso a los hitos y la lista.

var _rows: Array = []


func _init() -> void:
	scrollable = true


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	add_label(36, text, tr("Logros"))
	add_label(20, text, tr("%d / %d logros  ·  +%s%% de producción") % [Game.achievements_unlocked_count(), Game.achievements.size(),
		NumberFormat.format_rate((Game.achievement_multiplier() - 1.0) * 100.0)])
	var hitos := add_button(tr("Ver los hitos de los generadores") + "  ›", Themes.color("panel").lightened(0.12), accent)
	SafeTap.connect_tap(hitos, func(): switch_to.emit(MilestonesPopup.new()))
	_rows.clear()
	for a in Game.achievements:
		var row := AchievementRow.new(a)
		content.add_child(row)
		row.refresh()
		_rows.append(row)
	SafeTap.connect_tap(add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text), close)
