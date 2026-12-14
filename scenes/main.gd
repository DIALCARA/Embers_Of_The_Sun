extends Control
## Pantalla principal. Solo presenta datos: la lógica vive en Game (core/game_state.gd)
## y los textos/colores vienen del tema activo (Themes).

const GeneratorRowScene := preload("res://scenes/generator_row.tscn")
## Modos de compra: un solo botón que va rotando x1 -> x10 -> x100 -> MAX.
const BUY_MODES := [1, 10, 100, GeneratorRow.BUY_MAX]

@onready var background: ColorRect = %Background
@onready var margin: MarginContainer = %Margin
@onready var title: Label = %Title
@onready var settings_button: Button = %SettingsButton
@onready var store_button: Button = %StoreButton
@onready var boost_button: Button = %BoostButton
@onready var missions_button: Button = %MissionsButton
@onready var currency_amount: Label = %CurrencyAmount
@onready var currency_name: Label = %CurrencyName
@onready var rate_label: Label = %RateLabel
@onready var prestige_button: Button = %PrestigeButton
@onready var click_area: Control = %ClickArea
@onready var mine: MineView = %Mine
@onready var shop_panel: PanelContainer = %ShopPanel
@onready var generators_tab: Button = %GeneratorsTab
@onready var upgrades_tab: Button = %UpgradesTab
@onready var achievements_tab: Button = %AchievementsTab
@onready var achievement_list: VBoxContainer = %AchievementList
@onready var achievement_summary: Label = %AchievementSummary
@onready var buy_mode_button: Button = %BuyModeButton
@onready var scroll: ScrollContainer = %Scroll
@onready var generator_list: VBoxContainer = %GeneratorList
@onready var upgrade_list: VBoxContainer = %UpgradeList
@onready var no_upgrades_label: Label = %NoUpgradesLabel
@onready var floating_layer: Control = %FloatingLayer

var _rows: Array[GeneratorRow] = []
var _buy_mode: int = 1
var _upgrade_rows: Array[UpgradeRow] = []
var _upgrade_ids: Array = []  # ids mostrados ahora (para saber cuándo reconstruir la lista)
var _achievement_rows: Array[AchievementRow] = []
var _toast_queue: Array[Toast] = []
var _house_badge: Label
var _grieta_badge: Label  ## "!" en la Grieta: la cuadrilla de expedición ha vuelto
var _workshop_was_open := false
var _modal: Modal  # ventana emergente abierta (como mucho una)
var _cinematic: Cinematic  # escena de historia en curso (intro, prestige...), por encima de todo
var _ad_overlay: MockAdOverlay
var _level: Control  # nivel de combate abierto (tapa la mina)
var _lore_queue: Array[Cinematic] = []  # momentos de historia esperando su turno
var _junta_badge: Label     # "!" en la Junta: volver a la superficie ya daría reliquias
var _barracks_badge: Label  # "!" en el barracón: turno extra gratis, geodas de los liberados o cuadrilla de vuelta
var _find: LuckyFind  # hallazgo (cofre) en pantalla
var _icons := {}  # botón -> HudIcon (la barra superior va con iconos, ver _make_icons)
var _guide: FerraGuide  # Ferra explicando algo (tutoriales e indicaciones, ver _check_guide)
var _guide_queue: Array = []  # [texto, objetivo] esperando su turno
var _guide_layer: CanvasLayer
var _guide_check_ms := 0
var _last_cap := 0  # para que Ferra avise cuando sube el tope de generadores
## Las pruebas de captura la fuerzan (fuera de la partida real no sale).
var force_guide := false
var _find_timer := randf_range(Shop.FIND_MIN, Shop.FIND_MAX)


func _ready() -> void:
	Game.currency_changed.connect(func(_amount): _refresh())
	Game.generator_bought.connect(_on_generator_bought)
	Game.milestone_reached.connect(_on_milestone)
	Game.upgrade_bought.connect(_on_upgrade_bought)
	Game.prestiged.connect(_on_prestiged)
	Game.achievement_unlocked.connect(_on_achievement_unlocked)
	Game.offline_earned.connect(func(_a, _c, _w): _show_offline_popup())
	Themes.theme_will_change.connect(func(_old): _close_modal())
	Themes.theme_changed.connect(_on_theme_changed)
	click_area.item_rect_changed.connect(_sync_mine)
	shop_panel.item_rect_changed.connect(_sync_mine)
	resized.connect(_sync_mine)
	settings_button.pressed.connect(_open_modal.bind(SettingsPopup))
	prestige_button.pressed.connect(_open_modal.bind(PrestigePopup))
	store_button.pressed.connect(_open_modal.bind(StorePopup))
	boost_button.pressed.connect(_on_boost_pressed)
	missions_button.pressed.connect(_open_modal.bind(MissionsPopup))
	Missions.changed.connect(_refresh_missions)
	Settings.intro_requested.connect(play_intro)
	_make_house_badge()
	_make_hitos_button()
	_clean_top()
	Workshop.changed.connect(_refresh_house_badge)
	Workshop.sunken_freed.connect(func(i: int):  # cada rescate se anima; el primero es una escena entera
		# los ocho con nombre tienen su escena; los demás se cuentan en grupo (25, 50, 75 y los 99)
		if _story_on() and i < Workshop.SUNKEN.size():
			queue_lore(RescueCinematic.new() if i == 0 else LoreMoment.rescue(i)))
	Workshop.chapter_unlocked.connect(func(i: int, n: int):  # cada capítulo de un Hundido se anima
		if _story_on() or force_guide:
			queue_lore(LoreMoment.chapter(i, n)))
	Workshop.brida_forged.connect(func(_id: String):
		if _story_on() or force_guide:
			queue_lore(LoreMoment.brida(1)))
	Workshop.item_granted.connect(func(id: String, n: int):
		_show_toast(tr("¡Objeto para el taller!"), "%s x%d" % [Workshop.item_name(id), n]))
	Combat.changed.connect(_refresh)
	Shop.changed.connect(func():
		_apply_skin()
		_refresh())
	Shop.purchase_completed.connect(_on_purchase_completed)
	Shop.purchase_failed.connect(_on_purchase_failed)
	Shop.gems_granted.connect(func(n: int, why: String): _show_toast(tr("+%d gemas") % n, why))
	Shop.mock_ad_started.connect(_on_mock_ad_started)
	Shop.mock_interstitial_started.connect(func(s: float): _on_mock_ad_started(s, tr("PUBLICIDAD SIMULADA")))
	get_viewport().size_changed.connect(_apply_safe_area)

	_make_icons()
	_setup_shop_tabs()
	_apply_safe_area()
	_on_theme_changed(Themes.current)
	_sync_mine.call_deferred()
	# La partida se cargó antes de que existiera esta pantalla: si había ganancias, mostrarlas
	if Game.pending_offline > 0.0:
		_show_offline_popup()
	_refresh_missions()
	# La primera vez, la intro (no en las pruebas, que cuentan ventanas y toques)
	if not Settings.intro_seen and Saves.save_dir == Saves.DEFAULT_DIR:
		play_intro()
	_offer_login_bonus.call_deferred()
	Feedback.music(_music_here())
	_guide_layer = CanvasLayer.new()
	_guide_layer.layer = 18  # sobre la mina y la tienda; bajo las cinemáticas
	add_child(_guide_layer)
	_last_cap = Game.generator_cap()


