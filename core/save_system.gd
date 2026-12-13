extends Node
## Guarda y carga la partida en disco, y calcula el tiempo que el jugador estuvo fuera.
##
## CUÁNDO SE GUARDA
##   - Cada AUTOSAVE_SECONDS segundos.
##   - Al pasar a segundo plano (Android: botón de inicio, llamada, apagar pantalla).
##   - Al cerrar la ventana o pulsar "atrás" en Android.
##   - Antes de cambiar de tema (modo desarrollo).
##
## CÓMO SE EVITA CORROMPER LA PARTIDA (p. ej. si el móvil se apaga a mitad de guardado)
##   1. Se escribe en <tema>.tmp
##   2. La partida anterior pasa a <tema>.bak
##   3. El .tmp se renombra a <tema>.json
##   Si el principal está dañado al cargar, se usa el .bak.
##
## TRAMPAS CON EL RELOJ DEL MÓVIL
##   Se guarda la hora más alta vista jamás ("max_time_seen") y nunca se reduce.
##   - Atrasar el reloj -> la ausencia sale negativa -> 0 ganancias.
##   - Adelantar el reloj -> como mucho cobra el límite de horas offline UNA vez; para volver
##     a cobrar tendría que esperar a que la hora real alcance a la falsa.

const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 10.0
const DEFAULT_DIR := "user://saves"

var save_dir: String = DEFAULT_DIR
## Para pruebas: si es >= 0 se usa como "hora actual" en lugar del reloj del sistema.
var time_override: float = -1.0

var _max_time_seen: float = 0.0
var _theme_id: String = ""
var _autosave: Timer


## En _init (no en _ready): otros autoloads que arrancan antes (Shop) ya necesitan save_dir.
func _init() -> void:
	# Las pruebas pasan --save-dir=<carpeta> para no tocar la partida real
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save-dir="):
			save_dir = arg.trim_prefix("--save-dir=")


func _ready() -> void:

	Themes.theme_will_change.connect(func(_old): save_game())
	Themes.theme_changed.connect(func(theme): load_game(theme.get("id", "")))

	_autosave = Timer.new()
	_autosave.wait_time = AUTOSAVE_SECONDS
	_autosave.timeout.connect(save_game)
	add_child(_autosave)
	_autosave.start()

	load_game(Themes.current.get("id", ""))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			save_game()
		NOTIFICATION_APPLICATION_RESUMED:
			_apply_time_away()


func now() -> float:
	return time_override if time_override >= 0.0 else Time.get_unix_time_from_system()


func path_for(theme_id: String, ext: String = "json") -> String:
	return save_dir.path_join("%s.%s" % [theme_id, ext])


# --- Guardar -------------------------------------------------------------------

func save_game() -> bool:
	if _theme_id.is_empty():
		return false
	_max_time_seen = maxf(_max_time_seen, now())
	var data := Game.get_save_data()
	data["version"] = SAVE_VERSION
	data["theme"] = _theme_id
	data["saved_at"] = now()
	data["max_time_seen"] = _max_time_seen

	DirAccess.make_dir_recursive_absolute(save_dir)
	var main_path := path_for(_theme_id)
	var tmp_path := path_for(_theme_id, "tmp")
	var bak_path := path_for(_theme_id, "bak")

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo guardar: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "", false, true))  # full_precision: no perder decimales
	file.close()

	if FileAccess.file_exists(main_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		DirAccess.rename_absolute(main_path, bak_path)
	var err := DirAccess.rename_absolute(tmp_path, main_path)
	if err != OK:
		push_error("No se pudo renombrar el guardado: %s" % error_string(err))
		return false
	return true


# --- Cargar --------------------------------------------------------------------

## Carga la partida del tema y aplica el tiempo fuera. Devuelve false si no había partida.
func load_game(theme_id: String) -> bool:
	_theme_id = theme_id
	_max_time_seen = 0.0
	var data := _read(path_for(theme_id))
	if data.is_empty():
		data = _read(path_for(theme_id, "bak"))
		if not data.is_empty():
			push_warning("Partida principal dañada; se cargó la copia de seguridad.")
	if data.is_empty():
		Game.reset()
		_max_time_seen = now()
		return false

	Game.load_save_data(_migrate(data))
	_max_time_seen = maxf(float(data.get("max_time_seen", 0.0)), float(data.get("saved_at", 0.0)))
	_apply_time_away()
	return true


## Borra la partida del tema activo y empieza de cero (botón de desarrollo).
func wipe() -> void:
	for ext in ["json", "bak", "tmp"]:
		var p := path_for(_theme_id, ext)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	Game.reset()
	_max_time_seen = now()


func _apply_time_away() -> void:
	var t := now()
	var away := t - _max_time_seen
	_max_time_seen = maxf(_max_time_seen, t)
	if away > 0.0:
		Game.apply_offline(away)


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()  # a diferencia de JSON.parse_string(), no llena el log si está dañado
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var parsed = json.data
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("version"):
		return {}
	return parsed


## Aquí se adaptarán partidas antiguas cuando cambie el formato (version 1 -> 2...).
func _migrate(data: Dictionary) -> Dictionary:
	return data
