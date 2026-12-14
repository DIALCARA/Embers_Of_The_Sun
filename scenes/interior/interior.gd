class_name Interior
extends Modal
## Una caseta de la superficie por dentro (taller, barracón, Junta), a pantalla completa:
##   - arriba, la sala (RoomView): ancha, se desliza de lado y tiene varias zonas;
##   - en medio, las pestañas de las zonas;
##   - abajo, el panel: sin nada elegido muestra la zona y sus objetos; al tocar un objeto
##     (en la sala o en la lista) sube con lo suyo: mejoras, llaves, diario...
## El panel es el 'content' de Modal, así que las subclases usan add_label/add_button como siempre.
## Las ventanas que se abren desde aquí (vitrina, tallas, logros...) salen encima y, al cerrarlas,
## se vuelve a la caseta.

const TOP := 92.0
const TAB_H := 64.0

var room: RoomView
var spot := ""            ## objeto abierto ("" = la vista de la zona)
var start_spot := ""      ## lo que se abre al entrar
var start_zone := 0
var _opened: Array = []   ## objetos ya abiertos en esta visita (apagan su "!")
var _tabs: HBoxContainer
var _sheet: PanelContainer
var _sheet_y := 0.0
var _geodes: Label
var _child: Modal


func _init() -> void:
	scrollable = true


# --- Lo que pone cada caseta --------------------------------------------------------------

func title() -> String:
	return ""


func make_room() -> RoomView:
	return RoomView.new()


## [[nombre, descripción], ...] una por zona.
func zone_info() -> Array:
	return [["", ""]]


## Rellena el panel con lo del objeto 'id'.
func build_spot(_id: String) -> void:
	pass


## ¿El objeto tiene algo nuevo (un "!")?
func news(_id: String) -> bool:
	return false


## Añadidos de la vista de una zona (encima de la lista de objetos).
func build_zone_extra(_z: int) -> void:
	pass


# --- Armazón -----------------------------------------------------------------------------

func spot_news(id: String) -> bool:
	return not _opened.has(id) and news(id)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color("120a06")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var rh := clampf(vp.y * 0.4, 400.0, 600.0)
	room = make_room()
	room.interior = self
	room.position = Vector2(0, TOP - 12)
	room.size = Vector2(vp.x, rh)
	room.zones = zone_info().size()
	if start_spot != "" and room.spot_zone(start_spot) >= 0:
		start_zone = room.spot_zone(start_spot)
	room.zone = start_zone
	room.pan = start_zone * vp.x
	add_child(room)
	room.zone_changed.connect(_on_zone)

	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(16, room.position.y + rh + 6)
	_tabs.size = Vector2(vp.x - 32, TAB_H - 12)
	_tabs.add_theme_constant_override("separation", 8)
	add_child(_tabs)

	_sheet_y = room.position.y + rh + TAB_H
	_sheet = PanelContainer.new()
	_sheet.position = Vector2(0, _sheet_y)
	_sheet.size = Vector2(vp.x, vp.y - _sheet_y)
	var box := Styles.box(Themes.color("panel"), Themes.color("accent"), 28, 3)
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	box.border_width_bottom = 0
	_sheet.add_theme_stylebox_override("panel", box)
	add_child(_sheet)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 12)
	_sheet.add_child(margin)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	margin.add_child(_scroll)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)

	_top_bar(vp)
	spot = start_spot
	if spot != "":
		_opened.append(spot)
	_show(true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	Combat.changed.connect(_refresh_geodes)


func _process(_delta: float) -> void:
	_refresh_geodes()


## Arriba: volver a la mina, el nombre de la caseta y las geodas que llevas.
func _top_bar(vp: Vector2) -> void:
	var shade := ColorRect.new()
	shade.color = Color("1e120a")
	shade.position = Vector2.ZERO
	shade.size = Vector2(vp.x, TOP - 12)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var back := Button.new()
	back.text = "‹  " + tr("Mina")
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(12, 10)
	back.size = Vector2(150, 60)
	back.add_theme_font_size_override("font_size", 26)
	var fill := Themes.color("panel")
	for st in ["normal", "hover", "pressed"]:
		back.add_theme_stylebox_override(st, Styles.box(fill if st != "pressed" else fill.darkened(0.2), Themes.color("accent"), 30, 2))
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		back.add_theme_color_override(st, Themes.color("text"))
	back.pressed.connect(close)
	add_child(back)
	var name_lbl := Label.new()
	name_lbl.text = title()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.position = Vector2(170, 14)
	name_lbl.size = Vector2(vp.x - 340, 50)
	name_lbl.add_theme_font_size_override("font_size", 32)
	name_lbl.add_theme_color_override("font_color", Color("ffe6c0"))
	name_lbl.add_theme_color_override("font_outline_color", Color("1a0e06"))
	name_lbl.add_theme_constant_override("outline_size", 8)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_lbl)
	_geodes = Label.new()
	_geodes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_geodes.position = Vector2(vp.x - 200, 18)
	_geodes.size = Vector2(184, 44)
	_geodes.add_theme_font_size_override("font_size", 24)
	_geodes.add_theme_color_override("font_color", InventoryChip.GEODE_COLOR)
	_geodes.add_theme_color_override("font_outline_color", Color("1a0e06"))
	_geodes.add_theme_constant_override("outline_size", 6)
	_geodes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_geodes)
	_refresh_geodes()


