class_name Valuation
extends RefCounted
## Precio estimado de un reloj (céntimos).
## apparent = lo que se ve: no cuenta defectos ni réplicas que aún no se han descubierto.

const REPLICA_FACTOR := 0.12
const REGULATED_BONUS := 0.15  ## lo que suma una marcha perfecta


static func estimate(w: WatchInstance, reputation: float = 50.0, apparent: bool = true) -> int:
	if not w.is_complete():
		return parts_value(w, apparent)
	var replica_k := REPLICA_FACTOR if _counts_as_replica(w, apparent) else 1.0
	var v: float = float(w.model.mint_value) * WatchInstance.EDITION_VALUE[w.edition]
	v *= lerpf(0.2, 1.0, pow(w.average_quality(apparent), 1.5))
	v *= lerpf(0.6, 1.0, w.originality())
	if w.originality() >= 1.0:  # los coleccionistas pagan de más por un raro con todo lo suyo
		v *= 1.0 + float(Rarity.tier(w.model.id)["bonus"])
	var mv := w.part(&"movement")
	if mv:
		v *= lerpf(0.8, 1.0, mv.condition.lubrication / 100.0)
	if not w.is_running():
		v *= 0.35
	if w.regulated:
		v *= 1.0 + REGULATED_BONUS * w.precision
	v *= lerpf(0.9, 1.1, clampf(reputation, 0.0, 100.0) / 100.0)
	return int(v * replica_k)


## Valor de las piezas sueltas (reloj incompleto).
static func parts_value(w: WatchInstance, apparent: bool = true) -> int:
	var total := 0.0
	for p in w.parts.values() + w.loose.values():
		total += p.def.base_value * p.condition.quality(apparent) * 0.5
	if _counts_as_replica(w, apparent):
		total *= REPLICA_FACTOR
	return int(total)


static func _counts_as_replica(w: WatchInstance, apparent: bool) -> bool:
	return w.is_replica() and (not apparent or w.auth_detected)