# --- Zona segura (notch, barra de gestos) --------------------------------------

## En móviles con notch o cámara en pantalla, separa el contenido de esas zonas.
func _apply_safe_area() -> void:
	var top := 24.0
	var bottom := 16.0
	if OS.has_feature("mobile"):
		var screen := DisplayServer.screen_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if screen.y > 0:
			var to_viewport := get_viewport_rect().size.y / float(screen.y)
			top += safe.position.y * to_viewport
			bottom += maxf(0.0, screen.y - safe.end.y) * to_viewport
	margin.add_theme_constant_override("margin_top", int(top))
	margin.add_theme_constant_override("margin_bottom", int(bottom))


# --- La mina y los toques ---------------------------------------------------------

## La mina ocupa el fondo: el suelo va justo debajo del marcador y llega hasta la tienda.
func _sync_mine() -> void:
	var inv: Transform2D = mine.get_global_transform().affine_inverse()
	var area := click_area.get_global_rect()
	mine.set_bounds((inv * area.position).y + 44.0, (inv * shop_panel.get_global_rect().position).y + 40.0)


## Se leen los toques directamente para admitir VARIOS DEDOS a la vez:
## cada dedo que toca la mina (la zona entre el marcador y la tienda) cuenta como un golpe.
func _input(event: InputEvent) -> void:
	if _modal != null or is_instance_valid(_ad_overlay) or is_instance_valid(_level) or is_instance_valid(_cinematic):
		return
	if is_instance_valid(_find) and _find.get_global_rect().has_point(_event_pos(event)):
		return  # lo recoge el propio cofre
	if is_instance_valid(_guide) and _guide.box_global_rect().has_point(_event_pos(event)):
		return  # es el bocadillo de Ferra
	var pos: Vector2
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:  # el ratón "simulado" desde un toque no cuenta doble
		pos = event.position
	else:
		return
	var grieta := mine.grieta_global_rect()
	if grieta.has_area() and grieta.grow(16.0).has_point(pos):  # (vacía hasta abrir la capa de roca)
		_open_expeditions()
		get_viewport().set_input_as_handled()
		return
	var pool := mine.pool_global_rect()
	if pool.has_area() and pool.grow(18.0).has_point(pos):  # Noche de Selene: su minijuego
		_open_selene_game()
		get_viewport().set_input_as_handled()
		return
	if mine.house_global_rect().grow(8.0).has_point(pos):
		_on_house_tapped()
		get_viewport().set_input_as_handled()
		return
	if mine.building_global_rect(0).grow(8.0).has_point(pos):
		Feedback.tap()
		_open_modal(BarracksPopup)
		get_viewport().set_input_as_handled()
		return
	if mine.building_global_rect(2).grow(8.0).has_point(pos):
		Feedback.tap()
		_open_modal(JuntaPopup)
		get_viewport().set_input_as_handled()
		return
	if click_area.get_global_rect().has_point(pos):
		_on_click(pos)
		get_viewport().set_input_as_handled()


## La caseta de la superficie es el Taller de la Orden.
func _on_house_tapped() -> void:
	Feedback.tap()
	if Workshop.is_open():
		_open_modal(WorkshopPopup)
	elif _guide_on():
		if not is_instance_valid(_guide):
			say(tr("Mi taller sigue cerrado. Lo abriré en cuanto me traigas tu primer objeto especial o tu primera reliquia."))
	else:
		_show_toast(tr("El taller está cerrado"),
			tr("Ferra lo abrirá cuando consigas tu primer objeto especial o tu primera reliquia."))


## La parte de arriba solo lleva el oro y los iconos (misiones, tienda, opciones): el título, el
## inventario, la vuelta a la superficie y el multiplicador se quitaron para que se vea la superficie.
## Esos sitios son ahora las casetas: el barracón (turno extra), el taller y la Junta (prestige, logros).
## La fila de debajo del oro queda vacía, reservando el cielo.
func _clean_top() -> void:
	title.visible = false
	prestige_button.visible = false
	boost_button.visible = false
	var info_row: HBoxContainer = %InfoRow
	info_row.custom_minimum_size.y = SKY_ROOM
	achievements_tab.visible = false  # los logros están en la Junta
	currency_amount.add_theme_font_size_override("font_size", 56)


## Alto de cielo libre bajo el oro (para el sol, la luna y las casetas).
const SKY_ROOM := 120.0


## En la lista de logros (que ya no se ve en la tienda) seguía el acceso a los hitos.
func _make_hitos_button() -> void:
	var hitos := Button.new()
	hitos.text = tr("Ver los hitos de los generadores") + "  ›"
	hitos.focus_mode = Control.FOCUS_NONE
	hitos.flat = true
	hitos.add_theme_font_size_override("font_size", 22)
	hitos.custom_minimum_size.y = 56
	achievement_list.add_child(hitos)
	achievement_list.move_child(hitos, achievement_summary.get_index() + 1)
	SafeTap.connect_tap(hitos, func(): _open_modal(MilestonesPopup))
	var paint := func(_t = null):
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			hitos.add_theme_color_override(st, Themes.color("accent"))
	paint.call()
	Themes.theme_changed.connect(paint)


func _refresh_house_badge() -> void:
	Workshop.check_selene()
	# Avisos de historia de cada capa (no en las pruebas, que cuentan avisos; se prueban en earth_test)
	# Todo lo que toca la historia tiene su animación (LoreMoment), en fila (no en las pruebas,
	# que cuentan avisos y ventanas; la lógica se prueba en earth_test)
	if _story_on():
		for news in Workshop.take_layer_news(Game.mine_depth()):
			queue_lore(LoreMoment.layer(news[2], news[0], news[1]))
		for m in Workshop.take_lore_moments():
			match m[0]:
				"taller": queue_lore(LoreMoment.taller())
				"page": queue_lore(LoreMoment.page(m[1]))
				"selene": queue_lore(LoreMoment.selene(m[1]))
				"brida": queue_lore(LoreMoment.brida(0))
				"crowd": queue_lore(LoreMoment.crowd(m[1]))
				"final": queue_lore(EarthEndCinematic.new())
		# La carta de la Junta: llega el sobre (animación) y después se lee
		if _modal == null and _level == null and _lore_queue.is_empty() and not is_instance_valid(_cinematic):
			var letter := Workshop.take_junta_letter(Game.mine_depth())
			if letter != "":
				var env := LoreMoment.letter()
				env.finished.connect(func(): _show_modal(JuntaLetterPopup.create(letter)))
				queue_lore(env)
	if Workshop.take_selene_toast():
		_show_toast(tr("Noche de Selene"), tr("Luna llena: geodas x%d en las expediciones") % Selene.GEODE_MULT)
	var open := Workshop.is_open()
	if open and not _workshop_was_open and not Workshop.seen_intro and not _story_on():
		_show_toast(tr("¡Ferra ha abierto el taller!"), tr("Toca la caseta de la superficie para entrar"))
	_workshop_was_open = open
	var show := Workshop.has_news() and _modal == null
	if _house_badge.visible != show:
		_house_badge.visible = show
		if show:
			_pulse(_house_badge)
	if show:
		var r := mine.house_global_rect()
		var inv: Transform2D = get_global_transform().affine_inverse()
		_house_badge.position = inv * (Vector2(r.end.x, r.position.y)) - _house_badge.size / 2.0


