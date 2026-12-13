extends Node
## Notificaciones (solo Android, con el plugin DialcaraServices; en PC no hace nada):
##   - PUSH (Firebase Cloud Messaging) por temas: "all", "game_excavadora" y "lang_<idioma>".
##     Se envían desde la consola de Firebase -> Messaging, eligiendo el tema (p. ej. lang_es).
##   - AVISOS LOCALES que se programan al salir del juego y se cancelan al volver:
##     premio diario, mina llena y misiones diarias a punto de renovarse. Nunca de 22:00 a 9:00.
## El permiso del sistema (Android 13+) se pide una vez, al cobrar el primer premio diario.
## Estado de ESTE móvil (no viaja a la nube): <save_dir>/notifications.cfg

const STATE_FILE := "notifications.cfg"
const ID_LOGIN := 1
const ID_MINE_FULL := 2
const ID_MISSIONS := 3
const ID_SELENE := 4
const ID_CREW := 5
const QUIET_FROM := 22
const QUIET_TO := 9
const GAME_TOPIC := "game_excavadora"

## Plugin de Android (null en PC). Las pruebas pueden poner uno falso.
var native: Object = null
var enabled := true  ## interruptor de Opciones
var asked := false  ## ya se pidió el permiso del sistema
var _push_lang := ""


func _ready() -> void:
	if Engine.has_singleton("DialcaraServices"):
		native = Engine.get_singleton("DialcaraServices")
	load_state()
	I18n.changed.connect(sync_push)
	if native and enabled:
		sync_push()


func available() -> bool:
	return native != null


func _notification(what: int) -> void:
	if native == null or Saves.save_dir != Saves.DEFAULT_DIR:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			schedule()
		NOTIFICATION_APPLICATION_RESUMED:
			cancel_all()


## Xiaomi, Huawei, Oppo...: sin "inicio automático" el sistema bloquea los avisos con el juego cerrado.
func needs_autostart() -> bool:
	return native != null and native.has_method("needsAutostart") and native.needsAutostart()


func open_autostart() -> void:
	if native and native.has_method("openAutostartSettings"):
		native.openAutostartSettings()


## Aviso de prueba dentro de 'seconds' (para comprobar que llegan; no se cancela al volver).
const ID_TEST := 9


## Uno ya mismo (¿deja el móvil mostrar avisos?) y otro programado (¿deja que se despierten?).
func test(seconds := 20) -> void:
	if native == null:
		return
	if native.has_method("notifyNow"):
		native.notifyNow(ID_TEST + 1, "Embers of the Sun", tr("Aviso inmediato: los avisos del juego se ven."))
	native.scheduleLocal(ID_TEST, "Embers of the Sun", tr("Así te llegarán los avisos del juego."), seconds)


# --- Permiso e interruptor --------------------------------------------------------

## Tras cobrar un premio diario: pide el permiso del sistema la primera vez.
func maybe_ask() -> void:
	if native == null or not enabled or asked or native.hasNotificationPermission():
		return
	asked = true
	save_state()
	native.requestNotificationPermission()


func set_enabled(on: bool) -> void:
	enabled = on
	save_state()
	if native == null:
		return
	if on:
		if not native.hasNotificationPermission():
			native.requestNotificationPermission()
		sync_push()
	else:
		native.pushUnsubscribe(PackedStringArray(push_topics()))
		_push_lang = ""
		save_state()
		cancel_all()


# --- Push ------------------------------------------------------------------------

func push_topics() -> Array:
	return ["all", GAME_TOPIC, "lang_" + I18n.current]


## Suscribe este móvil a los temas (y cambia el de idioma si el jugador cambió de idioma).
func sync_push() -> void:
	if native == null or not enabled:
		return
	if not _push_lang.is_empty() and _push_lang != I18n.current:
		native.pushUnsubscribe(PackedStringArray(["lang_" + _push_lang]))
	native.pushInit(tr("Avisos del juego"), PackedStringArray(push_topics()))
	_push_lang = I18n.current
	save_state()


