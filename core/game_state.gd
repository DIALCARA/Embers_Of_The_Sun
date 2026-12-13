extends Node
## Estado económico del jugador. Es la única fuente de verdad:
## la interfaz solo LEE de aquí y escucha sus señales, nunca guarda su propia copia.

signal currency_changed(amount: float)
signal generator_bought(generator: Generator, amount: int)
signal upgrade_bought(upgrade: Upgrade)
## Se emite al hacer prestige ("volver a la superficie") con las reliquias ganadas.
signal prestiged(gained: int)
signal achievement_unlocked(achievement: Achievement)
## Se emite al volver tras una ausencia. 'counted' puede ser menor que 'away' si se superó el límite.
signal offline_earned(amount: float, counted_seconds: float, away_seconds: float)
## Un generador llegó a un hito (25, 50, 100... unidades): ese generador produce x'mult' para siempre en esta partida.
signal milestone_reached(generator: Generator, owned: int, mult: float)

## Un fotograma nunca paga más de esto: tras una pausa larga (app en segundo plano)
## el tiempo perdido lo paga el sistema offline, no un fotograma gigante.
const MAX_FRAME_DELTA := 1.0
## Ausencias más cortas se pagan en silencio y al 100% (cambiar de app un momento no es "estar fuera").
const OFFLINE_MIN_SECONDS := 60.0

## Escalones de mejora de cada generador si el tema no define los suyos:
## al tener 'owned' unidades aparece una mejora que cuesta base_cost * cost_mult y multiplica x'mult'.
const DEFAULT_UPGRADE_TIERS := [
	{"owned": 10, "cost_mult": 25, "mult": 2},
	{"owned": 25, "cost_mult": 500, "mult": 2},
	{"owned": 50, "cost_mult": 25000, "mult": 2},
	{"owned": 100, "cost_mult": 5000000, "mult": 3},
]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
## Bonus de producción por cada logro desbloqueado (0.02 = +2%).
const ACHIEVEMENT_BONUS := 0.02
## Cada cuánto se comprueban los logros (no hace falta cada fotograma).
const ACHIEVEMENT_CHECK_SECONDS := 0.5
## Mejoras de toque y globales si el tema no define las suyas.
const DEFAULT_UPGRADES := [
	{"id": "click_1", "name": "Toque firme", "effect": "click_add", "value": 1, "cost": 50, "unlock_lifetime": 20},
	{"id": "click_2", "name": "Toque doble", "effect": "click_mult", "value": 2, "cost": 500, "unlock_lifetime": 200},
	{"id": "click_3", "name": "Toque experto", "effect": "click_pps", "value": 0.01, "cost": 5000, "unlock_lifetime": 2000},
	{"id": "click_4", "name": "Toque maestro", "effect": "click_mult", "value": 2, "cost": 50000, "unlock_lifetime": 20000},
	{"id": "global_1", "name": "Producción eficiente", "effect": "global_mult", "value": 1.5, "cost": 250000, "unlock_lifetime": 100000},
	{"id": "click_5", "name": "Toque legendario", "effect": "click_pps", "value": 0.02, "cost": 2000000, "unlock_lifetime": 1000000},
]

## Moneda disponible para gastar.
var currency: float = 0.0
## Todo lo ganado en ESTA partida (se reinicia con el prestige; desbloquea mejoras).
var lifetime_earned: float = 0.0
## Todo lo ganado en TODAS las partidas (nunca se reinicia con el prestige; da las reliquias).
var all_time_earned: float = 0.0

# --- Prestige ---
## Reliquias (la moneda de prestige del tema): cada una da +relic_bonus de producción para siempre.
var relics: int = 0
## Veces que se ha hecho prestige (para estadísticas y logros).
var prestige_count: int = 0
## Reliquias totales = floor((all_time_earned / prestige_threshold) ^ relic_exponent).
var prestige_threshold: float = 100000.0
## 0.5 = raíz cuadrada; más bajo = cada reliquia cuesta mucho más que la anterior.
var relic_exponent: float = 0.5
## Hitos por generador (del tema): [{"owned": 25, "mult": 2}, ...], ordenados por 'owned'.
var milestones: Array = []
## Tope de unidades por generador (del tema, "economy.cap"); vacío = sin tope. Ver generator_cap().
var cap_rules: Dictionary = {}
## Bonus de producción por reliquia (0.10 = +10%).
var relic_bonus: float = 0.10
## Valor base del toque (del tema) y valor actual (con mejoras). Ver click_power().
var base_click_value: float = 1.0
var click_value: float = 1.0
## Fracción de la producción por segundo que se suma a cada toque (mejoras click_pps).
var click_pps_fraction: float = 0.0
## Multiplicador de toda la producción (mejoras global_mult x bonus de reliquias).
var global_multiplier: float = 1.0
## Generadores del tema activo, en orden de la tienda.
var generators: Array[Generator] = []
## Mejoras del tema activo.
var upgrades: Array[Upgrade] = []
## Logros del tema activo y toques totales (ambos sobreviven al prestige).
var achievements: Array[Achievement] = []
var total_clicks: int = 0
var _achievement_timer: float = 0.0
## Las pruebas que comprueban cifras exactas lo desactivan (los logros cambian la producción).
var auto_check_achievements: bool = true
var _generators_by_id: Dictionary = {}

