extends "res://scripts/ui/tabs/shop_view.gd"
## Tienda de muebles y equipo. Todo se desbloquea por nivel.

const Furn = preload("res://scripts/core/furniture_catalog.gd")

signal buy_furniture(id: String)


func _categories() -> Array:
	return ["Vitrinas", "Taller", "Decoración", "Equipo"]


func _items() -> Array:
	var out: Array = []
	for f in Furn.FURNITURE:
		out.append({"id": f["id"], "name": f["name"], "category": f["category"], "data": f, "equipment": false})
	for e in Furn.EQUIPMENT:
		out.append({"id": e["id"], "name": e["name"], "category": "Equipo", "data": e, "equipment": true})
	return out


## El equipo no tiene modelo 3D: se muestra su inicial.
func _card_picture(parent: Node, item: Dictionary) -> void:
	if not item["equipment"]:
		super._card_picture(parent, item)
		return
	var l := Kit.label(parent, String(item["name"]).left(1), 56, Color(0.7, 0.85, 1.0))
	l.custom_minimum_size = Vector2(146, 100)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _fill_preview(p, item: Dictionary) -> void:
	p.visible = not item["equipment"]
	if not item["equipment"]:
		p.show_furniture(item["id"])


func _error(item: Dictionary) -> String:
	return GameState.equipment_error(item["id"]) if item["equipment"] else GameState.furniture_error(item["id"])


func _card_info(item: Dictionary) -> Array:
	var d: Dictionary = item["data"]
	if item["equipment"] and GameState.has_equipment(item["id"]):
		return ["Comprado", Color(0.5, 1, 0.6), false]
	if GameState.level() < int(d["level"]):
		return ["Nivel %d" % int(d["level"]), Color(1, 0.6, 0.5), false]
	return [Pricing.format_money(int(d["cost"])), Color.WHITE, _error(item) == ""]


func _fill_detail(box: VBoxContainer, item: Dictionary) -> void:
	var d: Dictionary = item["data"]
	var id: String = item["id"]
	_text(box, d["name"], 20)
	_text(box, d["desc"], 14, Color(1, 1, 1, 0.75))
	if not item["equipment"]:
		var s := Furn.size_of(d)
		var extra := " · máximo %d" % int(d["max"]) if d.has("max") else ""
		_text(box, "%.1f × %.1f m · tienes %d%s" % [s.x, s.z, GameState.furniture_count(id), extra], 13, Color(1, 1, 1, 0.65))
	_text(box, "Nivel %d · %s" % [int(d["level"]), Pricing.format_money(int(d["cost"]))], 16)
	var err := _error(item)
	var buy := Kit.button(box, "Comprar" if item["equipment"] else "Comprar y colocar", func():
		if item["equipment"]:
			_buy_equipment(id)
		else:
			buy_furniture.emit(id))
	buy.custom_minimum_size = Vector2(0, 38)
	buy.disabled = err != ""
	if err != "":
		_text(box, err, 13, Color(1, 0.6, 0.5))


func _buy_equipment(id: String) -> void:
	if GameState.buy_equipment(id):
		message.emit("Has comprado: %s." % Furn.get_equipment(id)["name"])
	else:
		message.emit(GameState.equipment_error(id))
	refresh()
