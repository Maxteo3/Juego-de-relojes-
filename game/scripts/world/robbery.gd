extends RefCounted
## Robos nocturnos: qué se llevan los ladrones. Entran al salón, así que lo que hay en la caja
## fuerte y en el almacén está a salvo.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const MIN_LEVEL := 3
const CHANCE := 0.12     ## por noche
const REST_DAYS := 3     ## días de respiro después de un robo
const CASH := Vector2(0.08, 0.2)  ## parte del dinero que se llevan


static func possible() -> bool:
	return GameState.level() >= MIN_LEVEL and GameState.day - GameState.last_robbery >= REST_DAYS


## Roba en `store` (main.gd). Devuelve lo que falta, línea por línea ([] = no había nada que llevarse).
static func run(store, rng: RandomNumberGenerator) -> Array:
	var kinds: Array = []
	if GameState.money >= 1000:
		kinds.append("cash")
	var cases: Array = store.cases().filter(func(c): return c.count > 0)
	if not cases.is_empty():
		kinds.append("case")
	var drawer := GameState.drawer_watches()
	if not drawer.is_empty():
		kinds.append("drawer")
	var street: Array = store._loose_boxes().filter(func(b): return b.is_stock() and b.resting().z > 5.0)
	if not street.is_empty():
		kinds.append("street")
	var out: Array = []
	for n in mini(kinds.size(), rng.randi_range(1, 2)):
		var kind: String = kinds.pop_at(rng.randi() % kinds.size())
		match kind:
			"cash":
				var cents := roundi(GameState.money * rng.randf_range(CASH.x, CASH.y))
				GameState.lose_money(cents)
				out.append("%s de la caja registradora" % Pricing.format_money(cents))
			"case":
				var c = cases[rng.randi() % cases.size()]
				var id: String = c.watch_id
				var qty := mini(c.count, rng.randi_range(1, 3))
				c.set_stock(id, c.count - qty)
				out.append("%d × %s de una vitrina" % [qty, Catalog.get_watch(id)["name"]])
			"drawer":
				var w: WatchInstance = drawer[rng.randi() % drawer.size()]
				out.append("%s del cajón del mostrador (valía unos %s)" % [w.display_name(), Pricing.format_money(Valuation.estimate(w))])
				GameState.remove_used_watch(w)
				store.watch_gone(w)
			"street":
				var b = street[rng.randi() % street.size()]
				out.append("Una caja de %s que estaba en la vereda (%d relojes)" % [Catalog.get_watch(b.watch_id)["name"], b.count])
				b.free()
				store.settle_boxes()
	if not out.is_empty():
		GameState.last_robbery = GameState.day
	return out
