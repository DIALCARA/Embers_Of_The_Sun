extends Node
## Nube: Firebase (proyecto "dialcara-labs-tech", compartido por todos los juegos de Dialcara),
## hablando por REST con HTTPRequest. Lo único nativo (plugin DialcaraServices) es pedir el token
## de Google en el móvil.
##
## CUENTA
##   La primera vez se crea una cuenta ANÓNIMA (sin pantallas). Su "refresh token" se guarda en
##   <save_dir>/cloud.json. El jugador puede VINCULARLA con Google (mismo uid, nada se pierde) para
##   recuperar la partida en otro móvil. Si esa cuenta de Google ya tenía partida (otro móvil),
##   se le pregunta cuál quiere conservar (señal google_result "conflict").
##
## DOCUMENTOS (reglas: firebase/firestore.rules)
##   players/{uid}/saves/excavadora  la partida: todos los .json de <save_dir> salvo cloud.json
##   players/{uid}                   perfil entre juegos: games.excavadora = progreso (bonus en
##                                   los próximos juegos de Dialcara con la misma cuenta de Google)
##   contacts/{uid}                  correo para avisar de juegos nuevos (solo con permiso)
##
## CUÁNDO SE SUBE
##   Al arrancar, cada UPLOAD_EVERY segundos y al pasar a segundo plano; solo si algo cambió.
##   Solo en el móvil, o en PC con el argumento --cloud (pruebas). Sin conexión no pasa nada.
##   Tras "Borrar mis datos" queda en pausa hasta que el jugador la reactive.

signal status_changed
## status: "linked" | "conflict" (info = copia de la nube, ver fetch()) | "cancelled" | "error"
signal google_result(status: String, info: Dictionary)
signal _google_done(result: Dictionary)

const API_KEY := "AIzaSyDJ_1lHX7ekF6ruUI6uX_AvKNPcsOETtOA"  # pública por diseño (identifica el proyecto)
const PROJECT_ID := "dialcara-labs-tech"
const GAME_ID := "excavadora"
const STATE_FILE := "cloud.json"
const UPLOAD_EVERY := 600.0
const FORMAT_VERSION := 1

const AUTH_URL := "https://identitytoolkit.googleapis.com/v1/accounts:"
const TOKEN_URL := "https://securetoken.googleapis.com/v1/token?key="
const DB_URL := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/"

var enabled := false
## Plugin de Android (null en PC). Las pruebas pueden poner uno falso.
var native: Object = null
var uid := ""
var provider := "anonymous"  ## "anonymous" | "google"
var account_email := ""  ## correo de la cuenta de Google vinculada
var contact_email := ""  ## correo dejado para recibir novedades ("" = no)
var paused := false  ## true tras "Borrar mis datos": no se sube nada hasta reactivarla
var last_upload := 0.0  ## hora real (unix) de la última subida correcta; 0 = nunca
var last_error := ""
var busy := false

var _refresh_token := ""
var _id_token := ""
var _token_expires := 0.0
var _install_id := ""
var _last_hash := ""
var _first_seen := 0.0
var _profile_day := -1


func _ready() -> void:
	enabled = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--cloud")
	if Engine.has_singleton("DialcaraServices"):
		native = Engine.get_singleton("DialcaraServices")
		native.google_signed_in.connect(func(token: String, email: String, name: String):
			_google_done.emit({"token": token, "email": email, "name": name}))
		native.google_failed.connect(func(reason: String): _google_done.emit({"error": reason}))
	load_state()
	if not enabled:
		return
	var timer := Timer.new()
	timer.wait_time = UPLOAD_EVERY
	timer.timeout.connect(upload)
	add_child(timer)
	timer.start()
	# En las pruebas la subida la controla la propia prueba
	if Saves.save_dir == Saves.DEFAULT_DIR:
		upload.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and enabled and Saves.save_dir == Saves.DEFAULT_DIR:
		upload()


func signed_in() -> bool:
	return not uid.is_empty()


func can_link_google() -> bool:
	return enabled and native != null and provider != "google"


## Texto corto para Opciones.
func status_text() -> String:
	if paused:
		return tr("Copia en la nube: desactivada")
	if busy:
		return tr("Copia en la nube: guardando…")
	if last_upload <= 0.0:
		return tr("Copia en la nube: pendiente")
	return tr("Copia en la nube: hace %s") % NumberFormat.format_duration(_now() - last_upload)


