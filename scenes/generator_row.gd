class_name GeneratorRow
extends PanelContainer
## Una fila de la tienda: nombre, cuántos tienes, cuánto producen y botón de compra.

signal buy_requested(generator: Generator, amount: int)

## Modo de compra "máximo": compra todo lo que se pueda pagar.
const BUY_MAX := -1

@onready var name_label: Label = %NameLabel
@onready var info_label: Label = %InfoLabel
@onready var buy_button: Button = %BuyButton

var generator: Generator
var _amount := 1


func _ready() -> void:
	# La fila deja pasar el gesto a la lista (si no, empezar a deslizar sobre una fila no movía nada)
	mouse_filter = Control.MOUSE_FILTER_PASS
	SafeTap.connect_tap(buy_button, func(): buy_requested.emit(generator, _amount))


## Llamar después de add_child().
func setup(gen: Generator) -> void:
	generator = gen
	name_label.text = gen.name
	apply_theme()


## buy_mode: 1, 10, 100 o BUY_MAX.
func refresh(buy_mode: int) -> void:
	var room := Game.room(generator)
	_amount = mini(buy_mode, maxi(room, 1))
	if buy_mode == BUY_MAX:
		_amount = maxi(1, mini(generator.max_affordable(Game.currency), room))
	var cost := generator.cost_for(_amount)

	# Se llama cada fotograma (la moneda cambia continuamente): solo se toca
	# la interfaz si algo cambió, para no recalcular el diseño en vano.
	# Con hitos: "20/25 → x2" (cuánto falta para que este generador produzca el doble).
	# Con tope (una mina joven no aguanta más): "200/200 · tope"; el hito tras el tope no se anuncia.
	var rate := NumberFormat.format_rate(Game.generator_production(generator))
	var cap := Game.generator_cap()
	var gain := NumberFormat.format_rate(Game.production_gain(generator, _amount)) if room > 0 else ""
	var next := Game.next_milestone(generator)
	var info: String
	if room <= 0:
		info = tr("%d/%d · tope de la mina  ·  +%s/s") % [generator.owned, cap, rate]
	elif next.is_empty() or (cap > 0 and int(next.owned) > cap):
		info = (tr("Tienes %d  ·  +%s/s") % [generator.owned, rate]) if cap <= 0 \
			else tr("%d/%d (tope)  ·  +%s/s") % [generator.owned, cap, rate]
	else:
		info = "%d/%d → x%s  ·  +%s/s" % [generator.owned, int(next.owned),
			NumberFormat.format_rate(float(next.mult)), rate]
	# Arriba, lo que produce ahora en total; debajo, lo que SUMA comprar las unidades del botón
	if gain != "":
		info += "\n" + tr("Comprar x%d: +%s/s") % [_amount, gain]
	_set_text(info_label, info)
	if room <= 0:
		_set_text(buy_button, tr("Tope") + "\n%d" % cap)
	else:
		_set_text(buy_button, "x%d\n%s" % [_amount, NumberFormat.format(cost, true)])
	var disabled := room <= 0 or not Game.can_afford(cost)
	if buy_button.disabled != disabled:
		buy_button.disabled = disabled


## Destello al comprar: la fila se ilumina un instante.
func play_bought() -> void:
	modulate = Color(1.35, 1.35, 1.35)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.3)


## Aparición de un generador nuevo en la tienda: entra deslizándose.
func play_reveal() -> void:
	modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.35)
	# Se anima el contenido (no la fila: su posición la controla el contenedor)
	var inner: Control = get_child(0)
	inner.position.x = 60.0
	t.tween_property(inner, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _set_text(control: Control, text: String) -> void:
	if control.text != text:
		control.text = text


func apply_theme() -> void:
	var panel := Themes.color("panel")
	var accent := Themes.color("accent")
	var text := Themes.color("text")
	var bg := Themes.color("background")

	add_theme_stylebox_override("panel", Styles.box(panel, Color.TRANSPARENT, 18, 0))
	name_label.add_theme_color_override("font_color", text)
	info_label.add_theme_color_override("font_color", text.darkened(0.25))

	buy_button.add_theme_stylebox_override("normal", Styles.box(accent, accent, 14, 0))
	buy_button.add_theme_stylebox_override("hover", Styles.box(accent.lightened(0.1), accent, 14, 0))
	buy_button.add_theme_stylebox_override("pressed", Styles.box(accent.darkened(0.2), accent, 14, 0))
	buy_button.add_theme_stylebox_override("disabled", Styles.box(panel.darkened(0.25), panel, 14, 0))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		buy_button.add_theme_color_override(state, bg)
	buy_button.add_theme_color_override("font_disabled_color", text.darkened(0.5))