## Ganancias offline calculadas pero aún no cobradas (se cobran en la ventana de bienvenida).
var pending_offline: float = 0.0
## Horas máximas que cuentan mientras el jugador no está.
var offline_max_hours: float = 4.0
## Fracción de la producción que se gana estando fuera (0.5 = la mitad).
var offline_efficiency: float = 0.5
## Horas extra (además de las del VIP, que se consultan a la tienda en cada momento).
var offline_bonus_hours: float = 0.0
## Datos de la última ausencia (para mostrarlos si la pantalla aún no existía al calcularse).
var last_offline_counted: float = 0.0
var last_offline_away: float = 0.0


func _ready() -> void:
	Themes.theme_changed.connect(_on_theme_changed)
	_on_theme_changed(Themes.current)


## Cambiar de tema = otra partida (de momento solo se usa en modo desarrollo).
func _on_theme_changed(theme: Dictionary) -> void:
	var economy: Dictionary = theme.get("economy", {})
	base_click_value = float(theme.get("click", {}).get("value", 1.0))
	offline_max_hours = float(economy.get("offline_max_hours", 4.0))
	offline_efficiency = float(economy.get("offline_efficiency", 0.5))
	var prestige: Dictionary = theme.get("prestige", {})
	prestige_threshold = float(prestige.get("threshold", 100000.0))
	relic_bonus = float(prestige.get("bonus", 0.10))
	relic_exponent = float(prestige.get("exponent", 0.5))
	milestones = economy.get("milestones", [])
	cap_rules = economy.get("cap", {})
	var growth := float(economy.get("cost_growth", Generator.DEFAULT_GROWTH))
	generators.clear()
	_generators_by_id.clear()
	for data in theme.get("generators", []):
		var g := Generator.from_dict(data, growth)
		generators.append(g)
		_generators_by_id[g.id] = g
	_build_upgrades(theme)
	achievements = Achievement.build_all(theme, generators)
	reset()


func _build_upgrades(theme: Dictionary) -> void:
	upgrades.clear()
	var tiers: Array = theme.get("economy", {}).get("upgrade_tiers", DEFAULT_UPGRADE_TIERS)
	for data in theme.get("generators", []):
		var gen: Generator = _generators_by_id[str(data.get("id", ""))]
		var names: Array = data.get("upgrade_names", [])
		for i in tiers.size():
			var upgrade_name: String = names[i] if i < names.size() else "%s %s" % [gen.name, ROMAN[i]]
			upgrades.append(Upgrade.for_generator_tier(gen, tiers[i], i, upgrade_name))
	for data in theme.get("upgrades", DEFAULT_UPGRADES):
		upgrades.append(Upgrade.from_dict(data))
	for u in upgrades:
		if u.description.is_empty():
			u.description = u.auto_description(_generators_by_id)


## Partida nueva desde cero (incluidas las reliquias).
func reset() -> void:
	relics = 0
	prestige_count = 0
	all_time_earned = 0.0
	total_clicks = 0
	for a in achievements:
		a.unlocked = false
	Combat.reset()  # las expediciones también empiezan de cero (el prestige NO las toca)
	_reset_run()


## Reinicia la partida actual pero conserva las reliquias (lo que hace el prestige).
func _reset_run() -> void:
	currency = 0.0
	lifetime_earned = 0.0
	pending_offline = 0.0
	for g in generators:
		g.owned = 0
	for u in upgrades:
		u.purchased = false
	_recalculate()
	currency_changed.emit(currency)


func earn(amount: float) -> void:
	if amount <= 0.0:
		return
	currency += amount
	lifetime_earned += amount
	all_time_earned += amount
	currency_changed.emit(currency)


func can_afford(cost: float) -> bool:
	return currency >= cost


## Devuelve true si se pudo pagar.
func spend(cost: float) -> bool:
	if cost < 0.0 or not can_afford(cost):
		return false
	currency -= cost
	currency_changed.emit(currency)
	return true