# --- Cuenta --------------------------------------------------------------------

## Deja un token válido (renueva o crea la cuenta anónima). false si no hay conexión.
func ensure_auth() -> bool:
	if not _id_token.is_empty() and _now() < _token_expires - 60.0:
		return true
	if not _refresh_token.is_empty():
		var r := await _http(HTTPClient.METHOD_POST, TOKEN_URL + API_KEY,
			"grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode(),
			"application/x-www-form-urlencoded")
		if r.code == 200:
			_set_tokens(r.data.get("id_token", ""), r.data.get("refresh_token", ""),
				r.data.get("user_id", uid), float(r.data.get("expires_in", "3600")))
			return true
		if r.code != 400:  # sin conexión o error del servidor: se reintenta luego
			last_error = "token %d" % r.code
			return false
		# 400 = la cuenta ya no existe o el token se revocó: se crea otra (anónima)
		_refresh_token = ""
		provider = "anonymous"
		account_email = ""
	var s := await _http(HTTPClient.METHOD_POST, AUTH_URL + "signUp?key=" + API_KEY,
		JSON.stringify({"returnSecureToken": true}))
	if s.code != 200:
		last_error = "signUp %d" % s.code
		return false
	_set_tokens(s.data.get("idToken", ""), s.data.get("refreshToken", ""),
		s.data.get("localId", ""), float(s.data.get("expiresIn", "3600")))
	return true


func _set_tokens(id_token: String, refresh: String, user: String, expires_in: float) -> void:
	_id_token = id_token
	_refresh_token = refresh
	_token_expires = _now() + expires_in
	if user != uid:
		_last_hash = ""  # cuenta nueva: hay que subir aunque no haya cambios
		_profile_day = -1
	uid = user
	_save_state()


## Pide al plugin la cuenta de Google: {"token", "email", "name"} o {"error": motivo}.
func google_token() -> Dictionary:
	if native == null:
		return {"error": "unavailable"}
	native.googleSignIn()
	return await _google_done


## Botón "Vincular con Google". El resultado llega por la señal google_result.
func link_google() -> void:
	var g := await google_token()
	if g.has("error"):
		google_result.emit("cancelled" if g.error == "cancelled" else "error", g)
		return
	await link_with_google_token(g.token, g.get("email", ""))


func link_with_google_token(google_id_token: String, email := "") -> void:
	busy = true
	status_changed.emit()
	var status := "error"
	var info := {}
	if await ensure_auth():
		var r := await _idp(google_id_token, true)
		var err := _error_message(r)
		if r.code == 200 and err.is_empty():
			# Vinculada: la cuenta anónima pasa a ser de Google, con el mismo uid
			_set_tokens(r.data.idToken, r.data.refreshToken, r.data.localId, float(r.data.get("expiresIn", "3600")))
			_set_google(r.data.get("email", email))
			status = "linked"
		elif err.contains("FEDERATED_USER_ID_ALREADY_LINKED") or err.contains("EMAIL_EXISTS"):
			# Esa cuenta de Google ya existe (otro móvil): se entra en ella
			var s := await _idp(google_id_token, false)
			if s.code == 200 and _error_message(s).is_empty():
				await _delete_remote_docs()  # la cuenta anónima de este móvil ya no hace falta
				await _http(HTTPClient.METHOD_POST, AUTH_URL + "delete?key=" + API_KEY,
					JSON.stringify({"idToken": _id_token}))
				_set_tokens(s.data.idToken, s.data.refreshToken, s.data.localId, float(s.data.get("expiresIn", "3600")))
				_set_google(s.data.get("email", email))
				if not contact_email.is_empty():
					await save_contact(contact_email)
				var snap := await fetch()
				if snap.has("files"):
					status = "conflict"
					info = snap
				else:
					status = "linked"
			else:
				info = {"error": _error_message(s)}
		else:
			info = {"error": err if not err.is_empty() else "http %d" % r.code}
	busy = false
	if status == "linked":
		paused = false
		_save_state()
		upload(true)
	status_changed.emit()
	google_result.emit(status, info)


func _set_google(email: String) -> void:
	provider = "google"
	account_email = email
	_save_state()


