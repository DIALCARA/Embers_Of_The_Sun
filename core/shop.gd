extends Node
## Monetización: gemas, compras, suscripción VIP, anuncios con recompensa, pase de temporada y cosméticos.
##
## Todo el estado es de la CUENTA (no del tema ni de la partida): se guarda en <save_dir>/store.json
## y sobrevive al prestige y a "Reiniciar".
##
## BACKEND
##   En el móvil, compras y anuncios son REALES (PlayStore: Google Play Billing + AdMob, por el plugin
##   DialcaraServices). Play solo vende los productos dados de alta en Play Console; mientras no lo
##   estén, en las builds de desarrollo se usa el backend SIMULADO (compras al instante, vídeos de
##   unos segundos), igual que en el PC y en las pruebas. En una build de publicación sin Play,
##   comprar aparece como "no disponible".

signal changed
## Gemas recibidas fuera de una compra directa (logros del pase, VIP diaria...), para avisar al jugador.
signal gems_granted(amount: int, reason: String)
signal purchase_completed(product_id: String)
## Una compra real que no salió (sin conexión, pendiente de pago, error de Play). Cancelar no avisa.
signal purchase_failed(product_id: String, reason: String)
## Se abrió un cofre perdido (para las misiones).
signal find_opened
## Backend simulado: empieza un "vídeo con recompensa" de 'seconds' segundos (la interfaz lo muestra).
signal mock_ad_started(seconds: float)
## Backend simulado: empieza una "publicidad" entre niveles (solo cuentas gratis).
signal mock_interstitial_started(seconds: float)

const STORE_FILE := "store.json"
const DAY := 86400.0
const HOUR := 3600.0

## Catálogo. Los precios son orientativos: los reales los da Google Play por país.
const PRODUCTS := {
	"gems_small":   {"type": "consumable", "price": "0,99 €", "title": "Bolsa de gemas", "gems": 100},
	"gems_medium":  {"type": "consumable", "price": "4,99 €", "title": "Cofre de gemas", "gems": 600},
	"gems_large":   {"type": "consumable", "price": "9,99 €", "title": "Montaña de gemas", "gems": 1400},
	"no_ads":       {"type": "permanent",  "price": "2,99 €", "title": "Sin anuncios"},
	"no_ads_vip":   {"type": "subscription", "price": "2,49 €/mes", "title": "Sin anuncios VIP"},
	"vip_monthly":  {"type": "subscription", "price": "4,99 €/mes", "title": "VIP"},
	"starter_pack": {"type": "permanent",  "price": "1,99 €", "title": "Pack de inicio", "gems": 300, "boost_hours": 24},
	"season_pass":  {"type": "season",     "price": "3,99 €", "title": "Pase de temporada"},
}

# --- Niveles de cuenta ---
## Cada nivel tiene lo suyo + todo lo del anterior. Ver docs/monetizacion.md.
##   FREE        publicidad entre niveles; recompensa mejorada (x2) viendo un vídeo
##   NO_ADS      sin publicidad; x2 sin vídeo; reserva de 5 intentos cada 12 h
##   NO_ADS_VIP  sin publicidad; x2 sin vídeo y x3 con vídeo; reserva de 10 intentos
##   VIP         sin publicidad; x4 sin vídeo; reserva de 15 intentos; + ventajas VIP
## Los vídeos con recompensa son SIEMPRE ilimitados (p. ej. cada vídeo = +1 intento).
enum Tier { FREE, NO_ADS, NO_ADS_VIP, VIP }
## Multiplicador de recompensa (ganancias offline, botín de expediciones, boost) por nivel de premio.
const REWARD_BASIC := 1.0
const REWARD_IMPROVED := 2.0
const REWARD_VIP := 4.0
## "Sin anuncios VIP" con vídeo: el 50% del salto de mejorada a VIP (por definir).
const REWARD_NO_ADS_VIP_VIDEO := 3.0
## Publicidad entre niveles: como mucho 1 cada INTERSTITIAL_GAP segundos y nunca en la primera sesión.
const INTERSTITIAL_GAP := 180.0
## Boost gratis (sin vídeo) de Sin anuncios y Sin anuncios VIP: 1 cada FREE_BOOST_COOLDOWN. El VIP, sin límite.
const FREE_BOOST_COOLDOWN := 12.0 * 3600.0

