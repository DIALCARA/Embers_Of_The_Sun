class_name InventoryPopup
extends Modal
## Inventario: todo lo que el jugador tiene, de dónde sale y para qué sirve. Tres pestañas:
##   - Recursos: oro, reliquias, geodas, gemas, objetos del taller y el progreso.
##   - Archivo de la Orden: lo que ya se sabe de la historia (diario de Elva, reliquias con
##     nombre, Hundidos liberados, cartas de la Junta, reflejos de Selene), para releerlo.
##   - Colección: minerales de las expediciones, aspectos del pico y récords.
## Se abre tocando el marcador de geodas y gemas de arriba (InventoryChip).

const TABS := [["recursos", "Recursos"], ["archivo", "Archivo"], ["coleccion", "Colección"]]

var tab := "recursos"


func _init(start_tab := "") -> void:
	scrollable = true
	if start_tab != "":
		tab = start_tab


func _build() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	add_label(38, text, tr("Inventario"))
	_tabs()
	match tab:
		"archivo": _archive()
		"coleccion": _collection()
		_: _resources()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	for b in [add_button(tr("Ver hitos") + "  ›", Themes.color("panel").lightened(0.12), text),
			add_button(tr("Cerrar"), accent, Themes.color("background"))]:
		content.remove_child(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	SafeTap.connect_tap(row.get_child(0), func(): switch_to.emit(MilestonesPopup.new()))
	SafeTap.connect_tap(row.get_child(1), close)


func _tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for pair in TABS:
		var id: String = pair[0]
		var b := _small_button(tr(pair[1]), id == tab)
		b.custom_minimum_size = Vector2(0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SafeTap.connect_tap(b, func():
			tab = id
			rebuild())
		row.add_child(b)


# --- Recursos ------------------------------------------------------------------------

func _resources() -> void:
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	add_label(28, accent, tr("Recursos"))
	var gold_name := tr(str(Themes.current.get("currency", {}).get("name", "Oro")))
	var relic_name := tr(str(Themes.current.get("prestige", {}).get("currency", "Reliquias")))
	_entry(InventoryChip.GOLD, "%s: %s" % [gold_name, NumberFormat.format(Game.currency)],
		tr("Lo que produce la mina. Se gasta en generadores y mejoras."))
	_entry(InventoryChip.RELIC, "%s: %d" % [relic_name, Game.relics],
		tr("Se ganan al volver a la superficie. Cada una: +%d%% de producción para siempre.") % roundi(Game.relic_bonus * 100.0))
	_entry(InventoryChip.GEODE, tr("%d geodas") % Combat.geodes,
		tr("Salen de las expediciones. Se gastan en el taller: cuadrilla, perforadora y llaves de brasa."))
	_entry(InventoryChip.GEM, tr("%d gemas") % Shop.gems,
		tr("Salen de las misiones, el premio de conexión y la tienda. Se gastan en la tienda."))
	if Workshop.key_credit > 0:
		_entry(InventoryChip.GEODE, tr("Llave adelantada: %d geodas") % Workshop.key_credit,
			tr("Los rescates en las cavernas abaratan la próxima llave de brasa."))

	if Workshop.is_open():
		add_label(28, accent, tr("Objetos del taller"))
		for id in Workshop.ITEMS:
			_entry(InventoryChip.ITEM, tr("%s  x%d") % [Workshop.item_name(id), Workshop.count(id)], Workshop.item_desc(id))

	add_label(28, accent, tr("Progreso"))
	add_label(21, text, tr("Hundidos liberados: %d/%d") % [Workshop.rescued, Workshop.SUNKEN_MAX])
	var done := Combat.completed.size()
	add_label(21, text, tr("Expediciones superadas: %d/%d") % [done, Combat.PLAYABLE.size()])
	add_label(21, text, tr("Hitos de los generadores: %d de %d") % MilestonesPopup.totals())
	add_label(21, text, tr("Minerales: %d/%d") % [Workshop.minerals.size(), Workshop.MINERALS.size()])


# --- Archivo de la Orden ---------------------------------------------------------------

func _archive() -> void:
	var accent := Themes.color("accent")
	var dim := Themes.color("text").darkened(0.35)
	add_label(19, dim, tr("Todo lo que la Orden ha averiguado hasta ahora. Aquí puedes releerlo."))

	# El diario de Elva
	add_label(28, accent, tr("El diario de Elva Soler"))
	if not Workshop.is_open():
		add_label(19, dim, tr("Ferra lo encontrará cuando abra el taller."))
	else:
		var pages := Workshop.pages_unlocked()
		for i in Workshop.PAGES.size():
			if i < pages:
				_card(tr("Página %d") % (i + 1), "«%s»" % tr(Workshop.PAGES[i]), Color("e8d8b0"))
			else:
				_card(tr("Página %d") % (i + 1), tr("Llegará con la próxima reliquia."), dim, true)
				break

	# Reliquias con nombre
	add_label(28, accent, tr("Reliquias de la primera expedición"))
	if Game.relics == 0:
		add_label(19, dim, tr("Las reliquias se ganan al volver a la superficie."))
	for i in mini(Game.relics, Workshop.RELICS.size()):
		_entry(InventoryChip.RELIC, Workshop.relic_name(i), Workshop.relic_desc(i))
	if Game.relics > Workshop.RELICS.size():
		_entry(InventoryChip.RELIC, tr("Y %d fragmentos más") % (Game.relics - Workshop.RELICS.size()),
			tr("Restos menores de la primera expedición. Cada uno también enseña algo a la Orden."))
	elif Game.relics < Workshop.RELICS.size():
		_card("???", tr("La siguiente reliquia te espera al volver a la superficie."), dim, true)

	# Hundidos liberados
	add_label(28, accent, tr("Hundidos liberados"))
	if Workshop.rescued == 0:
		add_label(19, dim, tr("Ferra forja llaves de brasa para liberarlos cuando el diario confirma quiénes son (página %d).") % Workshop.KEY_PAGE)
	for i in mini(Workshop.rescued, Workshop.SUNKEN.size()):
		_card(Workshop.sunken_name(i), Workshop.sunken_line(i), Color("ffd060"))
	if Workshop.rescued > Workshop.SUNKEN.size():
		add_label(20, Themes.color("text"), tr("Y %d excavadores más de la primera expedición.") % (Workshop.rescued - Workshop.SUNKEN.size()))
	if Workshop.elva_freed:
		_card(tr("Elva Soler, la capitana"), tr("Gea la soltó al fin. Ahora espera en el taller."), Color("ff9a50"))

	# Las historias de los Hundidos (capítulos de las tallas del pico)
	var any_told := false
	for i in Workshop.CUTS.size():
		any_told = any_told or Workshop.chapters_told(i) > 0
	if any_told:
		add_label(28, accent, tr("Historias de los Hundidos"))
		for i in Workshop.CUTS.size():
			for n in Workshop.chapters_told(i):
				_card("%s · %d. %s" % [Workshop.sunken_name(i), n + 1, Workshop.chapter_title(i, n)],
					Workshop.chapter_text(i, n), Workshop.cut_color(i).lightened(0.3))

	# La Brida de Elva
	if Workshop.brida_plan_known():
		add_label(28, accent, tr("La Brida de Elva"))
		add_label(19, dim, tr("Piezas de la Brida: %d/%d. Las demás no están en la Tierra.") % [Workshop.brida.size(), Workshop.BRIDA_PIECES])
		for id in Workshop.BRIDA:
			if Workshop.brida.has(id):
				_card(Workshop.brida_name(id), Workshop.brida_desc(id), Color("ffd080"))
			else:
				_card("???", tr("Ada encontró en el taller un plano de Elva: una brida para sujetar el fuego. La primera pieza pide los %d minerales de la Tierra como guía (tienes %d).") % [
					Workshop.MINERALS.size(), Workshop.minerals.size()], dim, true)

	# Cartas de la Junta
	if not Workshop.junta.is_empty():
		add_label(28, accent, tr("Cartas de la Junta"))
		for id in Workshop.junta:
			var letter: String = tr(Workshop.JUNTA[id].text)
			var b := add_button(tr("Releer la carta de la Junta") + "  ›", Themes.color("panel").lightened(0.12), Themes.color("text"))
			SafeTap.connect_tap(b, func(): switch_to.emit(JuntaLetterPopup.create(letter)))

	# Reflejos de Selene
	var reflections := Workshop.selene_main + Workshop.selene_night.size()
	if reflections > 0:
		add_label(28, accent, tr("Reflejos de Selene"))
		for i in Workshop.selene_main:
			_card(tr("Reflejo %d") % (i + 1), tr(Workshop.SELENE_MAIN[i]), Color("c8d4f0"))
		for i in Workshop.selene_night:
			_card(tr("Noche de Selene"), tr(Workshop.SELENE_NIGHT[i]), Color("c8d4f0"))


# --- Colección ------------------------------------------------------------------------

func _collection() -> void:
	var accent := Themes.color("accent")
	var text := Themes.color("text")
	var dim := text.darkened(0.35)

	add_label(28, accent, tr("Minerales: %d/%d") % [Workshop.minerals.size(), Workshop.MINERALS.size()])
	var bonus := roundi((Workshop.collection_multiplier() - 1.0) * 100.0)
	add_label(19, dim, tr("Al ganar una expedición puede salir un mineral nuevo. Cada uno: +%d%% de producción; la colección completa, +%d%% más. Ahora: +%d%%.") % [
		roundi(Workshop.MINERAL_BONUS * 100.0), roundi(Workshop.COLLECTION_BONUS * 100.0), bonus])
	add_label(19, Color("ffd080"), tr("Con los %d minerales, Ferra forja en el taller la primera pieza de la Brida.") % Workshop.MINERALS.size()
		if not Workshop.brida.has("bocado") else tr("Con ellos, Ferra forjó %s.") % Workshop.brida_name("bocado"))
	for id in Workshop.MINERALS:
		var m: Dictionary = Workshop.MINERALS[id]
		var where: String = tr(ExpeditionPopup.LEVELS[int(m.level) - 1].name)
		if Workshop.minerals.has(id):
			_mineral(Color(m.color), Workshop.mineral_name(id), tr(m.desc) + "  ·  " + where)
		else:
			_mineral(Color(0.3, 0.26, 0.24), "???", tr("Se encuentra en «%s».") % where)

	if Workshop.rescued > 0:
		add_label(28, accent, tr("Tallas del pico"))
		SafeTap.connect_tap(add_button(tr("Tallas del pico") + "  ›", Themes.color("panel").lightened(0.12), text),
			func(): switch_to.emit(CutsPopup.new()))

	add_label(28, accent, tr("Aspectos del pico"))
	for id in Shop.SKINS:
		if not Shop.owns_skin(id):
			continue
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_theme_constant_override("separation", 12)
		content.add_child(h)
		var swatch := ColorRect.new()
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.custom_minimum_size = Vector2(40, 40)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = Color(Shop.SKINS[id].get("ring", Themes.color("accent").to_html()))
		h.add_child(swatch)
		var l := Label.new()
		l.text = tr(Shop.SKINS[id].name)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 23)
		l.add_theme_color_override("font_color", text)
		h.add_child(l)
		var on: bool = Shop.skin == id
		var b := _small_button(tr("Equipado") if on else tr("Equipar"), on)
		b.custom_minimum_size = Vector2(170, 52)
		b.disabled = on
		SafeTap.connect_tap(b, func():
			Shop.equip_skin(id)
			Saves.save_game()
			rebuild())
		h.add_child(b)
	add_label(18, dim, tr("Más aspectos en la tienda."))

	add_label(28, accent, tr("Récords"))
	for n in Combat.PLAYABLE:
		var lvl_name: String = tr(ExpeditionPopup.LEVELS[n - 1].name)
		var parts := PackedStringArray()
		parts.append(tr("Superado") if Combat.completed.has(n) else tr("Sin superar"))
		if Combat.best_depth.has(n) and n != 5:
			parts.append(tr("Récord %d m") % Combat.best_depth[n])
		if Combat.completed.has(n):
			parts.append(tr("veta cobrada") if Combat.veins.has(n) else tr("veta por cobrar"))
		_line("%d. %s" % [n, lvl_name], "  ·  ".join(parts))
	var currency: String = I18n.lower(Themes.current.get("currency", {}).get("name", ""))
	_line(tr("Ganado en total"), "%s %s" % [NumberFormat.format(Game.all_time_earned), currency])
	_line(tr("Vueltas a la superficie"), str(Game.prestige_count))
	_line(tr("Toques"), NumberFormat.format(Game.total_clicks))
	_line(tr("Logros"), "%d/%d" % [Game.achievements_unlocked_count(), Game.achievements.size()])


# --- Piezas ---------------------------------------------------------------------------

## Una línea del inventario: icono + nombre/cantidad + para qué sirve.
func _entry(icon: int, title: String, desc: String) -> void:
	var ic := InventoryChip.Icon.new()
	ic.kind = icon
	_row_with(ic, title, desc)


func _mineral(col: Color, title: String, desc: String) -> void:
	var ic := MineralIcon.new()
	ic.color = col
	_row_with(ic, title, desc)


func _row_with(ic: Control, title: String, desc: String) -> void:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", 14)
	content.add_child(h)
	ic.custom_minimum_size = Vector2(44, 44)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	for pair in [[24, Themes.color("text"), title], [18, Themes.color("text").darkened(0.35), desc]]:
		if pair[2] == "":
			continue
		var l := add_label(pair[0], pair[1], pair[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		content.remove_child(l)
		v.add_child(l)


## Tarjeta de texto (una página, un Hundido, un reflejo…).
func _card(title: String, body: String, body_color: Color, locked := false) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var panel := Themes.color("panel")
	var box := Styles.box(panel.lightened(0.05) if not locked else panel.darkened(0.1), panel.lightened(0.2), 14, 0 if locked else 2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 10
	box.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", box)
	content.add_child(card)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	for pair in [[22, Themes.color("accent") if not locked else Themes.color("text").darkened(0.4), title], [20, body_color, body]]:
		var l := add_label(pair[0], pair[1], pair[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		content.remove_child(l)
		v.add_child(l)


func _line(left: String, right: String) -> void:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_child(h)
	var gap := Control.new()  # hueco para la barra de desplazamiento
	gap.custom_minimum_size.x = 14
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	h.move_child.call_deferred(gap, -1)
	for pair in [[left, Themes.color("text"), true], [right, Themes.color("text").darkened(0.25), false]]:
		var l := Label.new()
		l.text = pair[0]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", pair[1])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if pair[2] else HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)


func _small_button(label: String, primary: bool) -> Button:
	var accent := Themes.color("accent")
	var fill := accent if primary else Themes.color("panel").lightened(0.15)
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Styles.box(fill, fill, 14))
	var font := Themes.color("background") if primary else Themes.color("text")
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(st, font)
	return b


## Un mineral: cristal tallado del color del mineral (gris si aún no se tiene).
class MineralIcon extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, -r * 0.3), c + Vector2(r * 0.55, r * 0.75),
			c + Vector2(-r * 0.55, r * 0.75), c + Vector2(-r * 0.7, -r * 0.3)])
		draw_colored_polygon(pts, color)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.7, -r * 0.3), c + Vector2(0, 0)]), color.lightened(0.35))
		draw_colored_polygon(PackedVector2Array([c, c + Vector2(r * 0.55, r * 0.75), c + Vector2(-r * 0.55, r * 0.75)]), color.darkened(0.25))
		draw_polyline(pts + PackedVector2Array([pts[0]]), color.darkened(0.5), 2.0, true)