func _idp(google_id_token: String, link: bool) -> Dictionary:
	var body := {
		"postBody": "id_token=%s&providerId=google.com" % google_id_token,
		"requestUri": "http://localhost",
		"returnSecureToken": true,
		"returnIdpCredential": true,
	}
	if link:
		body["idToken"] = _id_token
	return await _http(HTTPClient.METHOD_POST, AUTH_URL + "signInWithIdp?key=" + API_KEY, JSON.stringify(body))


func _error_message(r: Dictionary) -> String:
	var e = r.data.get("error", {})
	return str(r.data.get("errorMessage", e.get("message", "") if e is Dictionary else ""))


# --- Subir y bajar -------------------------------------------------------------

## Sube la partida si cambió desde la última subida (o siempre con force).
func upload(force := false) -> bool:
	if busy or paused:
		return false
	busy = true
	status_changed.emit()
	var ok := await _upload(force)
	busy = false
	status_changed.emit()
	return ok


func _upload(force: bool) -> bool:
	Saves.save_game()
	var files := collect_files()
	var data := JSON.stringify(files)
	var digest := _digest(files)
	if digest == _last_hash and not force:
		return true
	if not await ensure_auth():
		return false
	var fields := {
		"data": {"stringValue": data},
		"saved_at": {"doubleValue": _now()},
		"version": {"integerValue": str(FORMAT_VERSION)},
		"device": {"stringValue": _install_id},
		"summary": _encode({"all_time": Game.all_time_earned, "relics": Game.relics}),
	}
	var r := await _http(HTTPClient.METHOD_PATCH, _doc_url("players/%s/saves/%s" % [uid, GAME_ID]),
		JSON.stringify({"fields": fields}))
	if r.code != 200:
		last_error = "upload %d" % r.code
		return false
	last_upload = _now()
	last_error = ""
	_last_hash = digest
	_save_state()
	await _update_profile()
	return true


## Perfil entre juegos (una vez al día): lo leerán los próximos juegos de Dialcara.
func _update_profile() -> void:
	var day := int(_now() / 86400.0)
	if day == _profile_day:
		return
	var game := {
		"first_seen": _first_seen,
		"last_seen": _now(),
		"all_time": Game.all_time_earned,
		"relics": Game.relics,
		"prestiges": Game.prestige_count,
	}
	var r := await _http(HTTPClient.METHOD_PATCH,
		_doc_url("players/" + uid) + "&updateMask.fieldPaths=games." + GAME_ID,
		JSON.stringify({"fields": {"games": _encode({GAME_ID: game})}}))
	if r.code == 200:
		_profile_day = day
		_save_state()


## Juegos de Dialcara jugados con esta cuenta: {"excavadora": {"first_seen", "all_time", ...}, ...}.
## Sirve en los próximos juegos para dar el bonus de bienvenida (con la misma cuenta de Google).
func owned_games() -> Dictionary:
	if not await ensure_auth():
		return {}
	var r := await _http(HTTPClient.METHOD_GET, _doc_url("players/" + uid))
	if r.code != 200:
		return {}
	var games = _decode(r.data.get("fields", {}).get("games", {}))
	return games if games is Dictionary else {}


## Baja la copia de la nube: {"files": {...}, "saved_at", "device", "all_time"};
## {"none": true} si no hay copia; {} si falló.
func fetch() -> Dictionary:
	if not await ensure_auth():
		return {}
	var r := await _http(HTTPClient.METHOD_GET, _doc_url("players/%s/saves/%s" % [uid, GAME_ID]))
	if r.code == 404:
		return {"none": true}
	if r.code != 200:
		last_error = "fetch %d" % r.code
		return {}
	var f: Dictionary = r.data.get("fields", {})
	var files = JSON.parse_string(f.get("data", {}).get("stringValue", ""))
	if not files is Dictionary:
		return {}
	var summary = _decode(f.get("summary", {}))
	return {
		"files": files,
		"saved_at": float(f.get("saved_at", {}).get("doubleValue", 0.0)),
		"device": f.get("device", {}).get("stringValue", ""),
		"all_time": float(summary.get("all_time", 0.0)) if summary is Dictionary else 0.0,
	}


