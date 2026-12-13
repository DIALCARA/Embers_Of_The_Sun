class_name Styles
extends RefCounted
## Utilidades de estilo compartidas por todas las pantallas.


## Caja con fondo, borde y esquinas redondeadas.
## padding_x >= 0 fija el margen interior horizontal (para botones con texto).
static func box(fill: Color, border: Color, radius: int, border_width: int = 0, padding_x: int = -1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(border_width)
	b.set_corner_radius_all(radius)
	# Más segmentos en curvas grandes: en pantallas de alta densidad un círculo se veía poligonal
	b.corner_detail = clampi(radius / 3, 8, 64)
	b.anti_aliasing = true
	if padding_x >= 0:
		b.content_margin_left = padding_x
		b.content_margin_right = padding_x
	return b
