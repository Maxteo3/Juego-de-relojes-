extends RefCounted
## Muebles, equipamiento y ampliaciones. Se desbloquean por NIVEL y se pagan con dinero.
## Los muebles se compran tantas veces como se quiera (salvo "max").
## Medidas en metros: "size" = [ancho, alto, fondo]. El frente del mueble mira a +Z local.

## Cada tipo de decoración distinto hace que los clientes acepten un poco más de precio.
const COMFORT := 0.01
const COMFORT_TEXT := " Los clientes aceptan un 1 % más de precio."

const FURNITURE: Array = [
	{"id": "case_small", "name": "Vitrina pequeña", "kind": "case", "category": "Vitrinas",
		"level": 1, "cost": 12000, "capacity": 4, "size": [1.0, 1.0, 0.6],
		"desc": "4 relojes de un modelo."},
	{"id": "case_used", "name": "Vitrina de ocasión", "kind": "used_case", "category": "Vitrinas",
		"level": 3, "cost": 25000, "capacity": 4, "size": [1.2, 1.0, 0.7],
		"desc": "4 relojes usados, cada uno con su precio."},
	{"id": "case_medium", "name": "Vitrina mediana", "kind": "case", "category": "Vitrinas",
		"level": 7, "cost": 35000, "capacity": 8, "size": [2.0, 1.0, 0.8],
		"desc": "8 relojes de un modelo."},
	{"id": "case_wall", "name": "Vitrina de pared", "kind": "case", "category": "Vitrinas",
		"level": 16, "cost": 80000, "capacity": 12, "size": [2.0, 2.0, 0.5],
		"desc": "12 relojes en dos estantes."},
	{"id": "case_island", "name": "Isla de lujo", "kind": "case", "category": "Vitrinas",
		"level": 46, "cost": 150000, "capacity": 6, "size": [1.4, 1.1, 1.4], "tolerance": 0.15,
		"desc": "6 relojes. Los clientes aceptan un 15 % más de precio."},
	{"id": "register2", "name": "Segunda caja", "kind": "register", "category": "Cajas",
		"level": 5, "cost": 60000, "max": 1, "size": [2.2, 1.3, 0.8], "front": 2.2, "back": 1.0,
		"desc": "Otro mostrador para cobrar: la gente se reparte en dos filas. La atiendes tú o un segundo cajero. Necesita sitio delante para la fila y detrás para quien cobra."},
	{"id": "workbench", "name": "Banco de relojero", "kind": "workbench", "category": "Taller",
		"level": 2, "cost": 90000, "max": 1, "size": [1.6, 0.95, 0.8],
		"desc": "Abre el taller: inspecciona, desmonta y restaura relojes."},
	{"id": "auth_station", "name": "Puesto de autenticidad", "kind": "auth", "category": "Taller",
		"level": 3, "cost": 45000, "max": 1, "size": [1.5, 1.3, 0.75],
		"desc": "Haz pruebas a los relojes que te venden y decide si son originales o copias."},
	{"id": "plant", "name": "Planta", "kind": "decor", "category": "Decoración",
		"level": 2, "cost": 3000, "size": [0.5, 1.3, 0.5], "desc": "Da vida a la tienda." + COMFORT_TEXT},
	{"id": "customer_bench", "name": "Banco para clientes", "kind": "decor", "category": "Decoración",
		"level": 4, "cost": 7000, "size": [1.4, 0.5, 0.5], "desc": "Un sitio para esperar." + COMFORT_TEXT},
	{"id": "floor_lamp", "name": "Lámpara de pie", "kind": "decor", "category": "Decoración",
		"level": 17, "cost": 18000, "size": [0.45, 1.7, 0.45], "desc": "Pantalla de tela y pie de latón." + COMFORT_TEXT},
	{"id": "floor_clock", "name": "Reloj de pie", "kind": "decor", "category": "Decoración",
		"level": 36, "cost": 60000, "size": [0.55, 2.1, 0.4], "desc": "De nogal, con péndulo y en hora." + COMFORT_TEXT},
	{"id": "sofa", "name": "Sofá de cuero", "kind": "decor", "category": "Decoración",
		"level": 51, "cost": 90000, "size": [1.7, 0.85, 0.8], "desc": "Para los clientes importantes." + COMFORT_TEXT},
]

const EQUIPMENT: Array = [
	{"id": "timegrapher", "name": "Cronocomparador", "level": 4, "cost": 45000,
		"desc": "Para el banco: ajusta la marcha de un reloj. Bien ajustado vale más."},
	{"id": "auth_kit", "name": "Kit de autenticidad", "level": 11, "cost": 100000,
		"desc": "Para el puesto de autenticidad: número de serie y luz negra."},
	{"id": "calibre_analyzer", "name": "Analizador de calibre", "level": 52, "cost": 350000,
		"desc": "Para el puesto de autenticidad: abre el calibre y delata hasta las copias casi perfectas."},
	{"id": "ads", "name": "Publicidad en el barrio", "level": 26, "cost": 180000,
		"desc": "Llega más gente a la tienda cada día."},
	{"id": "wholesale", "name": "Acuerdo mayorista", "level": 61, "cost": 900000,
		"desc": "Las cajas de relojes nuevos cuestan un 10 % menos."},
	{"id": "school", "name": "Diploma de maestro relojero", "level": 71, "cost": 1500000,
		"desc": "Los encargos pagan un 25 % más."},
	{"id": "ads_big", "name": "Publicidad en toda la ciudad", "level": 76, "cost": 2200000,
		"desc": "Viene gente de otros barrios: entran clientes más seguido."},
	{"id": "wholesale_gold", "name": "Acuerdo mayorista de oro", "level": 82, "cost": 3000000,
		"desc": "Las cajas de relojes nuevos cuestan un 15 % menos en total."},
]