## Lo que da un toque ahora mismo.
func click_power() -> float:
	return click_value + production_per_second() * click_pps_fraction


## Un toque del jugador. Devuelve lo ganado (para mostrar el "+X" flotante).
func click() -> float:
	total_clicks += 1
	var amount := click_power()
	earn(amount)
	return amount


# --- Generadores --------------------------------------------------------------

## Tope de unidades por generador en esta mina (0 = sin tope). Una mina joven no aguanta más:
## cada vuelta a la superficie (pozo nuevo, mejor apuntalado) y cada Hundido liberado lo suben.
func generator_cap() -> int:
	if cap_rules.is_empty():
		return 0
	var cap := int(cap_rules.get("base", 200)) + int(cap_rules.get("per_prestige", 0)) * prestige_count 		+ int(cap_rules.get("per_sunken", 0)) * Workshop.rescued
	return mini(cap, int(cap_rules.get("max", cap)))


## Tope máximo al que puede llegar (0 = sin tope).
func generator_cap_max() -> int:
	return int(cap_rules.get("max", 0)) if not cap_rules.is_empty() else 0


## Unidades que aún caben de un generador (muchísimas si no hay tope).
func room(generator: Generator) -> int:
	var cap := generator_cap()
	return 1 << 30 if cap <= 0 else maxi(0, cap - generator.owned)


## Compra 'amount' unidades (como mucho hasta el tope). Devuelve true si se pudo pagar.
func buy(generator: Generator, amount: int) -> bool:
	amount = mini(amount, room(generator))
	if amount <= 0 or not spend(generator.cost_for(amount)):
		return false
	var before := generator.owned
	generator.owned += amount
	var crossed := milestones.filter(func(m): return before < int(m.owned) and generator.owned >= int(m.owned))
	if not crossed.is_empty():
		_recalculate()
	generator_bought.emit(generator, amount)
	for m in crossed:
		milestone_reached.emit(generator, int(m.owned), float(m.mult))
	return true


## Compra todas las unidades que se puedan pagar. Devuelve cuántas compró.
func buy_max(generator: Generator) -> int:
	var amount := mini(generator.max_affordable(currency), room(generator))
	return amount if buy(generator, amount) else 0


## Producción total por segundo de todos los generadores.
func production_per_second() -> float:
	var total := 0.0
	for g in generators:
		total += g.production()
	return total * global_multiplier * Shop.production_multiplier()


## Producción por segundo de un generador, con todos los multiplicadores.
func generator_production(g: Generator) -> float:
	return g.production() * global_multiplier * Shop.production_multiplier()


## Cuánto sube la producción por segundo si compras 'amount' unidades de 'g' (contando los hitos
## que cruzarías: al llegar a 25, 50… el generador entero produce el doble).
func production_gain(g: Generator, amount: int) -> float:
	if amount <= 0:
		return 0.0
	var per_unit := g.base_production * g.multiplier / milestone_multiplier(g.owned)  # sin los hitos
	var after := per_unit * milestone_multiplier(g.owned + amount) * (g.owned + amount)
	return (after - g.production()) * global_multiplier * Shop.production_multiplier()


# --- Mejoras -----------------------------------------------------------------------

## Mejoras que se pueden comprar ya (desbloqueadas y no compradas), de la más barata a la más cara.
func available_upgrades() -> Array[Upgrade]:
	var list: Array[Upgrade] = []
	list.assign(upgrades.filter(func(u: Upgrade):
		return not u.purchased and u.is_unlocked(_generators_by_id, lifetime_earned)))
	list.sort_custom(func(a: Upgrade, b: Upgrade): return a.cost < b.cost)
	return list


func buy_upgrade(u: Upgrade) -> bool:
	if u.purchased or not u.is_unlocked(_generators_by_id, lifetime_earned):
		return false
	if not spend(u.cost):
		return false
	u.purchased = true
	_recalculate()
	upgrade_bought.emit(u)
	return true


## Recalcula todos los multiplicadores a partir de las mejoras compradas.
## (Se recalcula desde cero en vez de ir sumando: imposible que se "descuadre".)
func _recalculate() -> void:
	for g in generators:
		g.multiplier = milestone_multiplier(g.owned)
	var click_add := 0.0
	var click_mult := 1.0
	click_pps_fraction = 0.0
	global_multiplier = 1.0
	for u in upgrades:
		if not u.purchased:
			continue
		match u.effect:
			Upgrade.Effect.GENERATOR_MULT:
				if _generators_by_id.has(u.target):
					_generators_by_id[u.target].multiplier *= u.value
			Upgrade.Effect.CLICK_ADD:
				click_add += u.value
			Upgrade.Effect.CLICK_MULT:
				click_mult *= u.value
			Upgrade.Effect.CLICK_PPS:
				click_pps_fraction += u.value
			Upgrade.Effect.GLOBAL_MULT:
				global_multiplier *= u.value
	for g in generators:  # la cuadrilla mejorada en el taller
		g.multiplier *= Workshop.generator_multiplier(g.id)
	global_multiplier *= relic_multiplier() * achievement_multiplier() * Workshop.sunken_multiplier() \
		* Workshop.collection_multiplier() * Workshop.production_bonus() 		* Workshop.brida_multiplier()
	click_value = (base_click_value + click_add) * click_mult * Workshop.click_bonus()


