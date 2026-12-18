class_name PartInstance
extends RefCounted
## Una pieza concreta: definición + estado.

var def: PartDef
var condition: PartCondition


func _init(p_def: PartDef = null, p_condition: PartCondition = null) -> void:
	def = p_def
	condition = p_condition if p_condition else PartCondition.new()


func display_name() -> String:
	return def.display_name if def else "?"
