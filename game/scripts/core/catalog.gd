extends RefCounted
## Catálogo de relojes nuevos (de proveedor). Todas las marcas son inventadas.
## Importes en céntimos. "box" = relojes por caja al hacer un pedido.
## Cada modelo necesita su licencia: "license_level" (nivel mínimo) y "license_cost".

const WATCHES: Array = [
	{"id": "kronel_basic", "name": "Kronel Basic", "tier": "Económica",
		"cost": 1500, "market": 2900, "box": 6, "color": "#b8bcc4",
		"license_level": 1, "license_cost": 0},
	{"id": "vantor_sport", "name": "Vantor Sport", "tier": "Económica",
		"cost": 2200, "market": 3900, "box": 6, "color": "#2f6fd6",
		"license_level": 1, "license_cost": 25000},
	{"id": "brisal_mini", "name": "Brisal Mini", "tier": "Económica",
		"cost": 3000, "market": 5400, "box": 6, "color": "#58b8a8",
		"license_level": 3, "license_cost": 60000},
	{"id": "lumea_rose", "name": "Lumea Rose", "tier": "Moda",
		"cost": 4500, "market": 7900, "box": 4, "color": "#e39aa8",
		"license_level": 4, "license_cost": 120000},
	{"id": "atria_chrono", "name": "Atria Chrono", "tier": "Moda",
		"cost": 6000, "market": 9900, "box": 4, "color": "#2b2b2b",
		"license_level": 6, "license_cost": 200000},
	{"id": "corvane_aero", "name": "Corvane Aero", "tier": "Deportiva",
		"cost": 9000, "market": 14900, "box": 4, "color": "#5a6b3c",
		"license_level": 8, "license_cost": 320000},
	{"id": "solenne_classic", "name": "Solenne Classic", "tier": "Lujo",
		"cost": 18000, "market": 29900, "box": 2, "color": "#d4af37",
		"license_level": 10, "license_cost": 500000},
	{"id": "ondara_deep", "name": "Ondara Deep", "tier": "Deportiva",
		"cost": 27000, "market": 44900, "box": 2, "color": "#e07a2a",
		"license_level": 12, "license_cost": 800000},
	{"id": "mareva_tourbillon", "name": "Maréva Tourbillon", "tier": "Lujo",
		"cost": 42000, "market": 69900, "box": 2, "color": "#e8e8f0",
		"license_level": 15, "license_cost": 1200000},
	{"id": "haldric_regent", "name": "Haldric Regent", "tier": "Alta relojería",
		"cost": 60000, "market": 99900, "box": 2, "color": "#7a2436",
		"license_level": 17, "license_cost": 1800000},
	{"id": "astrelle_noir", "name": "Astrelle Noir", "tier": "Alta relojería",
		"cost": 85000, "market": 139900, "box": 2, "color": "#3a3f5c",
		"license_level": 19, "license_cost": 2600000},
	{"id": "obrion_grand", "name": "Obrion Grand", "tier": "Alta relojería",
		"cost": 120000, "market": 199900, "box": 1, "color": "#f0d9a0",
		"license_level": 20, "license_cost": 4000000},
]


static func get_watch(id: String) -> Dictionary:
	for w in WATCHES:
		if w["id"] == id:
			return w
	return {}


static func watch_color(id: String) -> Color:
	var w := get_watch(id)
	if w.is_empty():
		return Color.WHITE
	return Color.html(w["color"])


static func watch_name(id: String) -> String:
	var w := get_watch(id)
	return "?" if w.is_empty() else String(w["name"])
