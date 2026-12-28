extends HBoxContainer
## Pantalla "Ampliación": plano del local y compra de la siguiente ampliación (por nivel).

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal message(text: String)
signal expansion_bought

var _plan: VBoxContainer
var _info: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	_plan = VBoxContainer.new()
	_plan.custom_minimum_size = Vector2(300, 0)
	_plan.add_theme_constant_override("separation", 3)
	add_child(_plan)
	_info = VBoxContainer.new()
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.add_theme_constant_override("separation", 10)
	add_child(_info)


func refresh() -> void:
	for c in _plan.get_children() + _info.get_children():
		c.queue_free()
	# Plano: el fondo arriba, la fachada abajo
	Kit.label(_plan, "Plano del local", 18, Color(0.7, 0.85, 1.0))
	var back := HBoxContainer.new()
	back.add_theme_constant_override("separation", 3)
	_plan.add_child(back)
	for t in ["Almacén", "Oficina"]:
		var room := Kit.card(back, Color(0.17, 0.26, 0.36))
		room.custom_minimum_size = Vector2(138.5, 60)
		Kit.label(room, t, 15)
	for i in range(Furn.EXPANSIONS.size() - 1, -1, -1):
		var e: Dictionary = Furn.EXPANSIONS[i]
		var owned := GameState.expansion > i
		var next := GameState.expansion == i
		var bg := Color(0.2, 0.35, 0.25) if owned else (Color(0.25, 0.23, 0.15) if next else Color(0.14, 0.14, 0.16))
		var border := Color(0.95, 0.75, 0.25) if next else Color(0, 0, 0, 0)
		var block := Kit.card(_plan, bg, border)
		block.custom_minimum_size = Vector2(280, 66)
		Kit.label(block, "%s\n%s" % [e["name"], "Comprada" if owned else ("Disponible a nivel %d" % int(e["level"]))], 15,
			Color.WHITE if owned or next else Color(0.6, 0.6, 0.6))
	var base := Kit.card(_plan, Color(0.2, 0.35, 0.25))
	base.custom_minimum_size = Vector2(280, 100)
	Kit.label(base, "Salón inicial (12 × 10 m)", 15)
	Kit.label(_plan, "(abajo: puerta y calle)", 14, Color(1, 1, 1, 0.6))
	# Información y compra
	Kit.label(_info, "Ampliar la tienda", 22, Color(0.7, 0.85, 1.0))
	var depth := 10.0 + 5.0 * GameState.expansion
	Kit.label(_info, "Tamaño actual: 12 × %d m" % int(depth), 16)
	if GameState.expansion >= Furn.EXPANSIONS.size():
		Kit.label(_info, "Ya tienes la tienda más grande.", 16, Color(0.5, 1, 0.6))
		return
	var e: Dictionary = Furn.EXPANSIONS[GameState.expansion]
	Kit.label(_info, e["name"], 20)
	Kit.label(_info, e["desc"], 15, Color(1, 1, 1, 0.75))
	Kit.label(_info, "Nivel necesario: %d   ·   Precio: %s" % [int(e["level"]), Pricing.format_money(int(e["cost"]))], 16)
	var err := GameState.expansion_error()
	var b := Kit.button(_info, "Comprar ampliación", _buy)
	b.custom_minimum_size = Vector2(220, 40)
	b.disabled = err != ""
	if err != "":
		Kit.label(_info, err, 15, Color(1, 0.6, 0.5))


func _buy() -> void:
	if GameState.buy_expansion():
		message.emit("¡Tienda ampliada! Tienes más espacio al fondo para nuevos muebles.")
		expansion_bought.emit()
	else:
		message.emit(GameState.expansion_error())
	refresh()
