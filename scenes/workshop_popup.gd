class_name WorkshopPopup
extends Modal
## Taller de la Orden: se abre tocando la caseta de la superficie (historia en docs/lore.md).
## Se mejora a la cuadrilla, se forjan llaves de brasa para liberar a los Hundidos
## y se lee el diario de Elva Soler.

var _freed := -1  ## último Hundido liberado en esta visita (para anunciarlo arriba)
var _elva_line := ""  ## la frase de Elva de esta visita (no cambia al reconstruir la ventana)


func _init() -> void:
	scrollable = true


func _build() -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.25)
	var accent := Themes.color("accent")
	add_label(38, text, tr("Taller de la Orden"))
	var scene := WorkshopScene.new()  # la cuadrilla y la perforadora, con el aspecto de su nivel
	content.add_child(scene)
	if not Workshop.seen_intro:
		add_label(22, dim, tr("Ferra, la forjadora, ha abierto por fin el viejo taller de la primera expedición. En un cajón olvidado estaban las tapas del diario de Elva Soler, la fundadora de la Orden, y su primera hoja. Las demás se perdieron bajo tierra con la expedición."))
	else:
		add_label(22, dim, tr("Ferra: «Trae todo lo que encuentres. Con esto, tu cuadrilla y tus máquinas serán otras.»"))

	_goal_card(text, accent)
	# la vitrina: minerales, objetos y lo que llevas (antes era el inventario de debajo del oro)
	SafeTap.connect_tap(add_button(tr("Vitrina: minerales y objetos") + "  ›", Themes.color("panel").lightened(0.12), text),
		func(): switch_to.emit(InventoryPopup.new()))

	if Selene.is_night(Saves.now()):
		var night := _card(Color("2a3448"), Color("c8d4f0"))
		_card_label(night, 25, Color("e8eeff"), tr("Noche de Selene"))
		_card_label(night, 19, Color("c8d4f0"), tr("Geodas x%d en las expediciones durante %s más.") % [
			Selene.GEODE_MULT, NumberFormat.format_duration(Selene.night_left(Saves.now()))])

	# Elva y la Brasa de la Tierra (después de Gea)
	if Workshop.elva_freed:
		var brasa := _card(Color("3a2014"), Color("e8803a"))
		_card_label(brasa, 25, Color("ffd8a0"), tr("La Brasa de la Tierra"))
		_card_label(brasa, 19, text, tr("Ferra: «La Brasa va en el farol, y el farol no se abre. No me preguntes por qué: mi abuela lo decía, y yo lo digo.»"))
		if _elva_line == "":
			_elva_line = Workshop.take_elva_line()
		_card_label(brasa, 20, Color("ffe6c0"), _elva_line)

	# Material: objetos y geodas
	add_label(28, accent, tr("Material"))
	var stock := PackedStringArray([tr("%d geodas") % Combat.geodes])
	for id in Workshop.ITEMS:
		stock.append(tr("%s  x%d") % [Workshop.item_name(id), Workshop.count(id)])
	add_label(22, text, "  ·  ".join(stock))
	add_label(18, dim.darkened(0.2), tr("Las geodas salen de las expediciones; los objetos, de las misiones y del premio de conexión."))

	# La cuadrilla
	add_label(28, accent, tr("La cuadrilla"))
	for member in Workshop.CREW:
		_crew_card(member, text, dim, accent)

	# La perforadora de Ada (expediciones)
	add_label(28, accent, tr("La perforadora de Ada"))
	add_label(18, dim.darkened(0.2), tr("La que baja por la Grieta. Si una expedición sale mal, mejórala con las geodas y vuelve a intentarlo."))
	for part in Workshop.DRILL:
		_drill_card(part, text, dim, accent)

	# Los Hundidos
	add_label(28, accent, tr("Los Hundidos"))
	_sunken_section(text, dim, accent)

	# La Brida de Elva (con la colección de minerales)
	if Workshop.brida_plan_known():
		add_label(28, accent, tr("La Brida de Elva"))
		if Workshop.brida.has("bocado"):
			var card := _card(accent.darkened(0.55), accent)
			_card_label(card, 24, accent.lightened(0.3), Workshop.brida_name("bocado"))
			_card_label(card, 19, text, Workshop.brida_desc("bocado"))
			add_label(19, dim, tr("Piezas de la Brida: %d/%d. Las demás no están en la Tierra.") % [Workshop.brida.size(), Workshop.BRIDA_PIECES])
		else:
			add_label(20, dim, tr("Ada encontró en el taller un plano de Elva: una brida para sujetar el fuego. La primera pieza pide los %d minerales de la Tierra como guía (tienes %d).") % [
				Workshop.MINERALS.size(), Workshop.minerals.size()])
			var ok := Workshop.can_forge_brida("bocado")
			var fb := add_button(tr("Forjar el bocado: %d geodas") % Workshop.brida_cost("bocado"), accent if ok else Themes.color("panel").darkened(0.2),
				Themes.color("background") if ok else dim)
			fb.disabled = not ok
			SafeTap.connect_tap(fb, func():
				if Workshop.forge_brida("bocado"):
					rebuild())

	# Las tallas del pico (las hacen los Hundidos liberados)
	if Workshop.rescued > 0:
		add_label(28, accent, tr("Tallas del pico"))
		var socketed := Workshop.sockets.slice(0, Workshop.sockets_open()).filter(func(s): return s != "").size()
		add_label(20, dim, tr("Huecos: %d abiertos, %d con talla. Cada talla trae la historia de su Hundido.") % [Workshop.sockets_open(), socketed])
		SafeTap.connect_tap(add_button(tr("Tallas del pico") + "  ›", Themes.color("panel").lightened(0.12), text),
			func(): switch_to.emit(CutsPopup.new()))

	# Los reflejos de Selene
	var memories := Workshop.selene_memories()
	if not memories.is_empty():
		add_label(28, Color("c8d4f0"), tr("Reflejos de Selene"))
		for i in memories.size():
			var new := i >= Workshop.seen_selene
			add_label(20, Color("e8eeff") if new else text.darkened(0.1), "«%s»" % memories[i])
		add_label(18, dim.darkened(0.2), tr("Con cada luna llena (Noche de Selene) puede llegar otro reflejo."))

	# El diario
	add_label(28, accent, tr("Diario de Elva Soler"))
	var pages := Workshop.pages_unlocked()
	for i in pages:
		var new := i >= Workshop.seen_pages
		add_label(21, accent.lightened(0.3) if new else text, tr("Página %d: «%s»") % [i + 1, tr(Workshop.PAGES[i])])
	if pages < Workshop.PAGES.size():
		add_label(19, dim.darkened(0.2), tr("Cada reliquia nueva trae otra página. Quedan %d.") % (Workshop.PAGES.size() - pages))

	SafeTap.connect_tap(add_button(tr("Cerrar"), accent, Themes.color("background")), close)
	Workshop.mark_seen.call_deferred()  # lo nuevo se resalta en esta visita y ya no la siguiente