func _make_house_badge() -> void:
	_house_badge = _new_badge()
	_grieta_badge = _new_badge()
	_junta_badge = _new_badge()
	_barracks_badge = _new_badge()
	_workshop_was_open = Workshop.is_open()


func _new_badge() -> Label:
	var badge := Label.new()
	badge.text = "!"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(40, 40)
	badge.size = Vector2(40, 40)
	badge.add_theme_font_size_override("font_size", 28)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	add_child(badge)  # encima de la mina (se oculta mientras hay una ventana abierta)
	return badge


## "!" en la Junta cuando volver a la superficie ya da reliquias, y en el barracón cuando hay turno
## extra gratis (los vídeos no avisan: siempre los hay), geodas de los liberados o alguien de vuelta.
func _refresh_building_badges() -> void:
	var calm := _modal == null and _level == null and mine.layout != null
	for pair in [[_junta_badge, 2, JuntaPopup.has_news()], [_barracks_badge, 0, BarracksPopup.has_news()]]:
		var badge: Label = pair[0]
		var show: bool = calm and pair[2]
		if badge.visible != show:
			badge.visible = show
			if show:
				_pulse(badge)
		if show:
			var r := mine.building_global_rect(pair[1])
			var inv: Transform2D = get_global_transform().affine_inverse()
			badge.position = inv * (Vector2(r.end.x - 6.0, r.position.y + 8.0)) - badge.size / 2.0


## La Grieta lleva un "!" cuando alguien de la cuadrilla de expedición ha vuelto con geodas.
func _refresh_grieta_badge() -> void:
	var show := _modal == null and _level == null and Workshop.trips_ready() > 0 and MineView.grieta_visible()
	if _grieta_badge.visible != show:
		_grieta_badge.visible = show
		if show:
			_pulse(_grieta_badge)
	if show:
		var r := mine.grieta_global_rect()
		var inv: Transform2D = get_global_transform().affine_inverse()
		_grieta_badge.position = inv * (Vector2(r.end.x + 14.0, r.position.y)) - _grieta_badge.size / 2.0


func _apply_house_badge_theme() -> void:
	for badge in [_house_badge, _grieta_badge, _junta_badge, _barracks_badge]:
		badge.add_theme_color_override("font_color", Themes.color("background"))
		badge.add_theme_stylebox_override("normal", Styles.box(Themes.color("accent"), Themes.color("background"), 20, 3))


func _on_click(at: Vector2) -> void:
	var gained := Game.click()
	Feedback.tap()
	var rock := mine.dig(at)  # golpe en la pared: onda, temblor y la cuadrilla acelera
	_spawn_particles(at, Shop.skin_colors().get("particles", rock))
	_spawn_floating_text("+" + NumberFormat.format(gained), at)


## Esquirlas que saltan desde el dedo y caen (del color de la roca, o del aspecto equipado).
func _spawn_particles(at: Vector2, color := Color.TRANSPARENT) -> void:
	var p := CPUParticles2D.new()
	p.position = floating_layer.get_global_transform().affine_inverse() * at
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 10
	p.lifetime = 0.7
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 260.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 1400)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 6.0
	p.scale_amount_max = 13.0
	var accent: Color = color if color.a > 0.0 else Shop.skin_colors().get("particles", Themes.color("accent"))
	var ramp := Gradient.new()
	ramp.set_color(0, accent.lightened(0.2))
	ramp.set_color(1, Color(accent, 0.0))
	p.color_ramp = ramp
	floating_layer.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Texto "+1" que sube y se desvanece desde donde tocó el jugador.
func _spawn_floating_text(text: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 42)
	label.add_theme_color_override("font_color", Themes.color("accent"))
	label.add_theme_color_override("font_outline_color", Themes.color("background"))
	label.add_theme_constant_override("outline_size", 8)
	floating_layer.add_child(label)

	var start := floating_layer.get_global_transform().affine_inverse() * at
	start += Vector2(randf_range(-30.0, 30.0), -50.0) - label.get_minimum_size() / 2.0
	label.position = start

	var t := label.create_tween().set_parallel()
	t.tween_property(label, "position:y", start.y - 170.0, 0.8) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(label.queue_free)


# --- Ventanas emergentes ---------------------------------------------------------

## La intro de la historia (también desde Opciones → "Ver la historia").
func play_intro() -> void:
	play_cinematic(IntroCinematic.new())


## Muestra una cinemática (Cinematic) en su propia capa, por encima de ventanas y avisos.
## Lo que estuviera abierto sigue ahí al terminar. Si ya hay una en curso, no se muestra la nueva.
func play_cinematic(c: Cinematic) -> bool:
	if is_instance_valid(_cinematic):
		c.free()
		return false
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_cinematic = c
	var story := not c is LoreMoment  # los momentos cortos no cambian la música
	if story:
		Feedback.music("historia")
	c.finished.connect(func():
		layer.queue_free()
		_cinematic = null
		if story:
			Feedback.music(_music_here())
		_next_lore.call_deferred())
	layer.add_child(c)
	return true


## Pone en fila un momento de historia (LoreMoment o una cinemática corta): sale cuando no
## haya otra cinemática delante ni un nivel abierto. Solo en la partida real (no en las pruebas).
func queue_lore(c: Cinematic) -> void:
	_lore_queue.append(c)
	_next_lore()


func _next_lore() -> void:
	if _lore_queue.is_empty() or is_instance_valid(_cinematic) or _level != null:
		return
	play_cinematic(_lore_queue.pop_front())


func _story_on() -> bool:
	return Themes.current.get("id", "") == "excavadora" and Saves.save_dir == Saves.DEFAULT_DIR


