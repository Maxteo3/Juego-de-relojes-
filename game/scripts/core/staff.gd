extends RefCounted
## Empleados: quién busca trabajo, qué tal se le da cada puesto (1 a 5 estrellas), lo que cobra y
## lo que hace según sus estrellas. Los contratados están en GameState.staff ({"id", "role"}).

const ROLES := {
	"cajero": {"name": "Cajero", "plural": "Cajeros", "does": "Cobra a los clientes de la cola. Con pocas estrellas tarda y se equivoca con el vuelto."},
	"repositor": {"name": "Repositor", "plural": "Repositores", "does": "Lleva las cajas del camión a las vitrinas. Con más estrellas anda y coloca más rápido."},
	"reparador": {"name": "Reparador", "plural": "Reparadores", "does": "Arregla en el banco los encargos y tus relojes usados. Con más estrellas sabe hacer más cosas."},
}
## Lo que cambia con las estrellas (índice 0 = una estrella).
const CHECKOUT_TIME := [15.0, 11.0, 8.0, 6.0, 4.0]    ## segundos por cobro
const MISTAKE := [0.18, 0.10, 0.05, 0.02, 0.0]        ## probabilidad de dar vuelto de más
const PLACE_TIME := [2.4, 1.7, 1.2, 0.8, 0.5]         ## segundos por reloj colocado
const WALK := [0.75, 0.88, 1.0, 1.15, 1.3]            ## paso al llevar cajas
const REPAIR_TIME := [16.0, 12.0, 9.0, 6.5, 4.5]      ## segundos por tarea en el banco
## Estrellas que hacen falta para cada tarea del banco.
const TASK_STARS := {"clean": 1, "polish": 1, "lubricate": 2, "replace": 3, "regulate": 4, "original": 4}
const TASK_NAMES := {"clean": "Limpiando", "polish": "Puliendo", "lubricate": "Lubricando", "replace": "Cambiando una pieza",
	"original": "Poniendo un recambio original", "regulate": "Ajustando la marcha"}

