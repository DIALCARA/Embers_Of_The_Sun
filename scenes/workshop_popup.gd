class_name WorkshopPopup
extends Interior
## El taller de la Orden por dentro (se entra tocando la caseta del medio; historia en docs/lore.md).
## Tres zonas (WorkshopRoom): la forja (llaves de brasa y Hundidos, la Brida, la pizarra de Ferra),
## el banco (la perforadora de Ada y las tallas del pico) y el rincón de Elva (el diario, la vitrina
## y la ventana de Selene). La cuadrilla vive en el barracón (BarracksPopup).

var _freed := -1  ## último Hundido liberado en esta visita (para anunciarlo)
var _elva_line := ""  ## la frase de Elva de esta visita (no cambia al reconstruir)
var _seen := {}   ## lo que ya se había visto al entrar (para el "!" y resaltar lo nuevo)


func _init() -> void:
	super()
	start_spot = "pizarra"
	_seen = {"pages": Workshop.seen_pages, "items": Workshop.seen_items, "selene": Workshop.seen_selene,
		"intro": Workshop.seen_intro}
	Workshop.mark_seen.call_deferred()  # el aviso de la caseta se apaga al entrar


func title() -> String:
	return tr("Taller de la Orden")


func make_room() -> RoomView:
	return WorkshopRoom.new()


func zone_info() -> Array:
	return [
		[tr("La forja"), tr("Aquí Ferra forja las llaves de brasa que liberan a los Hundidos. En la pizarra apunta lo que toca ahora.")],
		[tr("El banco"), tr("La perforadora de Ada y tu pico. Aquí se mejoran con geodas y gemas.")],
		[tr("El rincón de Elva"), tr("Lo que dejó la fundadora de la Orden: su diario, la vitrina con lo que vas encontrando y la ventana por donde mira Selene.")],
	]


func news(id: String) -> bool:
	match id:
		"llaves": return Workshop.can_rescue() or Workshop.can_master()
		"perforadora": return Workshop.DRILL.keys().any(func(p): return Workshop.can_upgrade_drill(p))
		"brida": return Workshop.can_forge_brida("bocado")
		"diario": return Workshop.pages_unlocked() > int(_seen.pages)
		"vitrina": return Workshop.total_items() > int(_seen.items)
		"ventana": return Workshop.selene_count() > int(_seen.selene)
	return false


func build_spot(id: String) -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.25)
	var accent := Themes.color("accent")
	match id:
		"pizarra": _board(text, dim, accent)
		"llaves": _sunken_section(text, dim, accent)
		"brida": _brida(text, dim, accent)
		"perforadora":
			add_label(19, dim, tr("La que baja por la Grieta. Si una expedición sale mal, mejórala con las geodas y vuelve a intentarlo."))
			for part in Workshop.DRILL:
				_drill_card(part, text, dim, accent)
		"tallas": _cuts(text, dim)
		"diario": _diary(text, dim, accent)
		"vitrina": _showcase(text, dim)
		"ventana": _window(text, dim)
		"brasa": _brasa(text)


# --- La forja ----------------------------------------------------------------------------

## La pizarra de Ferra: lo primero que se ve. Qué toca ahora y dónde sacar geodas.
func _board(text: Color, dim: Color, accent: Color) -> void:
	if not _seen.intro:
		add_label(21, dim, tr("Ferra, la forjadora, ha abierto por fin el viejo taller de la primera expedición. En un cajón olvidado estaban las tapas del diario de Elva Soler, la fundadora de la Orden, y su primera hoja. Las demás se perdieron bajo tierra con la expedición."))
	var goal := Workshop.current_goal()
	var need_geodes := Workshop.keys_unlocked() and not Workshop.elva_freed \
		and Workshop.rescued < Workshop.SUNKEN_MAX and Workshop.geodes_for_key() > 0
	if goal == "" and not need_geodes:
		add_label(21, text, tr("Ferra: «Trae todo lo que encuentres. Con esto, tu cuadrilla y tus máquinas serán otras.»"))
	else:
		var c := card(Color("24382c"), Color("e8e8e0"))
		card_label(c, 25, Color("f0f4ea"), tr("Ferra te aconseja"))
		if goal != "":
			card_label(c, 20, text, goal)
		if need_geodes:
			card_label(c, 20, Color("8fe6ff"), tr("Próxima llave: tienes %d de %d geodas.") % [Combat.geodes, Workshop.key_price()])
			for tip in Workshop.geode_tips():
				card_label(c, 18, text.darkened(0.1), "•  " + tip)
	if Selene.is_night(Saves.now()):
		var night := card(Color("2a3448"), Color("c8d4f0"))
		card_label(night, 24, Color("e8eeff"), tr("Noche de Selene"))
		card_label(night, 19, Color("c8d4f0"), tr("Geodas x%d en las expediciones durante %s más.") % [
			Selene.GEODE_MULT, NumberFormat.format_duration(Selene.night_left(Saves.now()))])
	add_label(18, dim.darkened(0.2), tr("La cuadrilla está en el barracón: allí se mejora y allí traen sus geodas los liberados."))