func _crew_card(member: String, text: Color, dim: Color, accent: Color) -> void:
	var lv := Workshop.level(member)
	var card := _card(Themes.color("panel").lightened(0.06), Themes.color("panel").lightened(0.2))
	_card_label(card, 25, text, tr("%s  ·  Nivel %d/%d") % [Workshop.member_name(member), lv, Workshop.MAX_LEVEL])
	_card_label(card, 19, dim, Workshop.member_desc(member))
	var cost := Workshop.next_cost(member)
	if cost.is_empty():
		_card_label(card, 20, accent, tr("Nivel máximo"))
		return
	var ok := Workshop.can_afford(cost)
	_card_label(card, 19, text if ok else Color("e07a5f"), tr("Siguiente nivel: %s") % _cost_text(cost))
	var b := add_button(tr("Mejorar"), accent if ok else Themes.color("panel").darkened(0.2),
		Themes.color("background") if ok else dim)
	b.disabled = not ok
	b.custom_minimum_size.y = 64
	content.remove_child(b)
	card.add_child(b)
	SafeTap.connect_tap(b, func():  # deja deslizar la lista empezando encima del botón
		if Workshop.upgrade(member):
			Feedback.buy()
			_freed = -1
			rebuild())


func _drill_card(part: String, text: Color, dim: Color, accent: Color) -> void:
	var lv := Workshop.drill_level(part)
	var card := _card(Themes.color("panel").lightened(0.06), Themes.color("panel").lightened(0.2))
	_card_label(card, 24, text, tr("%s  ·  Nivel %d/%d") % [tr(Workshop.DRILL[part].name), lv, Workshop.DRILL_MAX])
	_card_label(card, 18, dim, tr(Workshop.DRILL[part].desc))
	if lv >= Workshop.DRILL_MAX:
		_card_label(card, 20, accent, tr("Nivel máximo"))
		return
	var ok := Workshop.can_upgrade_drill(part)
	var b := add_button(tr("Mejorar: %d geodas") % Workshop.drill_cost(part), accent if ok else Themes.color("panel").darkened(0.2),
		Themes.color("background") if ok else dim)
	b.disabled = not ok
	b.custom_minimum_size.y = 60
	content.remove_child(b)
	card.add_child(b)
	SafeTap.connect_tap(b, func():
		if Workshop.upgrade_drill(part):
			Feedback.buy()
			rebuild())


