extends Node
## Pruebas de la tienda (backend simulado):
##   godot --headless --path . res://tests/shop_test.tscn -- --save-dir=user://test_saves

const HOUR := 3600.0
const DAY := 86400.0
const T0 := 1_800_000_000.0  # 15/01/2027 aprox.

var _failures := 0


func _ready() -> void:
	if Saves.save_dir == Saves.DEFAULT_DIR:
		push_error("Ejecuta las pruebas con -- --save-dir=user://test_saves (protege tu partida real)")
		get_tree().quit(2)
		return
	Game.set_process(false)
	Game.auto_check_achievements = false
	Shop.set_process(false)
	Saves.time_override = T0
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	Themes.set_theme("excavadora")
	Saves.wipe()
	var completed: Array = []
	Shop.purchase_completed.connect(func(id): completed.append(id))

	print("Estado inicial")
	_check(Shop.available(), "en desarrollo el backend simulado está disponible")
	_check(Shop.gems == 0 and Shop.production_multiplier() == 1.0, "0 gemas, sin multiplicador")
	_check(not Shop.is_vip() and not Shop.boost_active() and Shop.tier() == Shop.Tier.FREE, "cuenta gratis, sin VIP ni boost")

	print("Gemas")
	_check(Shop.purchase("gems_small") and Shop.gems == 100, "Bolsa de gemas: +100")
	_check(completed == ["gems_small"], "avisa de la compra completada")
	_check(Shop.purchase("gems_small") and Shop.gems == 200, "los consumibles se pueden repetir")
	_check(not Shop.purchase("no_existe"), "un producto inexistente no se compra")

	print("Pack de inicio")
	_check(Shop.purchase("starter_pack") and Shop.gems == 500, "+300 gemas")
	_check(Shop.boost_active() and is_equal_approx(Shop.boost_remaining(), 24 * HOUR), "y x2 durante 24 h")
	_check(not Shop.can_purchase("starter_pack") and not Shop.purchase("starter_pack"), "solo una vez")

	print("Boost x2 y producción")
	Game.earn(1000.0)
	Game.buy(Game.generators[0], 10)
	_check(is_equal_approx(Game.production_per_second(), 1.0 * 2.0), "10 picos con boost = 2/s")
	Saves.time_override = T0 + 25 * HOUR
	_check(not Shop.boost_active() and is_equal_approx(Game.production_per_second(), 1.0), "a las 25 h caduca: 1/s")

	print("Anuncios con recompensa (simulados)")
	var rewarded := [false]
	_check(Shop.show_rewarded(func(): rewarded[0] = true), "empieza el anuncio")
	_check(not rewarded[0], "la recompensa no llega hasta terminar")
	await get_tree().create_timer(Shop.MOCK_AD_SECONDS + 0.3).timeout
	_check(rewarded[0], "al terminar el anuncio llega la recompensa")
	Shop.watch_boost_ad()
	await get_tree().create_timer(Shop.MOCK_AD_SECONDS + 0.3).timeout
	_check(is_equal_approx(Shop.boost_remaining(), 4 * HOUR), "anuncio de boost: x2 durante 4 h")
	Shop.add_boost(4.0)
	_check(Shop.can_watch_boost_ad(), "con 8 h acumuladas aún se puede ver otro")
	Shop.add_boost(1.0)
	_check(not Shop.can_watch_boost_ad() and not Shop.watch_boost_ad(), "con más de 8 h ya no (máximo 12 h)")

	print("Niveles de cuenta")
	Shop.boost_until = 0.0
	_check(Shop.reward_free_mult() == 1.0 and Shop.reward_video_mult() == 2.0, "gratis: x1, o x2 con vídeo")
	_check(not Shop.can_claim_free_boost() and Shop.boost_video_mult() == 2.0, "gratis: boost solo con vídeo (x2)")
	_check(Shop.find_needs_video(), "gratis: los cofres se abren con vídeo")
	Shop.sessions = 5
	_check(Shop.maybe_show_interstitial(), "gratis: publicidad entre niveles")
	_check(not Shop.maybe_show_interstitial(), "pero nunca dos en menos de 3 min")
	Shop.sessions = 1
	Shop._last_interstitial = -1.0e18
	_check(not Shop.maybe_show_interstitial(), "ni en la primera sesión")
	Shop.sessions = 5
	Shop.purchase("no_ads")
	_check(Shop.tier() == Shop.Tier.NO_ADS and Shop.reward_free_mult() == 2.0 and Shop.reward_video_mult() == 0.0,
		"Sin anuncios: x2 sin vídeo")
	_check(not Shop.maybe_show_interstitial(), "Sin anuncios: sin publicidad")
	_check(Shop.claim_free_boost() and Shop.boost_mult == 2.0, "Sin anuncios: boost x2 gratis")
	Shop.boost_until = 0.0
	_check(not Shop.can_claim_free_boost() and Shop.free_boost_ready_in() > 11.9 * HOUR, "el siguiente boost gratis, en 12 h")
	_check(Shop.boost_video_mult() == 2.0, "mientras, con vídeo: x2")
	Saves.time_override += 12 * HOUR
	_check(Shop.can_claim_free_boost(), "a las 12 h vuelve a estar disponible")
	for i in 3:
		_check(not Shop.find_needs_video(), "Sin anuncios: cofre %d sin vídeo" % (i + 1))
		Shop.grant_find({"kind": "gems", "amount": 1})
	_check(Shop.find_needs_video(), "el 4.º de la hora necesita vídeo")
	Shop.grant_find({"kind": "gems", "amount": 1}, true)
	_check(Shop.finds_this_hour == 3, "los abiertos con vídeo no cuentan para el límite")
	Saves.time_override += HOUR
	_check(not Shop.find_needs_video(), "a la hora siguiente, otros 3")
	var pps0 := Game.production_per_second()
	Shop.grant_find({"kind": "frenzy", "amount": 30.0})
	_check(is_equal_approx(Game.production_per_second(), pps0 * Shop.FRENZY_MULT), "frenesí: producción x5")
	Saves.time_override += 31.0
	_check(is_equal_approx(Game.production_per_second(), pps0), "y a los 30 s se acaba")
	rewarded[0] = false
	Shop.show_rewarded(func(): rewarded[0] = true)
	_check(not rewarded[0], "los vídeos con recompensa se siguen viendo (no se saltan)")
	await get_tree().create_timer(Shop.MOCK_AD_SECONDS + 0.3).timeout
	_check(rewarded[0], "y al terminar dan su premio")
	_check(not Shop.purchase("no_ads"), "no se compra dos veces")
	_check(Shop.purchase("no_ads_vip") and Shop.tier() == Shop.Tier.NO_ADS_VIP, "se activa Sin anuncios VIP")
	_check(Shop.reward_free_mult() == 2.0 and Shop.reward_video_mult() == 3.0, "Sin anuncios VIP: x2, o x3 con vídeo")
	_check(Shop.boost_video_mult() == 3.0 and not Shop.find_needs_video(), "Sin anuncios VIP: boost x3 con vídeo y cofres sin límite")
	Shop.boost_until = 0.0

	print("VIP")
	Saves.time_override = T0 + 2 * DAY  # el boost ya caducó
	var gems := Shop.gems
	var limit := Game.offline_limit_seconds()
	_check(Shop.purchase("vip_monthly") and Shop.is_vip(), "se activa el VIP")
	_check(Shop.tier() == Shop.Tier.VIP and Shop.reward_free_mult() == 4.0 and Shop.reward_video_mult() == 0.0, "VIP: x4 sin vídeo")
	_check(not Shop.can_purchase("no_ads_vip"), "con VIP no se ofrece Sin anuncios VIP")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var doubled := false
	for i in 20:
		var f := Shop.roll_find(rng)
		if f.kind == "gems":
			doubled = int(f.amount) % 2 == 0 and f.amount >= 4
			break
	_check(doubled, "VIP: los cofres valen el doble")
	_check(Shop.gems == gems + Shop.VIP_DAILY_GEMS, "da las %d gemas del día" % Shop.VIP_DAILY_GEMS)
	_check(is_equal_approx(Game.production_per_second(), 1.0 * 2.0), "producción x2")
	_check(Game.offline_limit_seconds() == limit + 4 * HOUR, "+4 h de tiempo offline")
	_check(Shop.owns_skin("real"), "da el aspecto Real")
	_check(Shop.claim_free_boost() and Shop.boost_mult == 4.0 and is_equal_approx(Game.production_per_second(), 1.0 * 2.0 * 4.0),
		"boost VIP sin vídeo: x4 (y x2 del VIP)")
	Shop.boost_until = 0.0
	Shop.load_store()
	_check(Shop.gems == gems + Shop.VIP_DAILY_GEMS, "el mismo día no da más gemas")
	Saves.time_override += DAY
	Shop.load_store()
	_check(Shop.gems == gems + 2 * Shop.VIP_DAILY_GEMS, "al día siguiente, otras %d" % Shop.VIP_DAILY_GEMS)
	Saves.time_override += 31 * DAY
	_check(not Shop.is_vip() and Game.offline_limit_seconds() == limit, "a los 30 días caduca y se quita el extra offline")
	_check(not Shop.owns_skin("real"), "y el aspecto Real deja de estar disponible")

	print("Gastar gemas")
	Shop.gems = 100
	var pps := Game.production_per_second()
	var currency := Game.currency
	_check(is_equal_approx(Shop.buy_time_warp(), pps * HOUR), "salto en el tiempo: 1 h de producción")
	_check(is_equal_approx(Game.currency, currency + pps * HOUR) and Shop.gems == 50, "cobra 50 gemas")
	_check(Shop.buy_gem_boost() and Shop.gems == 20 and Shop.boost_active(), "boost por 30 gemas")
	_check(not Shop.buy_gem_boost() and Shop.gems == 20, "sin gemas suficientes no se compra")

	print("Aspectos")
	Shop.gems = 250
	_check(Shop.skin_colors().is_empty(), "el clásico usa los colores del tema")
	_check(Shop.buy_skin("diamante") and Shop.gems == 50, "comprar Diamante: 200 gemas")
	_check(Shop.equip_skin("diamante") and Shop.skin_colors().has("ring"), "equiparlo cambia los colores")
	_check(not Shop.buy_skin("lava"), "Lava (300) no alcanza")
	_check(not Shop.buy_skin("aurora") and not Shop.equip_skin("aurora"), "Aurora solo con el pase")

	print("Pase de temporada")
	Saves.time_override = T0
	Shop.load_store()
	var sid := Shop.season_id()
	Shop.add_season_xp(130)
	_check(Shop.season_tier() == 2, "130 XP = nivel 2")
	gems = Shop.gems
	_check(Shop.claim(1, false) and Shop.gems == gems + 10, "cobrar nivel 1 gratis: +10 gemas")
	_check(not Shop.claim(1, false), "no se cobra dos veces")
	_check(not Shop.claim(3, false), "el nivel 3 aún no se alcanza")
	_check(not Shop.claim(1, true), "el premium necesita el pase")
	_check(Shop.purchase("season_pass") and Shop.claim(1, true) and Shop.gems == gems + 50, "con el pase: +40 gemas premium")
	Shop.add_season_xp(1000)
	_check(Shop.season_tier() == 10 and Shop.claim(10, true) and Shop.owns_skin("aurora"), "nivel 10 premium: aspecto Aurora")
	Shop.load_store()
	_check(Shop.season.free == [1] and Shop.season.paid.has(10), "lo cobrado se guarda (y se recupera como enteros)")
	Saves.time_override = T0 + 40 * DAY
	Shop.add_season_xp(0)
	_check(Shop.season_id() != sid and Shop.season_tier() == 0 and not Shop.season.premium, "nuevo mes: temporada nueva")
	_check(Shop.owns_skin("aurora"), "los aspectos ganados se conservan")

	print("Persistencia")
	var snapshot := [Shop.gems, Shop.no_ads, Shop.skin, Shop.skins_owned.duplicate()]
	Shop.load_store()
	_check([Shop.gems, Shop.no_ads, Shop.skin, Shop.skins_owned] == snapshot, "todo se recupera al recargar")
	Saves.wipe()
	_check(Shop.no_ads and Shop.skins_owned.has("diamante"), "'Reiniciar' la partida no quita las compras")

	print("Ventana de la tienda")
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var store: Modal = main._open_modal(StorePopup)
	await get_tree().process_frame
	gems = Shop.gems
	var buy := _button_in_row(store, "Bolsa de gemas")
	_check(buy != null and buy.text == "0,99 €", "fila 'Bolsa de gemas' con su precio")
	buy.button_down.emit()
	buy.pressed.emit()
	await get_tree().process_frame
	_check(Shop.gems == gems + 100, "tocar el precio compra (simulado)")
	var see := _button_in_row(main._modal, "Temporada %s" % Shop.season_id())
	see.button_down.emit()
	see.pressed.emit()
	await get_tree().process_frame
	_check(main._modal is SeasonPopup, "'Ver pase' abre el pase de temporada")
	main._modal.close()
	await get_tree().process_frame
	var find: LuckyFind = main.spawn_find()
	_check(find != null and main.get_children().has(find), "aparece un cofre en la mina")
	var hour_count: int = Shop.finds_this_hour if Shop.tier() == Shop.Tier.NO_ADS else -1
	find.tapped.emit()
	await get_tree().process_frame
	_check(not is_instance_valid(find) or find.is_queued_for_deletion(), "tocarlo lo abre")
	if hour_count >= 0 and hour_count < Shop.FIND_FREE_PER_HOUR:
		_check(Shop.finds_this_hour == hour_count + 1, "y cuenta para el límite por hora")

	await _play_store_tests()

	TestUtil.clear_dir(Saves.save_dir)
	print("\n%s" % ("TODO OK" if _failures == 0 else "%d FALLOS" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Compras y anuncios REALES (PlayStore) con un Google Play falso (FakePlay).
func _play_store_tests() -> void:
	print("Google Play (con un Play falso)")
	TestUtil.clear_dir(Saves.save_dir)
	Shop.load_store()
	var fake := FakePlay.new()
	var ps := PlayStore.new()
	add_child(ps)
	ps.setup(fake)
	Shop.store = ps
	_check(fake.calls.has("billingStart") and fake.calls.has("adsInit"), "al empezar conecta con Play y AdMob")
	fake.products = ["gems_small", "no_ads", "starter_pack", "vip_monthly", "season_pass"]
	fake.emit_signal("billing_products", JSON.stringify({"gems_small": "S/ 2.90", "vip_monthly": "S/ 14.90"}))
	_check(Shop.price("gems_small") == "S/ 2.90", "el precio sale de Play, en la moneda del jugador")
	_check(Shop.purchase("gems_small") and fake.calls.has("billingBuy:gems_small") and Shop.gems == 0,
		"comprar abre el pago de Play; aún no entrega nada")
	var buy := {"ids": ["gems_small"], "token": "t1", "acknowledged": false}
	fake.emit_signal("billing_purchased", JSON.stringify(buy))
	_check(Shop.gems == 100 and fake.calls.has("billingConsume:t1"), "Play confirma: +100 gemas y se consume")
	fake.emit_signal("billing_purchased", JSON.stringify(buy))
	fake.emit_signal("billing_owned", JSON.stringify([buy]))
	_check(Shop.gems == 100, "la misma compra nunca se entrega dos veces")
	fake.emit_signal("billing_owned", JSON.stringify([{"ids": ["no_ads"], "token": "t2", "acknowledged": true},
		{"ids": ["starter_pack"], "token": "t3", "acknowledged": true}]))
	_check(Shop.no_ads and Shop.starter_bought and Shop.gems == 100, "al reinstalar se recupera lo permanente sin repetir gemas")
	Shop.starter_bought = false
	fake.emit_signal("billing_owned", JSON.stringify([{"ids": ["starter_pack"], "token": "t4", "acknowledged": false}]))
	_check(Shop.starter_bought and Shop.gems == 400 and fake.calls.has("billingAcknowledge:t4"),
		"una compra a medias (sin confirmar) se entrega y se confirma")
	fake.emit_signal("billing_owned", JSON.stringify([{"ids": ["vip_monthly"], "token": "t5", "acknowledged": false}]))
	_check(Shop.is_vip() and Shop.vip_until <= Shop.now() + PlayStore.SUB_GRACE + 1.0 and fake.calls.has("billingAcknowledge:t5"),
		"suscripción activa en Play: VIP unos días por delante, renovándose")
	var failed: Array = []
	Shop.purchase_failed.connect(func(_id, why): failed.append(why))
	fake.emit_signal("billing_failed", "gems_small", "cancelled")
	fake.emit_signal("billing_failed", "gems_small", "network")
	_check(failed == ["network"], "si falla avisa; si se cancela, no")
	fake.emit_signal("billing_purchased", JSON.stringify({"ids": ["season_pass"], "token": "t6", "acknowledged": false}))
	_check(Shop.season.get("premium", false) and fake.calls.has("billingConsume:t6"), "el pase se consume (se compra cada temporada)")
	Shop.load_store()
	_check(Shop.delivered.has("t1") and Shop.delivered.has("t6"), "las compras entregadas se guardan")

	print("AdMob (con un Play falso)")
	var got := [0]
	fake.rewarded = true
	_check(Shop.show_rewarded(func(): got[0] += 1) and fake.calls.has("adsShowRewarded"), "con vídeo cargado lo muestra")
	fake.emit_signal("ad_rewarded")
	fake.emit_signal("ad_closed", true)
	await get_tree().process_frame
	_check(got[0] == 1, "si se ve entero, premio al cerrar")
	Shop.show_rewarded(func(): got[0] += 1)
	fake.emit_signal("ad_closed", false)
	await get_tree().process_frame
	_check(got[0] == 1, "si se cierra antes, no hay premio")
	Shop.store = null
	ps.queue_free()
	fake.free()


## Google Play y AdMob falsos: mismas señales y métodos que el plugin DialcaraServices.
class FakePlay extends Object:
	signal billing_products(json: String)
	signal billing_owned(json: String)
	signal billing_purchased(json: String)
	signal billing_failed(id: String, why: String)
	signal billing_unavailable(why: String)
	signal ads_ready
	signal ad_rewarded
	signal ad_closed(earned: bool)
	signal ad_failed(why: String)
	var calls: Array = []
	var products: Array = []
	var rewarded := false

	func billingStart(_inapp, _subs) -> void: calls.append("billingStart")
	func billingHas(id: String) -> bool: return products.has(id)
	func billingBuy(id: String) -> void: calls.append("billingBuy:" + id)
	func billingConsume(t: String) -> void: calls.append("billingConsume:" + t)
	func billingAcknowledge(t: String) -> void: calls.append("billingAcknowledge:" + t)
	func adsInit(_r, _i) -> void: calls.append("adsInit")
	func adsRewardedReady() -> bool: return rewarded
	func adsShowRewarded() -> void: calls.append("adsShowRewarded")
	func adsShowInterstitial() -> void: calls.append("adsShowInterstitial")
	func adsPrivacyRequired() -> bool: return false
	func adsShowPrivacy() -> void: pass


## Botón de la fila cuyo título es 'title'.
func _button_in_row(root: Node, title: String) -> Button:
	for l in root.find_children("*", "Label", true, false):
		if l.text == title and not l.is_queued_for_deletion():
			var hbox: Node = l.get_parent().get_parent()
			for c in hbox.get_children():
				if c is Button:
					return c
	return null


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)
