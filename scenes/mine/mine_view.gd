class_name MineView
extends Control
## La mina en corte que ocupa el fondo de la pantalla principal.
##   - MineBackdrop: escenario fijo, dibujado una vez en un SubViewport y pasado por el filtro del planeta.
##   - MineActors: la cuadrilla y los efectos, encima y sin filtro (igual en todos los planetas).
## main.gd le dice dónde va el suelo (debajo del marcador) y dónde empieza la tienda,
## y le avisa de cada toque con dig().

var planet: Dictionary = Planets.DEFAULT
var layout: MineLayout
var _surface_y := 320.0
var _bottom_y := 800.0
var _sv: SubViewport
var _backdrop: MineBackdrop
var _view: TextureRect
var _actors: MineActors
var _shake := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_sv = SubViewport.new()
	_sv.disable_3d = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_sv)
	_backdrop = MineBackdrop.new()
	_sv.add_child(_backdrop)
	_view = TextureRect.new()
	_view.texture = _sv.get_texture()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_view)
	_actors = MineActors.new()
	add_child(_actors)
	resized.connect(_rebuild)


## El filtro guarda una referencia a la imagen del SubViewport: se suelta al salir para no dejarla viva.
func _exit_tree() -> void:
	if _view:
		_view.material = null


var _sky_mark := -1  ## cada 5 minutos el cielo (fijo) se vuelve a dibujar con la hora


func _process(delta: float) -> void:
	var mark := int(DayNight.hour() * 12.0)
	if mark != _sky_mark and layout != null:
		_sky_mark = mark
		_backdrop.queue_redraw()
		_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		_view.position = off
		_actors.position = off


## Planeta del tema (campo "planet" del JSON); sin él, vectorial sin filtro.
func apply_theme(theme: Dictionary) -> void:
	planet = Planets.by_id(theme.get("planet", ""))
	if _view:
		_view.material = PlanetShaders.make(planet.style, _sv.get_texture())
	_rebuild()


## Suelo (justo debajo del marcador) y comienzo del panel de la tienda, en coordenadas de esta vista.
func set_bounds(surface_y: float, bottom_y: float) -> void:
	if absf(surface_y - _surface_y) < 1.0 and absf(bottom_y - _bottom_y) < 1.0:
		return
	_surface_y = surface_y
	_bottom_y = bottom_y
	_rebuild()


## Al comprar o desbloquear generadores: abre túneles nuevos si toca.
func refresh() -> void:
	if layout != null and _open_layers() != layout.depth:
		_rebuild()


## Golpe del jugador en 'at' (coordenadas globales). Devuelve el color de las esquirlas de esa capa.
func dig(at: Vector2) -> Color:
	var local := get_global_transform().affine_inverse() * at
	_actors.add_hit(local)
	_shake = 3.0
	if layout == null:
		return MinePainter.GOLD
	var li := layout.layer_at(local.y)
	return Color(planet.layers[li][2]) if li >= 0 else Color(planet.surface[1])


## La caseta del taller, en coordenadas globales (vacía si la mina aún no tiene tamaño).
## La Grieta, en coordenadas globales (vacía si aún no se ha abierto la capa de roca).
func grieta_global_rect() -> Rect2:
	if layout == null or not grieta_visible():
		return Rect2()
	return get_global_transform() * layout.grieta_rect()


static func grieta_visible() -> bool:
	return Game.mine_depth() >= Combat.UNLOCK_DEPTH[1]


## La luna del cielo (para que Ferra la señale).
func moon_global_rect() -> Rect2:
	if layout == null:
		return Rect2()
	return get_global_transform() * Rect2(layout.moon_center() - Vector2(28, 28), Vector2(56, 56))


## El charco de Selene (solo en la Noche de Selene; tocarlo abre su minijuego).
func pool_global_rect() -> Rect2:
	if layout == null or not Selene.is_night(Saves.now()):
		return Rect2()
	return get_global_transform() * layout.pool_rect()


## Una caseta de la superficie en coordenadas globales (0 barracón, 1 taller, 2 Junta).
func building_global_rect(i: int) -> Rect2:
	return get_global_transform() * layout.building_rect(i) if layout else Rect2()


func house_global_rect() -> Rect2:
	return get_global_transform() * layout.house_rect() if layout else Rect2()


func set_ring_color(c: Color) -> void:
	if _actors:
		_actors.ring_color = c


func _open_layers() -> int:
	return Game.mine_depth()


func _rebuild() -> void:
	if _sv == null or size.x < 10.0 or size.y < 10.0:
		return
	layout = MineLayout.new(size, _surface_y, _bottom_y, _open_layers())
	# El escenario se dibuja a la resolución real de la pantalla para que se vea nítido en el móvil
	var f := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 2.5)
	_sv.size = Vector2i(ceili(size.x * f), ceili(size.y * f))
	_backdrop.scale = Vector2(f, f)
	_view.size = size
	_backdrop.setup(planet, layout)
	_actors.setup(planet, layout)
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