func _sunken_section(text: Color, dim: Color, accent: Color) -> void:
	if not Workshop.keys_unlocked():
		add_label(20, dim, tr("Bajo la mina hay criaturas con cascos como los de la Orden. El diario de Elva dirá quiénes son (página %d).") % Workshop.KEY_PAGE)
		add_label(19, accent, tr("Cada reliquia trae una página del diario: te faltan %d. Las reliquias se ganan al volver a la superficie.") % (Workshop.KEY_PAGE - Workshop.pages_unlocked()))
		return
	add_label(21, dim, tr("Son la primera expedición. Ferra ha encontrado el plano de una llave de brasa: cada una libera a un Hundido, que vuelve a trabajar en tu mina."))
	add_label(23, text, tr("Liberados: %d/%d  ·  +%d%% de producción") % [Workshop.rescued, Workshop.SUNKEN_MAX,
		roundi(Workshop.SUNKEN_BONUS * 100.0 * Workshop.rescued)])
	if Workshop.rescued > 0:  # traen geodas: 1 al día cada uno (hasta 2 días acumulados)
		var pend := Workshop.pending_geodes()
		add_label(19, dim, tr("Los liberados conocen las vetas: cada uno trae 1 geoda al día (se guardan hasta 2 días)."))
		var gb := add_button(tr("Recoger %d geodas de los liberados") % pend if pend > 0 else tr("Aún no han traído geodas"),
			accent if pend > 0 else Themes.color("panel").darkened(0.2), Themes.color("background") if pend > 0 else dim)
		gb.disabled = pend <= 0
		SafeTap.connect_tap(gb, func():
			if Workshop.collect_geodes() > 0:
				Feedback.collect()
				rebuild())
	if Workshop.elva_freed and Workshop.rescued < Workshop.SUNKEN_MAX:
		add_label(19, Color("ffd060"), tr("Gea dice dónde están los que faltan: en las expediciones encontrarás Hundidos atrapados y se liberan al perforarlos."))
	if _freed >= 0:  # el que se acaba de liberar
		var card := _card(accent.darkened(0.55), accent)
		_card_label(card, 27, accent.lightened(0.3), tr("Libre: %s") % Workshop.sunken_name(_freed))
		_card_label(card, 21, text, Workshop.sunken_line(_freed))
	if Workshop.rescued >= Workshop.SUNKEN_MAX:
		add_label(20, accent, tr("Solo queda la capitana Elva Soler. Su vínculo es demasiado fuerte para una llave: hará falta que Gea la suelte."))
		return
	if Workshop.rescued < Combat.GEA_RESCUES:
		add_label(19, accent, tr("La cámara de Gea pide %d liberados: te faltan %d.") % [Combat.GEA_RESCUES, Combat.GEA_RESCUES - Workshop.rescued])
	var ok := Workshop.can_rescue()
	add_label(19, text if ok else Color("e07a5f"), tr("Llave de brasa: %d geodas") % Workshop.key_price())
	if not ok:
		add_label(19, Color("e07a5f"), tr("Tienes %d: te faltan %d. Mira arriba dónde conseguirlas.") % [Combat.geodes, Workshop.geodes_for_key()])
	if Workshop.key_credit > 0:
		add_label(17, Color("ffd060"), tr("Ya tienes %d geodas de llave adelantadas por los rescates en las cavernas.") % Workshop.key_credit)
	var b := add_button(tr("Forjar la llave y liberar"), accent if ok else Themes.color("panel").darkened(0.2),
		Themes.color("background") if ok else dim)
	b.disabled = not ok
	SafeTap.connect_tap(b, func():
		var i := Workshop.rescue()
		if i >= 0:
			Feedback.rescue()
			_freed = i
			rebuild())
	if Workshop.elva_freed:  # la llave maestra de Rosa y Ferra: varios a la vez
		if Workshop.rescued < Workshop.MASTER_AT:
			add_label(18, dim, tr("Con %d liberados, Rosa y Ferra forjarán juntas una llave maestra que libera a %d a la vez.") % [Workshop.MASTER_AT, Workshop.MASTER_FREES])
		else:
			var okm := Workshop.can_master()
			var mb := add_button(tr("Llave maestra: libera a %d (%d geodas)") % [mini(Workshop.MASTER_FREES, Workshop.SUNKEN_MAX - Workshop.rescued), Workshop.master_cost()],
				accent if okm else Themes.color("panel").darkened(0.2), Themes.color("background") if okm else dim)
			mb.disabled = not okm
			SafeTap.connect_tap(mb, func():
				if Workshop.rescue_master() > 0:
					Feedback.rescue()
					_freed = Workshop.rescued - 1
					rebuild())


