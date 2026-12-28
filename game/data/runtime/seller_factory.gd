class_name SellerFactory
extends RefCounted
## Relojes de segunda mano: los que traen los particulares y los lotes del proveedor.

const MODELS := [
	"res://data/watches/diver_1968.tres",
	"res://data/watches/dress_1975.tres",
	"res://data/watches/field_1962.tres",
]
const REPLICA_CHANCE := 0.35
const Catalog = preload("res://scripts/core/catalog.gd")

static var _loaded := {}


## Los que pueden aparecer usados con este nivel: los antiguos siempre, y los de marca cuando ya se
## puede sacar su licencia. `min_value`: nada que valga menos que eso.
static func pool(level := 1, min_value := 0) -> Array:
	var out := MODELS.duplicate()
	for id in WatchDisplay.FULL_WATCHES:
		var w := Catalog.get_watch(id)
		if level >= int(w["license_level"]) and int(w["market"]) >= min_value:
			out.append("res://data/watches/%s.tres" % id)
	return out


## Uno al azar: cuanto más raro, menos sale.
static func random_model(rng: RandomNumberGenerator, level := 1, min_value := 0) -> WatchModel:
	var from := pool(level, min_value)
	var total := 0.0
	for p: String in from:
		total += Rarity.tier(p.get_file().get_basename())["weight"]
	var pick := rng.randf() * total
	for p: String in from:
		pick -= Rarity.tier(p.get_file().get_basename())["weight"]
		if pick < 0.0:
			return _model(p)
	return _model(from[-1])


## Una ficha con sus piezas son 17 archivos: se lee una vez y se queda en memoria.
static func _model(path: String) -> WatchModel:
	if not _loaded.has(path):
		_loaded[path] = load(path)
	return _loaded[path]


static func used_watch(rng: RandomNumberGenerator, defect_chance := 0.5, level := 1, min_value := 0) -> WatchInstance:
	return WatchFactory.create(random_model(rng, level, min_value), rng.randi(), defect_chance)


## Particular que quiere vender: puede traer una réplica que hace pasar por original.
## Devuelve {"watch": WatchInstance, "asking": int}.
static func create_offer(rng: RandomNumberGenerator, level := 1) -> Dictionary:
	var w := used_watch(rng, 0.5, level)
	if rng.randf() < REPLICA_CHANCE:
		var r := rng.randf()
		w.authenticity = WatchInstance.Auth.REPLICA_CRUDE if r < 0.45 else (
			WatchInstance.Auth.REPLICA_GOOD if r < 0.8 else WatchInstance.Auth.REPLICA_PERFECT)
	var apparent := Valuation.estimate(w, 50.0, true)
	var k := rng.randf_range(0.45, 0.85) if not w.is_replica() else rng.randf_range(0.55, 0.9)
	var asking: int = max(1000, int(round(apparent * k / 500.0)) * 500)
	return {"watch": w, "asking": asking}


## Respuesta a una contraoferta. Devuelve la probabilidad de aceptarla.
static func accept_chance(offer: int, asking: int) -> float:
	if asking <= 0:
		return 1.0
	var ratio := float(offer) / float(asking)
	return clampf((ratio - 0.6) / 0.35, 0.0, 1.0) * 0.9