# --- Ferra, la guía -------------------------------------------------------------------
# Los tutoriales y las indicaciones los cuenta Ferra (FerraGuide): su retrato asoma con un
# bocadillo y señala el sitio del que habla. Cada consejo sale una vez (Workshop.take_moment);
# sale cuando no hay ventana, nivel ni cinemática delante. Solo en la partida real de la Tierra.

func _guide_on() -> bool:
	return force_guide or _story_on()


## Ferra dice 'text' señalando 'target' (Callable -> Rect2 global). Con 'id', solo la primera vez.
func say(text: String, target := Callable(), id := "") -> void:
	if not _guide_on() or (id != "" and not Workshop.take_moment("guia_" + id)):
		return
	_guide_queue.append([text, target])
	_next_guide()


func _next_guide() -> void:
	if _guide_queue.is_empty() or is_instance_valid(_guide) or _modal != null or _level != null 			or is_instance_valid(_cinematic) or not _lore_queue.is_empty() or _guide_layer == null:
		return
	var item: Array = _guide_queue.pop_front()
	_guide = FerraGuide.create(item[0], item[1])
	_guide.dismissed.connect(func():
		_guide = null
		_next_guide.call_deferred())
	_guide_layer.add_child(_guide)


func _rect_of(c: Control) -> Callable:
	return func(): return c.get_global_rect() if is_instance_valid(c) and c.is_visible_in_tree() else Rect2()


## Qué toca explicar ahora (se mira un par de veces por segundo). Cada consejo, una sola vez.
func _check_guide() -> void:
	if not _guide_on():
		return
	var now := Time.get_ticks_msec()
	if now < _guide_check_ms:
		return
	_guide_check_ms = now + 400
	_next_guide()
	if is_instance_valid(_cinematic) or _level != null:
		return
	if Workshop.take_moment("guia_init") and (Game.prestige_count > 0 or not Combat.completed.is_empty()):
		for id in ["cavar", "comprar", "mejoras", "hito", "inventario", "grieta", "taller"]:
			Workshop.take_moment("guia_" + id)  # partida avanzada: lo básico ya lo sabe
	var first_run := Game.prestige_count == 0
	if first_run and Game.lifetime_earned < 15.0 and Game.generators.size() > 0 and Game.generators[0].owned == 0:
		say(tr("Soy Ferra, la forjadora de la Orden. Toca la pared de la mina para picar oro."),
			_rect_of(click_area), "cavar")
	if first_run and not _rows.is_empty() and Game.generators[0].owned == 0 			and Game.can_afford(Game.generators[0].next_cost()) and generator_list.visible:
		say(tr("Ya puedes pagar tu primer %s. Los generadores pican por ti, incluso cuando no estás.") % I18n.lower(Game.generators[0].name),
			_rect_of(_rows[0].buy_button), "comprar")
	if first_run and Game.upgrades_purchased_count() == 0 and not Game.available_upgrades().is_empty():
		say(tr("Hay una mejora nueva en Mejoras. Las mejoras multiplican lo que ya tienes."),
			_rect_of(upgrades_tab), "mejoras")
	if Combat.geodes > 0 and MineView.grieta_visible():
		say(tr("¡Tus primeras geodas! Las cuentas al tocar la Grieta, y en el taller se gastan."),
			func(): return mine.grieta_global_rect(), "inventario")
	if MineView.grieta_visible():
		say(tr("Se ha abierto la Grieta. Tócala para bajar de expedición: ahí abajo hay geodas y Hundidos."),
			func(): return mine.grieta_global_rect(), "grieta")
	if Workshop.is_open():
		say(tr("Mi taller ya está abierto: toca la caseta de la superficie. Con geodas mejoro tu equipo."),
			func(): return mine.house_global_rect(), "taller")
	if Workshop.keys_unlocked():
		say(tr("Con esta página del diario ya sé forjar llaves de brasa. Tráeme geodas y liberaremos a los Hundidos."),
			func(): return mine.house_global_rect(), "llaves")
	if Workshop.keys_unlocked() and not Workshop.elva_freed and Workshop.rescued < Combat.GEA_RESCUES:
		say(tr("Escucha: en lo más hondo está Gea, y su cámara solo se abre ante %d liberados. Ese es nuestro objetivo. En el taller te apunto siempre lo que toca.") % Combat.GEA_RESCUES,
			func(): return mine.house_global_rect(), "gea_meta")
		if Workshop.geodes_for_key() > 0 and Combat.is_playable(1):
			var tips := Workshop.geode_tips()
			say(tr("Para la próxima llave te faltan %d geodas. Lo que mejor te sale ahora: %s") % [Workshop.geodes_for_key(), tips[0] if not tips.is_empty() else ""],
				func(): return mine.grieta_global_rect(), "geodas_donde")
	if Workshop.elva_freed and Workshop.rescued < Workshop.SUNKEN_MAX:
		say(tr("Gea ha levantado su orden y nos dice dónde están los que faltan. Los encontrarás atrapados en las expediciones, y mis llaves ya cuestan siempre lo mismo."),
			func(): return mine.grieta_global_rect(), "tras_gea")
	if Workshop.pending_geodes() >= 1 and Workshop.rescued > 0:
		say(tr("Los liberados duermen en el barracón y conocen las vetas de geodas: cada uno trae una al día. Recógelas allí, en el saco."),
			func(): return mine.building_global_rect(0), "geodas_hundidos")
	if Workshop.selene_main >= 1 and not Selene.is_night(Saves.now()):
		say(tr("¿Has visto la luna de la mina? Crece y mengua igual que la de verdad. Cuando esté llena, mira la superficie: Selene vuelve a asomarse."),
			func(): return mine.moon_global_rect(), "luna_fases")
	if Workshop.selene_game_left() > 0:
		say(tr("Luna llena: Selene se refleja en un charco de plata junto al pozo. Tócalo: sus reflejos dan geodas y uno de sus recuerdos."),
			func(): return mine.pool_global_rect(), "selene_charco")
	if Workshop.brida_ready("bocado"):
		say(tr("¡Ya están los ocho minerales! Ven al taller: con ellos como guía puedo forjar la primera pieza de la Brida."),
			func(): return mine.house_global_rect(), "brida")
	if Workshop.sockets_open() > 0:
		say(tr("Tomás dice que sabe tallar la luz de las gemas. He abierto un hueco en tu pico: en el taller, «Tallas del pico». Cada talla trae un trozo de su historia."),
			func(): return mine.house_global_rect(), "tallas")
	if Game.pending_relics() > 0:
		say(tr("Ya puedes volver a la superficie: la Junta te espera en su oficina. Empiezas de cero, pero cada reliquia te da producción para siempre y una página del diario."),
			func(): return mine.building_global_rect(2), "prestige")
	if MineView.grieta_visible() and Combat.PLAYABLE.any(func(n): return Combat.can_sweep(n)):
		say(tr("¿Un nivel que ya superaste? En la Grieta puedo mandar a Ada sola: trae geodas sin que juegues, a cambio de un intento."),
			func(): return mine.grieta_global_rect(), "barrido")
	if MineView.grieta_visible() and Workshop.trips_unlocked():
		say(tr("La cuadrilla ya conoce el camino: desde la Grieta puedes mandar a alguien de expedición unas horas. Vuelve con geodas aunque cierres el juego."),
			func(): return mine.grieta_global_rect(), "cuadrilla_exp")
	if Game.prestige_count > 0 and not Combat.completed.is_empty():
		say(tr("Mina nueva, vetas nuevas: la primera victoria en cada expedición vuelve a dar geodas de más."),
			func(): return mine.grieta_global_rect(), "veta")
	var cap := Game.generator_cap()
	if cap > 0:
		for g in Game.generators:
			if g.owned >= cap:
				say(tr("Esta mina no aguanta más de %d por generador: las vigas crujen. Un pozo nuevo (volver a la superficie) se apuntala mejor, y cada Hundido liberado refuerza las vigas.") % cap,
					func(): return mine.building_global_rect(2), "tope")
				break
		if _last_cap > 0 and cap > _last_cap:
			say(tr("Las vigas aguantan más: ahora caben %d de cada generador.") % cap)
	_last_cap = cap


