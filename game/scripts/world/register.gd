extends StaticBody3D
## Mostrador con caja registradora y la cola de clientes.

var queue_points: Array = []  # Vector3 globales, el primero es el que paga
var queue: Array = []
var on_checkout: Callable = func(_customer): pass


func join_queue(c) -> void:
	queue.append(c)
	_update_positions()


func leave_queue(c) -> void:
	queue.erase(c)
	_update_positions()


func _update_positions() -> void:
	for i in queue.size():
		var idx: int = min(i, queue_points.size() - 1)
		queue[i].go_to_queue_spot(queue_points[idx])


func front_ready():
	if queue.is_empty():
		return null
	var c = queue[0]
	return c if c.is_waiting_to_pay() else null


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	var c = front_ready()
	if c:
		return "E: atender al vendedor" if c.is_seller() else "E: cobrar al cliente"
	return "Caja registradora (no hay nadie esperando)"


func interact(_player) -> void:
	var c = front_ready()
	if c:
		on_checkout.call(c)
