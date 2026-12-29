extends "res://scripts/ui/tabs/shop_view.gd"
## Tienda de muebles y equipo. Todo se desbloquea por nivel.

const Furn = preload("res://scripts/core/furniture_catalog.gd")

const MODELS := "res://assets/models/mueble_"
## Muestras de los materiales de cada mueble: [nombre, textura o color].
const MATERIALS := {
	"sofa": [["Cuero coñac", "sofa_cuero_albedo"], ["Nogal", "sofa_nogal_albedo"], ["Latón", Color(0.85, 0.65, 0.32)]],
	"floor_lamp": [["Lino plisado", "floor_lamp_lino_albedo"], ["Latón", Color(0.85, 0.65, 0.32)]],
	"floor_clock": [["Nogal", "floor_clock_nogal_albedo"], ["Esfera", "floor_clock_esfera2"], ["Latón", Color(0.85, 0.65, 0.32)]],
}

signal buy_furniture(id: String)


func _ready() -> void:
	super()
	GameState.design_changed.connect(func():  # llevan escrito el nombre de la tienda
		for id in ["school", "ads", "wholesale"]:
			_fill_preview(cards[id]["picture"], cards[id]["item"]))


func _categories() -> Array:
	return ["Vitrinas", "Cajas", "Taller", "Decoración", "Equipo"]


func _items() -> Array:
	var out: Array = []
	for f in Furn.FURNITURE:
		out.append({"id": f["id"], "name": f["name"], "category": f["category"], "data": f, "equipment": false})
	for e in Furn.EQUIPMENT:
		out.append({"id": e["id"], "name": e["name"], "category": "Equipo", "data": e, "equipment": true})
	return out


func _fill_preview(p, item: Dictionary) -> void:
	if item["equipment"]:
		p.show_equipment(item["id"])
	else:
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
		var packed := GameState.packed_count(id)
		var extra := " · máximo %d" % int(d["max"]) if d.has("max") else ""
		_text(box, "%.1f × %.1f m · tienes %d%s%s" % [s.x, s.z, GameState.furniture_count(id) + packed, " (%d en caja)" % packed if packed > 0 else "", extra], 13, Color(1, 1, 1, 0.65))
	if MATERIALS.has(id):
		_swatches(box, MATERIALS[id])
	if not item["equipment"]:
		_text(box, "Si no lo colocas ahora, queda guardado en su caja.", 13, Color(1, 1, 1, 0.6))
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


func _swatches(box: Node, list: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for e in list:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		row.add_child(v)
		var pic: Control
		if e[1] is Color:
			pic = ColorRect.new()
			pic.color = e[1]
		else:
			pic = TextureRect.new()
			pic.texture = load(MODELS + e[1] + ".webp")
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(90, 40)
		v.add_child(pic)
		Kit.label(v, e[0], 12, Color(1, 1, 1, 0.75))


func _buy_equipment(id: String) -> void:
	if GameState.buy_equipment(id):
		message.emit("Has comprado: %s." % Furn.get_equipment(id)["name"])
	else:
		message.emit(GameState.equipment_error(id))
	refresh()