# --- Hallazgos (mini bonus que aparece en la mina) ---
## Aparece cada FIND_MIN..FIND_MAX segundos de juego y se esconde a los FIND_LIFETIME segundos.
const FIND_MIN := 180.0
const FIND_MAX := 360.0
const FIND_LIFETIME := 20.0
## Sin anuncios: FIND_FREE_PER_HOUR sin vídeo cada hora; después, con vídeo.
const FIND_FREE_PER_HOUR := 3
const FRENZY_MULT := 5.0
const FRENZY_SECONDS := 30.0
const MOCK_INTERSTITIAL_SECONDS := 2.5

# --- Ventajas ---
const VIP_PRODUCTION_MULT := 2.0
const VIP_OFFLINE_HOURS := 4.0
const VIP_DAILY_GEMS := 20
const BOOST_MULT := 2.0
const AD_BOOST_HOURS := 4.0
## Con anuncios el boost se puede acumular hasta este máximo (el pack de inicio puede superarlo).
const BOOST_MAX_HOURS := 12.0
const MOCK_AD_SECONDS := 3.0

# --- Gastos de gemas ---
const TIME_WARP_COST := 50       # 1 hora de producción al instante
const TIME_WARP_HOURS := 1.0
const GEM_BOOST_COST := 30       # x2 durante 4 h sin ver anuncio

# --- Pase de temporada (se renueva cada mes natural) ---
const SEASON_TIERS := 10
const SEASON_XP_PER_TIER := 60
const XP_PER_MINUTE := 1
const XP_PER_ACHIEVEMENT := 10
const XP_PER_PRESTIGE := 25

## Aspectos del pico (golpes en la mina). "clasico" = colores del tema.
const SKINS := {
	"clasico":   {"name": "Clásico", "cost": 0},
	"diamante":  {"name": "Diamante", "cost": 200, "fill": "#1e3a5f", "ring": "#8fd3ff", "particles": "#bfeaff"},
	"lava":      {"name": "Lava", "cost": 300, "fill": "#3b0d0d", "ring": "#ff5a1f", "particles": "#ffb02e"},
	"esmeralda": {"name": "Esmeralda", "cost": 300, "fill": "#0f3b2a", "ring": "#3ddc84", "particles": "#a7f3c4"},
	"aurora":    {"name": "Aurora", "cost": -1, "source": "season", "fill": "#1b1035", "ring": "#c77dff", "particles": "#7df9ff"},
	"real":      {"name": "Real", "cost": -1, "source": "vip", "fill": "#2b2410", "ring": "#ffd700", "particles": "#fff1a8"},
}

var gems: int = 0
var no_ads: bool = false
var no_ads_vip_until: float = 0.0
var vip_until: float = 0.0
var vip_last_daily: String = ""
var starter_bought: bool = false
var boost_until: float = 0.0
var boost_mult: float = BOOST_MULT
var sessions: int = 0          ## veces que se abrió el juego (sin publicidad en la primera)
var free_boost_at: float = -1.0e18   ## último boost gratis (para el límite de 12 h)
var frenzy_until: float = 0.0        ## frenesí de un hallazgo: producción x5 unos segundos
var finds_hour_start: float = 0.0
var finds_this_hour: int = 0
var skins_owned: Array = ["clasico"]
var skin: String = "clasico"
var season: Dictionary = {}
var delivered: Array = []   ## tokens de compras de Play ya entregadas (para no entregar dos veces)
var store: PlayStore        ## compras y anuncios reales (solo en el móvil)

var _minute_timer: float = 0.0
var _ad_reward: Callable
var _last_interstitial := -1.0e18


func _ready() -> void:
	load_store()
	if Engine.has_singleton("DialcaraServices"):
		store = PlayStore.new()
		add_child(store)
		store.setup(Engine.get_singleton("DialcaraServices"))
	sessions += 1
	_save_and_notify()
	Game.achievement_unlocked.connect(func(_a): add_season_xp(XP_PER_ACHIEVEMENT))
	Game.prestiged.connect(func(_n): add_season_xp(XP_PER_PRESTIGE))


