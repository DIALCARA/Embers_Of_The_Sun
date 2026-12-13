class_name Upgrade
extends RefCounted
## Una mejora: compra ÚNICA que multiplica la producción o el toque.
##
## TIPOS DE EFECTO
##   generator_mult  -> un generador produce x'value'           (Picos templados: picos x2)
##   click_add       -> +'value' por toque                       (Guantes: +1 por toque)
##   click_mult      -> toque x'value'                           (Martillo: toque x2)
##   click_pps       -> cada toque da además 'value' (fracción) de la producción por segundo
##                      (mantiene útil tocar aunque la producción sea enorme)
##   global_mult     -> toda la producción x'value'
##
## CUÁNDO APARECE
##   unlock_generator + unlock_owned  -> al tener N unidades de un generador
##   unlock_lifetime                  -> al haber ganado X en total en la partida

enum Effect { GENERATOR_MULT, CLICK_ADD, CLICK_MULT, CLICK_PPS, GLOBAL_MULT }

const EFFECTS := {
	"generator_mult": Effect.GENERATOR_MULT,
	"click_add": Effect.CLICK_ADD,
	"click_mult": Effect.CLICK_MULT,
	"click_pps": Effect.CLICK_PPS,
	"global_mult": Effect.GLOBAL_MULT,
}

var id: String
var name: String
var description: String = ""
var cost: float
var effect: Effect
var value: float
## Para generator_mult: id del generador afectado.
var target: String = ""
var unlock_generator: String = ""
var unlock_owned: int = 0
var unlock_lifetime: float = 0.0
var purchased: bool = false


static func from_dict(d: Dictionary) -> Upgrade:
	var u := Upgrade.new()
	u.id = str(d.get("id", ""))
	u.name = I18n.t(str(d.get("name", u.id)))
	u.description = I18n.t(str(d.get("description", "")))
	u.cost = float(d.get("cost", 100.0))
	u.effect = EFFECTS.get(str(d.get("effect", "")), Effect.GLOBAL_MULT)
	u.value = float(d.get("value", 1.0))
	u.target = str(d.get("target", ""))
	u.unlock_generator = str(d.get("unlock_generator", ""))
	u.unlock_owned = int(d.get("unlock_owned", 0))
	u.unlock_lifetime = float(d.get("unlock_lifetime", 0.0))
	return u


## Mejora automática de un generador para un "escalón" (al tener 10, 25, 50... unidades).
static func for_generator_tier(gen: Generator, tier: Dictionary, index: int, upgrade_name: String) -> Upgrade:
	var u := Upgrade.new()
	u.id = "%s_t%d" % [gen.id, index + 1]
	u.name = upgrade_name
	u.effect = Effect.GENERATOR_MULT
	u.target = gen.id
	u.value = float(tier.get("mult", 2.0))
	u.cost = gen.base_cost * float(tier.get("cost_mult", 25.0))
	u.unlock_generator = gen.id
	u.unlock_owned = int(tier.get("owned", 10))
	return u


func is_unlocked(generators_by_id: Dictionary, lifetime_earned: float) -> bool:
	if not unlock_generator.is_empty():
		var g: Generator = generators_by_id.get(unlock_generator)
		if g == null or g.owned < unlock_owned:
			return false
	return lifetime_earned >= unlock_lifetime


## Texto del efecto si el tema no da una descripción propia.
func auto_description(generators_by_id: Dictionary) -> String:
	var v := NumberFormat.format_rate(value)
	match effect:
		Effect.GENERATOR_MULT:
			var g: Generator = generators_by_id.get(target)
			return tr("%s produce x%s") % [g.name if g else target, v]
		Effect.CLICK_ADD:
			return tr("+%s por toque") % v
		Effect.CLICK_MULT:
			return tr("Cada toque vale x%s") % v
		Effect.CLICK_PPS:
			return tr("Cada toque suma además el %s%% de tu producción por segundo") % NumberFormat.format_rate(value * 100.0)
		Effect.GLOBAL_MULT:
			return tr("Toda la producción x%s") % v
	return ""
