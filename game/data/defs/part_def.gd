class_name PartDef
extends Resource
## Definición fija de una pieza (catálogo). El estado de una pieza concreta va en PartInstance.

enum Category { CASE, STRAP, CASEBACK, CROWN, BEZEL, CRYSTAL, HANDS, DIAL, MOVEMENT,
	BARREL, GEARS, BRIDGE, ESCAPEMENT, BALANCE, ROTOR, MODULE,  ## el interior, en los que se desarman del todo
	HOUR_HAND, MINUTE_HAND, SECOND_HAND, STEM, MOTION, MAINSPRING, CENTER_WHEEL, THIRD_WHEEL, FOURTH_WHEEL, SCREW,
	FORK, HAIRSPRING, REGULATOR, REMONTOIR, RING }
## Las que van con la cara buena hacia el fondo: en la bandeja se dejan dadas vuelta.
const FACE_DOWN := [Category.BARREL, Category.GEARS, Category.BRIDGE, Category.ESCAPEMENT, Category.BALANCE, Category.ROTOR, Category.MAINSPRING,
	Category.CENTER_WHEEL, Category.THIRD_WHEEL, Category.FOURTH_WHEEL, Category.SCREW, Category.FORK, Category.HAIRSPRING, Category.REGULATOR, Category.REMONTOIR]
## Las más chicas: van en la bandeja de casillas pequeñas.
const TINY := [Category.HOUR_HAND, Category.MINUTE_HAND, Category.SECOND_HAND, Category.STEM, Category.MAINSPRING, Category.SCREW,
	Category.FORK, Category.HAIRSPRING, Category.REGULATOR, Category.REMONTOIR]

@export var id: StringName
@export var display_name: String
@export var category: Category = Category.CASE
@export var base_value: int = 1000  ## céntimos, pieza nueva
@export var tool_required: StringName = &""  ## vacío = sale a mano
@export var allowed_actions: Array[StringName] = [&"clean"]
@export var bare := false  ## lo que suele llevar dentro (áncora, espiral) va en una pieza aparte
@export var weight := 1.0  ## gramos
@export var mesh_scene: PackedScene  ## opcional: modelo final; si falta se genera uno provisional
@export_group("Prototipo")
@export var proto_color: Color = Color(0.8, 0.8, 0.82)
@export_range(0.0, 1.0) var proto_metallic: float = 1.0
@export_range(0.0, 1.0) var proto_roughness: float = 0.3
