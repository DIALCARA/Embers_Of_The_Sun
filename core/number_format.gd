class_name NumberFormat
extends RefCounted
## Convierte números grandes en texto corto: 1234 -> "1.23K", 5.6e9 -> "5.60B".
##
## Por defecto TRUNCA (para dinero): el jugador nunca ve más de lo que tiene.
## Con round_up = true REDONDEA HACIA ARRIBA (para costes): un precio nunca parece
## más barato de lo que es. Así, si el número que ves en tu dinero es >= al del precio,
## puedes comprarlo de verdad.

const SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
]


static func format(value: float, round_up: bool = false) -> String:
	if is_nan(value):
		return "0"
	if is_inf(value):
		return "∞"
	var prefix := "-" if value < 0.0 else ""
	var v := absf(value)

	if v < 1000.0:
		var whole := ceilf(v - 1e-9) if round_up else floorf(v + 1e-9)
		if whole < 1000.0:
			return prefix + str(int(whole))
		v = 1000.0  # p. ej. 999.5 redondeado hacia arriba

	var tier := int(floor(log(v) / log(1000.0)))
	var mantissa := v / pow(1000.0, tier)
	# Corrige imprecisiones de log(): la mantisa debe quedar en [1, 1000)
	if mantissa >= 1000.0:
		mantissa /= 1000.0
		tier += 1
	elif mantissa < 1.0:
		mantissa *= 1000.0
		tier -= 1

	if tier >= SUFFIXES.size():
		return prefix + _scientific(v, round_up)

	var factor := pow(10.0, _decimals_for(mantissa))
	if round_up:
		mantissa = ceilf(mantissa * factor - 1e-6) / factor
	else:
		mantissa = floorf(mantissa * factor + 1e-6) / factor
	if mantissa >= 1000.0:  # el redondeo hacia arriba pasó de 999.x a 1000
		mantissa = 1.0
		tier += 1
		if tier >= SUFFIXES.size():
			return prefix + _scientific(v, round_up)
	return prefix + ("%." + str(_decimals_for(mantissa)) + "f") % mantissa + SUFFIXES[tier]


## Para tasas pequeñas (producción por segundo): muestra un decimal por debajo de 100.
## 0.3 -> "0.3", 12.5 -> "12.5", 7.0 -> "7", 1500 -> "1.50K"
static func format_rate(value: float) -> String:
	var v := absf(value)
	if v < 100.0:
		var tenths := floorf(v * 10.0 + 1e-6) / 10.0
		var text := str(int(tenths)) if is_equal_approx(tenths, roundf(tenths)) else "%.1f" % tenths
		return ("-" if value < 0.0 else "") + text
	return format(value)


@warning_ignore("integer_division")
## Duraciones legibles: 45 -> "45s", 200 -> "3m 20s", 7980 -> "2h 13m", 200000 -> "2d 7h"
static func format_duration(seconds: float) -> String:
	var s := int(maxf(seconds, 0.0))
	var d := s / 86400
	var h := (s % 86400) / 3600
	var m := (s % 3600) / 60
	if d > 0:
		return "%dd %dh" % [d, h] if h > 0 else "%dd" % d
	if h > 0:
		return "%dh %dm" % [h, m] if m > 0 else "%dh" % h
	if m > 0:
		return "%dm %ds" % [m, s % 60] if s % 60 > 0 else "%dm" % m
	return "%ds" % s


static func _decimals_for(mantissa: float) -> int:
	return 2 if mantissa < 10.0 else (1 if mantissa < 100.0 else 0)


## Para números más allá de "Dc" (1e33): notación científica, p. ej. "1.50e36".
static func _scientific(v: float, round_up: bool = false) -> String:
	var exponent := int(floor(log(v) / log(10.0)))
	var mantissa := v / pow(10.0, exponent)
	if mantissa >= 10.0:
		mantissa /= 10.0
		exponent += 1
	if round_up:
		mantissa = ceilf(mantissa * 100.0 - 1e-6) / 100.0
	else:
		mantissa = floorf(mantissa * 100.0 + 1e-6) / 100.0
	if mantissa >= 10.0:
		mantissa = 1.0
		exponent += 1
	return "%.2fe%d" % [mantissa, exponent]