func _open_modal(modal_class) -> Modal:
	return _show_modal(modal_class.new())


func _show_modal(modal: Modal) -> Modal:
	_close_modal()
	_modal = modal
	_modal.closed.connect(func(): _modal = null)
	_modal.switch_to.connect(_show_modal)
	add_child(_modal)
	return _modal


## Al abrir el juego, si hay bono de conexión por cobrar, se ofrece (tras la ventana de bienvenida).
## No en las pruebas (--save-dir), que cuentan ventanas y avisos.
func _offer_login_bonus() -> void:
	if not Missions.can_claim_login() or Saves.save_dir != Saves.DEFAULT_DIR:
		return
	if is_instance_valid(_cinematic):
		_cinematic.finished.connect(_offer_login_bonus.call_deferred, CONNECT_ONE_SHOT)
		return
	if _modal:
		_modal.closed.connect(_offer_login_bonus.call_deferred, CONNECT_ONE_SHOT)
		return
	_show_modal(MissionsPopup.new("login"))


func _refresh_missions() -> void:
	var n := Missions.claimable_count()
	missions_button.tooltip_text = tr("Misiones (%d)") % n if n > 0 else tr("Misiones")
	if _icons.has(missions_button):
		_icons[missions_button].set_badge(n)
		_icons[missions_button].set_color(Themes.color("accent") if n > 0 else Themes.color("text"))


func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null


func _show_offline_popup() -> void:
	# Si ya estaba abierta (volvió dos veces sin cobrar), se actualiza con el total
	var popup := _modal as OfflinePopup
	if popup == null:
		popup = _open_modal(OfflinePopup)
	popup.show_earnings(Game.pending_offline, Game.last_offline_counted, Game.last_offline_away)


# --- Barra superior con iconos -----------------------------------------------------

## Misiones, tienda y opciones son solo icono; reliquias y multiplicador, icono + su dato.
## (El "Reiniciar" de desarrollo está ahora en Opciones.)
func _make_icons() -> void:
	_icons[missions_button] = HudIcon.attach(missions_button, HudIcon.MISSIONS, true)
	_icons[store_button] = HudIcon.attach(store_button, HudIcon.STORE, true)
	_icons[settings_button] = HudIcon.attach(settings_button, HudIcon.SETTINGS, true)
	_icons[prestige_button] = HudIcon.attach(prestige_button, HudIcon.RELIC, false)
	_icons[boost_button] = HudIcon.attach(boost_button, HudIcon.BOOST, false)
	missions_button.tooltip_text = tr("Misiones")
	store_button.tooltip_text = tr("Tienda")
	settings_button.tooltip_text = tr("Opciones")


# --- Pestañas de la tienda y modo de compra --------------------------------------

func _setup_shop_tabs() -> void:
	var group := ButtonGroup.new()
	for tab: Button in [generators_tab, upgrades_tab, achievements_tab]:
		tab.button_group = group
	generators_tab.pressed.connect(_show_tab.bind(TAB_GENERATORS))
	upgrades_tab.pressed.connect(_show_tab.bind(TAB_UPGRADES))
	achievements_tab.pressed.connect(_show_tab.bind(TAB_ACHIEVEMENTS))
	buy_mode_button.pressed.connect(_cycle_buy_mode)


enum { TAB_GENERATORS, TAB_UPGRADES, TAB_ACHIEVEMENTS }


func _show_tab(tab: int) -> void:
	generator_list.visible = tab == TAB_GENERATORS
	upgrade_list.visible = tab == TAB_UPGRADES
	achievement_list.visible = tab == TAB_ACHIEVEMENTS
	buy_mode_button.visible = tab == TAB_GENERATORS  # el modo x10/MAX solo aplica a generadores
	scroll.scroll_vertical = 0
	_refresh()


func _cycle_buy_mode() -> void:
	_set_buy_mode(BUY_MODES[(BUY_MODES.find(_buy_mode) + 1) % BUY_MODES.size()])


func _set_buy_mode(mode: int) -> void:
	_buy_mode = mode
	buy_mode_button.text = "MAX" if mode == GeneratorRow.BUY_MAX else "x%d" % mode
	_refresh()


# --- Tema --------------------------------------------------------------------

func _on_theme_changed(theme: Dictionary) -> void:
	_apply_theme(theme)
	_build_rows()
	_rebuild_upgrade_rows([])
	_build_achievement_rows()
	generators_tab.button_pressed = true  # otra partida: la tienda vuelve a Generadores
	_show_tab(TAB_GENERATORS)


