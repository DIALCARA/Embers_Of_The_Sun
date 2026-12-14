class_name JuntaPopup
extends Interior
## La oficina de la Junta por dentro (caseta de la derecha). Dos zonas (JuntaRoom): el despacho
## (volver a la superficie, el prestige, y las cartas de la Junta) y la sala de la Orden (las
## reliquias en su estantería y los logros en el cuadro de honor).


## ¿Ya se enseña lo de volver a la superficie? (desde el 10% del camino a la primera reliquia)
static func prestige_known() -> bool:
	return Game.relics > 0 or Game.all_time_earned >= Game.prestige_threshold * 0.1


## "!" en la caseta: volver a la superficie ya daría reliquias.
static func has_news() -> bool:
	return prestige_known() and Game.pending_relics() > 0


func _init() -> void:
	super()
	start_spot = "mesa"
	Game.prestiged.connect(_on_prestiged)


## Al volver a la superficie se sale de la oficina: hay que ver la mina nueva.
func _on_prestiged(_gained: int) -> void:
	close()


func title() -> String:
	return tr("Oficina de la Junta")


func make_room() -> RoomView:
	return JuntaRoom.new()


func zone_info() -> Array:
	return [
		[tr("El despacho"), tr("Desde aquí la Junta manda: sellar esta mina y abrir otra, y sus cartas.")],
		[tr("La sala de la Orden"), tr("Las reliquias de la primera expedición y el cuadro de honor.")],
	]


func news(id: String) -> bool:
	return id == "mesa" and has_news()


func build_spot(id: String) -> void:
	var text := Themes.color("text")
	var dim := text.darkened(0.25)
	var accent := Themes.color("accent")
	match id:
		"mesa": _desk(text, dim, accent)
		"cartas": _letters(dim)
		"reliquias": _relics(text, dim)
		"logros": _achievements(text)


func _relic_name() -> String:
	return Themes.current.get("prestige", {}).get("currency", tr("Reliquias"))


func _desk(text: Color, dim: Color, accent: Color) -> void:
	if not prestige_known():
		add_label(20, dim, tr("Aún es pronto: la Junta te llamará cuando esta mina pueda dar su primera reliquia."))
		return
	var relic_name := _relic_name()
	add_label(22, text, tr("Tienes %d %s  ·  producción +%s%%") % [Game.relics, I18n.lower(relic_name),
		NumberFormat.format_rate((Game.relic_multiplier() - 1.0) * 100.0)])
	var pending := Game.pending_relics()
	if pending > 0:
		add_label(22, accent, tr("Si vuelves ahora: +%d %s") % [pending, I18n.lower(relic_name)])
	var b := add_button(tr("Ver qué pasaría") + "  ›", accent if pending > 0 else Themes.color("panel").lightened(0.12),
		Themes.color("background") if pending > 0 else text)
	SafeTap.connect_tap(b, func(): open_child(PrestigePopup.new()))


func _letters(dim: Color) -> void:
	if Workshop.junta.is_empty():
		add_label(20, dim, tr("Aún no ha llegado ninguna carta. La Junta escribe cuando tu mina llega hondo."))
		return
	for id in Workshop.junta:
		var letter: String = tr(Workshop.JUNTA[id].text)
		link(tr("Releer la carta de la Junta"), func(): return JuntaLetterPopup.create(letter))


func _relics(text: Color, dim: Color) -> void:
	add_label(20, dim, tr("Cada reliquia: +%d%% de producción para siempre y una página del diario de Elva. Se ganan al volver a la superficie.") % roundi(Game.relic_bonus * 100.0))
	if Game.relics == 0:
		add_label(19, dim, tr("La estantería está vacía."))
	for i in mini(Game.relics, Workshop.RELICS.size()):
		var c := card(Themes.color("panel").lightened(0.06), Color("c99a4a").darkened(0.2))
		card_label(c, 22, Color("e8d8b0"), Workshop.relic_name(i))
		card_label(c, 18, text, Workshop.relic_desc(i))
	if Game.relics > Workshop.RELICS.size():
		add_label(20, text, tr("Y %d fragmentos más") % (Game.relics - Workshop.RELICS.size()))
	elif Game.relics < Workshop.RELICS.size():
		add_label(19, dim, tr("La siguiente reliquia te espera al volver a la superficie."))


func _achievements(text: Color) -> void:
	add_label(22, text, tr("%d / %d logros  ·  +%s%% de producción") % [Game.achievements_unlocked_count(), Game.achievements.size(),
		NumberFormat.format_rate((Game.achievement_multiplier() - 1.0) * 100.0)])
	link(tr("Ver los logros"), func(): return AchievementsPopup.new())
	link(tr("Ver hitos"), func(): return MilestonesPopup.new())
