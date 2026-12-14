class_name BarracksPopup
extends Interior
## El barracón por dentro (caseta de la izquierda): donde vive la gente. Tres zonas (BarracksRoom):
## las literas de los Hundidos liberados y el saco de sus geodas, la mesa de la cuadrilla (mejorar a
## Bram, Nita, Ada y Ferra) y la salida (el tablón de la cuadrilla de expedición y la campana del
## turno extra, el multiplicador de producción).


## "!" en la caseta: turno extra gratis, geodas de los liberados o alguien que ha vuelto de expedición.
static func has_news() -> bool:
	return Shop.can_claim_free_boost() or (Workshop.rescued > 0 and Workshop.pending_geodes() >= 1) \
		or Workshop.trips_ready() > 0


func _init() -> void:
	super()
	start_zone = 1
	if Workshop.rescued > 0 and Workshop.pending_geodes() >= 1:
		start_spot = "saco"
	elif Shop.can_claim_free_boost():
		start_spot = "campana"
	elif Workshop.trips_ready() > 0:
		start_spot = "tablon"


func title() -> String:
	return tr("Barracón")


func make_room() -> RoomView:
	return BarracksRoom.new()


func zone_info() -> Array:
	return [
		[tr("Las literas"), tr("Aquí duermen los Hundidos que liberas. Cada uno trae 1 geoda al día: conocen las vetas.")],
		[tr("La mesa"), tr("Tu cuadrilla. Toca a cualquiera para mejorarlo con geodas y objetos del taller.")],
		[tr("La salida"), tr("El tablón de la cuadrilla de expedición y la campana del turno extra.")],
	]


func news(id: String) -> bool:
	match id:
		"saco": return Workshop.rescued > 0 and Workshop.pending_geodes() >= 1
		"campana": return Shop.can_claim_free_boost()
		"tablon": return Workshop.trips_ready() > 0
		"bram", "nita", "ada", "ferra": return Workshop.can_upgrade(id)
	return false


func build_spot(id: String) -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.25)
	var accent := Themes.color("accent")
	match id:
		"literas": _bunks(text, dim, accent)
		"saco": _sack(text, dim)
		"tablon": content.add_child(TripBoard.new(self, false))
		"campana": _bell(text, accent)
		_: _member(id, text, dim, accent)


func _bunks(text: Color, dim: Color, accent: Color) -> void:
	add_label(23, text, tr("Liberados: %d/%d  ·  +%d%% de producción") % [Workshop.rescued, Workshop.SUNKEN_MAX,
		roundi(Workshop.SUNKEN_BONUS * 100.0 * Workshop.rescued)])
	if Workshop.rescued == 0:
		add_label(20, dim, tr("Las literas están vacías. Cuando Ferra sepa forjar llaves de brasa, los Hundidos que liberes dormirán aquí."))
		return
	for i in mini(Workshop.rescued, Workshop.SUNKEN.size()):
		var c := card(Themes.color("panel").lightened(0.06), Color("ffd060").darkened(0.3))
		card_label(c, 22, Color("ffd060"), Workshop.sunken_name(i))
		card_label(c, 18, text, Workshop.sunken_line(i))
	if Workshop.rescued > Workshop.SUNKEN.size():
		add_label(20, text, tr("Y %d excavadores más de la primera expedición.") % (Workshop.rescued - Workshop.SUNKEN.size()))
	add_label(18, dim.darkened(0.2), tr("Las llaves para liberar a más se forjan en el taller."))


func _sack(text: Color, dim: Color) -> void:
	if Workshop.rescued == 0:
		add_label(20, dim, tr("Los liberados conocen las vetas: cada uno trae 1 geoda al día (se guardan hasta 2 días)."))
		return
	var pend := Workshop.pending_geodes()
	add_label(20, dim, tr("Los liberados conocen las vetas: cada uno trae 1 geoda al día (se guardan hasta 2 días)."))
	SafeTap.connect_tap(action(tr("Recoger %d geodas de los liberados") % pend if pend > 0 else tr("Aún no han traído geodas"), pend > 0), func():
		if Workshop.collect_geodes() > 0:
			Feedback.collect()
			rebuild())


func _member(member: String, text: Color, dim: Color, accent: Color) -> void:
	var lv := Workshop.level(member)
	add_label(22, text, tr("%s  ·  Nivel %d/%d") % [Workshop.member_name(member), lv, Workshop.MAX_LEVEL])
	add_label(19, dim, Workshop.member_desc(member))
	if Workshop.is_away(member):
		add_label(19, Color("e0a040"), tr("Ahora está de expedición; se puede mejorar igual."))
	var cost := Workshop.next_cost(member)
	if cost.is_empty():
		add_label(20, accent, tr("Nivel máximo"))
		return
	var ok := Workshop.can_afford(cost)
	add_label(19, text if ok else Color("e07a5f"), tr("Siguiente nivel: %s") % _cost_text(cost))
	SafeTap.connect_tap(action(tr("Mejorar"), ok), func():
		if Workshop.upgrade(member):
			Feedback.buy()
			rebuild())


## La campana: el turno extra (gratis según el nivel de cuenta, o con un vídeo).
func _bell(text: Color, accent: Color) -> void:
	add_label(20, text.darkened(0.25), tr("Si le pides un turno extra a la cuadrilla, la mina entera produce más durante unas horas."))
	var hours := int(Shop.AD_BOOST_HOURS)
	if Shop.boost_active():
		add_label(24, Color("8ee06a"), tr("En marcha: producción x%d · quedan %s") % [int(Shop.boost_mult), NumberFormat.format_duration(Shop.boost_remaining())])
	var video := Shop.boost_video_mult()
	if Shop.can_claim_free_boost():
		add_button(tr("Turno extra gratis: x%d · %d h") % [int(Shop.reward_free_mult()), hours], accent, Themes.color("background")).pressed.connect(func():
			if Shop.boost_video_mult() > Shop.reward_free_mult():
				open_child(BoostPopup.new())
			else:
				Shop.claim_free_boost()
				Feedback.collect()
				rebuild())
	elif video > 1.0 and Shop.can_watch_boost_ad():
		add_button(tr("Ver un vídeo: x%d · %d h") % [int(video), hours], accent, Themes.color("background")).pressed.connect(func():
			close()
			Shop.watch_boost_ad())
	elif not Shop.boost_active():
		add_label(19, text.darkened(0.3), tr("La cuadrilla está descansando. Vuelve más tarde."))
	else:
		add_label(19, text.darkened(0.3), tr("No se pueden acumular más horas por ahora."))


func _cost_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in cost:
		if k == "geodes":
			parts.append(tr("%d geodas") % int(cost[k]))
		else:
			parts.append("%d %s" % [int(cost[k]), Workshop.item_name(k)])
	return ", ".join(parts)