# --- Avisos locales --------------------------------------------------------------

## Avisos que se programarían ahora: [[id, título, texto, segundos], ...].
func plan() -> Array:
	var out := []
	if not enabled:
		return out
	var day := int(Missions.login_state().next) + 1
	var login_text := tr("Entra y cobra el premio del día %d.") % day
	if Missions.can_claim_login():
		out.append([ID_LOGIN, tr("Tu premio diario te espera"), login_text, _shift(3 * 3600.0)])
	else:
		out.append([ID_LOGIN, tr("Tu premio diario te espera"), login_text,
			_shift(Missions.resets_in("daily") + 10 * 3600.0)])  # mañana a las 10:00
	if Game.production_per_second() > 0.0:
		out.append([ID_MINE_FULL, tr("Tu mina está llena"),
			tr("Tus mineros ya no pueden guardar más. ¡Vuelve a cobrar!"), _shift(Game.offline_limit_seconds())])
	var pending := Missions.missions("daily").any(func(m): return not m.claimed)
	var before_reset := Missions.resets_in("daily") - 2 * 3600.0
	if pending and before_reset > 3600.0 and _shift(before_reset) == int(before_reset):
		out.append([ID_MISSIONS, tr("Tus misiones diarias terminan pronto"),
			tr("Quedan 2 horas para completarlas y cobrar sus premios."), int(before_reset)])
	# La próxima Noche de Selene (luna llena real), si el jugador ya conoce a Selene
	if Workshop.selene_main >= 1:
		var now := Saves.now()
		var wait := Selene.next_night_in(now)
		if wait <= 0.0:  # ya es de noche: la siguiente
			wait = Selene.night_left(now) + 60.0
			wait += Selene.next_night_in(now + wait)
		out.append([ID_SELENE, tr("Noche de Selene"),
			tr("Hay luna llena: Selene se refleja en un charco de plata junto a tu mina."), _shift(wait + 3600.0)])
	# La cuadrilla de expedición vuelve con geodas
	var back := Workshop.next_trip_in()
	if back > 0.0:
		out.append([ID_CREW, tr("Tu cuadrilla ha vuelto"),
			tr("Han subido por la Grieta con geodas. Entra a recogerlas."), _shift(back + 30.0)])
	return out


func schedule() -> void:
	cancel_all()
	for n in plan():
		native.scheduleLocal(n[0], n[1], n[2], n[3])


func cancel_all() -> void:
	if native == null:
		return
	for id in [ID_LOGIN, ID_MINE_FULL, ID_MISSIONS, ID_SELENE, ID_CREW]:
		native.cancelLocal(id)


## Si el aviso caería en horas de descanso (22:00-9:00 locales), se pasa a las 9:00.
func _shift(delay: float) -> int:
	var bias := float(Time.get_time_zone_from_system().bias) * 60.0
	var hour := fposmod(Saves.now() + delay + bias, 86400.0) / 3600.0
	if hour >= QUIET_FROM:
		delay += (24.0 - hour + QUIET_TO) * 3600.0
	elif hour < QUIET_TO:
		delay += (QUIET_TO - hour) * 3600.0
	return int(delay)


# --- Estado ------------------------------------------------------------------------

func _path() -> String:
	return Saves.save_dir.path_join(STATE_FILE)


func load_state() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_path())
	enabled = cfg.get_value("notify", "enabled", true)
	asked = cfg.get_value("notify", "asked", false)
	_push_lang = cfg.get_value("notify", "push_lang", "")


func save_state() -> void:
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	var cfg := ConfigFile.new()
	cfg.set_value("notify", "enabled", enabled)
	cfg.set_value("notify", "asked", asked)
	cfg.set_value("notify", "push_lang", _push_lang)
	cfg.save(_path())