func _process(delta: float) -> void:
	_minute_timer += delta
	if _minute_timer >= 60.0:
		_minute_timer -= 60.0
		add_season_xp(XP_PER_MINUTE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_check_season()
		_grant_vip_daily()


func now() -> float:
	return Saves.now()


## true si se puede comprar / ver anuncios (real en el móvil; simulado en desarrollo).
func available() -> bool:
	return store != null or OS.is_debug_build()


## ¿Se puede comprar este producto ahora? (lo vende Play, o estamos en desarrollo)
func can_buy(product_id: String) -> bool:
	if not PRODUCTS.has(product_id) or not can_purchase(product_id):
		return false
	return (store != null and store.has(product_id)) or OS.is_debug_build()


## Precio para mostrar: el de Play, con la moneda del jugador. Sin Play, el orientativo (desarrollo) o "—".
func price(product_id: String) -> String:
	if store != null and store.prices.has(product_id):
		return store.prices[product_id]
	return PRODUCTS[product_id].price if OS.is_debug_build() else "—"


# --- Estado derivado ------------------------------------------------------------

func is_vip() -> bool:
	return now() < vip_until


func is_no_ads_vip() -> bool:
	return now() < no_ads_vip_until


func tier() -> Tier:
	if is_vip():
		return Tier.VIP
	if is_no_ads_vip():
		return Tier.NO_ADS_VIP
	if no_ads:
		return Tier.NO_ADS
	return Tier.FREE


## Recompensa que se recibe sin ver nada (x1 gratis, x2 sin anuncios, x4 VIP).
func reward_free_mult() -> float:
	match tier():
		Tier.VIP:
			return REWARD_VIP
		Tier.NO_ADS, Tier.NO_ADS_VIP:
			return REWARD_IMPROVED
	return REWARD_BASIC


## Recompensa mejor que se consigue viendo un vídeo, o 0 si un vídeo no mejora nada.
func reward_video_mult() -> float:
	match tier():
		Tier.FREE:
			return REWARD_IMPROVED if available() else 0.0
		Tier.NO_ADS_VIP:
			return REWARD_NO_ADS_VIP_VIDEO if available() else 0.0
	return 0.0


func boost_active() -> bool:
	return now() < boost_until


func boost_remaining() -> float:
	return maxf(0.0, boost_until - now())


## Multiplicador de producción de la tienda (boost x2 y VIP x2 se acumulan).
func production_multiplier() -> float:
	var m := 1.0
	if boost_active():
		m *= boost_mult
	if now() < frenzy_until:
		m *= FRENZY_MULT
	if is_vip():
		m *= VIP_PRODUCTION_MULT
	return m


func can_watch_boost_ad() -> bool:
	return boost_remaining() <= (BOOST_MAX_HOURS - AD_BOOST_HOURS) * HOUR


# --- Compras ---------------------------------------------------------------------

## Compra un producto con dinero real. Con Play, abre su ventana de pago y devuelve true: la entrega
## llega después (purchase_completed). En desarrollo sin Play, se completa al instante.
func purchase(product_id: String) -> bool:
	if not can_buy(product_id):
		return false
	if store != null and store.has(product_id):
		store.buy(product_id)
		return true
	_deliver(product_id)
	purchase_completed.emit(product_id)
	return true


## Entrega una compra real de Play (una vez por token).
func deliver_real(product_id: String, token: String) -> void:
	mark_delivered(token)
	_deliver(product_id)
	purchase_completed.emit(product_id)


func mark_delivered(token: String) -> void:
	if token == "" or delivered.has(token):
		return
	delivered.append(token)
	if delivered.size() > 300:
		delivered = delivered.slice(delivered.size() - 300)
	_save_and_notify()


## Recupera lo permanente de una compra que ya se entregó en otra instalación (sin repetir gemas).
func restore(product_id: String) -> void:
	match product_id:
		"no_ads":
			no_ads = true
		"starter_pack":
			starter_bought = true
	_save_and_notify()


## Suscripción activa según Play: sigue vigente 'grace' segundos más (se renueva cada vez que Play lo confirma).
func keep_subscription(product_id: String, grace: float) -> void:
	match product_id:
		"vip_monthly":
			vip_until = maxf(vip_until, now() + grace)
			_grant_vip_daily()
		"no_ads_vip":
			no_ads_vip_until = maxf(no_ads_vip_until, now() + grace)
	_save_and_notify()


func can_purchase(product_id: String) -> bool:
	match product_id:
		"no_ads":
			return not no_ads
		"no_ads_vip":
			return not is_vip()  # el VIP ya lo incluye todo
		"starter_pack":
			return not starter_bought
		"season_pass":
			return not season.get("premium", false)
	return true


func _deliver(product_id: String) -> void:
	var p: Dictionary = PRODUCTS[product_id]
	gems += int(p.get("gems", 0))
	match product_id:
		"no_ads":
			no_ads = true
		"no_ads_vip":
			no_ads_vip_until = maxf(no_ads_vip_until, now()) + 30.0 * DAY
		"vip_monthly":
			vip_until = maxf(vip_until, now()) + 30.0 * DAY
			_grant_vip_daily()
		"starter_pack":
			starter_bought = true
			add_boost(float(p.get("boost_hours", 0)))
		"season_pass":
			season["premium"] = true
	_save_and_notify()


# --- Gemas -----------------------------------------------------------------------

## Gemas de regalo (misiones, bono de conexión...).
func grant_gems(amount: int) -> void:
	if amount <= 0:
		return
	gems += amount
	_save_and_notify()


func spend_gems(amount: int) -> bool:
	if amount < 0 or gems < amount:
		return false
	gems -= amount
	_save_and_notify()
	return true


## Salto en el tiempo: cobra al instante TIME_WARP_HOURS de producción.
func buy_time_warp() -> float:
	if not spend_gems(TIME_WARP_COST):
		return 0.0
	var amount := Game.production_per_second() * TIME_WARP_HOURS * HOUR
	Game.earn(amount)
	return amount


func buy_gem_boost() -> bool:
	if not spend_gems(GEM_BOOST_COST):
		return false
	add_boost(AD_BOOST_HOURS)
	return true


## Suma 'hours' de boost. Si ya había uno, se queda el multiplicador mayor de los dos.
func add_boost(hours: float, mult: float = BOOST_MULT) -> void:
	boost_mult = maxf(boost_mult, mult) if boost_active() else mult
	boost_until = maxf(boost_until, now()) + hours * HOUR * Workshop.boost_hours_mult()  # talla de vigía
	_save_and_notify()


# --- Vídeos con recompensa y publicidad ----------------------------------------------

## Muestra un vídeo con recompensa y, si se ve entero, llama a on_reward.
## Los vídeos se ven SIEMPRE (también pagando): lo que da cada nivel de cuenta es una
## recompensa mejor SIN vídeo (reward_free_mult), no saltarse los vídeos.
func show_rewarded(on_reward: Callable) -> bool:
	if store != null and store.show_rewarded(on_reward):
		return true
	if not OS.is_debug_build():
		return false  # (móvil) aún no hay vídeo cargado
	_ad_reward = on_reward
	mock_ad_started.emit(MOCK_AD_SECONDS)
	get_tree().create_timer(MOCK_AD_SECONDS).timeout.connect(_finish_mock_ad)
	return true


func _finish_mock_ad() -> void:
	if _ad_reward.is_valid():
		_ad_reward.call()
	_ad_reward = Callable()


## Boost con vídeo: x2 (gratis y Sin anuncios, cuando ya usó el gratis), x3 (Sin anuncios VIP). El VIP no lo necesita.
func boost_video_mult() -> float:
	if not available():
		return 0.0
	match tier():
		Tier.FREE, Tier.NO_ADS:
			return REWARD_IMPROVED
		Tier.NO_ADS_VIP:
			return REWARD_NO_ADS_VIP_VIDEO
	return 0.0


func watch_boost_ad() -> bool:
	var mult := boost_video_mult()
	if not can_watch_boost_ad() or mult <= 1.0:
		return false
	return show_rewarded(func(): add_boost(AD_BOOST_HOURS, mult))


## ¿Puede pedir ahora el boost sin vídeo? (x2 Sin anuncios/Sin anuncios VIP 1 cada 12 h; x4 VIP siempre)
func can_claim_free_boost() -> bool:
	if reward_free_mult() <= 1.0 or not can_watch_boost_ad():
		return false
	return tier() == Tier.VIP or free_boost_ready_in() <= 0.0


## Segundos hasta el siguiente boost gratis (0 = ya).
func free_boost_ready_in() -> float:
	if tier() == Tier.VIP:
		return 0.0
	return maxf(0.0, FREE_BOOST_COOLDOWN - (now() - free_boost_at))


func claim_free_boost() -> bool:
	if not can_claim_free_boost():
		return false
	if tier() != Tier.VIP:
		free_boost_at = now()
	add_boost(AD_BOOST_HOURS, reward_free_mult())
	return true


# --- Hallazgos ---------------------------------------------------------------------------

func _roll_find_hour() -> void:
	if now() - finds_hour_start >= HOUR:
		finds_hour_start = now()
		finds_this_hour = 0


## ¿Hace falta ver un vídeo para abrir un hallazgo? Gratis: siempre. Sin anuncios: tras 3 en la hora.
func find_needs_video() -> bool:
	match tier():
		Tier.FREE:
			return true
		Tier.NO_ADS:
			_roll_find_hour()
			return finds_this_hour >= FIND_FREE_PER_HOUR
	return false


## ¿Se puede abrir de alguna forma? (si hace falta vídeo, que haya vídeos)
func can_open_find() -> bool:
	return not find_needs_video() or available()


## Premio al azar: oro (2-5 min de producción), gemas (2-5) o frenesí (x5 durante 30 s). VIP: el doble.
func roll_find(rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var x2 := 2.0 if tier() == Tier.VIP else 1.0
	var r := rng.randf()
	if r < 0.5:
		var secs := rng.randf_range(120.0, 300.0)
		return {"kind": "gold", "amount": maxf(50.0, Game.production_per_second() * secs) * x2}
	if r < 0.75:
		return {"kind": "gems", "amount": rng.randi_range(2, 5) * int(x2)}
	return {"kind": "frenzy", "amount": FRENZY_SECONDS * x2}


## Entrega el premio. 'watched_video' = se abrió con vídeo (no cuenta para el límite por hora).
func grant_find(reward: Dictionary, watched_video := false) -> void:
	if tier() == Tier.NO_ADS and not watched_video:
		_roll_find_hour()
		finds_this_hour += 1
	match reward.kind:
		"gold":
			Game.earn(reward.amount)
		"gems":
			gems += int(reward.amount)
		"frenzy":
			frenzy_until = maxf(frenzy_until, now()) + float(reward.amount)
	_save_and_notify()
	find_opened.emit()


## Publicidad entre niveles (tras una expedición o un prestige). Solo cuentas gratis,
## nunca en la primera sesión y como mucho una cada INTERSTITIAL_GAP segundos.
func maybe_show_interstitial() -> bool:
	if tier() != Tier.FREE or not available() or sessions < 2:
		return false
	if now() - _last_interstitial < INTERSTITIAL_GAP:
		return false
	_last_interstitial = now()
	if store != null:
		store.show_interstitial()
	else:
		mock_interstitial_started.emit(MOCK_INTERSTITIAL_SECONDS)
	return true


# --- VIP ---------------------------------------------------------------------------

func _today() -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(now()))
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


func _grant_vip_daily() -> void:
	if is_vip() and vip_last_daily != _today():
		vip_last_daily = _today()
		gems += VIP_DAILY_GEMS
		_save_and_notify()
		gems_granted.emit(VIP_DAILY_GEMS, tr("VIP diaria"))


# --- Pase de temporada ----------------------------------------------------------------

func season_id() -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(now()))
	return "%04d-%02d" % [d.year, d.month]


