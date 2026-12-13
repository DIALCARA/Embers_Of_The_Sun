extends Node
## Preferencias del jugador (independientes de la partida y del tema).

signal changed
## Opciones → "Ver la historia" (lo atiende la pantalla principal).
signal intro_requested

const PATH := "user://settings.cfg"

var sound_enabled := true
var music_enabled := true
var vibration_enabled := true
## Ya vio la intro (IntroCinematic): no vuelve a salir sola al abrir el juego.
var intro_seen := false


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		sound_enabled = cfg.get_value("audio", "sound", true)
		music_enabled = cfg.get_value("audio", "music", true)
		vibration_enabled = cfg.get_value("feedback", "vibration", true)
		intro_seen = cfg.get_value("general", "intro_seen", false)


func set_sound(enabled: bool) -> void:
	sound_enabled = enabled
	save()


func set_music(enabled: bool) -> void:
	music_enabled = enabled
	save()


func set_vibration(enabled: bool) -> void:
	vibration_enabled = enabled
	save()


## En las pruebas (--save-dir) no se guarda: settings.cfg es el de verdad.
func mark_intro_seen() -> void:
	intro_seen = true
	if Saves.save_dir == Saves.DEFAULT_DIR:
		save()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sound", sound_enabled)
	cfg.set_value("audio", "music", music_enabled)
	cfg.set_value("feedback", "vibration", vibration_enabled)
	cfg.set_value("general", "language", I18n.choice)
	cfg.set_value("general", "intro_seen", intro_seen)
	cfg.save(PATH)
	changed.emit()
