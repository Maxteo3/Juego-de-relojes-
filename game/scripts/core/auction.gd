extends RefCounted
## Subasta de relojes usados: día por medio, desde el nivel 18.
## Cada lote sale por debajo de lo que parece valer y otros compradores pujan contra ti. Cada rival tiene
## un límite que no dice, pero duda cuando se acerca. Aquí están solo las reglas (sin pantalla).

const MIN_LEVEL := 18
const EVERY := 2
const NOBODY := -2
const PLAYER := -1
## Segundos sin pujas hasta "a la una", "a las dos" y "adjudicado".
const CALLS := [2.8, 4.3, 5.8]
const HARD_STEPS := 4  ## una puja fuerte sube esto de golpe
const REPLICA_CHANCE := 0.15
const DEFECT_CHANCE := 0.4

## low/high: hasta dónde llega, según lo que parece valer. pace: cuánto tarda en contestar.
## nerve: cuánto resiste una puja fuerte. rare: lo que añade si es una edición especial.
const RIVALS := [
	{"name": "Don Aurelio", "person": "persona_hombre_04", "note": "Coleccionista: se vuelve loco con las ediciones especiales", "low": 0.8, "high": 1.0, "pace": 1.6, "nerve": 0.8, "rare": 0.2},
	{"name": "Vera", "person": "persona_mujer_09", "note": "Revendedora: rápida, pero no paga de más", "low": 0.62, "high": 0.85, "pace": 0.8, "nerve": 0.6, "rare": 0.0},
	{"name": "Nico", "person": "persona_hombre_08", "note": "Impulsivo: nunca se sabe hasta dónde llega", "low": 0.5, "high": 1.15, "pace": 0.9, "nerve": 0.35, "rare": 0.05},
	{"name": "Señora Ferrán", "person": "persona_mujer_04", "note": "Prudente: una puja fuerte la asusta", "low": 0.72, "high": 0.95, "pace": 2.1, "nerve": 0.15, "rare": 0.05},
	{"name": "El Suizo", "person": "persona_hombre_07", "note": "Experto: paga bien y no se inmuta", "low": 0.85, "high": 1.08, "pace": 1.9, "nerve": 0.95, "rare": 0.1},
]

## Lote en juego.
var watch: WatchInstance
var price := 0
var step := 0
var leader := NOBODY
var bids := 0
var call := 0  ## cuántas veces avisó el subastador (0..2)
var over := false
var rivals: Array = []  ## [{"who": índice en RIVALS, "limit", "wait", "out"}]
var rng := RandomNumberGenerator.new()
var _quiet := 0.0


static func is_day(day: int) -> bool:
	return day % EVERY == 1


static func days_left(day: int) -> int:
	return 0 if is_day(day) else 1


static func lot_count(level: int) -> int:
	return 3 if level < 44 else (4 if level < 66 else 5)


static func looks(auth_level: int) -> int:
	return auth_level


static func rival_count(level: int) -> int:
	return 2 if level < 35 else (3 if level < 60 else 4)


