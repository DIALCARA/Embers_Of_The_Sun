class_name DayNight
extends RefCounted
## El cielo de la superficie sigue la hora REAL del jugador (la de su móvil): amanecer, día,
## atardecer y noche. Bajo tierra no cambia nada.
##   - hour(): hora local (0..24) con decimales.
##   - night(): 0 = pleno día … 1 = noche cerrada.
##   - sky(): los 3 colores del cielo (arriba, medio, horizonte) para esa hora.
## Las pruebas y capturas fuerzan la hora con 'force_hour'.

static var force_hour := -1.0

const DAWN := [5.0, 7.0]    ## de noche a día
const DUSK := [17.5, 20.0]  ## de día a noche (con el atardecer en medio)
const DAY_EARTH := ["5aa0dc", "8cc4ea", "f0dcb0"]
const SUNSET := ["2e2650", "a04a5a", "f29a4a"]
const NIGHT := ["060a1e", "101838", "2a2a4e"]


static func hour() -> float:
	if force_hour >= 0.0:
		return force_hour
	var bias := float(Time.get_time_zone_from_system().get("bias", 0))  # minutos respecto a UTC
	return fposmod(Saves.now() / 3600.0 + bias / 60.0, 24.0)


## 0 de día, 1 de noche (con el paso suave al amanecer y al atardecer).
static func night(h := -1.0) -> float:
	if h < 0.0:
		h = hour()
	if h < DAWN[0] or h >= DUSK[1]:
		return 1.0
	if h < DAWN[1]:
		return 1.0 - (h - DAWN[0]) / (DAWN[1] - DAWN[0])
	if h < DUSK[0]:
		return 0.0
	return (h - DUSK[0]) / (DUSK[1] - DUSK[0])


## Cuánto atardecer (o amanecer) hay: 1 en el centro del paso, 0 en pleno día o noche.
static func twilight(h := -1.0) -> float:
	var n := night(h)
	return 1.0 - absf(n - 0.5) * 2.0


## Colores del cielo: el del planeta de día (la Tierra, azul), rojizo al atardecer y oscuro de noche.
static func sky(planet: Dictionary, h := -1.0) -> Array:
	var n := night(h)
	var tw := twilight(h)
	var day: Array = DAY_EARTH if planet.get("id", "") == "tierra" else planet.get("sky", DAY_EARTH)
	var out: Array = []
	for i in 3:
		var c := Color(day[i]).lerp(Color(NIGHT[i]), n)
		out.append(c.lerp(Color(SUNSET[i]), tw * 0.85))
	return out


## Dónde está el sol (fracción del arco del día: 0 al salir, 1 al ponerse; fuera de 0..1 no se ve).
static func sun_arc(h := -1.0) -> float:
	if h < 0.0:
		h = hour()
	return (h - DAWN[0]) / (DUSK[1] - DAWN[0])


## Momento del día (para elegir qué dibujar o en pruebas).
static func period(h := -1.0) -> String:
	var n := night(h)
	if n <= 0.05:
		return "dia"
	if n >= 0.95:
		return "noche"
	return "tarde"