## `level`: nivel de la tienda desde el que acepta la oferta. `look`: solo lo que lo distingue;
## `head` estira la cabeza (ancho, alto, fondo) para que no comparta cara con los clientes.
const PEOPLE := [
	{"id": "nico", "name": "Nico Ferrán", "level": 3, "skills": {"cajero": 3, "repositor": 1, "reparador": 1},
		"headline": "Cajero con buena memoria para las caras", "city": "Barrio Norte", "contacts": 184,
		"about": "Tres años detrás de un mostrador. Cuento el vuelto dos veces y saludo una sola, pero bien.",
		"jobs": [["Cajero", "Kiosco La Esquina", "2 años"], ["Ayudante", "Feria del Libro", "1 año"]],
		"quote": ["Siempre llegó antes que yo. Y yo tenía la llave.", "Olga, dueña del kiosco"],
		"look": {"body": "persona_cliente", "hair": Color("b08a4e"), "skin": 0, "beard": 0.0, "height": 0.97, "girth": 0.95, "head": Vector3(0.93, 1.04, 0.98), "extras": [["glasses", Color("1a1a1c")]]}},
	{"id": "tobias", "name": "Tobías Luna", "level": 3, "skills": {"cajero": 1, "repositor": 3, "reparador": 1},
		"headline": "Repositor. Si entra en una caja, lo ordeno", "city": "Villa Reloj", "contacts": 97,
		"about": "Me gustan los estantes llenos y las cajas vacías. Con la gente soy más bien callado.",
		"jobs": [["Repositor nocturno", "Súper Ocho", "3 años"]],
		"quote": ["Los pasillos nunca estuvieron tan derechos.", "Raúl, encargado"],
		"look": {"body": "persona_cliente", "hair": Color("171210"), "skin": 4, "beard": 0.85, "height": 1.05, "girth": 1.1, "head": Vector3(1.07, 0.98, 1.03), "extras": []}},
	{"id": "santino", "name": "Santino Vega", "level": 3, "skills": {"cajero": 2, "repositor": 2, "reparador": 1},
		"headline": "Primer empleo · Aprendo rápido", "city": "Barrio Sur", "contacts": 41,
		"about": "Recién terminé los estudios. Sirvo un poco para todo y cobro poco.",
		"jobs": [["Voluntario", "Club de barrio", "6 meses"]],
		"quote": ["Preguntón, en el buen sentido.", "Mirta, profesora"],
		"look": {"body": "persona_cliente", "hair": Color("7c3f1f"), "skin": 0, "beard": 0.0, "height": 0.94, "girth": 0.92, "head": Vector3(1.05, 0.95, 1.0), "extras": []}},
	{"id": "abel", "name": "Abel Quiroga", "level": 3, "skills": {"cajero": 1, "repositor": 1, "reparador": 2},
		"headline": "Aficionado a los relojes mecánicos", "city": "Pasaje del Péndulo", "contacts": 66,
		"about": "Desarmé el despertador de mi abuela a los ocho años. A los doce lo volví a armar.",
		"jobs": [["Ayudante de taller", "Bicicletas Rayo", "2 años"]],
		"quote": ["Le sobró un tornillo, pero la bici anda.", "Beto, mecánico"],
		"look": {"body": "persona_vendedor", "hair": Color("5c3a24"), "skin": 1, "height": 0.99, "girth": 1.0, "cap": Color("3a4660"), "head": Vector3(0.94, 1.03, 1.0), "extras": []}},
	{"id": "bautista", "name": "Bautista Roldán", "level": 5, "skills": {"cajero": 2, "repositor": 4, "reparador": 1},
		"headline": "Logística y depósito · 8 años moviendo cajas", "city": "Puerto Viejo", "contacts": 312,
		"about": "Descargo un camión antes de que se enfríe el motor. Nunca se me cayó nada con vidrio.",
		"jobs": [["Jefe de depósito", "Mudanzas Tortuga", "5 años"], ["Repositor", "Bazar Central", "3 años"]],
		"quote": ["Rápido y prolijo. Lo echamos de menos.", "Delia, Mudanzas Tortuga"],
		"look": {"body": "persona_cliente", "hair": Color("3a241a"), "skin": 3, "beard": 0.4, "height": 1.03, "girth": 1.12, "head": Vector3(1.09, 1.0, 1.05), "extras": []}},
	{"id": "ramon", "name": "Ramón Ibarra", "level": 9, "skills": {"cajero": 4, "repositor": 2, "reparador": 1},
		"headline": "Atención al público · Caja y ventas", "city": "Centro", "contacts": 540,
		"about": "Veinte años de caja. Reconozco un billete falso por el ruido.",
		"jobs": [["Cajero principal", "Tienda Los Arcos", "12 años"], ["Cajero", "Cine Astral", "8 años"]],
		"quote": ["La cola se movía sola cuando estaba él.", "Teresa, Los Arcos"],
		"look": {"body": "persona_cliente", "hair": Color("d2cfca"), "skin": 1, "beard": 0.0, "height": 0.98, "girth": 1.08, "head": Vector3(1.04, 1.03, 1.04), "extras": [["glasses", Color("b8923f")]]}},
	{"id": "evaristo", "name": "Evaristo Pons", "level": 12, "skills": {"cajero": 1, "repositor": 1, "reparador": 4},
		"headline": "Relojero de oficio · Cronometría", "city": "Calle de los Relojeros", "contacts": 205,
		"about": "Ajusto la marcha de oído y después la compruebo con la máquina. Casi siempre coincidimos.",
		"jobs": [["Relojero", "Taller Hermanos Pons", "15 años"]],
		"quote": ["Mi reloj volvió mejor que nuevo.", "Aurelio, cliente"],
		"look": {"body": "persona_vendedor", "hair": Color("8d8b88"), "skin": 0, "height": 0.95, "girth": 1.05, "cap": Color("5a4434"), "head": Vector3(1.05, 0.98, 1.03), "extras": []}},
	{"id": "gael", "name": "Gael Medrano", "level": 21, "skills": {"cajero": 3, "repositor": 5, "reparador": 2},
		"headline": "Escaparatista y encargado de stock", "city": "Centro", "contacts": 731,
		"about": "Una vitrina vacía me quita el sueño. Una torcida, también.",
		"jobs": [["Encargado de stock", "Galerías Ámbar", "6 años"], ["Escaparatista", "Joyería Lis", "4 años"]],
		"quote": ["Parece que las vitrinas se llenan solas.", "Sonia, Galerías Ámbar"],
		"look": {"body": "persona_cliente", "hair": Color("171210"), "skin": 2, "beard": 0.4, "height": 1.02, "girth": 0.95, "head": Vector3(0.92, 1.05, 1.0), "extras": [["glasses", Color("6b4423")]]}},
	{"id": "octavio", "name": "Octavio Serra", "level": 33, "skills": {"cajero": 5, "repositor": 2, "reparador": 2},
		"headline": "Gerente de caja · Cero errores en 2019, 2020 y 2021", "city": "Avenida Real", "contacts": 1290,
		"about": "Cobro, sonrío y cuadro la caja al céntimo. En ese orden.",
		"jobs": [["Gerente de caja", "Almacenes Imperial", "9 años"], ["Cajero", "Hotel Miramar", "6 años"]],
		"quote": ["Revisamos sus cuentas tres veces. Estaban bien las tres.", "Auditoría, Almacenes Imperial"],
		"look": {"body": "persona_cliente", "hair": Color("3a241a"), "skin": 5, "beard": 0.85, "height": 1.04, "girth": 1.0, "head": Vector3(0.96, 1.02, 1.05), "extras": [["glasses", Color("1a1a1c")]]}},
	{"id": "lorenzo", "name": "Lorenzo Arce", "level": 41, "skills": {"cajero": 2, "repositor": 1, "reparador": 5},
		"headline": "Maestro relojero · Alta complicación", "city": "Calle de los Relojeros", "contacts": 988,
		"about": "He abierto relojes que no se abrían desde hacía cien años. Todos volvieron a andar.",
		"jobs": [["Maestro relojero", "Casa Montserrat", "22 años"], ["Restaurador", "Museo del Tiempo", "7 años"]],
		"quote": ["El museo atrasa desde que se fue.", "Dirección, Museo del Tiempo"],
		"look": {"body": "persona_vendedor", "hair": Color("d2cfca"), "skin": 3, "height": 1.02, "girth": 0.98, "cap": Color("2a2c33"), "head": Vector3(0.95, 1.05, 1.02), "extras": []}},
]
## Ropa de trabajo de cada puesto; el dibujo del uniforme está en assets/textures/uniformes.
const CLOTHES := {
	"cajero": {"top": Color("d6d4cd"), "coat": Color("6b2430"), "pants": Color("23252c"), "shoes": Color("1d1b1b")},
	"repositor": {"top": Color("d8922e"), "coat": Color("d8922e"), "pants": Color("4a4f45"), "shoes": Color("d6d2c8")},
	"reparador": {"top": Color("9fb3c4"), "coat": Color("e4e6e6"), "pants": Color("33405a"), "shoes": Color("4a3528")},
}