## Sustituye la partida local por la copia bajada con fetch() y la recarga.
func restore(snapshot: Dictionary) -> bool:
	var files: Dictionary = snapshot.get("files", {})
	if files.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	for name in files:
		if not _is_save_file(name) or not files[name] is String:
			continue
		var f := FileAccess.open(Saves.save_dir.path_join(name), FileAccess.WRITE)
		if f:
			f.store_string(files[name])
	Shop.load_store()
	Workshop.load_state()
	Missions.load_state()
	Saves.load_game(Themes.current.get("id", ""))
	_last_hash = _digest(collect_files())
	_save_state()
	return true


## Los archivos de la partida que viajan a la nube: nombre -> contenido.
func collect_files() -> Dictionary:
	var out := {}
	var dir := DirAccess.open(Saves.save_dir)
	if dir == null:
		return out
	for name in dir.get_files():
		if _is_save_file(name):
			out[name] = FileAccess.get_file_as_string(Saves.save_dir.path_join(name))
	return out


## Huella del contenido sin las horas de guardado (cambian en cada guardado aunque no se juegue).
func _digest(files: Dictionary) -> String:
	var parts := PackedStringArray()
	for name in files:
		var d = JSON.parse_string(files[name])
		if d is Dictionary:
			d.erase("saved_at")
			d.erase("max_time_seen")
			parts.append(name + JSON.stringify(d, "", true))
		else:
			parts.append(name + str(files[name]))
	parts.sort()
	return "".join(parts).sha256_text()


func _is_save_file(name: String) -> bool:
	return name.ends_with(".json") and name != STATE_FILE and name.get_file() == name \
		and name.trim_suffix(".json").is_valid_identifier()


# --- Correo para novedades -------------------------------------------------------

static func is_valid_email(email: String) -> bool:
	var re := RegEx.create_from_string("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")
	return email.length() < 200 and re.search(email) != null


## Guarda el correo (el jugador marcó la casilla de permiso).
func save_contact(email: String) -> bool:
	email = email.strip_edges()
	if not is_valid_email(email) or not await ensure_auth():
		return false
	var doc := {"email": email, "consent": true, "lang": I18n.current, "game": GAME_ID, "updated": _now()}
	var r := await _http(HTTPClient.METHOD_PATCH, _doc_url("contacts/" + uid),
		JSON.stringify({"fields": _encode(doc).mapValue.fields}))
	if r.code != 200:
		last_error = "contact %d" % r.code
		return false
	contact_email = email
	_save_state()
	return true


func remove_contact() -> bool:
	if not await ensure_auth():
		return false
	var r := await _http(HTTPClient.METHOD_DELETE, _doc_url("contacts/" + uid))
	if r.code != 200:
		return false
	contact_email = ""
	_save_state()
	return true


# --- Borrar mis datos ------------------------------------------------------------

## Borra la copia de la nube, el perfil, el correo y la cuenta (lo exige Google Play). La partida
## de este móvil se conserva. Con cuenta de Google pide elegirla otra vez (Firebase exige un
## inicio de sesión reciente para borrar). Después la nube queda en pausa.
func delete_everything() -> bool:
	busy = true
	status_changed.emit()
	var ok := false
	if provider == "google":
		var g := await google_token()
		if not g.has("error"):
			var s := await _idp(g.token, false)
			if s.code == 200 and _error_message(s).is_empty():
				_set_tokens(s.data.idToken, s.data.refreshToken, s.data.localId, float(s.data.get("expiresIn", "3600")))
				ok = true
	else:
		ok = await ensure_auth()
	if ok:
		ok = await _delete_remote_docs()
	if ok:
		var a := await _http(HTTPClient.METHOD_POST, AUTH_URL + "delete?key=" + API_KEY,
			JSON.stringify({"idToken": _id_token}))
		if a.code != 200:
			last_error = "delete account %d" % a.code  # los datos ya no están; la cuenta vacía queda
		uid = ""
		_id_token = ""
		_refresh_token = ""
		provider = "anonymous"
		account_email = ""
		contact_email = ""
		last_upload = 0.0
		_last_hash = ""
		_profile_day = -1
		paused = true
		_save_state()
	busy = false
	status_changed.emit()
	return ok


func _delete_remote_docs() -> bool:
	var ok := true
	for path in ["players/%s/saves/%s" % [uid, GAME_ID], "contacts/" + uid, "players/" + uid]:
		var r := await _http(HTTPClient.METHOD_DELETE, _doc_url(path))
		if r.code != 200:
			last_error = "delete %s %d" % [path, r.code]
			ok = false
	return ok


