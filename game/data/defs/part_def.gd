class_name PartDef
extends Resource
## Definición fija de una pieza (catálogo). El estado de una pieza concreta va en PartInstance.

enum Category { CASE, STRAP, CASEBACK, CROWN, BEZEL, CRYSTAL, HANDS, DIAL, MOVEMENT,
	BARREL, GEARS, BRIDGE, ESCAPEMENT, BALANCE, ROTOR, MODULE }  ## el interior, en los que se desarman del todo

@export var id: StringName
@export var display_name: String
@export var category: Category = Category.CASE
@export var base_value: int = 1000  ## céntimos, pieza nueva
@export var tool_required: StringName = &""  ## vacío = sale a mano
@export var allowed_actions: Array[StringName] = [&"clean"]
@export var mesh_scene: PackedScene  ## opcional: modelo final; si falta se genera uno provisional
@export_group("Prototipo")
@export var proto_color: Color = Color(0.8, 0.8, 0.82)
@export_range(0.0, 1.0) var proto_metallic: float = 1.0
@export_range(0.0, 1.0) var proto_roughness: float = 0.3
