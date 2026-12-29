class_name BenchModes
extends RefCounted
## Modos del banco: construcción libre, reparación, desmontaje, desafíos y colección.
## Usan relojes de práctica: no son de la tienda, no se venden y trabajar en ellos no cuesta nada.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

enum { NONE, BUILD, REPAIR, STRIP, CHALLENGE }

const SAMPLE := "muestra-"
const BUILD_ID := "libre-"
const PRACTICE := "practica-"
const PREFIXES := [SAMPLE, BUILD_ID, PRACTICE]
const MAX_BUILDS := 12
## Lo que se puede combinar de otras marcas, y qué piezas cambian juntas.
const GROUPS := {
	"Caja": [&"case", &"bezel", &"crystal", &"caseback"],
	"Esfera": [&"dial"],
	"Agujas": [&"hour_hand", &"minute_hand", &"second_hand"],
	"Correa": [&"strap"],
	"Corona": [&"crown"],
	"Rotor": [&"rotor"],
}
## Un desafío por rareza: segundos, piezas rotas, piezas sueltas en la bandeja, si está seco y el premio.
const CHALLENGES := [
	{"time": 180, "broken": 1, "loose": 0, "dry": false, "money": 3000, "xp": 40},
	{"time": 240, "broken": 1, "loose": 3, "dry": false, "money": 6000, "xp": 70},
	{"time": 330, "broken": 2, "loose": 4, "dry": false, "money": 12000, "xp": 120},
	{"time": 420, "broken": 2, "loose": 6, "dry": false, "money": 40000, "xp": 220},
	{"time": 540, "broken": 3, "loose": 8, "dry": false, "money": 90000, "xp": 320},
	{"time": 660, "broken": 3, "loose": 8, "dry": true, "money": 180000, "xp": 380},
	{"time": 720, "broken": 4, "loose": 10, "dry": true, "money": 280000, "xp": 440},
	{"time": 780, "broken": 5, "loose": 12, "dry": true, "money": 480000, "xp": 520},
]
const COLLECTION_XP := [60, 100, 200, 320, 400, 450, 500, 600]

var kind := NONE
var watch: WatchInstance
var tier := 0
var elapsed := 0.0
var build: Dictionary = {}  ## la creación que está en el banco
var rebuilding := false  ## desmontaje: ya se sacó todo, ahora hay que volver a armarlo
var over := false


# ---------- Qué hay desbloqueado ----------

static func is_practice(w: WatchInstance) -> bool:
	return w != null and PREFIXES.any(func(p: String) -> bool: return w.uid.begins_with(p))


## Todos los relojes del juego: los del catálogo y los antiguos, del más común al más raro.
static func all_of(t: int) -> Array:
	return Rarity.WATCHES.keys().filter(func(id: String) -> bool: return Rarity.of(id) == t)


static func unlocked() -> Array:
	return Rarity.WATCHES.keys().filter(func(id: String) -> bool: return GameState.in_collection(id))


## Nivel en el que aparece una rareza.
static func tier_level(t: int) -> int:
	var lv := 99
	for id: String in all_of(t):
		var d := Catalog.get_watch(id)
		if not d.is_empty():
			lv = mini(lv, int(d["license_level"]))
	return lv


static func model_of(id: String) -> WatchModel:
	return load("res://data/watches/%s.tres" % id)


# ---------- Relojes de práctica ----------

## Una muestra impecable, con todo puesto.
static func sample(id: String) -> WatchInstance:
	var w := WatchInstance.new(model_of(id))
	w.uid = SAMPLE + id
	w.regulated = true
	w.precision = 1.0
	for s in w.model.slots:
		w.parts[s.slot] = PartInstance.new(s.default_part, _fresh())
	return w


static func _fresh() -> PartCondition:
	var c := PartCondition.new()
	c.revealed = true
	return c


## Un reloj con fallas escondidas. `broken` piezas rotas (la primera siempre es de las que lo paran),
## `loose` ya sueltas en la bandeja y, si `dry`, sin aceite.
static func faulty(id: String, broken: int, loose: int, dry: bool, rng: RandomNumberGenerator) -> WatchInstance:
	var w := sample(id)
	w.uid = PRACTICE + id
	w.wound = 0.0
	w.regulated = false
	var vital: Array = []
	var rest: Array = []
	for s in w.model.slots:
		if s.removable:
			(vital if s.required_to_run else rest).append(s.slot)
	# La primera falla tiene que parar el mecanismo: en los de cuarzo, el motor anda sin algunas ruedas.
	w.wound = 0.5
	var stops := vital.filter(func(slot: StringName) -> bool:
		var c: PartCondition = w.parts[slot].condition
		var was := c.integrity
		c.integrity = 0.0
		var going := GearTrain.new(w).is_going()
		c.integrity = was
		return not going)
	w.wound = 0.0
	for i in broken:
		var from := stops if i == 0 and not stops.is_empty() else vital if i == 0 or rest.is_empty() or rng.randf() < 0.6 else rest
		if from.is_empty():
			break
		var slot: StringName = from.pop_at(rng.randi_range(0, from.size() - 1))
		vital.erase(slot)
		var c: PartCondition = w.parts[slot].condition
		c.integrity = rng.randf_range(3.0, 14.0)
		c.hidden_defect = true
		c.defect_note = WatchFactory.DEFECTS.get(w.parts[slot].def.category, "Daño interno")
	for p: PartInstance in w.parts.values():
		p.condition.revealed = false
	if dry:
		w.parts[&"movement"].condition.lubrication = 0.0
	var tries := 0
	while w.loose.size() < loose and tries < 200:
		tries += 1
		w.remove(w.model.slots[rng.randi_range(0, w.model.slots.size() - 1)].slot)
	return w


