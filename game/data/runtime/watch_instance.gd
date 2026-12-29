class_name WatchInstance
extends RefCounted
## Un reloj concreto. `parts` = montadas en el reloj; `loose` = desmontadas (en la bandeja).
##
## Regla de dependencias (SlotDef.blocked_by = lo que está encima):
## - Quitar X: nada de blocked_by(X) puede estar montado.
## - Montar X: todo S con X en blocked_by(S) (lo que está debajo) debe estar montado,
##   y nada de blocked_by(X) puede estar montado.

enum Auth { ORIGINAL, REPLICA_CRUDE, REPLICA_GOOD, REPLICA_PERFECT }
## Por debajo de esta lubricación el movimiento está seco y no anda.
const DRY_LIMIT := 10.0
## Ediciones especiales (solo salen en subastas) y cuánto multiplican el valor.
const EDITIONS := ["", "Primera serie", "Edición numerada", "Prototipo"]
const EDITION_VALUE := [1.0, 1.6, 2.5, 4.0]
const AUTH_NAMES := ["Original", "Réplica burda", "Réplica buena", "Réplica casi perfecta"]

## Piezas que en otros relojes (o en partidas anteriores) venían dentro de otra, y de cuál.
const INSIDE_OF := {&"hour_hand": &"hands", &"minute_hand": &"hands", &"second_hand": &"hands",
	&"center_wheel": &"gears", &"third_wheel": &"gears", &"fourth_wheel": &"gears", &"remontoir": &"gears", &"gears": &"movement",
	&"mainspring": &"barrel", &"barrel": &"movement", &"stem": &"crown", &"fork": &"escapement", &"escapement": &"movement",
	&"hairspring": &"balance", &"regulator": &"balance", &"balance": &"movement", &"bridge": &"movement", &"motion": &"movement",
	&"ring": &"movement", &"rotor": &"movement", &"module": &"movement",
	&"screw_1": &"bridge", &"screw_2": &"bridge", &"screw_3": &"bridge", &"screw_4": &"bridge", &"screw_5": &"bridge", &"screw_6": &"bridge"}

var uid: String = ""
var model: WatchModel
var parts: Dictionary = {}
var loose: Dictionary = {}
## Autenticidad real (el jugador no la ve hasta comprobarla).
var authenticity: int = Auth.ORIGINAL
## Mejor herramienta usada para comprobarla (0 = nunca, 1 lupa, 2 kit, 3 analizador).
var auth_checked: int = 0
var auth_detected := false
## Lo diste por original en el puesto de autenticidad (puedes haberte equivocado).
var auth_passed := false
## "storage", "bench", "hand" (lo lleva el jugador), "case:<uid>:<hueco>" o "sold".
var location := "storage"
## Precio de venta que pone el jugador (céntimos).
var list_price := 0
## Marcha: segundos que adelanta (+) o atrasa (-) al día, y descentrado del tic-tac (ms).
var rate := 0.0
var beat := 0.0
## Ya se ajustó en el cronocomparador, y precisión conseguida (0..1).
var regulated := false
var precision := 0.0
## Salió nuevo de tu vitrina (no es de segunda mano).
var factory := false
var edition := 0  ## índice en EDITIONS
## Cuerda que le queda al muelle real (0 a 1).
var wound := 0.6


## Un movimiento sin ajustar (de segunda mano o recién cambiado).
func randomize_rate(rng: RandomNumberGenerator) -> void:
	regulated = false
	precision = 0.0
	rate = rng.randf_range(35.0, 140.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	beat = rng.randf_range(1.5, 5.0) * (1.0 if rng.randf() < 0.5 else -1.0)


func _init(p_model: WatchModel = null) -> void:
	model = p_model


func slot_def(slot: StringName) -> SlotDef:
	for s in model.slots:
		if s.slot == slot:
			return s
	return null


func is_installed(slot: StringName) -> bool:
	return parts.has(slot)


func part(slot: StringName) -> PartInstance:
	if parts.has(slot):
		return parts[slot]
	return loose.get(slot)


## Piezas montadas que tapan `slot` (hay que quitarlas antes).
func removal_blockers(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var s := slot_def(slot)
	if s:
		for b in s.blocked_by:
			if parts.has(b):
				out.append(b)
	return out


## Piezas de debajo que faltan para poder montar `slot`.
func missing_supports(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for s in model.slots:
		if slot in s.blocked_by and not parts.has(s.slot):
			out.append(s.slot)
	return out


func remove(slot: StringName) -> bool:
	var s := slot_def(slot)
	if s == null or not s.removable or not parts.has(slot) or not removal_blockers(slot).is_empty():
		return false
	loose[slot] = parts[slot]
	parts.erase(slot)
	return true


func install(slot: StringName) -> bool:
	if not loose.has(slot) or not missing_supports(slot).is_empty() or not removal_blockers(slot).is_empty():
		return false
	parts[slot] = loose[slot]
	loose.erase(slot)
	return true


func is_complete() -> bool:
	return parts.size() == model.slots.size()


func is_running() -> bool:
	for s in model.slots:
		if s.required_to_run:
			var p: PartInstance = parts.get(s.slot)
			if p == null or p.condition.is_broken():
				return false
			if p.def.category == PartDef.Category.MOVEMENT and p.condition.lubrication < DRY_LIMIT:
				return false
	return true


## ¿Se puede seguir vendiendo como nuevo? Montado entero, andando y con todo lo suyo impecable.
func is_new() -> bool:
	return factory and is_complete() and is_running() and originality() >= 1.0 and average_quality() > 0.97


func originality() -> float:
	var n := 0
	var orig := 0
	for p in parts.values() + loose.values():
		n += 1
		if p.condition.is_original:
			orig += 1
	return float(orig) / float(max(n, 1))


func average_quality(apparent: bool = false) -> float:
	if parts.is_empty():
		return 0.0
	var total := 0.0
	for p in parts.values():
		total += p.condition.quality(apparent)
	return total / parts.size()


func is_replica() -> bool:
	return authenticity != Auth.ORIGINAL


func display_name() -> String:
	return model.full_name() + (" · " + EDITIONS[edition] if edition > 0 else "")


## Color de la caja, para dibujar el reloj en vitrinas y en las manos.
## Nombre del modelo (p. ej. "diver_1968"): sirve para buscar su modelo 3D realista.
func model_key() -> String:
	return model.resource_path.get_file().get_basename() if model else ""


func case_color() -> Color:
	var p := part(&"case")
	return p.def.proto_color if p else Color.WHITE