## "m2": superficie del salón después de comprarla.
const EXPANSIONS: Array = [
	{"name": "Ampliación 1", "level": 3, "cost": 80000, "m2": 140, "desc": "1 m más a cada lado y 2,5 m más de fondo: entra otra fila de vitrinas."},
	{"name": "Ampliación 2", "level": 9, "cost": 250000, "m2": 240, "desc": "1 m más a cada lado y 5 m más de fondo. Al tirar la pared aparecen las puertas del almacén y de la oficina."},
	{"name": "Ampliación 3", "level": 37, "cost": 800000, "m2": 360, "desc": "Otro metro a cada lado y otros 5 m de fondo: el salón más grande de la calle."},
]
const START_M2 := 90
## Medidas del salón según la ampliación: la pared del fondo (z) y la mitad del ancho.
const BACK_Z := [-2.5, -5.0, -10.0, -15.0]
const HALF_WIDTH := [6.0, 7.0, 8.0, 9.0]
## Ampliación con la que aparecen el almacén y la oficina.
const ROOMS_FROM := 2


## Instalaciones que aparecen, clausuradas, con la ampliación ROOMS_FROM: se pagan al llegar al nivel.
const ROOMS: Array = [
	{"id": "storage", "name": "Almacén", "level": 10, "cost": 90000, "desc": "Estanterías para 27 cajas con sus relojes dentro, a salvo de los ladrones. El repositor las usa solo."},
	{"id": "office", "name": "Oficina", "level": 22, "cost": 300000, "desc": "Con una caja fuerte para 6 relojes usados, que se puede mejorar. Los ladrones no pueden abrirla."},
]


static func get_room(id: String) -> Dictionary:
	for r in ROOMS:
		if r["id"] == id:
			return r
	return {}


## La caja fuerte de la oficina. La primera viene con la oficina; cada mejora reemplaza a la anterior.
## "size": ancho, alto y fondo · "stand": alto del mueble en el que se apoya.
const SAFES: Array = [
	{"name": "Caja fuerte pequeña", "level": 1, "cost": 0, "slots": 6, "cols": 3, "size": [0.62, 0.6, 0.5], "stand": 0.55, "color": Color(0.33, 0.36, 0.39), "velvet": Color(0.16, 0.2, 0.3), "gold": false},
	{"name": "Caja fuerte de oficina", "level": 26, "cost": 40000, "slots": 12, "cols": 4, "size": [0.8, 0.85, 0.55], "stand": 0.4, "color": Color(0.2, 0.27, 0.24), "velvet": Color(0.12, 0.27, 0.2), "gold": false},
	{"name": "Caja fuerte de joyería", "level": 34, "cost": 150000, "slots": 20, "cols": 5, "size": [1.0, 1.15, 0.55], "stand": 0.2, "color": Color(0.13, 0.18, 0.3), "velvet": Color(0.36, 0.1, 0.14), "gold": true},
	{"name": "Caja fuerte blindada", "level": 42, "cost": 450000, "slots": 32, "cols": 8, "size": [1.4, 1.3, 0.6], "stand": 0.0, "color": Color(0.11, 0.11, 0.13), "velvet": Color(0.1, 0.25, 0.2), "gold": true},
	{"name": "Cámara acorazada", "level": 62, "cost": 1200000, "slots": 48, "cols": 8, "size": [1.5, 2.0, 0.65], "stand": 0.0, "color": Color(0.55, 0.57, 0.6), "velvet": Color(0.18, 0.1, 0.26), "gold": true},
]


static func get_def(id: String) -> Dictionary:
	for f in FURNITURE:
		if f["id"] == id:
			return f
	return {}


static func get_equipment(id: String) -> Dictionary:
	for e in EQUIPMENT:
		if e["id"] == id:
			return e
	return {}


## Al ensancharse el salón, lo que estaba contra una pared de los lados se va con ella. Devuelve cuánto se
## corre en X un mueble con la huella `fp`.
static func side_shift(fp: Rect2, from: int, to: int) -> float:
	var wall: float = HALF_WIDTH[from] - 0.1
	var d: float = HALF_WIDTH[to] - HALF_WIDTH[from]
	if fp.position.x < -wall + 0.45:
		return -d
	return d if fp.end.x > wall - 0.45 else 0.0


## Lo que tiene que quedar libre alrededor de un mueble: delante y, en las cajas, también detrás.
static func clear_zones(def: Dictionary, pos: Vector3, rot: int) -> Array:
	if def["kind"] == "decor":
		return []
	var out: Array = [front_zone(size_of(def), pos, rot, float(def.get("front", 0.6)))]
	if def.has("back"):
		out.append(front_zone(size_of(def), pos, rot + 2, float(def["back"])))
	return out


static func size_of(def: Dictionary) -> Vector3:
	var s: Array = def.get("size", [1, 1, 1])
	return Vector3(s[0], s[1], s[2])


## Huella en el suelo (plano XZ) con giro en pasos de 90°.
static func footprint(size: Vector3, pos: Vector3, rot_steps: int) -> Rect2:
	var w := size.x if rot_steps % 2 == 0 else size.z
	var d := size.z if rot_steps % 2 == 0 else size.x
	return Rect2(pos.x - w / 2.0, pos.z - d / 2.0, w, d)


## Franja libre delante del mueble (donde se ponen los clientes).
static func front_zone(size: Vector3, pos: Vector3, rot_steps: int, depth := 0.6) -> Rect2:
	var fwd := Vector3(0, 0, 1).rotated(Vector3.UP, rot_steps * PI / 2.0)
	var center := pos + fwd * (size.z / 2.0 + depth / 2.0)
	return footprint(Vector3(size.x, 0, depth), center, rot_steps)
