class_name Achievement
extends RefCounted
## Un logro: objetivo que, al cumplirse, se queda desbloqueado para siempre (también tras el prestige)
## y da +Game.ACHIEVEMENT_BONUS de producción.
##
## Se generan solos a partir del tema (generadores, nombre de la moneda y del prestige),
## así cualquier tema nuevo tiene logros sin escribir nada.

enum Kind { EARN_TOTAL, CLICKS, OWNED, PRESTIGES, UPGRADES }

const ROMAN := ["I", "II", "III", "IV", "V"]
const EARN_STEPS := [
	[100.0, "Primeros pasos"], [1e4, "Pequeña fortuna"], [1e6, "Millonario"], [1e8, "Magnate"],
	[1e10, "Imperio"], [1e12, "Leyenda"], [1e15, "Inagotable"],
]
const CLICK_STEPS := [[100, "Dedo inquieto"], [1000, "Tocador incansable"], [10000, "Maestro del toque"]]
const OWNED_STEPS := [1, 25, 100]
const PRESTIGE_STEPS := [[1, "Primer regreso"], [5, "Veterano"], [25, "Eterno"]]
const UPGRADE_STEPS := [[10, "Mejorado"], [30, "Optimizado"]]

var id: String
var name: String
var description: String
var kind: Kind
var target: float
var generator_id: String = ""
var unlocked: bool = false


static func make(p_id: String, p_name: String, p_desc: String, p_kind: Kind, p_target: float, gen_id: String = "") -> Achievement:
	var a := Achievement.new()
	a.id = p_id
	a.name = I18n.t(p_name)
	a.description = p_desc
	a.kind = p_kind
	a.target = p_target
	a.generator_id = gen_id
	return a


## Lista completa de logros para un tema.
static func build_all(theme: Dictionary, generators: Array[Generator]) -> Array[Achievement]:
	var list: Array[Achievement] = []
	var currency: String = theme.get("currency", {}).get("name", "")
	var action: String = theme.get("prestige", {}).get("action", I18n.t("Prestige"))
	for step in EARN_STEPS:
		list.append(make("earn_%d" % int(log(step[0]) / log(10.0) + 0.5), step[1],
			I18n.t("Gana %s %s en total") % [NumberFormat.format(step[0]), I18n.lower(currency)], Kind.EARN_TOTAL, step[0]))
	for step in CLICK_STEPS:
		list.append(make("clicks_%d" % step[0], step[1], I18n.t("Toca %s veces") % NumberFormat.format(step[0]), Kind.CLICKS, step[0]))
	for g in generators:
		for i in OWNED_STEPS.size():
			var n: int = OWNED_STEPS[i]
			list.append(make("own_%s_%d" % [g.id, n], "%s %s" % [g.name, ROMAN[i]],
				I18n.t("Ten %d a la vez") % n, Kind.OWNED, n, g.id))
	for step in PRESTIGE_STEPS:
		list.append(make("prestige_%d" % step[0], step[1],
			(I18n.t("«%s» una vez") % action if step[0] == 1 else I18n.t("«%s» %d veces") % [action, step[0]]), Kind.PRESTIGES, step[0]))
	for step in UPGRADE_STEPS:
		list.append(make("upgrades_%d" % step[0], step[1], I18n.t("Ten %d mejoras compradas a la vez") % step[0], Kind.UPGRADES, step[0]))
	return list


## Valor actual de lo que mide este logro.
func current(game: Node) -> float:
	match kind:
		Kind.EARN_TOTAL:
			return game.all_time_earned
		Kind.CLICKS:
			return game.total_clicks
		Kind.OWNED:
			var g: Generator = game.generator_by_id(generator_id)
			return g.owned if g else 0.0
		Kind.PRESTIGES:
			return game.prestige_count
		Kind.UPGRADES:
			return game.upgrades_purchased_count()
	return 0.0


## 0..1
func progress(game: Node) -> float:
	return clampf(current(game) / target, 0.0, 1.0)
