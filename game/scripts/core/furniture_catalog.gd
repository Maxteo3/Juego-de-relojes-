extends RefCounted
## Muebles, equipamiento y ampliaciones. Se desbloquean por NIVEL y se pagan con dinero.
## Los muebles se compran tantas veces como se quiera (salvo "max").
## Medidas en metros: "size" = [ancho, alto, fondo]. El frente del mueble mira a +Z local.

const FURNITURE: Array = [
	{"id": "case_small", "name": "Vitrina pequeña", "kind": "case", "category": "Vitrinas",
		"level": 1, "cost": 12000, "capacity": 4, "size": [1.0, 1.0, 0.6],
		"desc": "4 relojes de un modelo."},
	{"id": "case_used", "name": "Vitrina de ocasión", "kind": "used_case", "category": "Vitrinas",
		"level": 3, "cost": 25000, "capacity": 4, "size": [1.2, 1.0, 0.7],
		"desc": "4 relojes usados, cada uno con su precio."},
	{"id": "case_medium", "name": "Vitrina mediana", "kind": "case", "category": "Vitrinas",
		"level": 3, "cost": 35000, "capacity": 8, "size": [2.0, 1.0, 0.8],
		"desc": "8 relojes de un modelo."},
	{"id": "case_wall", "name": "Vitrina de pared", "kind": "case", "category": "Vitrinas",
		"level": 5, "cost": 80000, "capacity": 12, "size": [2.0, 2.0, 0.5],
		"desc": "12 relojes en dos estantes."},
	{"id": "case_island", "name": "Isla de lujo", "kind": "case", "category": "Vitrinas",
		"level": 7, "cost": 150000, "capacity": 6, "size": [1.4, 1.1, 1.4], "tolerance": 0.15,
		"desc": "6 relojes. Los clientes aceptan un 15 % más de precio."},
	{"id": "workbench", "name": "Banco de relojero", "kind": "workbench", "category": "Taller",
		"level": 2, "cost": 90000, "max": 1, "size": [1.6, 0.95, 0.8],
		"desc": "Abre el taller: inspecciona, desmonta y restaura relojes."},
	{"id": "plant", "name": "Planta", "kind": "decor", "category": "Decoración",
		"level": 2, "cost": 3000, "size": [0.5, 1.3, 0.5], "desc": "Da vida a la tienda."},
	{"id": "customer_bench", "name": "Banco para clientes", "kind": "decor", "category": "Decoración",
		"level": 4, "cost": 7000, "size": [1.4, 0.5, 0.5], "desc": "Un sitio para esperar."},
]

const EQUIPMENT: Array = [
	{"id": "auth_kit", "name": "Kit de autenticidad", "level": 5, "cost": 100000,
		"desc": "Compara números de serie y grabados: detecta réplicas buenas."},
	{"id": "calibre_analyzer", "name": "Analizador de calibre", "level": 8, "cost": 350000,
		"desc": "Analiza el movimiento: detecta hasta las réplicas casi perfectas."},
]

const EXPANSIONS: Array = [
	{"name": "Ampliación 1", "level": 4, "cost": 250000, "desc": "Añade 5 m de fondo a la tienda."},
	{"name": "Ampliación 2", "level": 7, "cost": 800000, "desc": "Otros 5 m de fondo: tienda de 15 m."},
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
