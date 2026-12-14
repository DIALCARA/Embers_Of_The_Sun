class_name TripBoard
extends VBoxContainer
## La cuadrilla de expedición (Workshop.trips): quién está fuera, qué trae, recoger lo que traen y a
## quién mandar. Va en la Grieta (ExpeditionPopup) y en el tablón del barracón. Cuenta el tiempo sola.

var modal: Modal          ## la ventana que la contiene (sus botones y textos usan su estilo)
var with_title := true
var _pick := ""           ## miembro elegido para mandar
var _trip_labels: Array = []  ## [Label, salida] para ir contando el tiempo


func _init(owner_modal: Modal, title := true) -> void:
	modal = owner_modal
	with_title = title
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	build()


func _process(_delta: float) -> void:
	var again := false
	for pair in _trip_labels:
		var t: Dictionary = pair[1]
		var left := Workshop.trip_left(t)
		if left <= 0.0:
			again = true
		else:
			var txt := tr("%s · vuelve en %s · trae %d geodas") % [Workshop.member_short(t.member), NumberFormat.format_duration(left), int(t.geodes)]
			if pair[0].text != txt:
				pair[0].text = txt
	if again:
		build()


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_trip_labels.clear()
	var text := Themes.color("text")
	var accent := Themes.color("accent")
	var dim := text.darkened(0.3)
	if not Workshop.trips_unlocked():
		if not with_title:
			_lbl(20, dim, tr("Cuando superes tu primera expedición, la cuadrilla sabrá el camino y podrás mandarla a por geodas."))
		return
	if with_title:
		_lbl(28, accent, tr("Cuadrilla de expedición"))
	var next_at := -1
	for at: int in Workshop.TRIP_SLOT_AT:
		if Workshop.rescued < at:
			next_at = at
			break
	var slots := tr("Fuera: %d de %d.") % [Workshop.trips.size(), Workshop.trip_slots()]
	if next_at > 0:
		slots += " " + tr("Con %d liberados podrás mandar a uno más.") % next_at
	_lbl(18, dim, tr("Manda a alguien de la cuadrilla: baja solo y vuelve con geodas, aunque no juegues. Cuanto más nivel tiene, más trae.") + " " + slots)
	for t in Workshop.trips:
		if Workshop.trip_left(t) <= 0.0:
			_lbl(21, Color("8ee06a"), tr("%s ha vuelto con %d geodas") % [Workshop.member_short(t.member), int(t.geodes)])
		else:
			_trip_labels.append([_lbl(21, text, ""), t])
	var ready := 0
	for t in Workshop.trips:
		if Workshop.trip_left(t) <= 0.0:
			ready += int(t.geodes)
	if ready > 0:
		var cb := _btn(tr("Recoger %d geodas") % ready, accent, Themes.color("background"), self)
		SafeTap.connect_tap(cb, func():
			if Workshop.collect_trips() > 0:
				Feedback.collect()
				build())
	if Workshop.trips.size() >= Workshop.trip_slots():
		return
	var free: Array = Workshop.CREW.keys().filter(func(m): return not Workshop.is_away(m))
	if free.is_empty():
		return
	if not free.has(_pick):
		_pick = free[0]
	_lbl(19, text, tr("¿Quién baja?"))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	add_child(who)
	for m: String in free:
		var sel := m == _pick
		var mb := _btn("%s\n%s" % [Workshop.member_short(m), tr("Nivel %d") % Workshop.level(m)],
			accent if sel else Themes.color("panel").lightened(0.12), Themes.color("background") if sel else text, who)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SafeTap.connect_tap(mb, func():
			_pick = m
			build())
	_lbl(19, text, tr("¿Cuánto tiempo?"))
	var how_long := HBoxContainer.new()
	how_long.add_theme_constant_override("separation", 8)
	add_child(how_long)
	for h: int in Workshop.TRIP_GEODES:
		var db := _btn(tr("%d h") % h + "\n" + tr("+%d geodas") % Workshop.trip_geodes(_pick, h),
			Themes.color("panel").lightened(0.2), text, how_long)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SafeTap.connect_tap(db, func():
			if Workshop.send_trip(_pick, h):
				Feedback.buy()
				_pick = ""
				build())


func _lbl(fs: int, color: Color, txt: String) -> Label:
	var l := modal.add_label(fs, color, txt)
	l.get_parent().remove_child(l)
	add_child(l)
	return l


func _btn(txt: String, fill: Color, color: Color, parent: Control) -> Button:
	var b := modal.add_button(txt, fill, color)
	b.custom_minimum_size.y = 76
	b.add_theme_font_size_override("font_size", 21)
	b.get_parent().remove_child(b)
	parent.add_child(b)
	return b
