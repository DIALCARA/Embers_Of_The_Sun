class_name Generator
extends RefCounted
## Un generador: algo que se compra y produce moneda de forma automática.
##
## FÓRMULAS (growth = crecimiento del coste, normalmente 1.15 = +15% por unidad)
##   Coste de la siguiente unidad:   base_cost * growth^owned
##   Coste de comprar N de golpe:    siguiente * (growth^N - 1) / (growth - 1)
##       (es la suma de una serie geométrica: no hace falta sumar unidad por unidad)
##   Producción:                     base_production * owned * multiplier
##       (multiplier lo calculan las mejoras compradas: x2, x2, x3...)
##
## Por qué exponencial: la producción crece en línea recta (cada unidad suma lo mismo)
## pero el coste se multiplica. Así cada generador deja de "compensar" tarde o temprano
## y el jugador pasa al siguiente: ese es el motor de la progresión de un idle.

const DEFAULT_GROWTH := 1.15

var id: String
var name: String
var base_cost: float
var base_production: float
var growth: float
var owned: int = 0
## Multiplicador de producción por mejoras (lo recalcula Game; no se guarda).
var multiplier: float = 1.0


static func from_dict(data: Dictionary, default_growth: float = DEFAULT_GROWTH) -> Generator:
	var g := Generator.new()
	g.id = str(data.get("id", ""))
	g.name = str(data.get("name", g.id))
	g.base_cost = float(data.get("base_cost", 10.0))
	g.base_production = float(data.get("base_production", 0.1))
	g.growth = float(data.get("cost_growth", default_growth))
	return g


func next_cost() -> float:
	return base_cost * pow(growth, owned)


## Coste total de comprar 'amount' unidades a partir de las que ya se tienen.
func cost_for(amount: int) -> float:
	if amount <= 0:
		return 0.0
	if is_equal_approx(growth, 1.0):
		return next_cost() * amount
	return next_cost() * (pow(growth, amount) - 1.0) / (growth - 1.0)


## Cuántas unidades se pueden comprar con 'money' (despejando N de la fórmula de arriba).
func max_affordable(money: float) -> int:
	var first := next_cost()
	if money < first:
		return 0
	var n: int
	if is_equal_approx(growth, 1.0):
		n = int(floor(money / first))
	else:
		n = int(floor(log(money * (growth - 1.0) / first + 1.0) / log(growth)))
	# Corrección por imprecisión de coma flotante
	while cost_for(n + 1) <= money:
		n += 1
	while n > 0 and cost_for(n) > money:
		n -= 1
	return n


## Moneda por segundo que aporta este generador (sin el multiplicador global).
func production() -> float:
	return base_production * owned * multiplier