# ---------- Empezar y terminar ----------

func stop() -> void:
	kind = NONE
	watch = null
	build = {}
	over = false
	rebuilding = false
	elapsed = 0.0


func _begin(k: int, w: WatchInstance) -> WatchInstance:
	stop()
	kind = k
	watch = w
	tier = Rarity.of(w.model_key())
	return w


## Una creación nueva sobre el calibre de `id`, con todas las piezas en la bandeja.
func start_build(id: String) -> WatchInstance:
	if GameState.creations.size() >= MAX_BUILDS or not GameState.in_collection(id):
		return null
	var w := sample(id)
	w.uid = "%s%d" % [BUILD_ID, Time.get_ticks_usec()]
	w.wound = 0.0
	var moved := true
	while moved:
		moved = false
		for s in w.model.slots:
			moved = w.remove(s.slot) or moved
	var n := 1
	while GameState.creations.any(func(c: Dictionary) -> bool: return c["name"] == "Creación %d" % n):
		n += 1
	var made := {"name": "Creación %d" % n, "watch": w}
	GameState.creations.append(made)
	return open_build(made)


func open_build(made: Dictionary) -> WatchInstance:
	_begin(BUILD, made["watch"])
	build = made
	over = finished()
	return watch


static func delete_build(made: Dictionary) -> void:
	GameState.creations.erase(made)


func start_repair(t: int) -> WatchInstance:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ids := _available(t)
	if ids.is_empty():
		return null
	var c: Dictionary = CHALLENGES[t]
	return _begin(REPAIR, faulty(ids[rng.randi_range(0, ids.size() - 1)], c["broken"], int(c["loose"]) / 2, c["dry"], rng))


func start_strip(id: String) -> WatchInstance:
	return _begin(STRIP, sample(id)) if GameState.in_collection(id) else null


func start_challenge(t: int) -> WatchInstance:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ids := _available(t)
	if ids.is_empty():
		return null
	var c: Dictionary = CHALLENGES[t]
	return _begin(CHALLENGE, faulty(ids[rng.randi_range(0, ids.size() - 1)], c["broken"], c["loose"], c["dry"], rng))


## Los de esa rareza que ya aparecieron por nivel.
static func _available(t: int) -> Array:
	return all_of(t).filter(func(id: String) -> bool:
		var d := Catalog.get_watch(id)
		return not d.is_empty() and int(d["license_level"]) <= GameState.level())


# ---------- Combinar piezas ----------

## Relojes desbloqueados que tienen todas las piezas de ese grupo que lleva la creación.
func options(group: String) -> Array:
	var need: Array = GROUPS[group].filter(func(s: StringName) -> bool: return watch.slot_def(s) != null)
	if need.is_empty():
		return []
	return unlocked().filter(func(id: String) -> bool:
		var have := model_of(id).slots.map(func(s: SlotDef) -> StringName: return s.slot)
		return need.all(func(s: StringName) -> bool: return have.has(s)))


## De qué reloj es ahora el grupo.
func current(group: String) -> String:
	for s: StringName in GROUPS[group]:
		var p := watch.part(s)
		if p:
			for id: String in options(group):
				for d in model_of(id).slots:
					if d.slot == s and d.default_part == p.def:
						return id
	return ""


## Cambia el grupo por el de otro reloj. Devuelve las ranuras cambiadas.
func swap(group: String, id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if kind != BUILD or not options(group).has(id):
		return out
	for d in model_of(id).slots:
		if d.slot in GROUPS[group] and watch.part(d.slot):
			(watch.parts if watch.is_installed(d.slot) else watch.loose)[d.slot] = PartInstance.new(d.default_part, _fresh())
			out.append(d.slot)
	return out


# ---------- Marcha del modo ----------

func limit() -> float:
	return float(CHALLENGES[tier]["time"]) if kind == CHALLENGE else 0.0


## ¿Anda de verdad? Entero, sin nada roto y con cuerda.
func finished() -> bool:
	if watch == null or not watch.is_complete() or not watch.is_running():
		return false
	return watch.parts.values().all(func(p: PartInstance) -> bool: return not p.condition.is_broken()) \
		and (watch.wound > 0.0 or watch.model.movement == WatchModel.Movement.QUARTZ)


func _removable() -> int:
	return watch.model.slots.filter(func(s: SlotDef) -> bool: return s.removable).size()


## Lo que falta, para la línea del banco.
func left() -> String:
	if watch == null:
		return ""
	if kind == STRIP and not rebuilding:
		return "faltan sacar %d de %d" % [_removable() - watch.loose.size(), _removable()]
	if not watch.is_complete():
		return "%d piezas en la bandeja" % watch.loose.size()
	var parts: Array = watch.parts.values()
	if parts.any(func(p: PartInstance) -> bool: return p.condition.revealed and p.condition.is_broken()):
		return "cambia la pieza rota (B)"
	if parts.any(func(p: PartInstance) -> bool: return p.condition.is_broken()):
		return "algo sigue roto: revisa con la lupa"
	if not watch.is_running():
		return "falta aceite en la platina"
	return "dale cuerda (K)"


static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func line() -> String:
	match kind:
		BUILD:
			return "%s · %s" % [build["name"], "terminado" if over else left()]
		REPAIR:
			return "Reparación · %s · %s" % [clock(elapsed), "arreglado" if over else left()]
		STRIP:
			return "%s · %s · %s" % ["Armado" if rebuilding else "Desmontaje", clock(elapsed), "listo" if over else left()]
		CHALLENGE:
			if over:
				return "Desafío %s terminado" % Rarity.TIERS[tier]["name"]
			return "Desafío %s · quedan %s · %s" % [Rarity.TIERS[tier]["name"], clock(maxf(0.0, limit() - elapsed)), left()]
	return ""


## Avanza el reloj del modo. Devuelve [mensaje, es_malo] cuando pasa algo, o [].
func update(delta: float) -> Array:
	if kind == NONE or over or watch == null:
		return []
	elapsed += delta
	if kind == STRIP and not rebuilding:
		if watch.loose.size() < _removable():
			return []
		rebuilding = true
		var t := elapsed
		elapsed = 0.0
		return ["Desarmado entero en %s%s. Ahora vuelve a armarlo." % [clock(t), _record("desmontar:" + watch.model_key(), t)] \
			+ _reward("desmontar:" + watch.model_key(), 10 + _removable() / 2), false]
	if finished():
		over = true
		var id := watch.model_key()
		match kind:
			BUILD:
				return ["%s anda. Quedó guardado en tus creaciones.%s" % [build["name"], _reward("libre:" + id, 25)], false]
			REPAIR:
				return ["¡Anda! Reparado en %s%s%s" % [clock(elapsed), _record("reparar:%d" % tier, elapsed), _reward("reparar:%d" % tier, 20 + 10 * tier)], false]
			STRIP:
				return ["Armado en %s%s y andando.%s" % [clock(elapsed), _record("armar:" + id, elapsed), _reward("armar:" + id, 15 + _removable() / 2)], false]
			CHALLENGE:
				var c: Dictionary = CHALLENGES[tier]
				return ["¡Desafío superado en %s!%s%s" % [clock(elapsed), _record("desafio:%d" % tier, elapsed), _reward("desafio:%d" % tier, c["xp"], c["money"])], false]
	if kind == CHALLENGE and elapsed >= limit():
		over = true
		return ["Se acabó el tiempo. Puedes seguir arreglándolo o intentarlo otra vez (M).", true]
	return []


static func _record(key: String, t: float) -> String:
	var best: float = GameState.records.get(key, INF)
	if t >= best:
		return ""
	GameState.records[key] = snappedf(t, 0.1)
	return "" if best == INF else " (récord)"


## Premio, solo la primera vez.
static func _reward(key: String, xp: int, money := 0) -> String:
	if GameState.rewards.has(key):
		return ""
	GameState.rewards.append(key)
	GameState.add_xp(xp)
	if money > 0:
		GameState.earn(money)
	return "  +%d XP%s" % [xp, "  +" + Pricing.format_money(money) if money > 0 else ""]


## Rarezas completas que todavía no se premiaron. Devuelve los avisos.
static func collect() -> Array:
	var out: Array = []
	for t in Rarity.TIERS.size():
		if all_of(t).all(func(id: String) -> bool: return GameState.in_collection(id)):
			var got := _reward("coleccion:%d" % t, COLLECTION_XP[t])
			if got != "":
				out.append("Colección %s completa%s" % [Rarity.TIERS[t]["name"], got])
	return out
