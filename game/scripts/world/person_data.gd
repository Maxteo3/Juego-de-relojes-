class_name PersonData
extends Resource
## Una persona ya preparada (malla con pesos, huesos y medidas). La genera tests/bake_people.gd.

@export var mesh: ArrayMesh
@export var skin: Skin
@export var bones: Array = []
@export var feet: Array = []
@export var height := 1.8
@export var hand_r := Vector3.ZERO
## Cuánto se abre cada brazo en reposo (radianes): al animar se recoge hacia el cuerpo.
@export var splay := PackedFloat32Array([0.0, 0.0])