func _apply_theme(theme: Dictionary) -> void:
	var text_color := Themes.color("text")
	var accent := Themes.color("accent")
	var panel := Themes.color("panel")
	var bg := Themes.color("background")

	background.color = bg
	title.text = theme.get("name", "")
	currency_name.text = theme.get("currency", {}).get("name", "")
	mine.apply_theme(theme)

	for label: Label in [title, currency_name, rate_label]:
		label.add_theme_color_override("font_color", text_color)
	no_upgrades_label.add_theme_color_override("font_color", text_color.darkened(0.4))
	rate_label.add_theme_color_override("font_color", text_color.darkened(0.15))
	currency_amount.add_theme_color_override("font_color", accent)

	_apply_skin()
	_apply_house_badge_theme()

	# Panel de la tienda: un tono entre el fondo y los paneles, esquinas superiores redondeadas
	var shop_box := Styles.box(bg.lerp(panel, 0.45), bg, 24)
	shop_panel.add_theme_stylebox_override("panel", shop_box)

	# Botones secundarios (opciones, desarrollo)
	for b: Button in [settings_button, buy_mode_button, prestige_button, boost_button, missions_button]:
		b.add_theme_stylebox_override("normal", Styles.box(panel, panel, 12, 0, 18))
		b.add_theme_stylebox_override("hover", Styles.box(panel.lightened(0.08), panel, 12, 0, 18))
		b.add_theme_stylebox_override("pressed", Styles.box(panel.darkened(0.15), panel, 12, 0, 18))
		b.add_theme_color_override("font_color", text_color)
		b.add_theme_color_override("font_hover_color", text_color)
		b.add_theme_color_override("font_pressed_color", text_color)

	# Tienda: destacada con el color de acento
	store_button.add_theme_stylebox_override("normal", Styles.box(accent, accent, 12, 0, 18))
	store_button.add_theme_stylebox_override("hover", Styles.box(accent.lightened(0.1), accent, 12, 0, 18))
	store_button.add_theme_stylebox_override("pressed", Styles.box(accent.darkened(0.2), accent, 12, 0, 18))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		store_button.add_theme_color_override(state, bg)
	boost_button.add_theme_stylebox_override("disabled", Styles.box(panel, panel, 12, 0, 18))
	boost_button.add_theme_color_override("font_disabled_color", accent)
	# Iconos: hueco a la izquierda del texto en reliquias y multiplicador; colores del tema
	for b: Button in [prestige_button, boost_button]:
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(st)
			if sb:
				sb = sb.duplicate()
				sb.content_margin_left = 50
				sb.content_margin_right = 16
				b.add_theme_stylebox_override(st, sb)
	for b in _icons:
		_icons[b].set_color(bg if b == store_button else text_color)
	if _icons.has(boost_button):
		_icons[boost_button].set_color(accent)
	_refresh_missions()

	# Pestañas: la activa se rellena con el color de acento
	for b: Button in [generators_tab, upgrades_tab, achievements_tab]:
		b.add_theme_stylebox_override("normal", Styles.box(panel, panel, 12, 0, 16))
		b.add_theme_stylebox_override("hover", Styles.box(panel.lightened(0.08), panel, 12, 0, 16))
		b.add_theme_stylebox_override("pressed", Styles.box(accent, accent, 12, 0, 16))
		b.add_theme_stylebox_override("hover_pressed", Styles.box(accent, accent, 12, 0, 16))
		b.add_theme_color_override("font_color", text_color)
		b.add_theme_color_override("font_hover_color", text_color)
		b.add_theme_color_override("font_pressed_color", bg)
		b.add_theme_color_override("font_hover_pressed_color", bg)


# --- Tienda de generadores ---------------------------------------------------

func _build_rows() -> void:
	for row in _rows:
		row.queue_free()
	_rows.clear()
	for gen in Game.generators:
		var row: GeneratorRow = GeneratorRowScene.instantiate()
		generator_list.add_child(row)
		row.setup(gen)
		row.buy_requested.connect(_on_buy_requested)
		_rows.append(row)


func _on_buy_requested(gen: Generator, amount: int) -> void:
	Game.buy(gen, amount)


## La tienda se va revelando poco a poco (ver Game.is_generator_revealed).
func _is_revealed(index: int) -> bool:
	return Game.is_generator_revealed(index)


# --- Refresco de la interfaz -------------------------------------------------

# --- Mejoras ---------------------------------------------------------------------

## Reconstruye la lista solo cuando cambia QUÉ mejoras hay (no cada fotograma).
func _rebuild_upgrade_rows(available: Array[Upgrade]) -> void:
	for row in _upgrade_rows:
		row.queue_free()
	_upgrade_rows.clear()
	_upgrade_ids = available.map(func(u): return u.id)
	for u in available:
		var row := UpgradeRow.new(u)
		row.buy_requested.connect(func(up: Upgrade): Game.buy_upgrade(up))
		upgrade_list.add_child(row)
		_upgrade_rows.append(row)


func _refresh_upgrades() -> void:
	var available := Game.available_upgrades()
	var ids := available.map(func(u): return u.id)
	if ids != _upgrade_ids:
		var is_new := ids.size() > _upgrade_ids.size()
		_rebuild_upgrade_rows(available)
		if is_new and not upgrade_list.visible:
			_pulse(upgrades_tab)  # avisa de que hay algo nuevo en la otra pestaña
	var affordable := 0
	for row in _upgrade_rows:
		row.refresh()
		if Game.can_afford(row.upgrade.cost):
			affordable += 1
	no_upgrades_label.visible = upgrade_list.visible and available.is_empty()
	# La pestaña muestra cuántas hay; si alguna se puede pagar, se resalta en color de acento
	var tab_text := tr("Mejoras (%d)") % available.size() if available.size() > 0 else tr("Mejoras")
	if upgrades_tab.text != tab_text:
		upgrades_tab.text = tab_text
	var color := Themes.color("accent") if affordable > 0 and not upgrades_tab.button_pressed \
		else Themes.color("text")
	upgrades_tab.add_theme_color_override("font_color", color)


func _on_upgrade_bought(_u: Upgrade) -> void:
	Feedback.buy()
	_refresh()
	_pulse(rate_label)


# --- Prestige ----------------------------------------------------------------------

## El botón aparece al acercarse a la primera reliquia (10% del camino) y se ilumina
## cuando reiniciar daría alguna.
func _refresh_prestige() -> void:
	var should_show := Game.relics > 0 or Game.all_time_earned >= Game.prestige_threshold * 0.1
	# (el botón ya no se ve: la vuelta a la superficie está en la Junta; se sigue rellenando por si acaso)
	if not should_show:
		return
	prestige_button.tooltip_text = Themes.current.get("prestige", {}).get("currency", tr("Reliquias"))
	var pending := Game.pending_relics()
	# Medallón + "reliquias · bonus" y, si volver a la superficie daría más, "(+N)" en color
	var text := tr("%d · +%s%%") % [Game.relics,
		NumberFormat.format_rate((Game.relic_multiplier() - 1.0) * 100.0)]
	if pending > 0:
		text += tr("  (+%d)") % pending
	if prestige_button.text != text:
		prestige_button.text = text
	var color := Themes.color("accent") if pending > 0 else Themes.color("text").darkened(0.15)
	prestige_button.add_theme_color_override("font_color", color)
	prestige_button.add_theme_color_override("font_hover_color", color)


