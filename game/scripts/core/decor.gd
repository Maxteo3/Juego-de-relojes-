extends RefCounted
## Remodelación: paredes, pisos, luz, fachada y letrero. Cada estilo se desbloquea por nivel, se
## paga una vez y desde entonces se cambia gratis. Lo elegido está en GameState.design.

const KINDS := {"wall": "Paredes", "floor": "Pisos", "light": "Luz", "front": "Fachada", "sign": "Letrero"}
const DEFAULT := {"wall": "crema", "floor": "tablas", "light": "calida", "front": "marino", "sign": "clasico", "sign_color": "dorado"}
const DEFAULT_NAME := "Tic Tac Store"
const NAME_MAX := 22

## `mat`: material de mesh_kit.gd; `color` lo tiñe.
const STYLES := {
	"wall": [
		{"id": "crema", "name": "Crema", "level": 1, "cost": 0, "mat": "revoque", "color": Color(0.95, 0.91, 0.83)},
		{"id": "salvia", "name": "Verde salvia", "level": 1, "cost": 8000, "mat": "revoque", "color": Color(0.68, 0.76, 0.64)},
		{"id": "celeste", "name": "Celeste", "level": 1, "cost": 8000, "mat": "revoque", "color": Color(0.66, 0.79, 0.87)},
		{"id": "terracota", "name": "Terracota", "level": 2, "cost": 10000, "mat": "revoque", "color": Color(0.83, 0.55, 0.42)},
		{"id": "rayas", "name": "Papel a rayas", "level": 3, "cost": 20000, "mat": "papel_rayas", "color": Color(0.93, 0.88, 0.76)},
		{"id": "noche", "name": "Azul noche", "level": 4, "cost": 18000, "mat": "revoque", "color": Color(0.24, 0.31, 0.46)},
		{"id": "ladrillo", "name": "Ladrillo visto", "level": 5, "cost": 45000, "mat": "ladrillo", "color": Color(0.86, 0.66, 0.56)},
		{"id": "engranajes", "name": "Papel de engranajes", "level": 6, "cost": 55000, "mat": "papel_engranajes", "color": Color(0.62, 0.74, 0.68)},
		{"id": "madera", "name": "Paneles de nogal", "level": 8, "cost": 90000, "mat": "paneles", "color": Color(0.72, 0.5, 0.36)},
		{"id": "abanicos", "name": "Papel art déco", "level": 11, "cost": 150000, "mat": "papel_abanicos", "color": Color(1, 1, 1)},
	],
	"floor": [
		{"id": "tablas", "name": "Tablas de roble", "level": 1, "cost": 0, "mat": "tablas", "color": Color(0.78, 0.55, 0.36)},
		{"id": "claro", "name": "Tablas claras", "level": 1, "cost": 10000, "mat": "tablas", "color": Color(1.0, 0.86, 0.68)},
		{"id": "nogal", "name": "Tablas de nogal", "level": 2, "cost": 14000, "mat": "tablas", "color": Color(0.46, 0.3, 0.21)},
		{"id": "cemento", "name": "Cemento alisado", "level": 3, "cost": 22000, "mat": "cemento", "color": Color(0.62, 0.62, 0.61)},
		{"id": "damero", "name": "Damero", "level": 4, "cost": 35000, "mat": "damero", "color": Color(0.86, 0.86, 0.85)},
		{"id": "espiga", "name": "Parqué en espiga", "level": 6, "cost": 65000, "mat": "espiga", "color": Color(0.93, 0.7, 0.48)},
		{"id": "alfombra", "name": "Alfombra burdeos", "level": 8, "cost": 85000, "mat": "alfombra", "color": Color(0.4, 0.1, 0.14)},
		{"id": "marmol", "name": "Mármol", "level": 12, "cost": 220000, "mat": "marmol", "color": Color(0.8, 0.79, 0.77)},
	],
	"light": [
		{"id": "calida", "name": "Cálida", "level": 1, "cost": 0, "color": Color(1, 0.95, 0.85), "energy": 1.1},
		{"id": "vela", "name": "Tenue y dorada", "level": 2, "cost": 9000, "color": Color(1, 0.8, 0.55), "energy": 1.0},
		{"id": "blanca", "name": "Blanca de joyería", "level": 4, "cost": 20000, "color": Color(0.96, 0.98, 1.0), "energy": 1.35},
		{"id": "fria", "name": "Fría y moderna", "level": 7, "cost": 30000, "color": Color(0.78, 0.88, 1.0), "energy": 1.2},
	],
	"front": [
		{"id": "marino", "name": "Azul marino", "level": 1, "cost": 0, "color": Color(0.2, 0.27, 0.38), "awning": Color(0.16, 0.3, 0.5), "trim": Color(0.95, 0.92, 0.85)},
		{"id": "verde", "name": "Verde inglés", "level": 2, "cost": 15000, "color": Color(0.13, 0.3, 0.22), "awning": Color(0.12, 0.36, 0.25), "trim": Color(0.95, 0.92, 0.85)},
		{"id": "burdeos", "name": "Burdeos", "level": 3, "cost": 18000, "color": Color(0.4, 0.12, 0.17), "awning": Color(0.52, 0.13, 0.18), "trim": Color(0.95, 0.9, 0.82)},
		{"id": "turquesa", "name": "Turquesa", "level": 5, "cost": 30000, "color": Color(0.2, 0.52, 0.53), "awning": Color(0.9, 0.5, 0.36), "trim": Color(0.97, 0.95, 0.9)},
		{"id": "blanca", "name": "Blanca", "level": 7, "cost": 50000, "color": Color(0.88, 0.87, 0.84), "awning": Color(0.3, 0.32, 0.36), "trim": Color(0.42, 0.44, 0.48)},
		{"id": "negra", "name": "Negra y dorada", "level": 10, "cost": 120000, "color": Color(0.08, 0.08, 0.09), "awning": Color(0.09, 0.09, 0.1), "trim": Color(0.8, 0.64, 0.36)},
	],
	"sign": [
		{"id": "clasico", "name": "Letras pintadas", "level": 1, "cost": 0},
		{"id": "madera", "name": "Tabla de madera", "level": 2, "cost": 12000},
		{"id": "corporeo", "name": "Letras con volumen", "level": 4, "cost": 30000},
		{"id": "luminoso", "name": "Cartel luminoso", "level": 5, "cost": 40000},
		{"id": "neon", "name": "Neón", "level": 7, "cost": 70000},
		{"id": "bombillas", "name": "Marquesina de teatro", "level": 9, "cost": 110000},
	],
}
## Color de las letras: gratis.
const SIGN_COLORS := {
	"dorado": Color(1.0, 0.82, 0.45), "blanco": Color(0.98, 0.97, 0.94), "rojo": Color(1.0, 0.3, 0.27),
	"rosa": Color(1.0, 0.45, 0.72), "azul": Color(0.38, 0.7, 1.0), "verde": Color(0.42, 0.95, 0.6),
}


static func style(kind: String, id: String) -> Dictionary:
	for s in STYLES.get(kind, []):
		if s["id"] == id:
			return s
	return {}


## El estilo elegido, o el de siempre si `design` no lo trae.
static func chosen(design: Dictionary, kind: String) -> Dictionary:
	var s := style(kind, str(design.get(kind, "")))
	return s if not s.is_empty() else style(kind, DEFAULT[kind])


static func sign_color(design: Dictionary) -> Color:
	return SIGN_COLORS.get(str(design.get("sign_color", "")), SIGN_COLORS["dorado"])


## Nombre sin espacios de más ni caracteres raros, y con un largo que quepa en el cartel.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.strip_edges():
		if ch.unicode_at(0) >= 32 and not (ch == " " and out.ends_with(" ")):
			out += ch
	return out.left(NAME_MAX).strip_edges()