## Arriba del todo: qué toca ahora y, si faltan geodas para la llave, dónde sacarlas.
func _goal_card(text: Color, accent: Color) -> void:
	var goal := Workshop.current_goal()
	var need_geodes := Workshop.keys_unlocked() and not Workshop.elva_freed 		and Workshop.rescued < Workshop.SUNKEN_MAX and Workshop.geodes_for_key() > 0
	if goal == "" and not need_geodes:
		return
	var card := _card(Color("3a2a16"), Color("ffb070"))
	_card_label(card, 25, Color("ffd8a0"), tr("Ferra te aconseja"))
	if goal != "":
		_card_label(card, 20, text, goal)
	if need_geodes:
		_card_label(card, 20, Color("8fe6ff"), tr("Próxima llave: tienes %d de %d geodas.") % [Combat.geodes, Workshop.key_price()])
		for tip in Workshop.geode_tips():
			_card_label(card, 18, text.darkened(0.1), "•  " + tip)


func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in cost:
		if k == "geodes":
			parts.append(tr("%d geodas") % int(cost[k]))
		else:
			parts.append("%d %s" % [int(cost[k]), Workshop.item_name(k)])
	return ", ".join(parts)


func _card(fill: Color, border: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS  # las tarjetas no frenan el deslizamiento de la lista
	var box := Styles.box(fill, border, 18, 2)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", box)
	content.add_child(panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v


func _card_label(card: VBoxContainer, size: int, color: Color, text: String) -> Label:
	var l := add_label(size, color, text)
	content.remove_child(l)
	card.add_child(l)
	return l