## Si cambió el mes, empieza una temporada nueva (sin progreso ni pase premium).
func _check_season() -> void:
	if season.get("id", "") != season_id():
		season = {"id": season_id(), "xp": 0, "premium": false, "free": [], "paid": []}
		_save_and_notify()


@warning_ignore("integer_division")
func season_tier() -> int:
	return mini(SEASON_TIERS, int(season.get("xp", 0)) / SEASON_XP_PER_TIER)


func add_season_xp(amount: int) -> void:
	_check_season()
	season["xp"] = int(season.get("xp", 0)) + amount
	_save_and_notify()


## Recompensa de un escalón (1..SEASON_TIERS). premium = fila del pase de pago.
func season_reward(tier: int, premium: bool) -> Dictionary:
	if premium:
		return {"skin": "aurora", "gems": 200} if tier == SEASON_TIERS else {"gems": 40}
	return {"gems": 50 if tier == SEASON_TIERS else 10}


func can_claim(tier: int, premium: bool) -> bool:
	if tier < 1 or tier > season_tier():
		return false
	if premium and not season.get("premium", false):
		return false
	return not season.get("paid" if premium else "free", []).has(tier)


func claim(tier: int, premium: bool) -> bool:
	if not can_claim(tier, premium):
		return false
	var key := "paid" if premium else "free"
	var claimed: Array = season.get(key, [])
	claimed.append(tier)
	season[key] = claimed
	var reward := season_reward(tier, premium)
	gems += int(reward.get("gems", 0))
	if reward.has("skin") and not skins_owned.has(reward.skin):
		skins_owned.append(reward.skin)
	_save_and_notify()
	return true


