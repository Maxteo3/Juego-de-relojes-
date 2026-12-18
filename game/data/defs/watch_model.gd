class_name WatchModel
extends Resource
## Modelo de reloj (catálogo). Las marcas son inventadas.

enum Kind { DRESS, DIVER, CHRONOGRAPH, POCKET, FIELD }
enum Movement { QUARTZ, MANUAL, AUTOMATIC }

@export var id: StringName
@export var brand: String
@export var model_name: String
@export var kind: Kind = Kind.DIVER
@export var movement: Movement = Movement.AUTOMATIC
@export var year: int = 1970
@export var mint_value: int = 50000  ## céntimos: perfecto y 100 % original
@export_range(0.0, 1.0) var rarity: float = 0.3
@export var slots: Array[SlotDef] = []


func full_name() -> String:
	return "%s %s (%d)" % [brand, model_name, year]
