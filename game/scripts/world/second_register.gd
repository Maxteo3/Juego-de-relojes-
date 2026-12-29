extends "res://scripts/world/furniture.gd"
## La segunda caja: un mostrador como el principal que se compra y se coloca como un mueble. La cola, el
## cajón y el posnet los lleva su `reg` (register.gd).

const RegisterScript = preload("res://scripts/world/register.gd")

var reg


func _build_visual() -> void:
	reg = RegisterScript.new()
	reg.rotation.y = PI / 2.0  # en la caja los clientes están hacia -X; en un mueble, hacia +Z
	add_child(reg)
	reg.build()
	reg.queue_points = [Vector3(-0.9, 0, 0), Vector3(-1.7, 0, 0), Vector3(-2.5, 0, 0), Vector3(-2.5, 0, 0.8), Vector3(-2.5, 0, 1.6)]


func get_prompt(player) -> String:
	var t: String = reg.get_prompt(player)
	return t if t != "" or not reg.queue.is_empty() else super.get_prompt(player)


func interact(player) -> void:
	reg.interact(player)