func _refresh_geodes() -> void:
	if _geodes:
		var txt := tr("%d geodas") % Combat.geodes
		if _geodes.text != txt:
			_geodes.text = txt


## Abre un objeto (desde la sala, la lista o las pruebas).
func open_spot(id: String) -> void:
	if not _opened.has(id):
		_opened.append(id)
	spot = id
	var z := room.spot_zone(id)
	if z >= 0 and z != room.zone:
		room.go_zone(z)
	_show(true)


## Vuelve a la vista de la zona.
func close_spot() -> void:
	spot = ""
	_show(true)


func _on_zone(z: int) -> void:
	if spot != "" and room.spot_zone(spot) != z:
		spot = ""
		_show(true)
	else:
		_refresh_tabs()


## Reconstruye el panel; con 'slide', sube desde abajo y vuelve arriba del todo.
func _show(slide := false) -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_build()
	_refresh_tabs()
	if slide:
		_scroll.scroll_vertical = 0
		_sheet.position.y = _sheet_y + 90.0
		_sheet.modulate.a = 0.3
		var tw := create_tween().set_parallel()
		tw.tween_property(_sheet, "position:y", _sheet_y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_sheet, "modulate:a", 1.0, 0.18)


## Tras una compra: el mismo panel, sin perder la posición.
func rebuild() -> void:
	var keep := _scroll.scroll_vertical
	_show(false)
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = keep


func _build() -> void:
	if spot == "":
		_zone_view(room.zone)
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	content.add_child(head)
	var back := add_button("‹", Themes.color("panel").lightened(0.12), Themes.color("text"))
	back.custom_minimum_size = Vector2(72, 60)
	content.remove_child(back)
	head.add_child(back)
	SafeTap.connect_tap(back, close_spot)
	var name_lbl := add_label(30, Themes.color("accent"), _spot_name(spot))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.remove_child(name_lbl)
	head.add_child(name_lbl)
	build_spot(spot)


## La zona: qué es y qué se puede tocar en ella.
func _zone_view(z: int) -> void:
	var info: Array = zone_info()[z]
	add_label(30, Themes.color("accent"), info[0])
	if info[1] != "":
		add_label(20, Themes.color("text").darkened(0.25), info[1])
	build_zone_extra(z)
	for sp in room.spots():
		if sp.zone != z:
			continue
		var id: String = sp.id
		var mark := "!  " if spot_news(id) else ""
		var b := add_button(mark + sp.name + "  ›", Themes.color("accent") if mark != "" else Themes.color("panel").lightened(0.12),
			Themes.color("background") if mark != "" else Themes.color("text"))
		b.custom_minimum_size.y = 68
		SafeTap.connect_tap(b, func(): open_spot(id))
	if room.zones > 1:
		add_label(17, Themes.color("text").darkened(0.45), tr("Desliza la sala para ver las otras zonas, o toca los objetos."))


func _spot_name(id: String) -> String:
	for sp in room.spots():
		if sp.id == id:
			return sp.name
	return ""


func _refresh_tabs() -> void:
	if _tabs == null:
		return
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	var info := zone_info()
	if info.size() < 2:
		return
	var accent := Themes.color("accent")
	for i in info.size():
		var sel := i == room.zone
		var b := Button.new()
		b.text = info[i][0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		b.clip_text = true
		var fill := accent if sel else Themes.color("panel").darkened(0.1)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Styles.box(fill, accent.darkened(0.3), 24, 2))
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, Themes.color("background") if sel else Themes.color("text"))
		var zi := i
		b.pressed.connect(func(): room.go_zone(zi))
		_tabs.add_child(b)


## Abre otra ventana encima de la caseta; al cerrarla se vuelve aquí.
func open_child(m: Modal) -> Modal:
	if is_instance_valid(_child):
		_child.queue_free()
	_child = m
	m.switch_to.connect(open_child)
	m.closed.connect(func():
		if is_instance_valid(self):
			rebuild())
	add_child(m)
	return m


# --- Ayudas para los paneles ------------------------------------------------------------

func card(fill: Color, border: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS  # las tarjetas no frenan el deslizamiento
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


func card_label(c: VBoxContainer, fs: int, color: Color, text: String) -> Label:
	var l := add_label(fs, color, text)
	content.remove_child(l)
	c.add_child(l)
	return l


func card_button(c: VBoxContainer, text: String, ok: bool, h := 64) -> Button:
	var dim := Themes.color("text").darkened(0.25)
	var b := add_button(text, Themes.color("accent") if ok else Themes.color("panel").darkened(0.2),
		Themes.color("background") if ok else dim)
	b.disabled = not ok
	b.custom_minimum_size.y = h
	content.remove_child(b)
	c.add_child(b)
	return b


## Botón de acción del panel (activo o apagado).
func action(text: String, ok: bool) -> Button:
	var dim := Themes.color("text").darkened(0.25)
	var b := add_button(text, Themes.color("accent") if ok else Themes.color("panel").darkened(0.2),
		Themes.color("background") if ok else dim)
	b.disabled = not ok
	return b


## Botón que lleva a otra ventana ("Ver ... ›").
func link(text: String, target: Callable) -> Button:
	var b := add_button(text + "  ›", Themes.color("panel").lightened(0.12), Themes.color("text"))
	SafeTap.connect_tap(b, func(): open_child(target.call()))
	return b
