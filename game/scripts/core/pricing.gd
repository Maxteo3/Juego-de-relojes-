extends RefCounted
## Reglas de precio y dinero. Todo en céntimos enteros.

const BILLS: Array = [500, 1000, 2000, 5000, 10000, 20000, 50000]


## Qué parte de los clientes compra según precio / lo que creen que vale: [ratio, probabilidad].
const APPEAL := [[1.0, 0.95], [1.1, 0.78], [1.25, 0.4], [1.5, 0.08], [1.8, 0.0]]
## Probabilidad de llevarse otro más después de cada reloj.
const MORE := [[0.6, 0.75], [0.7, 0.64], [0.8, 0.5], [0.9, 0.36], [1.0, 0.2], [1.1, 0.05], [1.2, 0.0]]
const MAX_UNITS := 4


## Valor de `x` en una tabla de puntos [x, y], en línea recta entre ellos.
static func _curve(points: Array, x: float) -> float:
	if x <= points[0][0]:
		return points[0][1]
	for i in range(1, points.size()):
		if x <= points[i][0]:
			return remap(x, points[i - 1][0], points[i][0], points[i - 1][1], points[i][1])
	return points[-1][1]


static func buy_probability(price: int, market: int) -> float:
	if market <= 0 or price <= 0:
		return 0.0
	return _curve(APPEAL, float(price) / float(market))


## Probabilidad de querer otro igual. Barato, mucha; por encima del mercado, casi ninguna.
## De los relojes muy caros nadie compra un montón por barato que esté.
static func more_probability(price: int, market: int) -> float:
	if market <= 0 or price <= 0:
		return 0.0
	var luxury := 1.0 if market <= 10000 else (0.75 if market <= 30000 else (0.5 if market <= 100000 else 0.3))
	return _curve(MORE, float(price) / float(market)) * luxury


## Cuántos se lleva un cliente que ya ha decidido comprar, sin pasar de `stock`.
static func units_wanted(price: int, market: int, stock: int) -> int:
	var n := 1
	var more := more_probability(price, market)
	while n < mini(stock, MAX_UNITS) and randf() < more:
		n += 1
	return n


## Relojes que se lleva de media cada cliente que compra (con la vitrina llena).
static func expected_units(price: int, market: int) -> float:
	var more := more_probability(price, market)
	var sum := 0.0
	for i in MAX_UNITS:
		sum += pow(more, i)
	return sum


## Lo que piensan los clientes de un precio: [texto, color].
static func opinion(price: int, market: int) -> Array:
	var r := float(price) / maxf(market, 1.0)
	if r <= 0.8:
		return ["¡Ganga! Se llevan varios", Color(0.4, 1.0, 0.6)]
	if r <= 0.95:
		return ["Buen precio", Color(0.6, 1.0, 0.6)]
	if r <= 1.05:
		return ["Precio justo", Color(0.85, 1.0, 0.7)]
	if r <= 1.2:
		return ["Un poco caro", Color(1.0, 0.85, 0.45)]
	if r <= 1.4:
		return ["Caro: muchos se van", Color(1.0, 0.65, 0.4)]
	return ["Carísimo: casi nadie compra", Color(1.0, 0.45, 0.4)]


## Diferencia con el mercado: "+10 %", "-5 %" o "igual que el mercado".
static func versus(price: int, market: int) -> String:
	var pct := roundi((float(price) / maxf(market, 1.0) - 1.0) * 100.0)
	return "%+d %%" % pct if pct != 0 else "precio de mercado"


static func change_due(paid: int, total: int) -> int:
	return max(paid - total, 0)


## Lo que entrega un cliente que paga en efectivo: el billete más pequeño
## que cubre el total, o múltiplos de 100 € si es más caro que 500 €.
static func cash_offered(total: int) -> int:
	for b in BILLS:
		if b >= total:
			return b
	return int(ceil(total / 10000.0)) * 10000


static func format_money(cents: int) -> String:
	var sign := "-" if cents < 0 else ""
	var a: int = abs(cents)
	return "%s%d,%02d €" % [sign, a / 100, a % 100]


## Convierte "29,90", "29.90" o "29,90 €" a céntimos. Devuelve -1 si no es válido.
static func parse_money(text: String) -> int:
	var t := text.replace("€", "").replace(",", ".").strip_edges()
	if t == "" or not t.is_valid_float():
		return -1
	return roundi(t.to_float() * 100.0)
