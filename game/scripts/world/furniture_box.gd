extends "res://scripts/world/box.gd"
## Caja con un mueble guardado, con su imagen en cada cara (dibujos: tools/crear_cajas_muebles.gd). Se lleva,
## se apila y se guarda en el almacén como las demás. Se coloca con un clic y se devuelve con X.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const USED_REFUND := 0.7  ## lo que se devuelve por un mueble que ya se colocó; sin usar, todo

var type := ""
var used := false  ## ya estuvo colocado


func setup_furniture(p_type: String, p_used: bool) -> void:
	type = p_type
	used = p_used
	setup("mueble_" + type, 1)
	watch_id = ""
	add_to_group("furniture_boxes")


func is_stock() -> bool:
	return false


func def() -> Dictionary:
	return Furn.get_def(type)


func refund() -> int:
	return int(round(int(def()["cost"]) * (USED_REFUND if used else 1.0)))


func get_prompt(player) -> String:
	if player.held_box:
		return _rack().get_prompt(player) if shelf >= 0 else ""
	if player.held_watch:
		return ""
	return "E: Coger · X: Devolver · %s" % def()["name"]


func to_save() -> Dictionary:
	return {"furniture": type, "used": used, "count": 1}