## El taller (cuadrilla y Hundidos liberados) cambió: recalcula la producción.
func refresh_bonuses() -> void:
	_recalculate()


# --- Logros -------------------------------------------------------------------------

## Multiplicador de los hitos alcanzados con 'owned' unidades.
func milestone_multiplier(owned: int) -> float:
	var m := 1.0
	for ms in milestones:
		if owned >= int(ms.owned):
			m *= float(ms.mult)
	return m


## Siguiente hito de un generador (o {} si ya los tiene todos).
func next_milestone(g: Generator) -> Dictionary:
	for ms in milestones:
		if g.owned < int(ms.owned):
			return ms
	return {}


func generator_by_id(id: String) -> Generator:
	return _generators_by_id.get(id)


const MINE_LAYERS := 4
const GENERATORS_PER_LAYER := 3


## Capas de la mina abiertas (1..4): la más honda con algún generador desbloqueado.
## Marca qué túneles se ven en la mina y qué expediciones se pueden jugar.
func mine_depth() -> int:
	var d := 1
	for i in mini(generators.size(), MINE_LAYERS * GENERATORS_PER_LAYER):
		if is_generator_revealed(i):
			d = maxi(d, i / GENERATORS_PER_LAYER + 1)
	return d


## Un generador se muestra (en la tienda y en la mina) cuando: es el primero, ya tienes alguno,
## tienes el anterior, o alguna vez ganaste lo suficiente para pagarlo.
func is_generator_revealed(index: int) -> bool:
	if index < 0 or index >= generators.size():
		return false  # p. ej. un fotograma tras cambiar a un tema con menos generadores
	var gen: Generator = generators[index]
	return index == 0 \
		or gen.owned > 0 \
		or generators[index - 1].owned > 0 \
		or lifetime_earned >= gen.base_cost


func upgrades_purchased_count() -> int:
	return upgrades.filter(func(u): return u.purchased).size()


func achievements_unlocked_count() -> int:
	return achievements.filter(func(a): return a.unlocked).size()


func achievement_multiplier() -> float:
	return 1.0 + ACHIEVEMENT_BONUS * achievements_unlocked_count()


## Desbloquea los logros cumplidos. Devuelve los nuevos.
func check_achievements() -> Array[Achievement]:
	var unlocked_now: Array[Achievement] = []
	for a in achievements:
		if not a.unlocked and a.current(self) >= a.target:
			a.unlocked = true
			unlocked_now.append(a)
	if not unlocked_now.is_empty():
		_recalculate()
		for a in unlocked_now:
			achievement_unlocked.emit(a)
	return unlocked_now


# --- Prestige ----------------------------------------------------------------------
#
# Reliquias totales = floor( sqrt(oro ganado en TODAS las partidas / umbral) )
#   umbral 100K:  100K -> 1,  1M -> 3,  10M -> 10,  1B -> 100
# Raíz cuadrada: cada reliquia cuesta algo más que la anterior (la economía no se rompe),
# y como cuenta el oro de todas las partidas, nunca se pierde nada por reiniciar antes o después.

## Reliquias que corresponden a haber ganado 'total' en todas las partidas.
func relics_for(total: float) -> int:
	var r := int(floor(pow(maxf(total, 0.0) / prestige_threshold, relic_exponent) + 1e-9))
	if r > 0 and pow(r, 1.0 / relic_exponent) * prestige_threshold > total * (1.0 + 1e-12):
		r -= 1  # el margen contra el redondeo no debe regalar una reliquia que aún no toca
	return r


## Reliquias que se ganarían haciendo prestige ahora.
func pending_relics() -> int:
	return maxi(0, relics_for(all_time_earned) - relics)


## Oro total (de todas las partidas) necesario para la siguiente reliquia.
func next_relic_at() -> float:
	var n := relics_for(all_time_earned) + 1
	return pow(n, 1.0 / relic_exponent) * prestige_threshold