## Reactiva la copia en la nube tras borrar los datos (crea una cuenta nueva).
func resume() -> void:
	paused = false
	_save_state()
	upload(true)


## Para pruebas: lee un documento cualquiera con el token propio y devuelve el código HTTP.
func probe(path: String) -> int:
	if not await ensure_auth():
		return 0
	return (await _http(HTTPClient.METHOD_GET, _doc_url(path))).code


# --- Firestore y HTTP --------------------------------------------------------------

func _doc_url(path: String) -> String:
	return DB_URL % PROJECT_ID + path + "?key=" + API_KEY


## Valor de Godot -> valor tipado de Firestore.
static func _encode(v) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {"booleanValue": v}
		TYPE_INT:
			return {"integerValue": str(v)}
		TYPE_FLOAT:
			return {"doubleValue": v}
		TYPE_DICTIONARY:
			var fields := {}
			for k in v:
				fields[str(k)] = _encode(v[k])
			return {"mapValue": {"fields": fields}}
		TYPE_ARRAY:
			return {"arrayValue": {"values": v.map(func(x): return _encode(x))}}
	return {"stringValue": str(v)}


## Valor tipado de Firestore -> valor de Godot.
static func _decode(v):
	if not v is Dictionary:
		return null
	if v.has("stringValue"):
		return v.stringValue
	if v.has("booleanValue"):
		return v.booleanValue
	if v.has("integerValue"):
		return int(v.integerValue)
	if v.has("doubleValue"):
		return float(v.doubleValue)
	if v.has("mapValue"):
		var out := {}
		var fields: Dictionary = v.mapValue.get("fields", {})
		for k in fields:
			out[k] = _decode(fields[k])
		return out
	if v.has("arrayValue"):
		return v.arrayValue.get("values", []).map(func(x): return _decode(x))
	return null


## Devuelve {"code": estado HTTP (0 = sin conexión), "data": JSON de respuesta}.
func _http(method: int, url: String, body := "", content_type := "application/json") -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 20.0
	add_child(req)
	var headers := PackedStringArray(["Content-Type: " + content_type])
	if url.begins_with("https://firestore") and not _id_token.is_empty():
		headers.append("Authorization: Bearer " + _id_token)
	if req.request(url, headers, method, body) != OK:
		req.queue_free()
		return {"code": 0, "data": {}}
	var res: Array = await req.request_completed
	req.queue_free()
	var json := JSON.new()
	var data = json.data if json.parse((res[3] as PackedByteArray).get_string_from_utf8()) == OK else null
	var code: int = res[1] if res[0] == HTTPRequest.RESULT_SUCCESS else 0
	return {"code": code, "data": data if data is Dictionary else {}}


func _now() -> float:
	return Time.get_unix_time_from_system()


# --- Estado local --------------------------------------------------------------

func _state_path() -> String:
	return Saves.save_dir.path_join(STATE_FILE)


func load_state() -> void:
	var d = {}
	if FileAccess.file_exists(_state_path()):
		d = JSON.parse_string(FileAccess.get_file_as_string(_state_path()))
		if not d is Dictionary:
			d = {}
	uid = d.get("uid", "")
	_refresh_token = d.get("refresh", "")
	provider = d.get("provider", "anonymous")
	account_email = d.get("account_email", "")
	contact_email = d.get("contact_email", "")
	paused = d.get("paused", false)
	last_upload = float(d.get("last_upload", 0.0))
	_last_hash = d.get("hash", "")
	_install_id = d.get("install", "")
	_first_seen = float(d.get("first_seen", 0.0))
	_profile_day = int(d.get("profile_day", -1))
	_id_token = ""
	_token_expires = 0.0
	if _install_id.is_empty() or _first_seen <= 0.0:
		if _install_id.is_empty():
			_install_id = "%x%x" % [randi(), randi()]
		_first_seen = _now()
		_save_state()


func _save_state() -> void:
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	var f := FileAccess.open(_state_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"uid": uid, "refresh": _refresh_token, "provider": provider,
			"account_email": account_email, "contact_email": contact_email, "paused": paused,
			"last_upload": last_upload, "hash": _last_hash, "install": _install_id,
			"first_seen": _first_seen, "profile_day": _profile_day}))
