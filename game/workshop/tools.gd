class_name WorkTools
extends RefCounted
## Herramientas del banco (teclas 1–9 y 0). Las que dicen "machine" son máquinas de restauración.

const HAND := "hand"
const LOUPE := "loupe"

const ALL: Array = [
	{"id": "hand", "name": "Manos", "hint": "Piezas que salen sin herramienta"},
	{"id": "caseback_wrench", "name": "Llave de fondo", "hint": "Abre fondos de rosca"},
	{"id": "bezel_knife", "name": "Cuchilla de bisel", "hint": "Levanta biseles a presión"},
	{"id": "crystal_press", "name": "Prensa de cristal", "hint": "Saca y encaja cristales"},
	{"id": "hand_levers", "name": "Palancas de agujas", "hint": "Retira las agujas sin doblarlas"},
	{"id": "loupe", "name": "Lupa", "hint": "Inspecciona una pieza y revela defectos"},
	{"id": "cleaner", "name": "Limpiador ultrasónico", "hint": "Quita la suciedad de una pieza desmontada", "machine": true},
	{"id": "polisher", "name": "Pulidora", "hint": "Quita arañazos (la pieza tiene que estar limpia)", "machine": true},
	{"id": "oiler", "name": "Aceitera", "hint": "Lubrica movimiento y corona (limpios)", "machine": true},
	{"id": "screwdriver", "name": "Destornillador", "hint": "Suelta puentes, rotor, volante y módulos"},
]


static func name_of(id: String) -> String:
	for t in ALL:
		if t["id"] == id:
			return t["name"]
	return id


static func is_machine(id: String) -> bool:
	for t in ALL:
		if t["id"] == id:
			return t.get("machine", false)
	return false
