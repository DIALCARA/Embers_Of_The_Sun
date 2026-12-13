class_name InventoryChip
extends Button
## Marcador pequeño bajo el oro: geodas, gemas y piezas del taller de un vistazo.
## Al tocarlo se abre el inventario (con todo: reliquias, objetos, progreso…).

enum { GOLD, RELIC, GEODE, GEM, ITEM }

const GEODE_COLOR := Color("8fe6ff")
const GEM_COLOR := Color("ff7ab8")

var _geodes := -1
var _gems := -1
var _items := -1
const FONT := 22


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, 46)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = ""


## Se llama desde main._refresh(): solo redibuja si cambió algo.
func refresh() -> void:
	var items := _item_total()
	if _geodes == Combat.geodes and _gems == Shop.gems and _items == items:
		return
	_geodes = Combat.geodes
	_gems = Shop.gems
	_items = items
	var w := 12.0
	for n in _shown():
		w += 26.0 + _w(str(n[1])) + 16.0
	custom_minimum_size.x = w + 18.0
	queue_redraw()


## Piezas del taller (todas las cajas, engranajes y planos que se tienen).
static func _item_total() -> int:
	var n := 0
	for id in Workshop.ITEMS:
		n += Workshop.count(id)
	return n


## Qué se enseña: geodas y gemas siempre; las piezas, cuando hay alguna.
func _shown() -> Array:
	var list := [[GEODE, maxi(_geodes, 0)], [GEM, maxi(_gems, 0)]]
	if _items > 0:
		list.append([ITEM, _items])
	return list


func _w(t: String) -> float:
	return get_theme_default_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x


func _draw() -> void:
	var font := get_theme_default_font()
	draw_style_box(Styles.box(Color(Themes.color("panel"), 0.85), Color.TRANSPARENT, 12), Rect2(Vector2.ZERO, size))
	var y := size.y * 0.5
	var x := 12.0
	for n in _shown():
		Icon.paint(self, n[0], Vector2(x + 11.0, y), 11.0)
		x += 26.0
		draw_string(font, Vector2(x, y + 8), str(n[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, Themes.color("text"))
		x += _w(str(n[1])) + 16.0
	draw_string(font, Vector2(x - 6.0, y + 8), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Themes.color("text").darkened(0.3))


## Icono dibujado (sin depender de que la fuente tenga símbolos).
class Icon extends Control:
	var kind := GEODE

	func _draw() -> void:
		paint(self, kind, size * 0.5, minf(size.x, size.y) * 0.42)

	static func paint(ci: CanvasItem, k: int, c: Vector2, r: float) -> void:
		match k:
			GEODE:  # roca partida con cristales
				ci.draw_circle(c, r, Color("5a4a5e"), true, -1, true)
				ci.draw_circle(c, r * 0.7, Color("2d2440"), true, -1, true)
				for i in 5:
					var a := TAU * i / 5.0 - PI * 0.5
					var tip := c + Vector2(cos(a), sin(a)) * r * 0.62
					var side := Vector2(-sin(a), cos(a)) * r * 0.16
					ci.draw_colored_polygon(PackedVector2Array([c + side, tip, c - side]), GEODE_COLOR)
				ci.draw_circle(c, r * 0.18, Color.WHITE, true, -1, true)
			GEM:  # gema tallada
				var pts := PackedVector2Array([c + Vector2(-r, -r * 0.35), c + Vector2(-r * 0.5, -r * 0.85),
					c + Vector2(r * 0.5, -r * 0.85), c + Vector2(r, -r * 0.35), c + Vector2(0, r)])
				ci.draw_colored_polygon(pts, GEM_COLOR)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.85), c + Vector2(r * 0.5, -r * 0.85),
					c + Vector2(r * 0.25, -r * 0.35), c + Vector2(-r * 0.25, -r * 0.35)]), GEM_COLOR.lightened(0.45))
				ci.draw_polyline(pts + PackedVector2Array([pts[0]]), GEM_COLOR.darkened(0.4), 2.0, true)
			GOLD:  # pepita
				ci.draw_circle(c, r, Color("f2b134"), true, -1, true)
				ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color("ffe08a"), true, -1, true)
				ci.draw_arc(c, r, 0, TAU, 24, Color("8a5a10"), 2.0, true)
			RELIC:  # medallón antiguo
				ci.draw_circle(c, r, Color("c99a4a"), true, -1, true)
				ci.draw_arc(c, r * 0.7, 0, TAU, 24, Color("6a4a1a"), 2.5, true)
				ci.draw_circle(c, r * 0.25, Color("ffd060"), true, -1, true)
			_:  # objeto del taller: caja
				var rect := Rect2(c - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6))
				ci.draw_rect(rect, Color("8a6a3a"))
				ci.draw_rect(rect, Color("3a2819"), false, 2.0)
				ci.draw_line(c - Vector2(r, r * 0.2), c + Vector2(r, -r * 0.2), Color("3a2819"), 2.0)
