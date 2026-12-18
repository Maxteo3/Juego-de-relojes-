class_name SlotDef
extends Resource
## Hueco de un modelo de reloj: qué pieza va, dónde, y qué la tapa.

@export var slot: StringName
@export var default_part: PartDef
## Piezas que están "encima": deben quitarse antes de poder quitar esta.
@export var blocked_by: Array[StringName] = []
@export var removable: bool = true
@export var required_to_run: bool = false
@export var local_position: Vector3 = Vector3.ZERO
@export var explode_offset: Vector3 = Vector3(0, 0.01, 0)
