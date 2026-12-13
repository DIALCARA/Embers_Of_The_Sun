class_name Briefing
extends Control
## El encargo de la cuadrilla: la primera vez que entras a cada nivel, alguien te dice por qué bajas ahí.
## Pausa el nivel hasta que pulsas "¡Vamos!". Se guarda en Workshop.briefed (de la cuenta).

signal closed

var level := 1
var _who := ""
var _name := ""
var _line := ""


## ¿Toca enseñar el encargo de este nivel? (no en las pruebas, que cuentan el tiempo del nivel)
static func pending(n: int) -> bool:
	return not Workshop.briefed.has(n) and Saves.save_dir == Saves.DEFAULT_DIR


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	match level:
		1:
			_who = "bram"
			_name = tr("Bram, el minero")
			_line = tr("«Bajo la roca hay un hueco que no hicimos nosotros. Vamos a ver quién cavó.»")
		2:
			_who = "ada"
			_name = tr("Ada, la ingeniera")
			_line = tr("«Esos cascos son de la Orden. Quiero ver de cerca a quien los lleva… con cuidado.»")
		3:
			_who = "ferra"
			_name = tr("Ferra, la forjadora")
			_line = tr("«Las geodas solo crecen cerca de una Brasa. Tráeme todas las que puedas.»")
		4:
			_who = "nita"
			_name = tr("Nita, la dinamitera")
			_line = tr("«Si el magma sube, es que abajo algo arde. Por fin algo más caliente que mi dinamita.»")
		_:
			_who = "elva"
			_name = tr("Diario de Elva Soler")
			_line = tr("«Si alguien llega hasta Gea: no luchéis contra ella. Sacad a los nuestros.»")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", Styles.box(Color("2a1c14"), Color("f2b134"), 26, 4))
	card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 30
	card.offset_right = -30
	card.offset_top = -430
	card.offset_bottom = -90
	add_child(card)
	var face := Portrait.new()
	face.who = _who
	face.position = Vector2(30, 30)
	face.size = Vector2(124, 124)
	card.add_child(face)
	var name_label := Label.new()
	name_label.text = _name
	name_label.add_theme_font_size_override("font_size", 28)
	name_label.add_theme_color_override("font_color", Color("ffd060"))
	name_label.position = Vector2(176, 34)
	card.add_child(name_label)
	var line := Label.new()
	line.text = _line
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 24)
	line.add_theme_color_override("font_color", Color("f5ead6"))
	line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	line.offset_left = 176
	line.offset_right = -24
	line.offset_top = 80
	line.offset_bottom = 230
	card.add_child(line)
	var go := Button.new()
	go.text = tr("¡Vamos!")
	go.focus_mode = Control.FOCUS_NONE
	go.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed"]:
		go.add_theme_stylebox_override(st, Styles.box(Color("f2b134"), Color("f2b134"), 18))
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		go.add_theme_color_override(st, Color("22170f"))
	go.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	go.offset_left = 120
	go.offset_right = -120
	go.offset_top = -96
	go.offset_bottom = -26
	go.pressed.connect(close)
	card.add_child(go)


func close() -> void:
	if not Workshop.briefed.has(level):
		Workshop.briefed.append(level)
		Workshop.save_now()
	closed.emit()
	queue_free()


## Retrato sencillo de quien habla (o el diario de Elva).
class Portrait extends Control:
	var who := "bram"

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 60, Color("3a2a30"), true, -1, true)
		if who == "elva":  # el diario
			draw_rect(Rect2(c - Vector2(34, 42), Vector2(68, 84)), Color("6a3a20"))
			draw_rect(Rect2(c - Vector2(28, 36), Vector2(56, 72)), Color("8a5030"))
			draw_circle(c, 12, Color("ffd060"), false, 3, true)
			draw_line(c + Vector2(-7, 7), c + Vector2(7, -7), Color("ffd060"), 3, true)
			return
		var skin := Color("e8b090")
		draw_circle(c + Vector2(0, 10), 34, skin, true, -1, true)
		draw_circle(c + Vector2(-12, 10), 4, Color("2a2026"), true, -1, true)
		draw_circle(c + Vector2(12, 10), 4, Color("2a2026"), true, -1, true)
		match who:
			"bram":  # casco amarillo de minero
				draw_circle(c + Vector2(0, -10), 38, Color("f0b030"), true, -1, true)
				draw_rect(Rect2(c.x - 40, c.y - 12, 80, 8), Color("d09020"))
				draw_circle(c + Vector2(0, -30), 7, Color("fff6c0"), true, -1, true)
				draw_line(c + Vector2(-14, 30), c + Vector2(14, 30), Color("7a4a30"), 4, true)
			"ada":  # gafas de ingeniera
				draw_circle(c + Vector2(0, -14), 34, Color("5a3a28"), true, -1, true)
				draw_circle(c + Vector2(0, 14), 30, skin, true, -1, true)
				for s in [-1, 1]:
					draw_circle(c + Vector2(s * 13, 8), 10, Color("8fd0ff"), true, -1, true)
					draw_circle(c + Vector2(s * 13, 8), 10, Color("3a5a7a"), false, 3, true)
				draw_arc(c + Vector2(0, 28), 8, 0.2, PI - 0.2, 8, Color("7a4a30"), 3, true)
			"ferra":  # moño gris y delantal de forja
				draw_circle(c + Vector2(0, -26), 22, Color("b8b0a8"), true, -1, true)
				draw_arc(c + Vector2(0, -4), 34, PI, TAU, 16, Color("b8b0a8"), 8, true)
				draw_rect(Rect2(c.x - 30, c.y + 40, 60, 16), Color("7a3a20"))
				draw_line(c + Vector2(-12, 30), c + Vector2(12, 32), Color("7a4a30"), 4, true)
			"nita":  # pañuelo rojo
				draw_arc(c + Vector2(0, 4), 36, PI * 1.05, TAU - 0.05, 16, Color("d0402a"), 14, true)
				draw_circle(c + Vector2(30, -18), 8, Color("d0402a"), true, -1, true)
				draw_arc(c + Vector2(0, 24), 12, 0.3, PI - 0.3, 8, Color("7a4a30"), 4, true)
