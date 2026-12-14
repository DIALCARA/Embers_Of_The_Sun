class_name StorePopup
extends Modal
## Tienda: ofertas, VIP, pase de temporada, gemas, sin anuncios, gastar gemas y aspectos.


func _init() -> void:
	scrollable = true


func _build() -> void:
	if not Shop.changed.is_connected(rebuild):
		Shop.changed.connect(rebuild)
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var currency_name: String = Themes.current.get("currency", {}).get("name", "")

	add_label(40, text, tr("Tienda"))
	add_label(28, accent, tr("%s gemas") % NumberFormat.format(Shop.gems))
	var play_ok := Shop.store != null and Shop.store.billing_ok
	if not Shop.available():
		add_label(20, text.darkened(0.4), tr("Las compras aún no están disponibles en esta versión."))
	elif OS.is_debug_build() and not play_ok:
		add_label(18, text.darkened(0.45), tr("Modo desarrollo: compras y anuncios SIMULADOS (no se cobra nada)."))
	elif not play_ok:
		add_label(19, text.darkened(0.35), tr("Google Play no responde ahora mismo. Comprueba la conexión y vuelve a abrir la tienda."))

	# --- Ofertas
	if Shop.can_purchase("starter_pack"):
		_section(tr("Oferta de bienvenida"))
		_product("starter_pack", tr("300 gemas + producción x2 durante 24 h. Solo se puede comprar una vez."))

	# --- VIP
	_section(tr("VIP"))
	var vip_desc := (tr("Sin publicidad  ·  recompensas x4 sin ver vídeos  ·  reserva de 15 intentos cada 12 h  ·  ")
		+ tr("producción x2  ·  +%d h fuera  ·  intentos el doble de rápido  ·  %d gemas al día  ·  aspecto Real")) % [
		int(Shop.VIP_OFFLINE_HOURS), Shop.VIP_DAILY_GEMS]
	if Shop.is_vip():
		_offer(tr("VIP activo"), vip_desc, tr("Hasta %s") % _date(Shop.vip_until), false, Callable())
	else:
		_product("vip_monthly", vip_desc)

	# --- Sin anuncios VIP (suscripción intermedia)
	if not Shop.is_vip():
		_section(tr("Sin anuncios VIP"))
		var nav_desc := tr("Sin publicidad  ·  recompensas x2 sin ver vídeos, o x3 viendo uno  ·  reserva de 10 intentos cada 12 h")
		if Shop.is_no_ads_vip():
			_offer(tr("Sin anuncios VIP activo"), nav_desc, tr("Hasta %s") % _date(Shop.no_ads_vip_until), false, Callable())
		else:
			_product("no_ads_vip", nav_desc)

	# --- Pase de temporada
	_section(tr("Pase de temporada"))
	_offer(tr("Temporada %s") % Shop.season_id(),
		tr("Nivel %d / %d  ·  sube jugando, con logros y con el prestige") % [Shop.season_tier(), Shop.SEASON_TIERS],
		tr("Ver pase"), true, func(): switch_to.emit(SeasonPopup.new()))

	# --- Gemas
	_section(tr("Gemas"))
	for id in ["gems_small", "gems_medium", "gems_large"]:
		_product(id, tr("%d gemas") % Shop.PRODUCTS[id].gems)

	if Shop.can_purchase("no_ads"):
		_section(tr("Sin anuncios"))
		_product("no_ads", tr("Para siempre: sin publicidad  ·  recompensas x2 sin ver vídeos  ·  reserva de 5 intentos cada 12 h"))

	# --- Usar gemas
	_section(tr("Usar gemas"))
	var warp := Game.production_per_second() * Shop.TIME_WARP_HOURS * Shop.HOUR
	_offer(tr("Salto en el tiempo"), tr("Recibe al instante 1 hora de producción: +%s %s") % [
			NumberFormat.format(warp), I18n.lower(currency_name)],
		tr("%d gemas") % Shop.TIME_WARP_COST, Shop.gems >= Shop.TIME_WARP_COST and warp > 0.0,
		func():
			Shop.buy_time_warp()
			Feedback.collect())
	_offer(tr("Producción x2"), tr("Durante %d horas (se suma al tiempo que te quede)") % int(Shop.AD_BOOST_HOURS),
		tr("%d gemas") % Shop.GEM_BOOST_COST, Shop.gems >= Shop.GEM_BOOST_COST,
		func():
			Shop.buy_gem_boost()
			Feedback.buy())

	# --- Aspectos
	_section(tr("Aspectos del pico"))
	for id in Shop.SKINS:
		var s: Dictionary = Shop.SKINS[id]
		if Shop.skin == id and Shop.owns_skin(id):
			_offer(tr(s.name), tr("Equipado"), tr("Equipado"), false, Callable())
		elif Shop.owns_skin(id):
			_offer(tr(s.name), tr("Tuyo"), tr("Equipar"), true, func(): Shop.equip_skin(id))
		elif s.get("source", "") == "season":
			_offer(tr(s.name), tr("Recompensa del nivel %d del pase premium") % Shop.SEASON_TIERS, tr("Pase"), false, Callable())
		elif s.get("source", "") == "vip":
			_offer(tr(s.name), tr("Exclusivo para VIP"), tr("VIP"), false, Callable())
		else:
			_offer(tr(s.name), tr("Cambia el color de tus golpes y de las esquirlas"),
				tr("%d gemas") % s.cost, Shop.gems >= int(s.cost),
				func():
					if Shop.buy_skin(id):
						Shop.equip_skin(id)
						Feedback.buy())

	SafeTap.connect_tap(add_button(tr("Cerrar"), Themes.color("panel").lightened(0.12), text), close)


func _product(id: String, desc: String) -> void:
	var p: Dictionary = Shop.PRODUCTS[id]
	_offer(tr(p.title), desc, Shop.price(id), Shop.can_buy(id), func(): Shop.purchase(id))


func _section(title: String) -> void:
	var l := add_label(26, Themes.color("accent"), title)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## Fila: título y descripción a la izquierda, botón a la derecha (protegido contra deslizar).
func _offer(title: String, desc: String, button_text: String, enabled: bool, on_press: Callable) -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var panel := Themes.color("panel")

	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_stylebox_override("panel", Styles.box(panel.lightened(0.05), Color.TRANSPARENT, 16, 0, 16))
	content.add_child(row)
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	row.add_child(hbox)

	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(texts)
	for pair in [[title, 25, text], [desc, 19, text.darkened(0.3)]]:
		var l := Label.new()
		l.text = pair[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", pair[2])
		texts.add_child(l)

	var b := Button.new()
	b.text = button_text
	b.custom_minimum_size = Vector2(160, 72)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", Styles.box(accent, accent, 14))
	b.add_theme_stylebox_override("hover", Styles.box(accent.lightened(0.1), accent, 14))
	b.add_theme_stylebox_override("pressed", Styles.box(accent.darkened(0.2), accent, 14))
	b.add_theme_stylebox_override("disabled", Styles.box(panel.darkened(0.25), panel, 14))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, Themes.color("background"))
	b.add_theme_color_override("font_disabled_color", text.darkened(0.4))
	if on_press.is_valid():
		SafeTap.connect_tap(b, on_press)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_child(b)


static func _date(unix: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(unix))
	return "%02d/%02d/%04d" % [d.day, d.month, d.year]
