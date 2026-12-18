extends Node
## Estado de la partida (autoload "GameState"). Importes en céntimos.
## Progresión: la experiencia sube el nivel; el nivel habilita comprar muebles, equipamiento,
## ampliaciones y licencias de relojes (que además se pagan con dinero).

signal money_changed(money: int)
signal prices_changed
signal box_delivered(watch_id: String, qty: int)
signal xp_changed(xp: int, level: int)
signal level_up(level: int)
signal inventory_changed

const Catalog = preload("res://scripts/core/catalog.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const START_MONEY := 60000
const SAVE_PATH := "user://partida.json"
const SAVE_VERSION := 2
## Experiencia acumulada necesaria para cada nivel (índice 0 = nivel 1).
const LEVEL_XP: Array = [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000, 5000]
const DEFAULT_FURNITURE: Array = [
	{"uid": 1, "type": "case_small", "x": -3.5, "z": -4.55, "rot": 0},
	{"uid": 2, "type": "case_small", "x": -1.0, "z": -4.55, "rot": 0},
]
const LOT_COST := 25000
const XP_BUY_FROM_SELLER := 15
const XP_DETECT_REPLICA := 20
const XP_FIND_DEFECT := 5
const XP_COMPLAINT := -25

var money: int = START_MONEY
var day: int = 1
var xp: int = 0
var prices: Dictionary = {}
var day_stats: Dictionary = {}
var licenses: Array = []
var equipment: Array = []
## Instantánea de los muebles colocados: [{"uid","type","x","z","rot", "stock_id"?, "stock_count"?}]
var furniture: Array = []
var expansion: int = 0
## Cajas sin abrir: [{"id": String, "count": int}]
var boxes: Array = []
## Relojes de segunda mano que tienes (WatchInstance).
var used_inventory: Array = []
## Ventas de réplicas que el cliente descubrirá: [{"name": String, "price": int}]
var complaints: Array = []
var next_uid: int = 3


func _init() -> void:
	reset()


func reset() -> void:
	money = START_MONEY
	day = 1
	xp = 0
	prices = {}
	for w in Catalog.WATCHES:
		prices[w["id"]] = int(w["market"])
	licenses = ["kronel_basic"]
	equipment = []
	furniture = DEFAULT_FURNITURE.duplicate(true)
	expansion = 0
	boxes = []
	used_inventory = []
	complaints = []
	next_uid = 3
	reset_day_stats()


func reset_day_stats() -> void:
	day_stats = {"sales": 0, "revenue": 0, "spent": 0, "lost": 0, "xp": 0}


# ---------- Nivel ----------

func level() -> int:
	var lv := 1
	for i in LEVEL_XP.size():
		if xp >= int(LEVEL_XP[i]):
			lv = i + 1
	return lv


func xp_for_current() -> int:
	return int(LEVEL_XP[level() - 1])


## Experiencia total para el siguiente nivel, o -1 si ya es el máximo.
func xp_for_next() -> int:
	var lv := level()
	return int(LEVEL_XP[lv]) if lv < LEVEL_XP.size() else -1


## Suma (o resta) experiencia. Nunca hace bajar de nivel.
func add_xp(amount: int) -> void:
	var before := level()
	xp = max(xp + amount, xp_for_current())
	day_stats["xp"] += amount
	xp_changed.emit(xp, level())
	if level() > before:
		level_up.emit(level())


static func sale_xp(cents: int) -> int:
	return 10 + cents / 1000


# ---------- Dinero ----------

func spend(cents: int) -> bool:
	if cents < 0 or cents > money:
		return false
	money -= cents
	day_stats["spent"] += cents
	money_changed.emit(money)
	return true


func record_sale(_id: String, cents: int) -> void:
	money += cents
	day_stats["sales"] += 1
	day_stats["revenue"] += cents
	money_changed.emit(money)
	add_xp(sale_xp(cents))


func record_lost() -> void:
	day_stats["lost"] += 1


func profit_today() -> int:
	return int(day_stats["revenue"]) - int(day_stats["spent"])


# ---------- Licencias de relojes ----------

func has_license(id: String) -> bool:
	return licenses.has(id)


func license_error(id: String) -> String:
	var w := Catalog.get_watch(id)
	if w.is_empty():
		return "Modelo desconocido"
	if has_license(id):
		return "Ya tienes esta licencia"
	if level() < int(w["license_level"]):
		return "Requiere nivel %d" % int(w["license_level"])
	if money < int(w["license_cost"]):
		return "Dinero insuficiente"
	return ""


func buy_license(id: String) -> bool:
	if license_error(id) != "":
		return false
	spend(int(Catalog.get_watch(id)["license_cost"]))
	licenses.append(id)
	return true


# ---------- Pedidos ----------

func box_cost(id: String) -> int:
	var w := Catalog.get_watch(id)
	if w.is_empty():
		return -1
	return int(w["cost"]) * int(w["box"])


## Compra cajas. Falla (y no cobra nada) sin licencia o sin dinero suficiente.
func order(id: String, num_boxes: int = 1) -> bool:
	var w := Catalog.get_watch(id)
	if w.is_empty() or num_boxes <= 0 or not has_license(id):
		return false
	if not spend(box_cost(id) * num_boxes):
		return false
	for i in num_boxes:
		box_delivered.emit(id, int(w["box"]))
	return true


func get_price(id: String) -> int:
	return int(prices.get(id, 0))


func set_price(id: String, cents: int) -> void:
	if Catalog.get_watch(id).is_empty():
		return
	prices[id] = max(1, cents)
	prices_changed.emit()


# ---------- Muebles, equipamiento y ampliación (por nivel) ----------

func furniture_count(type: String) -> int:
	var n := 0
	for f in furniture:
		if f["type"] == type:
			n += 1
	return n


func has_workbench() -> bool:
	return furniture_count("workbench") > 0


func furniture_error(type: String) -> String:
	var def := Furn.get_def(type)
	if def.is_empty():
		return "Mueble desconocido"
	if level() < int(def["level"]):
		return "Requiere nivel %d" % int(def["level"])
	if def.has("max") and furniture_count(type) >= int(def["max"]):
		return "Ya tienes el máximo"
	if money < int(def["cost"]):
		return "Dinero insuficiente"
	return ""


func pay_furniture(type: String) -> bool:
	if furniture_error(type) != "":
		return false
	return spend(int(Furn.get_def(type)["cost"]))


func new_uid() -> int:
	next_uid += 1
	return next_uid - 1


func has_equipment(id: String) -> bool:
	return equipment.has(id)


func equipment_error(id: String) -> String:
	var e := Furn.get_equipment(id)
	if e.is_empty():
		return "Equipo desconocido"
	if has_equipment(id):
		return "Ya lo tienes"
	if level() < int(e["level"]):
		return "Requiere nivel %d" % int(e["level"])
	if money < int(e["cost"]):
		return "Dinero insuficiente"
	return ""


func buy_equipment(id: String) -> bool:
	if equipment_error(id) != "":
		return false
	spend(int(Furn.get_equipment(id)["cost"]))
	equipment.append(id)
	return true


## Mejor herramienta de autenticidad: 1 lupa, 2 kit, 3 analizador.
func auth_level() -> int:
	if has_equipment("calibre_analyzer"):
		return 3
	if has_equipment("auth_kit"):
		return 2
	return 1


func expansion_error() -> String:
	if expansion >= Furn.EXPANSIONS.size():
		return "Ya tienes todas las ampliaciones"
	var e: Dictionary = Furn.EXPANSIONS[expansion]
	if level() < int(e["level"]):
		return "Requiere nivel %d" % int(e["level"])
	if money < int(e["cost"]):
		return "Dinero insuficiente"
	return ""


func buy_expansion() -> bool:
	if expansion_error() != "":
		return false
	spend(int(Furn.EXPANSIONS[expansion]["cost"]))
	expansion += 1
	return true


# ---------- Relojes usados ----------

func lot_error() -> String:
	if not has_workbench():
		return "Necesitas un banco de relojero"
	if money < LOT_COST:
		return "Dinero insuficiente"
	return ""


## Lote sorpresa del proveedor: un reloj usado original (puede traer defectos ocultos).
func buy_lot(seed_value: int) -> WatchInstance:
	if lot_error() != "" or not spend(LOT_COST):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := SellerFactory.used_watch(rng, 0.6)
	add_used_watch(w)
	return w


func add_used_watch(w: WatchInstance) -> void:
	if w.list_price <= 0:
		w.list_price = max(100, Valuation.estimate(w))
	w.location = "storage"
	if not used_inventory.has(w):
		used_inventory.append(w)
	inventory_changed.emit()


func remove_used_watch(w: WatchInstance) -> void:
	used_inventory.erase(w)
	w.location = "sold"
	inventory_changed.emit()


## Relojes que se pueden llevar al banco o poner en una vitrina.
func storage_watches() -> Array:
	return used_inventory.filter(func(w): return w.location == "storage" or w.location == "bench")


## Aplica las reclamaciones pendientes. Devuelve los mensajes para el jugador.
func process_complaints() -> Array:
	var out: Array = []
	for c in complaints:
		var refund: int = min(int(c["price"]), money)
		money -= refund
		add_xp(XP_COMPLAINT)
		out.append("Un cliente devolvió el %s: era una réplica. Le devuelves %s." % [c["name"], "%d,%02d €" % [refund / 100, refund % 100]])
	complaints.clear()
	if not out.is_empty():
		money_changed.emit(money)
	return out


func next_day() -> void:
	day += 1
	reset_day_stats()


# ---------- Guardado ----------

func to_dict() -> Dictionary:
	var used: Array = []
	for w in used_inventory:
		used.append(WatchSerializer.to_dict(w))
	return {"version": SAVE_VERSION, "money": money, "day": day, "xp": xp, "prices": prices,
		"licenses": licenses, "equipment": equipment, "furniture": furniture,
		"expansion": expansion, "boxes": boxes, "used": used, "complaints": complaints,
		"next_uid": next_uid}


func save_game(path: String = SAVE_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


## Carga la partida. Si no existe o está dañada, deja una partida nueva y devuelve false.
func load_game(path: String = SAVE_PATH) -> bool:
	reset()
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	money = max(0, _to_int(data.get("money"), START_MONEY))
	day = max(1, _to_int(data.get("day"), 1))
	var p = data.get("prices", {})
	if typeof(p) == TYPE_DICTIONARY:
		for key in p:
			var id := str(key)
			if not Catalog.get_watch(id).is_empty():
				prices[id] = max(1, _to_int(p[key], get_price(id)))
	boxes = _clean_boxes(data.get("boxes", []))
	if _to_int(data.get("version"), 1) >= 2:
		xp = max(0, _to_int(data.get("xp"), 0))
		licenses = _clean_ids(data.get("licenses", []), func(id): return not Catalog.get_watch(id).is_empty())
		if not licenses.has("kronel_basic"):
			licenses.append("kronel_basic")
		equipment = _clean_ids(data.get("equipment", []), func(id): return not Furn.get_equipment(id).is_empty())
		expansion = clampi(_to_int(data.get("expansion"), 0), 0, Furn.EXPANSIONS.size())
		furniture = _clean_furniture(data.get("furniture", []))
		next_uid = max(_to_int(data.get("next_uid"), 3), 3)
		for f in furniture:
			next_uid = max(next_uid, int(f["uid"]) + 1)
		var used = data.get("used", [])
		if typeof(used) == TYPE_ARRAY:
			for d in used:
				var w := WatchSerializer.from_dict(d)
				if w and w.location != "sold":
					used_inventory.append(w)
		var comp = data.get("complaints", [])
		if typeof(comp) == TYPE_ARRAY:
			for c in comp:
				if typeof(c) == TYPE_DICTIONARY:
					complaints.append({"name": str(c.get("name", "reloj")), "price": max(0, _to_int(c.get("price"), 0))})
	money_changed.emit(money)
	prices_changed.emit()
	xp_changed.emit(xp, level())
	return true


static func _to_int(v, fallback: int) -> int:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return int(v)
	return fallback


static func _to_float(v, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v)
	return fallback


static func _clean_ids(raw, valid: Callable) -> Array:
	var out: Array = []
	if typeof(raw) == TYPE_ARRAY:
		for v in raw:
			var id := str(v)
			if valid.call(id) and not out.has(id):
				out.append(id)
	return out


static func _clean_boxes(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) == TYPE_DICTIONARY:
			var id := str(e.get("id", ""))
			var c := _to_int(e.get("count"), 0)
			if not Catalog.get_watch(id).is_empty() and c > 0:
				out.append({"id": id, "count": c})
	return out


static func _clean_furniture(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return DEFAULT_FURNITURE.duplicate(true)
	var seen := {}
	for e in raw:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var type := str(e.get("type", ""))
		var def := Furn.get_def(type)
		var uid := _to_int(e.get("uid"), -1)
		if def.is_empty() or uid <= 0 or seen.has(uid):
			continue
		seen[uid] = true
		var entry := {"uid": uid, "type": type,
			"x": clampf(_to_float(e.get("x"), 0.0), -6.0, 6.0),
			"z": clampf(_to_float(e.get("z"), 0.0), -16.0, 5.0),
			"rot": posmod(_to_int(e.get("rot"), 0), 4)}
		var sid := str(e.get("stock_id", ""))
		var sc := _to_int(e.get("stock_count"), 0)
		if def["kind"] == "case" and not Catalog.get_watch(sid).is_empty() and sc > 0:
			entry["stock_id"] = sid
			entry["stock_count"] = min(sc, int(def.get("capacity", 4)))
		out.append(entry)
	return out