## Multiplicador de producción que dan las reliquias.
func relic_multiplier(count: int = -1) -> float:
	return 1.0 + relic_bonus * (relics if count < 0 else count)


## Reinicia la partida a cambio de reliquias. Devuelve cuántas se ganaron (0 = no se pudo).
func prestige() -> int:
	var gained := pending_relics()
	if gained < 1:
		return 0
	relics += gained
	prestige_count += 1
	Combat.new_mine()  # mina nueva: las vetas de las expediciones vuelven a estar por descubrir
	_reset_run()  # _recalculate() ya aplica el nuevo bonus de reliquias
	prestiged.emit(gained)
	return gained


# --- Producción automática -----------------------------------------------------

## Cada fotograma se paga la parte proporcional del tiempo transcurrido:
## a 60 FPS, un generador de 1/s da 1/60 por fotograma -> el contador sube fluido.
func _process(delta: float) -> void:
	tick(minf(delta, MAX_FRAME_DELTA))
	_achievement_timer += delta
	if auto_check_achievements and _achievement_timer >= ACHIEVEMENT_CHECK_SECONDS:
		_achievement_timer = 0.0
		check_achievements()


## Avanza la producción 'seconds' segundos.
func tick(seconds: float) -> void:
	if seconds <= 0.0:
		return
	earn(production_per_second() * seconds)


# --- Ganancias offline -----------------------------------------------------------

func offline_limit_seconds() -> float:
	var vip_hours := Shop.VIP_OFFLINE_HOURS if Shop.is_vip() else 0.0
	return (offline_max_hours + offline_bonus_hours + vip_hours) * 3600.0


## Calcula lo ganado durante 'away_seconds' de ausencia. Devuelve lo que queda pendiente de cobrar.
func apply_offline(away_seconds: float) -> float:
	if away_seconds <= 0.0:
		return 0.0
	if away_seconds < OFFLINE_MIN_SECONDS:
		tick(away_seconds)
		return 0.0
	var counted := minf(away_seconds, offline_limit_seconds())
	var amount := production_per_second() * counted * (offline_efficiency + Workshop.offline_bonus())
	if amount <= 0.0:
		return 0.0
	pending_offline += amount
	last_offline_counted = counted
	last_offline_away = away_seconds
	offline_earned.emit(amount, counted, away_seconds)
	return amount


## Cobra lo pendiente. multiplier = 2 para el anuncio con recompensa. Devuelve lo cobrado.
func collect_offline(multiplier: float = 1.0) -> float:
	var amount := pending_offline * maxf(multiplier, 1.0)
	pending_offline = 0.0
	earn(amount)
	return amount


# --- Guardado (el archivo lo escribe SaveSystem; aquí solo se traduce a datos) ---

func get_save_data() -> Dictionary:
	var owned := {}
	for g in generators:
		owned[g.id] = g.owned
	return {
		"currency": currency,
		"lifetime_earned": lifetime_earned,
		"pending_offline": pending_offline,
		"generators": owned,
		"upgrades": upgrades.filter(func(u): return u.purchased).map(func(u): return u.id),
		"all_time_earned": all_time_earned,
		"relics": relics,
		"prestige_count": prestige_count,
		"total_clicks": total_clicks,
		"achievements": achievements.filter(func(a): return a.unlocked).map(func(a): return a.id),
		"combat": Combat.get_save_data(),
	}


func load_save_data(data: Dictionary) -> void:
	reset()
	currency = maxf(0.0, float(data.get("currency", 0.0)))
	lifetime_earned = maxf(currency, float(data.get("lifetime_earned", 0.0)))
	# Partidas anteriores al prestige no tienen estos campos: todo lo ganado era de esta partida
	all_time_earned = maxf(lifetime_earned, float(data.get("all_time_earned", 0.0)))
	relics = maxi(0, int(data.get("relics", 0)))
	prestige_count = maxi(0, int(data.get("prestige_count", 0)))
	total_clicks = maxi(0, int(data.get("total_clicks", 0)))
	var unlocked: Array = data.get("achievements", [])
	for a in achievements:
		a.unlocked = unlocked.has(a.id)
	pending_offline = maxf(0.0, float(data.get("pending_offline", 0.0)))
	var owned: Dictionary = data.get("generators", {})
	for g in generators:
		g.owned = maxi(0, int(owned.get(g.id, 0)))  # generadores nuevos en una actualización -> 0
	var bought: Array = data.get("upgrades", [])
	for u in upgrades:
		u.purchased = bought.has(u.id)  # mejoras eliminadas en una actualización se ignoran
	_recalculate()
	Combat.load_save_data(data.get("combat", {}))
	currency_changed.emit(currency)
