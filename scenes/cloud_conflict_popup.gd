class_name CloudConflictPopup
extends Modal
## Al vincular una cuenta de Google que ya tenía partida (de otro móvil): ¿cuál se conserva?

var _snap: Dictionary


static func create(snapshot: Dictionary) -> CloudConflictPopup:
	var p := CloudConflictPopup.new()
	p._snap = snapshot
	return p


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.25)
	var ago := Time.get_unix_time_from_system() - float(_snap.get("saved_at", 0.0))
	add_label(36, text, tr("Ya tienes una partida guardada"))
	add_label(24, dim, tr("Esta cuenta de Google ya tiene una partida en la nube. ¿Cuál quieres conservar?"))
	add_label(24, text, tr("En la nube: %s producido en total, guardada hace %s") %
		[NumberFormat.format(float(_snap.get("all_time", 0.0))), NumberFormat.format_duration(ago)])
	add_label(24, text, tr("En este móvil: %s producido en total") % NumberFormat.format(Game.all_time_earned))
	add_button(tr("Usar la de la nube"), Themes.color("accent"), Themes.color("background")).pressed.connect(func():
		Cloud.restore(_snap)
		close()
		get_tree().reload_current_scene.call_deferred())
	add_button(tr("Quedarme con la de este móvil"), Themes.color("panel").lightened(0.12), text).pressed.connect(func():
		Cloud.upload(true)
		close())
	add_label(18, dim.darkened(0.2), tr("La otra se perderá."))
