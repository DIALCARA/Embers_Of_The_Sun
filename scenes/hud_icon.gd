class_name HudIcon
extends Control
## Icono dibujado de la barra superior (misiones, tienda, opciones, reliquias, multiplicador).
## Va como hijo del botón: en los botones solo-icono ocupa el centro; en los de icono + texto,
## el hueco de la izquierda (el botón deja ese margen). Con 'badge' > 0 lleva un globo con el número.

enum { MISSIONS, STORE, SETTINGS, RELIC, BOOST }

var kind := MISSIONS
var badge := 0
## Marca de vídeo (un "play" pequeño junto al icono): el multiplicador se consigue viendo un vídeo.
var video := false
var color := Color.WHITE
## Solo-icono (centrado) o a la izquierda de un texto.
var centered := true


static func attach(button: Button, p_kind: int, p_centered: bool) -> HudIcon:
	var icon := HudIcon.new()
	icon.kind = p_kind
	icon.centered = p_centered
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return icon


func set_badge(n: int) -> void:
	if badge != n:
		badge = n
		queue_redraw()


func set_video(on: bool) -> void:
	if video != on:
		video = on
		queue_redraw()


func set_color(c: Color) -> void:
	if color != c:
		color = c
		queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.3 if centered else size.y * 0.27
	var c := size * 0.5 if centered else Vector2(10.0 + r, size.y * 0.5)
	match kind:
		MISSIONS: _missions(c, r)
		STORE: _store(c, r)
		SETTINGS: _gear(c, r)
		RELIC: InventoryChip.Icon.paint(self, InventoryChip.RELIC, c, r)
		BOOST: _bolt(c, r)
	if video:
		var p := c + Vector2(r * 0.95, r * 0.75)
		draw_circle(p, r * 0.55, Color("e8403a"), true, -1, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.18, -r * 0.27), p + Vector2(r * 0.3, 0),
			p + Vector2(-r * 0.18, r * 0.27)]), Color.WHITE)
	if badge > 0:  # globo con el número (misiones por cobrar)
		var b := Vector2(size.x - 14.0, 14.0)
		draw_circle(b, 13.0, Color("e8403a"), true, -1, true)
		draw_arc(b, 13.0, 0, TAU, 24, Themes.color("background"), 2.0, true)
		var font := ThemeDB.fallback_font
		var t := str(badge) if badge < 10 else "9+"
		draw_string(font, b + Vector2(-13, 6), t, HORIZONTAL_ALIGNMENT_CENTER, 26, 17, Color.WHITE)


## Pergamino con tareas marcadas.
func _missions(c: Vector2, r: float) -> void:
	var rect := Rect2(c - Vector2(r * 0.8, r), Vector2(r * 1.6, r * 2.0))
	draw_rect(rect, Color(color, 0.95), false, 3.0)
	draw_rect(Rect2(rect.position + Vector2(r * 0.3, -r * 0.18), Vector2(r, r * 0.36)), color)
	for i in 3:
		var y := rect.position.y + r * (0.6 + i * 0.5)
		draw_polyline(PackedVector2Array([Vector2(rect.position.x + r * 0.25, y), Vector2(rect.position.x + r * 0.4, y + r * 0.14),
			Vector2(rect.position.x + r * 0.62, y - r * 0.14)]), color, 2.5, true)
		draw_line(Vector2(rect.position.x + r * 0.8, y), Vector2(rect.end.x - r * 0.25, y), Color(color, 0.8), 2.5, true)


## Bolsa de la tienda con una gema.
func _store(c: Vector2, r: float) -> void:
	var body := PackedVector2Array([c + Vector2(-r, -r * 0.35), c + Vector2(r, -r * 0.35),
		c + Vector2(r * 0.85, r), c + Vector2(-r * 0.85, r)])
	draw_colored_polygon(body, color)
	draw_arc(c + Vector2(0, -r * 0.35), r * 0.5, PI, TAU, 16, color, 3.0, true)
	InventoryChip.Icon.paint(self, InventoryChip.GEM, c + Vector2(0, r * 0.3), r * 0.45)


## Engranaje.
func _gear(c: Vector2, r: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var s := Vector2(-d.y, d.x) * r * 0.22
		draw_colored_polygon(PackedVector2Array([c + d * r * 0.7 + s, c + d * r * 1.05 + s * 0.8,
			c + d * r * 1.05 - s * 0.8, c + d * r * 0.7 - s]), color)
	draw_circle(c, r * 0.78, color, true, -1, true)
	draw_circle(c, r * 0.32, Themes.color("panel"), true, -1, true)


## Rayo (el multiplicador de producción).
func _bolt(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(r * 0.25, -r * 1.1), c + Vector2(-r * 0.65, r * 0.15),
		c + Vector2(-r * 0.05, r * 0.15), c + Vector2(-r * 0.3, r * 1.1), c + Vector2(r * 0.7, -r * 0.2),
		c + Vector2(r * 0.08, -r * 0.2)])
	draw_colored_polygon(pts, color)