## Los lotes del día. Con la misma semilla salen siempre los mismos.
static func make_lots(seed_value: int, level: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var out: Array = []
	for i in lot_count(level):
		var w := SellerFactory.used_watch(r, DEFECT_CHANCE, level)
		w.uid = "subasta-%d-%d" % [seed_value, i]
		# El último lote es siempre el bueno.
		if i == lot_count(level) - 1 or r.randf() < 0.25:
			var top := 1 if level < 35 else (2 if level < 55 else 3)
			w.edition = r.randi_range(maxi(1, top - 1), top)
		if r.randf() < REPLICA_CHANCE:
			w.authenticity = [WatchInstance.Auth.REPLICA_CRUDE, WatchInstance.Auth.REPLICA_GOOD, WatchInstance.Auth.REPLICA_GOOD,
				WatchInstance.Auth.REPLICA_PERFECT][r.randi_range(0, 3)]
		out.append(w)
	return out


static func bid_step(value: int) -> int:
	for s in [500, 1000, 2000, 2500, 5000, 10000, 20000]:
		if value * 0.045 <= s:
			return s
	return 25000


## Cuánto falta para que caiga el martillo: 0 recién pujaron, 1 adjudicado.
func silence() -> float:
	return clampf(_quiet / float(CALLS[-1]), 0.0, 1.0)


## Pone un lote en juego.
func start(w: WatchInstance, level: int, seed_value: int) -> void:
	watch = w
	rng.seed = seed_value
	var value := Valuation.estimate(w)
	step = bid_step(value)
	price = maxi(step, int(value * 0.35 / step) * step)
	leader = NOBODY
	bids = 0
	call = 0
	over = false
	_quiet = 0.0
	rivals = []
	var pool := range(RIVALS.size() if level >= 35 else RIVALS.size() - 1)
	# Hay lotes que pasan desapercibidos (gangas) y otros que se disparan.
	var interest := rng.randf_range(0.65, 1.2)
	for i in rival_count(level):
		var who: int = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var d: Dictionary = RIVALS[who]
		var k := rng.randf_range(d["low"], d["high"]) + (float(d["rare"]) if w.edition > 0 else 0.0)
		rivals.append({"who": who, "limit": int(value * k * interest), "wait": _reaction(d) + 0.8, "out": false})


## Lo que cuesta la próxima puja (la primera es el precio de salida).
func next_price(hard := false) -> int:
	return price + (step * (HARD_STEPS if hard else 1) if leader != NOBODY else (step * (HARD_STEPS - 1) if hard else 0))


func can_bid(money: int, hard := false) -> bool:
	return not over and leader != PLAYER and money >= next_price(hard)


## Tu puja. Con `hard` subes de golpe y algún rival puede asustarse.
func bid(money: int, hard := false) -> bool:
	if not can_bid(money, hard):
		return false
	_place(PLAYER, next_price(hard))
	if hard:
		for r in rivals:
			if rng.randf() > float(RIVALS[r["who"]]["nerve"]):
				r["limit"] = int(r["limit"] * rng.randf_range(0.8, 0.95))
	_check_out()
	return true


## Avanza el tiempo. Devuelve lo que pasó: [{"type": "bid"|"out"|"call"|"end", "who"?, "n"?}].
func advance(delta: float) -> Array:
	var ev: Array = []
	if over:
		return ev
	_quiet += delta
	for i in rivals.size():
		var r: Dictionary = rivals[i]
		if r["out"] or leader == i:
			continue
		if next_price() > int(r["limit"]):
			r["out"] = true
			ev.append({"type": "out", "who": i})
			continue
		r["wait"] = float(r["wait"]) - delta
		if float(r["wait"]) <= 0.0:
			_place(i, next_price())
			ev.append({"type": "bid", "who": i})
			break
	var n := 0
	for c in CALLS:
		if _quiet >= float(c):
			n += 1
	if n > call:
		call = n
		if n >= CALLS.size():
			over = true
			ev.append({"type": "end"})
		else:
			ev.append({"type": "call", "n": n})
	return ev


## 0 tranquilo, 1 lo piensa, 2 duda mucho, 3 se retiró: es la pista para leerlos.
func mood(i: int) -> int:
	var r: Dictionary = rivals[i]
	if r["out"]:
		return 3
	var left := float(int(r["limit"]) - price) / float(step)
	return 2 if left < 2.0 else (1 if left < 5.0 else 0)


func _place(who: int, amount: int) -> void:
	price = amount
	leader = who
	bids += 1
	call = 0
	_quiet = 0.0
	for i in rivals.size():
		if i != who:
			var hesitate: float = [1.0, 1.35, 1.9, 1.0][mood(i)]
			rivals[i]["wait"] = _reaction(RIVALS[rivals[i]["who"]]) * hesitate


func _reaction(d: Dictionary) -> float:
	return minf(float(d["pace"]) * rng.randf_range(0.6, 1.4), CALLS[1])


func _check_out() -> void:
	for i in rivals.size():
		if leader != i and next_price() > int(rivals[i]["limit"]):
			rivals[i]["wait"] = minf(float(rivals[i]["wait"]), 0.6)