func _sunken_section(text: Color, dim: Color, accent: Color) -> void:
	if not Workshop.keys_unlocked():
		add_label(20, dim, tr("Bajo la mina hay criaturas con cascos como los de la Orden. El diario de Elva dirá quiénes son (página %d).") % Workshop.KEY_PAGE)
		add_label(19, accent, tr("Cada reliquia trae una página del diario: te faltan %d. Las reliquias se ganan al volver a la superficie.") % (Workshop.KEY_PAGE - Workshop.pages_unlocked()))
		return
	add_label(21, dim, tr("Son la primera expedición. Ferra ha encontrado el plano de una llave de brasa: cada una libera a un Hundido, que vuelve a trabajar en tu mina."))
	add_label(23, text, tr("Liberados: %d/%d  ·  +%d%% de producción") % [Workshop.rescued, Workshop.SUNKEN_MAX,
		roundi(Workshop.SUNKEN_BONUS * 100.0 * Workshop.rescued)])
	if Workshop.elva_freed and Workshop.rescued < Workshop.SUNKEN_MAX:
		add_label(19, Color("ffd060"), tr("Gea dice dónde están los que faltan: en las expediciones encontrarás Hundidos atrapados y se liberan al perforarlos."))
	if _freed >= 0:  # el que se acaba de liberar
		var c := card(accent.darkened(0.55), accent)
		card_label(c, 27, accent.lightened(0.3), tr("Libre: %s") % Workshop.sunken_name(_freed))
		card_label(c, 21, text, Workshop.sunken_line(_freed))
	if Workshop.rescued >= Workshop.SUNKEN_MAX:
		add_label(20, accent, tr("Solo queda la capitana Elva Soler. Su vínculo es demasiado fuerte para una llave: hará falta que Gea la suelte."))
		return
	if Workshop.rescued < Combat.GEA_RESCUES:
		add_label(19, accent, tr("La cámara de Gea pide %d liberados: te faltan %d.") % [Combat.GEA_RESCUES, Combat.GEA_RESCUES - Workshop.rescued])
	var ok := Workshop.can_rescue()
	add_label(19, text if ok else Color("e07a5f"), tr("Llave de brasa: %d geodas") % Workshop.key_price())
	if not ok:
		add_label(19, Color("e07a5f"), tr("Tienes %d: te faltan %d. En la pizarra, Ferra te dice dónde conseguirlas.") % [Combat.geodes, Workshop.geodes_for_key()])
	if Workshop.key_credit > 0:
		add_label(17, Color("ffd060"), tr("Ya tienes %d geodas de llave adelantadas por los rescates en las cavernas.") % Workshop.key_credit)
	SafeTap.connect_tap(action(tr("Forjar la llave y liberar"), ok), func():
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
			SafeTap.connect_tap(action(tr("Llave maestra: libera a %d (%d geodas)") % [mini(Workshop.MASTER_FREES, Workshop.SUNKEN_MAX - Workshop.rescued), Workshop.master_cost()], okm), func():
				if Workshop.rescue_master() > 0:
					Feedback.rescue()
					_freed = Workshop.rescued - 1
					rebuild())


func _brida(text: Color, dim: Color, accent: Color) -> void:
	if Workshop.brida.has("bocado"):
		var c := card(accent.darkened(0.55), accent)
		card_label(c, 24, accent.lightened(0.3), Workshop.brida_name("bocado"))
		card_label(c, 19, text, Workshop.brida_desc("bocado"))
		add_label(19, dim, tr("Piezas de la Brida: %d/%d. Las demás no están en la Tierra.") % [Workshop.brida.size(), Workshop.BRIDA_PIECES])
		return
	add_label(20, dim, tr("Ada encontró en el taller un plano de Elva: una brida para sujetar el fuego. La primera pieza pide los %d minerales de la Tierra como guía (tienes %d).") % [
		Workshop.MINERALS.size(), Workshop.minerals.size()])
	SafeTap.connect_tap(action(tr("Forjar el bocado: %d geodas") % Workshop.brida_cost("bocado"), Workshop.can_forge_brida("bocado")), func():
		if Workshop.forge_brida("bocado"):
			rebuild())


# --- El banco ----------------------------------------------------------------------------

func _drill_card(part: String, text: Color, dim: Color, accent: Color) -> void:
	var lv := Workshop.drill_level(part)
	var c := card(Themes.color("panel").lightened(0.06), Themes.color("panel").lightened(0.2))
	card_label(c, 24, text, tr("%s  ·  Nivel %d/%d") % [tr(Workshop.DRILL[part].name), lv, Workshop.DRILL_MAX])
	card_label(c, 18, dim, tr(Workshop.DRILL[part].desc))
	if lv >= Workshop.DRILL_MAX:
		card_label(c, 20, accent, tr("Nivel máximo"))
		return
	SafeTap.connect_tap(card_button(c, tr("Mejorar: %d geodas") % Workshop.drill_cost(part), Workshop.can_upgrade_drill(part), 60), func():
		if Workshop.upgrade_drill(part):
			Feedback.buy()
			rebuild())


func _cuts(text: Color, dim: Color) -> void:
	if Workshop.rescued <= 0:
		add_label(20, dim, tr("Los huecos del pico se abren cuando liberes a tu primer Hundido: ellos saben tallar la luz de las gemas."))
		return
	var socketed := Workshop.sockets.slice(0, Workshop.sockets_open()).filter(func(sk): return sk != "").size()
	add_label(20, dim, tr("Huecos: %d abiertos, %d con talla. Cada talla trae la historia de su Hundido.") % [Workshop.sockets_open(), socketed])
	link(tr("Tallas del pico"), func(): return CutsPopup.new())


# --- El rincón de Elva -------------------------------------------------------------------

func _diary(text: Color, dim: Color, accent: Color) -> void:
	var pages := Workshop.pages_unlocked()
	for i in pages:
		var new := i >= int(_seen.pages)
		add_label(21, accent.lightened(0.3) if new else text, tr("Página %d: «%s»") % [i + 1, tr(Workshop.PAGES[i])])
	if pages < Workshop.PAGES.size():
		add_label(19, dim.darkened(0.2), tr("Cada reliquia nueva trae otra página. Quedan %d.") % (Workshop.PAGES.size() - pages))


func _showcase(text: Color, dim: Color) -> void:
	var stock := PackedStringArray([tr("%d geodas") % Combat.geodes])
	for id in Workshop.ITEMS:
		stock.append(tr("%s  x%d") % [Workshop.item_name(id), Workshop.count(id)])
	add_label(22, text, "  ·  ".join(stock))
	add_label(20, dim, tr("Minerales: %d/%d") % [Workshop.minerals.size(), Workshop.MINERALS.size()])
	add_label(18, dim.darkened(0.2), tr("Las geodas salen de las expediciones; los objetos, de las misiones y del premio de conexión."))
	link(tr("Recursos y objetos"), func(): return InventoryPopup.new("recursos"))
	link(tr("Colección de minerales"), func(): return InventoryPopup.new("coleccion"))
	link(tr("Archivo de la Orden"), func(): return InventoryPopup.new("archivo"))


func _window(text: Color, dim: Color) -> void:
	if Selene.is_night(Saves.now()):
		var night := card(Color("2a3448"), Color("c8d4f0"))
		card_label(night, 24, Color("e8eeff"), tr("Noche de Selene"))
		card_label(night, 19, Color("c8d4f0"), tr("Geodas x%d en las expediciones durante %s más.") % [
			Selene.GEODE_MULT, NumberFormat.format_duration(Selene.night_left(Saves.now()))])
	var memories := Workshop.selene_memories()
	for i in memories.size():
		var new := i >= int(_seen.selene)
		add_label(20, Color("e8eeff") if new else text.darkened(0.1), "«%s»" % memories[i])
	add_label(18, dim.darkened(0.2), tr("Con cada luna llena (Noche de Selene) puede llegar otro reflejo."))


func _brasa(text: Color) -> void:
	var c := card(Color("3a2014"), Color("e8803a"))
	card_label(c, 25, Color("ffd8a0"), tr("La Brasa de la Tierra"))
	card_label(c, 19, text, tr("Ferra: «La Brasa va en el farol, y el farol no se abre. No me preguntes por qué: mi abuela lo decía, y yo lo digo.»"))
	if _elva_line == "":
		_elva_line = Workshop.take_elva_line()
	card_label(c, 20, Color("ffe6c0"), _elva_line)
