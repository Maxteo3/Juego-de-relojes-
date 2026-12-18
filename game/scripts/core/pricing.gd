extends RefCounted
## Reglas de precio y dinero. Todo en céntimos enteros.

const BILLS: Array = [500, 1000, 2000, 5000, 10000, 20000, 50000]


## Probabilidad de que un cliente compre según precio / precio de mercado.
## Ratio <= 1.0 -> 0.95, ratio >= 1.5 -> 0.0, lineal entre medias.
static func buy_probability(price: int, market: int) -> float:
	if market <= 0 or price <= 0:
		return 0.0
	var ratio := float(price) / float(market)
	if ratio <= 1.0:
		return 0.95
	if ratio >= 1.5:
		return 0.0
	return 0.95 * (1.5 - ratio) / 0.5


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
