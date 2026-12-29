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
signal staff_changed
signal design_changed  ## remodelación o nombre de la tienda

const Catalog = preload("res://scripts/core/catalog.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Jobs = preload("res://scripts/core/jobs.gd")
const Staff = preload("res://scripts/core/staff.gd")
const Decor = preload("res://scripts/core/decor.gd")
const Auction = preload("res://scripts/core/auction.gd")
const START_MONEY := 60000
const SAVE_PATH := "user://partida.json"
## 6: une la versión 4 con 85 niveles y las 4 y 5 con ampliaciones a lo ancho (ver load_game).
const SAVE_VERSION := 6
const Levels = preload("res://scripts/core/levels.gd")
const LEVEL_XP: Array = Levels.XP
const GATES: Array = Levels.GATES
const DEFAULT_FURNITURE: Array = [
	{"uid": 1, "type": "case_small", "x": -3.5, "z": -2.0, "rot": 0},
	{"uid": 2, "type": "case_small", "x": -1.0, "z": -2.0, "rot": 0},
]
const LOT_COST := 25000
const LOT_MIN_VALUE := 40000  ## en un lote no vienen relojes más baratos que esto
const XP_BUY_FROM_SELLER := 15
const XP_DETECT_REPLICA := 20
const XP_FIND_DEFECT := 5
const XP_COMPLAINT := -25
const XP_FALSE_ALARM := -10  ## acusar de copia a un original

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
## Mejora de la caja fuerte (índice en Furn.SAFES).
var safe_level: int = 0
## Instalaciones abiertas (ids de Furn.ROOMS).
var rooms: Array = []
## Relojes usados que están en la caja fuerte (sus uid); los demás, en el cajón del mostrador.
var vault: Array = []
var last_robbery := -99  ## día del último robo
## Cajas sin abrir: [{"id", "count"}] y dónde están: "shelf" (hueco del almacén) o "x", "y", "z", "rot"
## (sin nada de eso, en la zona de entrega).
var boxes: Array = []
## Relojes de segunda mano que tienes (WatchInstance).
var used_inventory: Array = []
## Ventas de réplicas que el cliente descubrirá: [{"name": String, "price": int}]
var complaints: Array = []
var next_uid: int = 3
## Encargos aceptados (ver jobs.gd). Sus relojes no son tuyos: no están en `used_inventory`.
var jobs: Array = []
## Contratados (ver staff.gd): [{"id": String, "role": String}], uno por puesto (dos cajeros con la segunda caja).
var staff: Array = []
## Aspecto de la tienda (ver decor.gd), estilos pagados ("tipo:id") y nombre del cartel.
var design: Dictionary = {}
var styles: Array = []
var store_name := Decor.DEFAULT_NAME
## Subasta de hoy: {"day", "seed", "level", "next": próximo lote, "seen": [lotes revisados], "lots"} ({} = sin preparar).
var auction: Dictionary = {}

## Modos del banco: relojes que ya conoces, mejores tiempos, premios cobrados y tus creaciones.
var collection: Array = []
var records: Dictionary = {}
var rewards: Array = []
var creations: Array = []  ## [{"name", "watch"}]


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
	safe_level = 0
	rooms = []
	vault = []
	last_robbery = -99
	boxes = []
	used_inventory = []
	complaints = []
	jobs = []
	staff = []
	design = Decor.DEFAULT.duplicate()
	styles = []
	store_name = Decor.DEFAULT_NAME
	auction = {}
	collection = []
	records = {}
	rewards = []
	creations = []
	next_uid = 3
	reset_day_stats()


func reset_day_stats() -> void:
	day_stats = {"sales": 0, "revenue": 0, "spent": 0, "lost": 0, "lost_price": 0, "xp": 0, "jobs": 0}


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


## Lo que enseña una venta: más si el reloj es raro.
static func sale_xp(cents: int, id := "") -> int:
	return roundi((10 + cents / 1000) * float(Rarity.tier(id)["xp"]))


# ---------- Dinero ----------

func spend(cents: int) -> bool:
	if cents < 0 or cents > money:
		return false
	money -= cents
	day_stats["spent"] += cents
	money_changed.emit(money)
	return true


func earn(cents: int) -> void:
	money += cents
	day_stats["revenue"] += cents
	money_changed.emit(money)


func record_sale(id: String, cents: int) -> void:
	money += cents
	day_stats["sales"] += 1
	day_stats["revenue"] += cents
	money_changed.emit(money)
	add_xp(sale_xp(cents, id))


## `by_price`: se fue porque le pareció caro.
func record_lost(by_price := false) -> void:
	day_stats["lost"] += 1
	if by_price:
		day_stats["lost_price"] += 1


func profit_today() -> int:
	return int(day_stats["revenue"]) - int(day_stats["spent"])


# ---------- Licencias de relojes ----------

func has_license(id: String) -> bool:
	return licenses.has(id)


## Un reloj entra en tu colección con su licencia o cuando pasa uno por tus manos.
func in_collection(id: String) -> bool:
	return licenses.has(id) or collection.has(id)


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
	var full := int(w["cost"]) * int(w["box"])
	if has_equipment("wholesale_gold"):
		return int(full * 0.85)
	return int(full * 0.9) if has_equipment("wholesale") else full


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


## Los que están guardados en cajas.
func packed_count(type: String) -> int:
	return get_tree().get_nodes_in_group("furniture_boxes").filter(func(b): return b.type == type).size() if is_inside_tree() else 0


## Devuelven el dinero de un mueble.
func refund(cents: int) -> void:
	money += cents
	day_stats["spent"] -= cents
	money_changed.emit(money)


func has_workbench() -> bool:
	return furniture_count("workbench") > 0


func has_auth_station() -> bool:
	return furniture_count("auth_station") > 0


func furniture_error(type: String) -> String:
	var def := Furn.get_def(type)
	if def.is_empty():
		return "Mueble desconocido"
	if level() < int(def["level"]):
		return "Requiere nivel %d" % int(def["level"])
	if def.has("max") and furniture_count(type) + packed_count(type) >= int(def["max"]):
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


## Hasta qué pruebas del puesto de autenticidad llega tu equipo: 1 las básicas, 2 kit, 3 analizador.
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


# ---------- Instalaciones clausuradas ----------

func has_room(id: String) -> bool:
	return rooms.has(id)


func room_error(id: String) -> String:
	var r := Furn.get_room(id)
	if r.is_empty():
		return "Instalación desconocida"
	if has_room(id):
		return "Ya está abierta"
	if expansion < Furn.ROOMS_FROM:
		return "Primero compra la %s" % Furn.EXPANSIONS[Furn.ROOMS_FROM - 1]["name"]
	if level() < int(r["level"]):
		return "Requiere nivel %d" % int(r["level"])
	if money < int(r["cost"]):
		return "Dinero insuficiente"
	return ""


func buy_room(id: String) -> bool:
	if room_error(id) != "":
		return false
	spend(int(Furn.get_room(id)["cost"]))
	rooms.append(id)
	inventory_changed.emit()
	return true


# ---------- Cajón del mostrador y caja fuerte ----------

const DRAWER_SLOTS := 8
const NO_ROOM := "No te queda sitio para más relojes usados: vende alguno, ponlo en una vitrina o consigue más caja fuerte."


func safe_watches() -> Array:
	return storage_watches().filter(func(w): return vault.has(w.uid)) if has_room("office") else []


func drawer_watches() -> Array:
	return storage_watches().filter(func(w): return not vault.has(w.uid)) if has_room("office") else storage_watches()


func drawer_free() -> int:
	return maxi(0, DRAWER_SLOTS - drawer_watches().size())


## Cuántos relojes usados más se pueden comprar (los de las vitrinas no ocupan).
func used_free() -> int:
	return drawer_free() + safe_free()


## Pasa un reloj del cajón a la caja fuerte, o al revés.
func move_watch(w: WatchInstance, to_safe: bool) -> bool:
	if not has_room("office") or vault.has(w.uid) == to_safe or (safe_free() if to_safe else drawer_free()) <= 0:
		return false
	if to_safe:
		vault.append(w.uid)
	else:
		vault.erase(w.uid)
	inventory_changed.emit()
	return true


## Dónde quedó un reloj recién comprado.
func place_name(w: WatchInstance) -> String:
	return "en la caja fuerte de la oficina" if has_room("office") and vault.has(w.uid) else "en el cajón del mostrador"


func safe_def() -> Dictionary:
	return Furn.SAFES[safe_level]


## La mejora siguiente ({} si ya es la más grande).
func next_safe() -> Dictionary:
	return Furn.SAFES[safe_level + 1] if safe_level + 1 < Furn.SAFES.size() else {}


func safe_free() -> int:
	return maxi(0, int(safe_def()["slots"]) - safe_watches().size()) if has_room("office") else 0


func safe_error() -> String:
	if not has_room("office"):
		return "La oficina está clausurada"
	var n := next_safe()
	if n.is_empty():
		return "Ya tienes la más grande"
	if level() < int(n["level"]):
		return "Requiere nivel %d" % int(n["level"])
	if money < int(n["cost"]):
		return "Dinero insuficiente"
	return ""


func upgrade_safe() -> bool:
	if safe_error() != "":
		return false
	spend(int(next_safe()["cost"]))
	safe_level += 1
	inventory_changed.emit()
	return true


# ---------- Relojes usados ----------

func lot_error() -> String:
	if not has_workbench():
		return "Necesitas un banco de relojero"
	if used_free() <= 0:
		return NO_ROOM
	if money < LOT_COST:
		return "Dinero insuficiente"
	return ""


## Lote sorpresa del proveedor: un reloj usado original (puede traer defectos ocultos).
func buy_lot(seed_value: int) -> WatchInstance:
	if lot_error() != "" or not spend(LOT_COST):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := SellerFactory.used_watch(rng, 0.6, level(), LOT_MIN_VALUE)
	add_used_watch(w)
	return w


func add_used_watch(w: WatchInstance) -> void:
	if w.list_price <= 0:
		w.list_price = max(100, Valuation.estimate(w))
	if not used_inventory.has(w) and drawer_free() <= 0 and safe_free() > 0 and not vault.has(w.uid):
		vault.append(w.uid)
	w.location = "storage"
	if not used_inventory.has(w):
		used_inventory.append(w)
	if not collection.has(w.model_key()):
		collection.append(w.model_key())
	inventory_changed.emit()


func remove_used_watch(w: WatchInstance) -> void:
	used_inventory.erase(w)
	vault.erase(w.uid)
	w.location = "sold"
	inventory_changed.emit()


## Relojes que se pueden llevar al banco: los tuyos y los de los encargos.
func bench_watches() -> Array:
	return storage_watches() + jobs.map(func(j): return j["watch"])


## Relojes tuyos que se pueden poner en una vitrina.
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


# ---------- Encargos ----------

func can_take_job() -> bool:
	return level() >= Jobs.MIN_LEVEL and has_workbench() and jobs.size() < Jobs.max_active(level())


func new_job(rng: RandomNumberGenerator) -> Dictionary:
	return Jobs.create(rng, level(), day, {"timegrapher": has_equipment("timegrapher"), "school": has_equipment("school")})


func accept_job(job: Dictionary) -> bool:
	if not can_take_job():
		return false
	jobs.append(job)
	inventory_changed.emit()
	return true


func job_of(w: WatchInstance) -> Dictionary:
	for j in jobs:
		if j["watch"] == w:
			return j
	return {}


## Entrega un encargo terminado: cobra y da experiencia. Devuelve false si falta algo.
func deliver_job(job: Dictionary) -> bool:
	if not jobs.has(job) or not Jobs.missing(job).is_empty():
		return false
	jobs.erase(job)
	money += int(job["pay"])
	day_stats["revenue"] += int(job["pay"])
	day_stats["jobs"] += 1
	money_changed.emit(money)
	inventory_changed.emit()
	add_xp(int(job["xp"]))
	return true


## Encargos fuera de plazo: el cliente se lleva su reloj sin pagar. Devuelve los avisos.
func process_jobs() -> Array:
	var out: Array = []
	for j in jobs.duplicate():
		if day > int(j["due"]):
			jobs.erase(j)
			add_xp(Jobs.LATE_XP)
			out.append("%s se llevó su %s: se pasó el plazo del encargo." % [j["client"], j["watch"].display_name()])
		elif day == int(j["due"]):
			out.append("Hoy vence el encargo de %s." % j["client"])
	if not out.is_empty():
		inventory_changed.emit()
	return out


# ---------- Subastas ----------

## Por qué no se puede entrar hoy a la subasta ("" = se puede).
func auction_error() -> String:
	if level() < Auction.MIN_LEVEL:
		return "Las subastas empiezan en el nivel %d." % Auction.MIN_LEVEL
	if not Auction.is_day(day):
		return "Hoy no hay subasta. La próxima es mañana."
	var a := today_auction()
	if int(a["next"]) >= a["lots"].size():
		return "La subasta de hoy ya terminó. La próxima es pasado mañana."
	return ""


## Prepara (una vez por día) la subasta de hoy. {} si hoy no toca.
func today_auction() -> Dictionary:
	if level() < Auction.MIN_LEVEL or not Auction.is_day(day):
		return {}
	if int(auction.get("day", -1)) != day:
		auction = {"day": day, "seed": randi() % 1000000000, "level": level(), "next": 0, "seen": []}
	if not auction.has("lots"):
		auction["lots"] = Auction.make_lots(auction["seed"], auction["level"])
		for i in auction["seen"]:
			_look_at(auction["lots"][i])
	return auction


func auction_looks_left() -> int:
	return maxi(0, Auction.looks(auth_level()) - today_auction().get("seen", []).size())


## Revisa un lote de cerca: autenticidad (según tus herramientas) y piezas rotas.
func inspect_lot(i: int) -> bool:
	var a := today_auction()
	if a.is_empty() or a["seen"].has(i) or auction_looks_left() <= 0 or i < int(a["next"]) or i >= a["lots"].size():
		return false
	a["seen"].append(i)
	if _look_at(a["lots"][i]):
		add_xp(XP_DETECT_REPLICA)
	return true


func _look_at(w: WatchInstance) -> bool:
	for p in w.parts.values():
		if p.condition.hidden_defect:
			p.condition.revealed = true
			p.condition.apparent_integrity = p.condition.integrity
	return Authenticity.check(w, auth_level())["new"]


## Lo que se sabe de un lote revisado: [texto, color].
func auction_report(w: WatchInstance) -> Array:
	if w.auth_detected:
		return ["Es una réplica: %s." % WatchInstance.AUTH_NAMES[w.authenticity].to_lower(), Color(1, 0.5, 0.4)]
	var auth := "Original confirmado" if w.auth_checked >= 3 else "No se ve nada falso"
	for p in w.parts.values():
		if p.condition.hidden_defect:
			return ["%s, pero tiene un defecto: %s." % [auth, p.condition.defect_note.to_lower()], Color(1, 0.8, 0.5)]
	return ["%s y sin piezas rotas escondidas." % auth, Color(0.6, 1, 0.7)]


## Paga y se lleva el lote. Devuelve la experiencia ganada (0 si no alcanzó el dinero).
func win_lot(w: WatchInstance, cents: int) -> int:
	if not spend(cents):
		return 0
	w.list_price = maxi(cents + 500, Valuation.estimate(w))
	add_used_watch(w)
	var gain := roundi(25 * (1.0 + 0.15 * (Levels.stage(level()) - 1.0)))
	add_xp(gain)
	return gain


func _auction_to_dict() -> Dictionary:
	var d := auction.duplicate()
	d.erase("lots")
	return d


static func _clean_auction(raw, today: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or _to_int(raw.get("day"), -1) != today or typeof(raw.get("seen")) != TYPE_ARRAY:
		return {}
	var lv := clampi(_to_int(raw.get("level"), 1), 1, LEVEL_XP.size())
	var n := Auction.lot_count(lv)
	var seen: Array = []
	for v in raw["seen"]:
		var i := _to_int(v, -1)
		if i >= 0 and i < n and not seen.has(i):
			seen.append(i)
	return {"day": today, "seed": _to_int(raw.get("seed"), 1), "level": lv, "next": clampi(_to_int(raw.get("next"), 0), 0, n), "seen": seen}


# ---------- Ritmo de la tienda (sube con el nivel) ----------

## 0 en el nivel 1 y 1 en el último.
func intensity() -> float:
	return (Levels.stage(level()) - 1.0) / float(GATES.size() - 1)


## Segundos entre un cliente y el siguiente: [mínimo, máximo].
func spawn_interval() -> Vector2:
	var k := 0.7 if has_equipment("ads_big") else (0.8 if has_equipment("ads") else 1.0)
	return Vector2(lerpf(7.0, 3.5, intensity()), lerpf(13.0, 7.0, intensity())) * k


func max_customers() -> int:
	return 4 if level() < 3 else (5 if level() < 15 else 6)


## Lo que un cliente aguanta en la cola (segundos).
func patience() -> float:
	return lerpf(95.0, 60.0, intensity())


## Margen extra de precio que aceptan los clientes por la decoración.
func comfort() -> float:
	var kinds := {}
	for f in furniture:
		if Furn.get_def(f["type"]).get("kind", "") == "decor":
			kinds[f["type"]] = true
	return kinds.size() * Furn.COMFORT


func next_day() -> void:
	day += 1
	reset_day_stats()


# ---------- Empleados ----------

func role_of(id: String) -> String:
	for s in staff:
		if s["id"] == id:
			return s["role"]
	return ""


## Quién ocupa el puesto ("" si está libre).
func staff_in(role: String) -> String:
	for s in staff:
		if s["role"] == role:
			return s["id"]
	return ""


## Todos los que están en ese puesto.
func all_in(role: String) -> Array:
	return staff.filter(func(s): return s["role"] == role).map(func(s): return s["id"])


## Cuántos caben en ese puesto: con la segunda caja, dos cajeros.
func role_seats(role: String) -> int:
	return 2 if role == "cajero" and furniture_count("register2") > 0 else 1


func role_full(role: String) -> bool:
	return all_in(role).size() >= role_seats(role)


func payroll() -> int:
	var total := 0
	for s in staff:
		total += Staff.wage(s["id"])
	return total


func hire_error(id: String, role: String) -> String:
	var p := Staff.person(id)
	if p.is_empty() or not Staff.ROLES.has(role):
		return "No existe"
	if role_of(id) != "":
		return "Ya trabaja aquí"
	if level() < int(p["level"]):
		return "Requiere nivel %d" % int(p["level"])
	if Staff.max_staff(level()) == 0:
		return "Los empleados llegan en el nivel %d" % Staff.SEATS[0]
	if staff.size() >= Staff.max_staff(level()):
		return "Equipo completo para tu nivel"
	if role_full(role):
		return "Puesto ocupado"
	if money < Staff.wage(id):
		return "Dinero insuficiente"
	return ""


## Contrata y paga el primer día.
func hire(id: String, role: String) -> bool:
	if hire_error(id, role) != "":
		return false
	spend(Staff.wage(id))
	staff.append({"id": id, "role": role})
	staff_changed.emit()
	return true


## Cambia de puesto; si estaba ocupado, los dos se lo intercambian.
func assign(id: String, role: String) -> bool:
	var old := role_of(id)
	if old == "" or old == role or not Staff.ROLES.has(role):
		return false
	var other := staff_in(role) if role_full(role) else ""
	for s in staff:
		if s["id"] == other:
			s["role"] = old
		elif s["id"] == id:
			s["role"] = role
	staff_changed.emit()
	return true


func fire(id: String) -> bool:
	if role_of(id) == "":
		return false
	staff = staff.filter(func(s): return s["id"] != id)
	staff_changed.emit()
	return true


## Sueldos del día que empieza. Quien no cobra, se va. Devuelve los avisos.
func pay_wages() -> Array:
	var out: Array = []
	var paid := 0
	for s in staff.duplicate():
		var w := Staff.wage(s["id"])
		if spend(w):
			paid += w
		else:
			out.append("%s se fue: no pudiste pagarle el día." % Staff.person(s["id"])["name"])
			fire(s["id"])
	if paid > 0:
		out.append("Sueldos de hoy: %d,%02d €." % [paid / 100, paid % 100])
	return out


## Dinero perdido (vuelto mal dado); cuenta como gasto y nunca deja la caja en negativo.
func lose_money(cents: int) -> void:
	spend(mini(cents, money))


# ---------- Remodelación ----------

func has_style(kind: String, id: String) -> bool:
	var s := Decor.style(kind, id)
	return not s.is_empty() and (int(s["cost"]) == 0 or styles.has(kind + ":" + id))


func style_error(kind: String, id: String) -> String:
	var s := Decor.style(kind, id)
	if s.is_empty():
		return "Estilo desconocido"
	if has_style(kind, id):
		return ""
	if level() < int(s["level"]):
		return "Requiere nivel %d" % int(s["level"])
	if money < int(s["cost"]):
		return "Dinero insuficiente"
	return ""


## Pone un estilo en la tienda; la primera vez lo paga.
func apply_style(kind: String, id: String) -> bool:
	if style_error(kind, id) != "":
		return false
	if not has_style(kind, id):
		spend(int(Decor.style(kind, id)["cost"]))
		styles.append(kind + ":" + id)
	design[kind] = id
	design_changed.emit()
	return true


func set_sign_color(id: String) -> void:
	if Decor.SIGN_COLORS.has(id):
		design["sign_color"] = id
		design_changed.emit()


## Cambia el nombre de la tienda. Devuelve false si no queda nada escrito.
func set_store_name(text: String) -> bool:
	var n := Decor.clean_name(text)
	if n == "":
		return false
	store_name = n
	design_changed.emit()
	return true


# ---------- Guardado ----------

func to_dict() -> Dictionary:
	var used: Array = []
	for w in used_inventory:
		used.append(WatchSerializer.to_dict(w))
	return {"version": SAVE_VERSION, "money": money, "day": day, "xp": xp, "prices": prices,
		"licenses": licenses, "equipment": equipment, "furniture": furniture,
		"expansion": expansion, "boxes": boxes, "used": used, "complaints": complaints,
		"next_uid": next_uid, "jobs": jobs.map(func(j): return Jobs.to_dict(j)), "staff": staff,
		"design": design, "styles": styles, "store_name": store_name, "auction": _auction_to_dict(), "safe": safe_level, "rooms": rooms, "vault": vault, "last_robbery": last_robbery,
		"collection": collection, "records": records, "rewards": rewards,
		"creations": creations.map(func(c): return {"name": c["name"], "watch": WatchSerializer.to_dict(c["watch"])})}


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
		# Hubo dos versiones 4 distintas: la de los 85 niveles lleva "collection"; la otra, "rooms".
		var version := _to_int(data.get("version"), 1)
		var levels_done: bool = version >= 6 or data.has("collection")
		var store_version: int = 3 if version < 6 and data.has("collection") else version
		if version == 2:
			xp = Levels.convert_xp(xp, Levels.XP_V2)
		elif not levels_done:
			xp = Levels.convert_xp(xp, Levels.XP_V3)
			if typeof(data.get("auction")) == TYPE_DICTIONARY:  # las del día siguen siendo las mismas
				data["auction"]["level"] = GATES[clampi(_to_int(data["auction"].get("level"), 1), 1, GATES.size()) - 1]
		var raw_jobs = data.get("jobs", [])
		if typeof(raw_jobs) == TYPE_ARRAY:
			for d in raw_jobs:
				var j := Jobs.from_dict(d)
				if not j.is_empty():
					jobs.append(j)
		staff = _clean_staff(data.get("staff", []))
		staff = staff.slice(0, Staff.max_staff(level()))
		_load_design(data)
		auction = _clean_auction(data.get("auction"), day)
		licenses = _clean_ids(data.get("licenses", []), func(id): return not Catalog.get_watch(id).is_empty())
		if not licenses.has("kronel_basic"):
			licenses.append("kronel_basic")
		equipment = _clean_ids(data.get("equipment", []), func(id): return not Furn.get_equipment(id).is_empty())
		expansion = clampi(_to_int(data.get("expansion"), 0), 0, Furn.EXPANSIONS.size())
		safe_level = clampi(_to_int(data.get("safe"), 0), 0, Furn.SAFES.size() - 1)
		furniture = _clean_furniture(data.get("furniture", []))
		rooms = _clean_ids(data.get("rooms", []), func(id): return not Furn.get_room(id).is_empty())
		if safe_level > 0 and not data.has("rooms"):  # pagó una caja fuerte cuando la oficina venía con la tienda
			rooms.append("office")
		if store_version < 4:
			_convert_old_store()
		if store_version < 5:
			_widen_old_store()
		for id in all_in("cajero").slice(role_seats("cajero")):  # dos cajeros, solo con dos cajas
			staff = staff.filter(func(s): return s["id"] != id)
		last_robbery = _to_int(data.get("last_robbery"), -99)
		next_uid = max(_to_int(data.get("next_uid"), 3), 3)
		for f in furniture:
			next_uid = max(next_uid, int(f["uid"]) + 1)
		var used = data.get("used", [])
		if typeof(used) == TYPE_ARRAY:
			for d in used:
				var w := WatchSerializer.from_dict(d)
				if w and w.location != "sold":
					used_inventory.append(w)
		_load_modes(data)
		var own := used_inventory.map(func(w): return w.uid)
		vault = _clean_ids(data.get("vault", []), func(id): return own.has(id))
		if not data.has("rooms"):  # los que no caben en el cajón siguen en su caja fuerte
			while has_room("office") and drawer_watches().size() > DRAWER_SLOTS:
				vault.append(drawer_watches()[-1].uid)
		var comp = data.get("complaints", [])
		if typeof(comp) == TYPE_ARRAY:
			for c in comp:
				if typeof(c) == TYPE_DICTIONARY:
					complaints.append({"name": str(c.get("name", "reloj")), "price": max(0, _to_int(c.get("price"), 0))})
	money_changed.emit(money)
	prices_changed.emit()
	xp_changed.emit(xp, level())
	staff_changed.emit()
	design_changed.emit()
	return true


func _load_modes(data: Dictionary) -> void:
	collection = _clean_ids(data.get("collection", []), func(id): return Rarity.WATCHES.has(id))
	for w in used_inventory:
		if not collection.has(w.model_key()):
			collection.append(w.model_key())
	rewards = _clean_ids(data.get("rewards", []), func(id): return id.length() < 60)
	var raw = data.get("records", {})
	if typeof(raw) == TYPE_DICTIONARY:
		for k in raw:
			if _to_float(raw[k], -1.0) > 0.0:
				records[str(k)] = _to_float(raw[k], 0.0)
	var made = data.get("creations", [])
	if typeof(made) == TYPE_ARRAY:
		for c in made.slice(0, 12):
			var w := WatchSerializer.from_dict(c.get("watch")) if typeof(c) == TYPE_DICTIONARY else null
			if w:
				creations.append({"name": str(c.get("name", "Creación")).left(24), "watch": w})


## Partidas de cuando la tienda empezaba con el tamaño de la ampliación 1: conserva sus metros. Quien ya
## tenía el almacén o la oficina recibe la ampliación con la que ahora aparecen, y lo de dentro se corre.
func _convert_old_store() -> void:
	expansion = mini(expansion + 1, Furn.EXPANSIONS.size())
	if rooms.is_empty() or expansion >= Furn.ROOMS_FROM:
		return
	expansion = Furn.ROOMS_FROM
	for e in furniture + boxes:
		if e.has("z") and float(e["z"]) < -5.0:
			e["z"] = float(e["z"]) - 5.0


## Partidas de cuando las ampliaciones solo daban fondo: el salón gana su ancho, y lo que estaba contra las
## paredes de los lados sigue contra ellas.
func _widen_old_store() -> void:
	for e in furniture:
		if float(e["z"]) > Furn.BACK_Z[expansion]:
			var fp := Furn.footprint(Furn.size_of(Furn.get_def(e["type"])), Vector3(e["x"], 0, e["z"]), e["rot"])
			e["x"] = clampf(e["x"] + Furn.side_shift(fp, 0, expansion), -9.0, 9.0)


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


## Solo gente que existe, un puesto válido cada uno y sin repetir.
static func _clean_staff(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var id := str(e.get("id", ""))
		var role := str(e.get("role", ""))
		if not Staff.person(id).is_empty() and Staff.ROLES.has(role) \
				and not out.any(func(s): return s["id"] == id) \
				and out.filter(func(s): return s["role"] == role).size() < (2 if role == "cajero" else 1):
			out.append({"id": id, "role": role})
	return out


func _load_design(data: Dictionary) -> void:
	styles = _clean_ids(data.get("styles", []), func(id): return not Decor.style(id.get_slice(":", 0), id.get_slice(":", 1)).is_empty())
	var d = data.get("design", {})
	if typeof(d) == TYPE_DICTIONARY:
		for kind in Decor.KINDS:
			if has_style(kind, str(d.get(kind, ""))):
				design[kind] = str(d[kind])
		if Decor.SIGN_COLORS.has(str(d.get("sign_color", ""))):
			design["sign_color"] = str(d["sign_color"])
	var n := Decor.clean_name(str(data.get("store_name", "")))
	if n != "":
		store_name = n


static func _clean_boxes(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) == TYPE_DICTIONARY:
			var id := str(e.get("id", ""))
			var c := _to_int(e.get("count"), 0)
			var f := str(e.get("furniture", ""))
			if not Furn.get_def(f).is_empty() or (not Catalog.get_watch(id).is_empty() and c > 0):
				var b := {"id": id, "count": c}
				if id == "" or Catalog.get_watch(id).is_empty():
					b = {"furniture": f, "used": bool(e.get("used", true)) if e.get("used") is bool else true, "count": 1}
				if _to_int(e.get("shelf"), -1) >= 0:
					b["shelf"] = int(e["shelf"])
				elif ["x", "y", "z", "rot"].all(func(k): return e.get(k) is float or e.get(k) is int):
					for k in ["x", "y", "z", "rot"]:
						b[k] = clampf(float(e[k]), -40.0, 40.0)
				out.append(b)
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
			"x": clampf(_to_float(e.get("x"), 0.0), -9.0, 9.0),
			"z": clampf(_to_float(e.get("z"), 0.0), -21.0, 5.0),
			"rot": posmod(_to_int(e.get("rot"), 0), 4)}
		var sid := str(e.get("stock_id", ""))
		var sc := _to_int(e.get("stock_count"), 0)
		if def["kind"] == "case" and not Catalog.get_watch(sid).is_empty() and sc > 0:
			entry["stock_id"] = sid
			entry["stock_count"] = min(sc, int(def.get("capacity", 4)))
		out.append(entry)
	return out
