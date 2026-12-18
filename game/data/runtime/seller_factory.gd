class_name SellerFactory
extends RefCounted
## Relojes de segunda mano: los que traen los particulares y los lotes del proveedor.

const MODELS := [
	"res://data/watches/diver_1968.tres",
	"res://data/watches/dress_1975.tres",
	"res://data/watches/field_1962.tres",
]
const REPLICA_CHANCE := 0.35


static func random_model(rng: RandomNumberGenerator) -> WatchModel:
	return load(MODELS[rng.randi_range(0, MODELS.size() - 1)])


static func used_watch(rng: RandomNumberGenerator, defect_chance := 0.5) -> WatchInstance:
	return WatchFactory.create(random_model(rng), rng.randi(), defect_chance)


## Particular que quiere vender: puede traer una réplica que hace pasar por original.
## Devuelve {"watch": WatchInstance, "asking": int}.
static func create_offer(rng: RandomNumberGenerator) -> Dictionary:
	var w := used_watch(rng, 0.5)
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