# --- Cosméticos ---------------------------------------------------------------------

func owns_skin(id: String) -> bool:
	if id == "real":
		return is_vip()
	return skins_owned.has(id)


func buy_skin(id: String) -> bool:
	var cost: int = SKINS.get(id, {}).get("cost", -1)
	if cost < 0 or owns_skin(id) or not spend_gems(cost):
		return false
	skins_owned.append(id)
	_save_and_notify()
	return true


func equip_skin(id: String) -> bool:
	if not owns_skin(id):
		return false
	skin = id
	_save_and_notify()
	return true


## Colores del aspecto equipado ({} = usar los del tema). Si deja de ser VIP, vuelve al clásico.
func skin_colors() -> Dictionary:
	var id := skin if owns_skin(skin) else "clasico"
	var s: Dictionary = SKINS.get(id, {})
	if not s.has("fill"):
		return {}
	return {"fill": Color(s.fill), "ring": Color(s.ring), "particles": Color(s.particles)}


# --- Guardado -------------------------------------------------------------------------

func _path() -> String:
	return Saves.save_dir.path_join(STORE_FILE)


func load_store() -> void:
	var data := {}
	if FileAccess.file_exists(_path()):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(_path())) == OK and typeof(json.data) == TYPE_DICTIONARY:
			data = json.data
	gems = int(data.get("gems", 0))
	no_ads = bool(data.get("no_ads", false))
	no_ads_vip_until = float(data.get("no_ads_vip_until", 0.0))
	vip_until = float(data.get("vip_until", 0.0))
	vip_last_daily = str(data.get("vip_last_daily", ""))
	starter_bought = bool(data.get("starter_bought", false))
	boost_until = float(data.get("boost_until", 0.0))
	boost_mult = float(data.get("boost_mult", BOOST_MULT))
	sessions = int(data.get("sessions", 0))
	free_boost_at = minf(float(data.get("free_boost_at", -1.0e18)), now())
	finds_hour_start = float(data.get("finds_hour_start", 0.0))
	finds_this_hour = int(data.get("finds_this_hour", 0))
	skins_owned = data.get("skins_owned", ["clasico"])
	skin = str(data.get("skin", "clasico"))
	season = data.get("season", {})
	delivered = data.get("delivered", [])
	# JSON guarda los números como decimales: los escalones cobrados se vuelven a enteros
	for key in ["free", "paid"]:
		season[key] = season.get(key, []).map(func(x): return int(x))
	_check_season()
	_grant_vip_daily()
	changed.emit()


func _save_and_notify() -> void:
	DirAccess.make_dir_recursive_absolute(Saves.save_dir)
	var data := {
		"gems": gems, "no_ads": no_ads, "no_ads_vip_until": no_ads_vip_until,
		"vip_until": vip_until, "vip_last_daily": vip_last_daily,
		"starter_bought": starter_bought, "boost_until": boost_until, "boost_mult": boost_mult, "sessions": sessions,
		"free_boost_at": free_boost_at, "finds_hour_start": finds_hour_start, "finds_this_hour": finds_this_hour,
		"skins_owned": skins_owned, "skin": skin, "season": season, "delivered": delivered,
	}
	var tmp := _path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "", false, true))
		f.close()
		if FileAccess.file_exists(_path()):
			DirAccess.remove_absolute(_path())
		DirAccess.rename_absolute(tmp, _path())
	changed.emit()