static func person(id: String) -> Dictionary:
	for p in PEOPLE:
		if p["id"] == id:
			return p
	return {}


static func stars(id: String, role: String) -> int:
	return clampi(int(person(id).get("skills", {}).get(role, 1)), 1, 5)


## El puesto que mejor se le da.
static func best_role(id: String) -> String:
	var best := "cajero"
	for r in ROLES:
		if stars(id, r) > stars(id, best):
			best = r
	return best


## Sueldo por día (céntimos): sube con el cuadrado de las estrellas.
static func wage(id: String) -> int:
	var sum := 0
	for r in ROLES:
		sum += stars(id, r) * stars(id, r)
	return 800 + sum * 170


## Nivel de la tienda en el que se abre cada plaza: el límite de empleados.
const SEATS := [3, 8, 12]


static func max_staff(level: int) -> int:
	return SEATS.filter(func(l): return level >= l).size()


## Aspecto completo (para StaffLook.create) con el uniforme de `role`.
static func look(id: String, role: String) -> Dictionary:
	var l: Dictionary = person(id)["look"].duplicate(true)
	var c: Dictionary = CLOTHES[role]
	var coat: bool = l["body"] == "persona_vendedor"
	l["skin"] = StaffLook.SKINS[int(l["skin"])]
	l["top"] = c["coat"] if coat else c["top"]
	l["pants"] = c["pants"]
	l["shoes"] = c["shoes"]
	l["shirt"] = c["top"]
	l["stripe"] = Color.TRANSPARENT
	l["stripe_size"] = 0.0
	l["uniform"] = role
	if not l.has("beard"):
		l["beard"] = 0.0
	if not l.has("cap"):
		l["cap"] = Color("6d6d6a")
	return l