## Celebración del prestige: explosión grande, sonido y el "+N Reliquias" flotando.
func _on_prestiged(gained: int) -> void:
	# En la Tierra, el cierre de la mina y el pozo nuevo se cuentan con una cinemática
	# (no en las pruebas, que cuentan ventanas); la publicidad, si toca, va después.
	if Themes.current.get("id", "") == "excavadora" and Saves.save_dir == Saves.DEFAULT_DIR 			and play_cinematic(PrestigeCinematic.create(gained)):
		_cinematic.finished.connect(func(): Shop.maybe_show_interstitial.call_deferred())
	else:
		Shop.maybe_show_interstitial.call_deferred()  # publicidad (solo cuentas gratis)
	Feedback.quake()
	var center := click_area.get_global_rect().get_center()
	for i in 4:
		_spawn_particles(center + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
	var relic_name: String = Themes.current.get("prestige", {}).get("currency", tr("Reliquias"))
	_spawn_floating_text(tr("+%d %s") % [gained, relic_name], center)
	generators_tab.button_pressed = true
	_show_tab(TAB_GENERATORS)


# --- Tienda: aspecto, boost, compras y anuncios -----------------------------------------

## Aspecto del pico: color de la onda de cada golpe (y de las esquirlas, en _on_click).
func _apply_skin() -> void:
	mine.set_ring_color(Shop.skin_colors().get("ring", Themes.color("accent")))


## Botón de boost: "Anuncio: x2 · 4 h" o, si está activo, el tiempo que queda.
## Botón de boost según el nivel de cuenta: "Vídeo: x2 · 4 h" (gratis), "x2 gratis · 4 h"
## (sin anuncios), "x4 gratis · 4 h" (VIP); o, si está activo, el multiplicador y el tiempo que queda.
func _refresh_boost() -> void:
	var free_ok := Shop.can_claim_free_boost()
	var video := Shop.boost_video_mult()
	var can_offer := free_ok or (video > 1.0 and Shop.can_watch_boost_ad())
	var hours := int(Shop.AD_BOOST_HOURS)
	var text: String
	var video_needed := false
	if Shop.boost_active():
		text = tr("x%d · %s") % [int(Shop.boost_mult), NumberFormat.format_duration(Shop.boost_remaining())]
		if can_offer:
			text += "  +"  # se puede sumar más tiempo
	elif free_ok:
		text = tr("x%d gratis · %d h") % [int(Shop.reward_free_mult()), hours]
	else:
		text = "x%d · %d h" % [int(video), hours]
		video_needed = true  # el icono lleva el "play" del vídeo
	if _icons.has(boost_button):
		_icons[boost_button].set_video(video_needed)
	if boost_button.text != text:
		boost_button.text = text
	var disabled := not can_offer
	if boost_button.disabled != disabled:
		boost_button.disabled = disabled


func _on_purchase_completed(product_id: String) -> void:
	Feedback.collect()
	var title_text: String = tr(Shop.PRODUCTS[product_id].title)
	var simulated := OS.is_debug_build() and not (Shop.store != null and Shop.store.has(product_id))
	_show_toast(tr("¡Compra completada!"), title_text + (tr("  (simulada)") if simulated else ""))


## Una compra de Play que no salió (cancelarla no avisa).
func _on_purchase_failed(_product_id: String, reason: String) -> void:
	var why := tr("Inténtalo de nuevo más tarde.")
	match reason:
		"pending":
			why = tr("El pago está pendiente: la recibirás en cuanto Google Play lo confirme.")
		"network":
			why = tr("Sin conexión con Google Play. Comprueba internet e inténtalo de nuevo.")
		"owned":
			why = tr("Ya la tienes: se ha recuperado.")
	_show_toast(tr("La compra no se completó"), why)


## Gratis: vídeo. De pago: boost sin vídeo; si además un vídeo da más (Sin anuncios VIP), se elige.
func _on_boost_pressed() -> void:
	var free_ok := Shop.can_claim_free_boost()
	if free_ok and Shop.boost_video_mult() > Shop.reward_free_mult():
		_show_modal(BoostPopup.new())
	elif free_ok:
		Shop.claim_free_boost()
	else:
		Shop.watch_boost_ad()


func _on_mock_ad_started(seconds: float, title := tr("VÍDEO SIMULADO")) -> void:
	_ad_overlay = MockAdOverlay.create(seconds, title)
	add_child(_ad_overlay)


# --- Hallazgos (mini bonus) ----------------------------------------------------------

## El contador solo corre mientras se está en la mina (sin ventanas ni expediciones).
func _process(delta: float) -> void:
	_check_guide()
	_refresh_grieta_badge()
	_refresh_building_badges()
	if is_instance_valid(_guide):  # Ferra espera detrás de ventanas y niveles
		_guide.visible = _modal == null and _level == null
	if _modal != null or is_instance_valid(_level) or is_instance_valid(_find) or is_instance_valid(_ad_overlay):
		return
	_find_timer -= delta
	if _find_timer <= 0.0:
		_find_timer = randf_range(Shop.FIND_MIN, Shop.FIND_MAX) * Workshop.find_interval_mult()  # talla de farol
		spawn_find()


## Aparece un cofre en un punto al azar de la mina.
func spawn_find() -> LuckyFind:
	if not Shop.can_open_find():
		return null
	var area := click_area.get_global_rect().grow(-LuckyFind.SIZE * 0.6)
	_find = LuckyFind.new()
	_find.position = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y)) - Vector2(LuckyFind.SIZE, LuckyFind.SIZE) / 2.0
	_find.tapped.connect(_on_find_tapped)
	add_child(_find)
	Feedback.buy()
	return _find


func _on_find_tapped() -> void:
	var at := _find.get_global_rect().get_center()
	_find.queue_free()
	var reward := Shop.roll_find()
	if Shop.find_needs_video():
		_show_modal(FindPopup.create(func():
			Shop.grant_find(reward, true)
			_announce_find(reward, at)))
	else:
		Shop.grant_find(reward)
		_announce_find(reward, at)


func _announce_find(reward: Dictionary, at: Vector2) -> void:
	Feedback.collect()
	for i in 3:
		_spawn_particles(at + Vector2(randf_range(-40, 40), randf_range(-40, 40)), MinePainter.GOLD)
	match reward.kind:
		"gold":
			var currency: String = I18n.lower(Themes.current.get("currency", {}).get("name", ""))
			_spawn_floating_text(tr("+%s %s") % [NumberFormat.format(reward.amount), currency], at)
			_show_toast(tr("¡Cofre perdido!"), tr("+%s %s") % [NumberFormat.format(reward.amount), currency])
		"gems":
			_spawn_floating_text(tr("+%d gemas") % reward.amount, at)
			_show_toast(tr("¡Cofre perdido!"), tr("+%d gemas") % reward.amount)
		"frenzy":
			_spawn_floating_text(tr("¡FRENESÍ x%d!") % int(Shop.FRENZY_MULT), at)
			_show_toast(tr("¡Frenesí!"), tr("Producción x%d durante %d s") % [int(Shop.FRENZY_MULT), int(reward.amount)])
	_refresh()


