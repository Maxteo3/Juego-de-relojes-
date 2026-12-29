extends RefCounted
## Encargos: un cliente deja su reloj para que se lo arregles, con un plazo y un pago.
## Cada encargo es {"uid", "client", "needs": [ids], "due": día, "pay": céntimos, "xp", "watch"}.
## Con el nivel piden más cosas a la vez y pagan mejor.

const Levels = preload("res://scripts/core/levels.gd")
const MIN_LEVEL := 2
## id -> lo que pide, nivel desde el que aparece, pago (céntimos) y XP de base.
const NEEDS := {
	"run": {"name": "Que vuelva a andar", "level": 2, "pay": 2500, "xp": 25},
	"shine": {"name": "Caja y bisel limpios y pulidos", "level": 2, "pay": 2000, "xp": 20},
	"defect": {"name": "Cambiar la pieza rota", "level": 3, "pay": 4000, "xp": 25},
	"rate": {"name": "Ajustar la marcha", "level": 4, "pay": 4000, "xp": 30},
	"deep": {"name": "Limpieza completa, pieza por pieza", "level": 13, "pay": 5000, "xp": 40},
	"original": {"name": "Solo recambios originales", "level": 23, "pay": 2500, "xp": 15},
}
const CLIENTS := ["Marta", "Julián", "Inés", "Ramiro", "Carmen", "Bruno", "Lidia", "Tomás", "Elena",
	"Gastón", "Nora", "Hugo", "Paula", "Iván", "Rosa", "Darío"]
const LATE_XP := -20
const CLEAN_LIMIT := 5.0
const SHINE_LIMIT := 95.0


## Cuántas cosas pide como mucho un encargo de este nivel.
static func max_needs(level: int) -> int:
	return 1 if level < 8 else (2 if level < 31 else (3 if level < 63 else 4))


## Cuántos encargos se pueden tener a la vez.
static func max_active(level: int) -> int:
	return 2 if level < 23 else (3 if level < 56 else (4 if level < 81 else 5))


## `gear`: {"timegrapher": bool, "school": bool} (lo que tiene la tienda).
static func create(rng: RandomNumberGenerator, level: int, day: int, gear := {}) -> Dictionary:
	var pool: Array = []
	for id in NEEDS:
		if int(NEEDS[id]["level"]) <= level and id != "original" and (id != "rate" or gear.get("timegrapher", false)):
			pool.append(id)
	var top := mini(max_needs(level), pool.size())
	var n := rng.randi_range(maxi(1, top - 1), top)
	var needs: Array = []
	while needs.size() < n and not pool.is_empty():
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		needs.append(id)
		# La limpieza completa ya incluye la caja: no se piden las dos.
		if id == "deep":
			pool.erase("shine")
		elif id == "shine":
			pool.erase("deep")
	if needs.has("defect") and level >= int(NEEDS["original"]["level"]) and rng.randf() < 0.5:
		needs.append("original")
	var w := SellerFactory.used_watch(rng, 1.0 if needs.has("defect") else 0.0, level)
	var mv := w.part(&"movement")
	if mv:
		mv.condition.lubrication = rng.randf_range(0.0, 8.0) if needs.has("run") else rng.randf_range(35.0, 70.0)
	w.uid = "encargo-%d" % rng.randi()
	var pay := 0.0
	var xp := 0.0
	for id in needs:
		pay += NEEDS[id]["pay"]
		xp += NEEDS[id]["xp"]
	if needs.has("deep"):  # cuantas más piezas, más trabajo
		pay += 100.0 * maxi(0, w.model.slots.size() - 9)
	pay *= (1.0 + 0.06 * Levels.stage(level)) * float(Rarity.tier(w.model.id)["job"])
	xp *= 1.0 + 0.15 * (Levels.stage(level) - 1.0)
	if gear.get("school", false):
		pay *= 1.25
	# El recambio lo pone la tienda: va incluido en el pago.
	for p in w.parts.values():
		if p.condition.is_broken():
			pay += p.def.base_value * 1.1
	return {"uid": w.uid, "client": CLIENTS[rng.randi_range(0, CLIENTS.size() - 1)], "needs": needs,
		"due": day + needs.size() + 1, "pay": int(round(pay / 500.0)) * 500, "xp": roundi(xp), "watch": w}


static func need_name(id: String) -> String:
	return NEEDS[id]["name"] if NEEDS.has(id) else id


## ¿Está hecho lo que pide `id`?
static func need_done(w: WatchInstance, id: String) -> bool:
	var all: Array = w.parts.values() + w.loose.values()
	match id:
		"run":
			return w.is_running()
		"shine":
			for slot in [&"case", &"bezel"]:
				var p := w.part(slot)
				if p and (p.condition.dirt > CLEAN_LIMIT or (p.def.allowed_actions.has(&"polish") and p.condition.polish < SHINE_LIMIT)):
					return false
			return true
		"defect":
			return all.all(func(p): return not p.condition.is_broken())
		"rate":
			return w.regulated
		"deep":
			return all.all(func(p): return p.condition.dirt <= CLEAN_LIMIT)
		"original":
			return all.all(func(p): return p.condition.is_original)
	return true


## Lo que falta para poder entregarlo ([] = listo).
static func missing(job: Dictionary) -> Array:
	var w: WatchInstance = job["watch"]
	var out: Array = []
	for id in job["needs"]:
		if not need_done(w, id):
			out.append(need_name(id))
	if not w.is_complete():
		out.append("Montar todas las piezas")
	elif not w.is_running() and not job["needs"].has("run"):
		out.append("Que ande")
	return out


static func to_dict(job: Dictionary) -> Dictionary:
	var d := job.duplicate()
	d["watch"] = WatchSerializer.to_dict(job["watch"])
	return d


## Devuelve {} si los datos guardados no valen.
static func from_dict(d) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var w := WatchSerializer.from_dict(d.get("watch"))
	var raw = d.get("needs", [])
	if w == null or typeof(raw) != TYPE_ARRAY:
		return {}
	var needs := raw.map(func(n): return str(n)).filter(func(n): return NEEDS.has(n)) as Array
	if needs.is_empty():
		return {}
	return {"uid": w.uid, "client": str(d.get("client", "Cliente")), "needs": needs, "due": _int(d.get("due"), 1),
		"pay": clampi(_int(d.get("pay"), 0), 0, 10000000), "xp": clampi(_int(d.get("xp"), 0), 0, 5000), "watch": w}


static func _int(v, fallback: int) -> int:
	return int(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback
