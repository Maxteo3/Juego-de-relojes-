class_name Restoration
extends RefCounted
## Restaurar piezas: limpiar, pulir, lubricar y cambiar por recambios.
## Solo se trabaja con piezas desmontadas (la caja, que no se desmonta, siempre).
## Las funciones check_* devuelven "" si se puede, o el motivo para el jugador.

const ACTIONS := {
	"clean": {"name": "Limpiar", "verb": "Limpiada", "cost": 200, "machine": "cleaner"},
	"polish": {"name": "Pulir", "verb": "Pulida", "cost": 300, "machine": "polisher"},
	"lubricate": {"name": "Lubricar", "verb": "Lubricada", "cost": 400, "machine": "oiler"},
}
const DIRT_LIMIT := 30.0  ## más sucia que esto no se puede pulir ni lubricar
const GENERIC_FACTOR := 0.35  ## un recambio genérico cuesta esto del original
const XP_ACTION := 3
const XP_REPLACE := 2


static func action_for_machine(machine: String) -> String:
	for a in ACTIONS:
		if ACTIONS[a]["machine"] == machine:
			return a
	return ""


static func action_cost(action: String) -> int:
	return int(ACTIONS[action]["cost"]) if ACTIONS.has(action) else 0


static func check_action(w: WatchInstance, slot: StringName, action: String) -> String:
	var p := w.part(slot)
	if p == null or not ACTIONS.has(action):
		return "No se puede"
	if w.is_installed(slot) and w.slot_def(slot).removable:
		return "Desmóntala primero para trabajarla"
	if not p.def.allowed_actions.has(StringName(action)):
		return "Esta pieza no se puede %s" % String(ACTIONS[action]["name"]).to_lower()
	var c := p.condition
	match action:
		"clean":
			if c.dirt < 1.0 and not dull(p):
				return "Ya está limpia"
		"polish":
			if c.dirt >= DIRT_LIMIT:
				return "Límpiala antes de pulirla"
			if c.polish > 99.0:
				return "Ya está pulida"
		"lubricate":
			if c.dirt >= DIRT_LIMIT:
				return "Límpiala antes: el aceite sobre suciedad no sirve"
			if c.lubrication > 99.0:
				return "Ya está lubricada"
	return ""


## Aplica la acción (sin cobrar: eso lo hace quien llama). Devuelve el mensaje.
static func apply(w: WatchInstance, slot: StringName, action: String) -> String:
	var c := w.part(slot).condition
	match action:
		"clean":
			c.dirt = 0.0
			if dull(w.part(slot)):
				c.polish = 100.0
		"polish":
			c.polish = 100.0
		"lubricate":
			c.lubrication = 100.0
	return "%s: %s" % [ACTIONS[action]["verb"], w.part(slot).display_name()]


## Sin brillo y sin poder ir a la pulidora (ruedas, muelles...): se lo devuelve el lavado.
static func dull(p: PartInstance) -> bool:
	return p.condition.polish <= 99.0 and not p.def.allowed_actions.has(&"polish")


## Las demás piezas chicas sueltas y sucias que entran en el mismo lavado que `slot`.
static func basket(w: WatchInstance, slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not is_small(w.part(slot)):
		return out
	for s: StringName in w.loose:
		if s != slot and is_small(w.part(s)) and check_action(w, s, "clean") == "":
			out.append(s)
	return out


## Entra en el canasto de la lavadora con las demás.
static func is_small(p: PartInstance) -> bool:
	return p.def.category in PartDef.FACE_DOWN + PartDef.TINY


static func replacement_cost(p: PartInstance, original: bool) -> int:
	var base := p.def.base_value
	return base if original else max(100, int(base * GENERIC_FACTOR))


static func check_replace(w: WatchInstance, slot: StringName) -> String:
	var s := w.slot_def(slot)
	if s == null or w.part(slot) == null:
		return "No se puede"
	if not s.removable:
		return "La caja es la base del reloj: no tiene recambio"
	if w.is_installed(slot):
		return "Desmóntala primero para cambiarla"
	return ""


## Cambia la pieza suelta por una nueva. Original = recambio de la marca; si no, genérico.
static func replace(w: WatchInstance, slot: StringName, original: bool) -> PartInstance:
	var old := w.part(slot)
	var c := PartCondition.new()
	c.is_original = original
	c.revealed = true
	var p := PartInstance.new(old.def, c)
	w.loose[slot] = p
	if old.def.category == PartDef.Category.MOVEMENT:  # movimiento nuevo: hay que ajustarlo otra vez
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		w.randomize_rate(rng)
	return p
