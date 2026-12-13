class_name Selene
extends RefCounted
## La Luna real y la "Noche de Selene" (docs/lore.md → Las lunas → Selene).
## Cada luna llena (calendario real) hay 3 días de evento: geodas x2 en las expediciones y un
## recuerdo secundario de Selene en el taller. Es opcional: los recuerdos vuelven en otras noches.

const SYNODIC := 29.530588853 * 86400.0  ## un mes lunar, en segundos
const REF_FULL := 948429600.0           ## luna llena del 21-01-2000 04:40 UTC
const HALF_WINDOW := 1.5 * 86400.0      ## la noche dura 3 días: 1,5 antes y 1,5 después de la llena
const GEODE_MULT := 2

## Para pruebas y capturas: -1 = calendario real, 0 = nunca, 1 = siempre.
static var force := -1


## Días desde la última luna llena, en [0, 1) de mes: 0 = llena, 0.5 = nueva.
static func phase(unix: float) -> float:
	return fposmod((unix - REF_FULL) / SYNODIC, 1.0)


static func is_night(unix: float) -> bool:
	if force >= 0:
		return force == 1
	var p := phase(unix)
	return minf(p, 1.0 - p) * SYNODIC <= HALF_WINDOW


## Número de la luna llena más cercana (identifica cada edición de la noche).
static func edition(unix: float) -> int:
	return roundi((unix - REF_FULL) / SYNODIC)


## Segundos que le quedan a la noche actual (0 si no es de noche).
static func night_left(unix: float) -> float:
	if not is_night(unix):
		return 0.0
	if force == 1:
		return HALF_WINDOW
	var full := REF_FULL + edition(unix) * SYNODIC
	return maxf(0.0, full + HALF_WINDOW - unix)


## Segundos hasta que empiece la próxima noche (0 si ya es de noche).
static func next_night_in(unix: float) -> float:
	if is_night(unix):
		return 0.0
	var k := floori((unix - REF_FULL) / SYNODIC)
	var start := REF_FULL + k * SYNODIC - HALF_WINDOW
	while start <= unix:
		k += 1
		start = REF_FULL + k * SYNODIC - HALF_WINDOW
	return start - unix