static func _event_pos(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		return event.position
	return Vector2(-1, -1)


# --- Expediciones (niveles de combate) ------------------------------------------------

func _open_expeditions() -> void:
	var popup: ExpeditionPopup = _open_modal(ExpeditionPopup)
	popup.start_level.connect(_start_level)


## Entra a un nivel: transición de bajada por la Grieta (no en las pruebas) y, al terminar, de subida.
func _start_level(n: int) -> void:
	var level: Control
	if n == 5:
		level = GeaLevel.new()  # el jefe: la cámara de Gea
	else:
		level = DescentLevel.new()  # niveles 1 a 4: descensos con distintos peligros
		level.level = n
	var animate := Saves.save_dir == Saves.DEFAULT_DIR
	var leave := func():
		level.queue_free()
		_level = null
		Feedback.music(_music_here())
		_next_lore.call_deferred()  # lo que pasó durante el nivel (un rescate, una página…) sale al volver
		_refresh()
		Shop.maybe_show_interstitial()  # publicidad al volver (solo cuentas gratis)
	level.done.connect(func():
		if animate:
			_transition(false, leave)
		else:
			leave.call())
	_level = level  # desde ya: los toques a la mina quedan bloqueados
	var enter := func():
		add_child(level)
		Feedback.music(_music_here())
	if animate:
		_transition(true, enter)
	else:
		enter.call()


## "El reflejo", el minijuego de Selene (charco de plata de la superficie, en la Noche de Selene).
## Ocupa el sitio de un nivel: bloquea la mina y la historia espera a que termine.
func _open_selene_game() -> void:
	Feedback.tap()
	var game := SeleneGame.new()
	_level = game
	game.done.connect(func():
		game.queue_free()
		_level = null
		Feedback.music(_music_here())
		_next_lore.call_deferred()  # el recuerdo de Selene (si se completó) sale al volver
		_refresh())
	add_child(game)
	Feedback.music("historia")


## Transición entre la mina y un nivel (LevelTransition). 'at_mid' se llama con la pantalla tapada.
func _transition(down: bool, at_mid: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	Feedback.whoosh()
	var tr_node := LevelTransition.new()
	tr_node.down = down
	tr_node.midpoint.connect(at_mid)
	tr_node.finished.connect(layer.queue_free)
	layer.add_child(tr_node)


## La música que toca según dónde está el jugador (la mina o un nivel; las cinemáticas la cambian aparte).
func _music_here() -> String:
	if _level == null or not _level.is_inside_tree():
		return "mina"
	return "gea" if _level is GeaLevel else "expedicion"


# --- Logros -------------------------------------------------------------------------

func _build_achievement_rows() -> void:
	for row in _achievement_rows:
		row.queue_free()
	_achievement_rows.clear()
	for a in Game.achievements:
		var row := AchievementRow.new(a)
		achievement_list.add_child(row)
		_achievement_rows.append(row)
	achievement_summary.add_theme_color_override("font_color", Themes.color("text"))


func _refresh_achievements() -> void:
	var text := tr("%d / %d logros  ·  +%s%% de producción") % [
		Game.achievements_unlocked_count(), Game.achievements.size(),
		NumberFormat.format_rate((Game.achievement_multiplier() - 1.0) * 100.0)]
	if achievement_summary.text != text:
		achievement_summary.text = text
	for row in _achievement_rows:
		row.refresh()


var _new_achievements: Array[Achievement] = []


## Los logros que llegan en el mismo instante se agrupan (p. ej. al cargar una partida antigua):
## 1-2 -> un aviso cada uno; más -> un único aviso con el total.
func _on_achievement_unlocked(a: Achievement) -> void:
	_new_achievements.append(a)
	if _new_achievements.size() == 1:
		_flush_achievement_toasts.call_deferred()


func _flush_achievement_toasts() -> void:
	Feedback.achievement()
	var bonus := int(Game.ACHIEVEMENT_BONUS * 100.0)
	_refresh()  # el bonus cambia la producción y el resumen de la pestaña
	if _new_achievements.size() <= 2:
		for a in _new_achievements:
			_show_toast(tr("¡Logro! %s") % a.name, tr("%s  ·  +%d%% producción") % [a.description, bonus])
	else:
		_show_toast(tr("¡%d logros desbloqueados!") % _new_achievements.size(),
			tr("+%d%% de producción  ·  míralos en la Junta") % (bonus * _new_achievements.size()))
	_new_achievements.clear()


## Muestra un aviso; si ya hay uno en pantalla, espera su turno.
func _show_toast(title_text: String, subtitle: String) -> void:
	var t := Toast.create(title_text, subtitle)
	_toast_queue.append(t)
	if _toast_queue.size() == 1:
		_play_next_toast()


func _play_next_toast() -> void:
	if _toast_queue.is_empty():
		return
	var t: Toast = _toast_queue[0]
	t.finished.connect(func():
		_toast_queue.pop_front()
		_play_next_toast()
	)
	add_child(t)  # último hijo de la pantalla: por encima de las ventanas emergentes
	# Bajo la cabecera: así no tapa el oro, la producción ni los botones de arriba
	var info_row: Control = %InfoRow
	t.play(func(): return info_row.get_global_rect().end.y + 10.0 - get_global_rect().position.y)


## Pequeño "latido" de un control (escala 1.25 -> 1).
func _pulse(control: Control) -> void:
	control.pivot_offset = control.size / 2.0
	control.scale = Vector2.ONE * 1.2
	create_tween().tween_property(control, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Se llama cada fotograma mientras haya producción: solo cambia lo que cambió.
func _refresh() -> void:
	_set_text(currency_amount, NumberFormat.format(Game.currency))
	_set_text(rate_label, "+%s/s" % NumberFormat.format_rate(Game.production_per_second()))
	for i in _rows.size():
		var revealed := _is_revealed(i)
		if _rows[i].visible != revealed:
			_rows[i].visible = revealed
			if revealed:
				_rows[i].play_reveal()
		if revealed:
			_rows[i].refresh(_buy_mode)
	mine.refresh()
	_refresh_house_badge()
	_refresh_upgrades()
	_refresh_prestige()
	_refresh_boost()
	if achievement_list.visible:
		_refresh_achievements()


static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


## Al comprar: sonido, vibración, la fila destella y el contador de producción "late".
func _on_milestone(gen: Generator, owned: int, mult: float) -> void:
	Feedback.achievement()
	say(tr("¡Primer hito! Cada generador multiplica su producción al llegar a 25, 50, 100… Los tienes todos en la Junta, en Logros."),
		_rect_of(achievements_tab), "hito")
	_show_toast(tr("¡Hito! %s") % gen.name,
		tr("Con %d, su producción se multiplica x%s") % [owned, NumberFormat.format_rate(mult)])


func _on_generator_bought(gen: Generator, _amount: int) -> void:
	Feedback.buy()
	_refresh()
	for row in _rows:
		if row.generator == gen:
			row.play_bought()
	_pulse(rate_label)
