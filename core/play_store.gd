class_name PlayStore
extends Node
## Puente entre la tienda del juego (Shop) y lo real de Android: compras de Google Play (Billing) y
## anuncios de AdMob, a través del plugin DialcaraServices (Billing.java, Ads.java).
## Solo existe en el móvil; en el PC (y en las pruebas) Shop usa su backend simulado.
##
## Compras: Play avisa de cada compra (billing_purchased) y, al empezar y al volver al juego, de todo
## lo que ya es tuyo (billing_owned). Cada compra se entrega UNA vez (Shop.delivered guarda su token)
## y después se cierra: las gemas y el pase se consumen (se pueden volver a comprar); lo demás se
## confirma (si no, Play lo reembolsa a los 3 días).
## Suscripciones: mientras Play diga que siguen activas, se renuevan SUB_GRACE por delante.

## IDs de AdMob (el de la app va en plugins/android/src/main/AndroidManifest.xml, APPLICATION_ID).
## Los reales solo se usan en la versión de Play; en desarrollo, los de PRUEBA de Google (anuncios de
## muestra que no pagan): ver o tocar anuncios propios de verdad puede costar la cuenta.
const ADMOB_REWARDED := "ca-app-pub-8305525054297875/3930657944"
const ADMOB_INTERSTITIAL := "ca-app-pub-8305525054297875/4880777534"
const TEST_REWARDED := "ca-app-pub-3940256099942544/5224354917"
const TEST_INTERSTITIAL := "ca-app-pub-3940256099942544/1033173712"
const SUB_GRACE := 3.0 * 86400.0
const CONSUMABLE := ["consumable", "season"]

var native
var prices := {}       ## id -> precio con la moneda del jugador, tal como lo da Play
var billing_ok := false
var ads_ok := false
var _reward: Callable


func setup(plugin) -> void:
	native = plugin
	native.connect("billing_products", _on_products)
	native.connect("billing_owned", _on_owned)
	native.connect("billing_purchased", _on_purchased)
	native.connect("billing_failed", _on_failed)
	native.connect("billing_unavailable", func(_why: String): billing_ok = false)
	native.connect("ads_ready", func(): ads_ok = true)
	native.connect("ad_closed", _on_ad_closed)
	native.connect("ad_failed", func(_why: String): _reward = Callable())
	var inapp := PackedStringArray()
	var subs := PackedStringArray()
	for id in Shop.PRODUCTS:
		if Shop.PRODUCTS[id].type == "subscription":
			subs.append(id)
		else:
			inapp.append(id)
	native.billingStart(inapp, subs)
	if OS.is_debug_build():
		native.adsInit(TEST_REWARDED, TEST_INTERSTITIAL)
	else:
		native.adsInit(ADMOB_REWARDED, ADMOB_INTERSTITIAL)


# --- Compras -------------------------------------------------------------------------

## ¿Play conoce este producto? (si la app aún no está en Play Console, no conoce ninguno)
func has(id: String) -> bool:
	return native != null and native.billingHas(id)


func buy(id: String) -> void:
	native.billingBuy(id)


func _on_products(json: String) -> void:
	var data = JSON.parse_string(json)
	if typeof(data) == TYPE_DICTIONARY:
		for id in data:
			prices[id] = str(data[id])
		billing_ok = billing_ok or not data.is_empty()
		Shop.changed.emit()


func _on_purchased(json: String) -> void:
	var p = JSON.parse_string(json)
	if typeof(p) == TYPE_DICTIONARY:
		_handle(p, true)


## Lo que ya es tuyo (al empezar y al volver): recupera lo comprado (reinstalar, otro móvil),
## mantiene las suscripciones y cierra lo que quedara a medias.
func _on_owned(json: String) -> void:
	var list = JSON.parse_string(json)
	if typeof(list) != TYPE_ARRAY:
		return
	for p in list:
		if typeof(p) == TYPE_DICTIONARY:
			_handle(p, false)


func _handle(p: Dictionary, fresh: bool) -> void:
	var token := str(p.get("token", ""))
	var acked := bool(p.get("acknowledged", false))
	for id in p.get("ids", []):
		id = str(id)
		if not Shop.PRODUCTS.has(id):
			continue
		var type: String = Shop.PRODUCTS[id].type
		var new := not Shop.delivered.has(token)
		if type == "subscription":
			Shop.keep_subscription(id, SUB_GRACE)
			if new:
				Shop.mark_delivered(token)
				if fresh:
					Shop.purchase_completed.emit(id)
		elif new and (fresh or not acked):
			# una compra que aún no se había entregado
			Shop.deliver_real(id, token)
		elif new:
			# ya entregada en otra instalación: solo se recupera lo permanente (sin repetir gemas)
			Shop.restore(id)
			Shop.mark_delivered(token)
		if CONSUMABLE.has(type):
			native.billingConsume(token)
		elif not acked:
			native.billingAcknowledge(token)


func _on_failed(id: String, why: String) -> void:
	if why != "cancelled":
		Shop.purchase_failed.emit(id, why)


# --- Anuncios --------------------------------------------------------------------------

func rewarded_ready() -> bool:
	return native != null and native.adsRewardedReady()


func show_rewarded(on_reward: Callable) -> bool:
	if not rewarded_ready():
		return false
	_reward = on_reward
	native.adsShowRewarded()
	return true


## El premio se da al cerrar el vídeo (de vuelta en el juego), solo si se vio entero.
func _on_ad_closed(earned: bool) -> void:
	var r := _reward
	_reward = Callable()
	if earned and r.is_valid():
		r.call_deferred()


func show_interstitial() -> void:
	native.adsShowInterstitial()


func privacy_required() -> bool:
	return native != null and native.adsPrivacyRequired()


func show_privacy() -> void:
	native.adsShowPrivacy()