# ---------- Banco ----------

## Lo siguiente que hay que hacerle a `w`: {"slot", "task"}, o {} si no queda nada que sepa hacer.
## `needs`: lo que pide el encargo ([] = es un reloj tuyo: se deja como nuevo).
static func next_task(w: WatchInstance, needs: Array, level: int, timegrapher: bool) -> Dictionary:
	for t in _tasks(w, needs, timegrapher):
		if level >= int(TASK_STARS[t["task"]]):
			return t
	return {}


static func _tasks(w: WatchInstance, needs: Array, timegrapher: bool) -> Array:
	var mine := needs.is_empty()
	var out: Array = []
	for s in w.model.slots:
		var p := w.part(s.slot)
		if p == null:
			continue
		var c := p.condition
		if s.removable and needs.has("original") and not c.is_original:
			out.append({"slot": s.slot, "task": "original"})
			continue
		if s.removable and c.is_broken():
			out.append({"slot": s.slot, "task": "original" if needs.has("original") else "replace"})
			continue
		var shiny: bool = mine or (needs.has("shine") and s.slot in [&"case", &"bezel"])
		var oil: bool = p.def.category == PartDef.Category.MOVEMENT and p.def.allowed_actions.has(&"lubricate") \
			and c.lubrication < (60.0 if mine else WatchInstance.DRY_LIMIT)
		if p.def.allowed_actions.has(&"clean") and c.dirt > (Restoration.DIRT_LIMIT - 1.0 if oil and not (shiny or needs.has("deep")) else 5.0) \
				and (shiny or oil or needs.has("deep")):
			out.append({"slot": s.slot, "task": "clean"})
		elif mine and c.polish < 95.0 and Restoration.dull(p):  # el lavado también da brillo
			out.append({"slot": s.slot, "task": "clean"})
		elif shiny and p.def.allowed_actions.has(&"polish") and c.polish < 95.0:
			out.append({"slot": s.slot, "task": "polish"})
		elif oil:
			out.append({"slot": s.slot, "task": "lubricate"})
	if out.is_empty() and timegrapher and not w.regulated and (mine or needs.has("rate")):
		out.append({"slot": &"movement", "task": "regulate"})
	return out


static func task_cost(w: WatchInstance, t: Dictionary) -> int:
	match t["task"]:
		"replace", "original":
			return Restoration.replacement_cost(w.part(t["slot"]), true)
		"regulate":
			return 0
	return Restoration.action_cost(t["task"])


## Hace la tarea (sin cobrarla) y deja el reloj montado.
static func do_task(w: WatchInstance, t: Dictionary, level: int) -> void:
	match t["task"]:
		"replace", "original":
			var was_on := w.parts.has(t["slot"])
			var p := Restoration.replace(w, t["slot"], true)
			if was_on:
				w.parts[t["slot"]] = p
				w.loose.erase(t["slot"])
		"regulate":
			w.precision = 0.6 + 0.08 * level
			w.rate = 6.0 - level
			w.beat = 0.2
			w.regulated = true
		_:
			Restoration.apply(w, t["slot"], t["task"])
			if t["task"] == "clean" and Restoration.is_small(w.part(t["slot"])):  # todas en el mismo canasto
				for p: PartInstance in w.parts.values() + w.loose.values():
					if Restoration.is_small(p):
						p.condition.dirt = 0.0
	assemble(w)


## Vuelve a montar las piezas que estén sueltas.
static func assemble(w: WatchInstance) -> void:
	var moved := true
	while moved:
		moved = false
		for slot in w.loose.keys():
			if w.install(slot):
				moved = true
