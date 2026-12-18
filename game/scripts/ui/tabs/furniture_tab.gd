extends ScrollContainer
## Pantalla "Muebles y equipo": vitrinas, banco de taller, decoración y equipamiento.
## Todo se desbloquea por nivel. Los muebles se compran tantas veces como quieras.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const CATEGORIES := ["Vitrinas", "Taller", "Decoración"]

signal message(text: String)
signal buy_furniture(id: String)

var _list: VBoxContainer


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var intro := Kit.label(_list, "Compra un mueble y colócalo en la tienda (clic para confirmar, R para girar). Subir de nivel desbloquea muebles nuevos.", 14, Color(1, 1, 1, 0.75))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	for cat in CATEGORIES:
		Kit.section(_list, cat)
		for f in Furn.FURNITURE:
			if f["category"] == cat:
				_row(f, false)
	Kit.section(_list, "Equipamiento de autenticidad")
	for e in Furn.EQUIPMENT:
		_row(e, true)


func _row(d: Dictionary, is_equipment: bool) -> void:
	var need := int(d["level"])
	var locked := GameState.level() < need
	var card := Kit.card(_list, Color(0.13, 0.13, 0.15) if locked else Color(0.15, 0.16, 0.2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	card.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	Kit.label(info, d["name"], 18, Color(0.6, 0.6, 0.6) if locked else Color.WHITE)
	var extra := ""
	if not is_equipment:
		var s := Furn.size_of(d)
		extra = "  ·  %.1f × %.1f m" % [s.x, s.z]
		if d.has("max"):
			extra += "  ·  máximo %d" % int(d["max"])
	Kit.label(info, d["desc"] + extra, 13, Color(1, 1, 1, 0.65))
	var lv_l := Kit.label(h, "Nivel %d" % need, 15, Color(1, 0.6, 0.5) if locked else Color(0.7, 0.9, 1.0))
	lv_l.custom_minimum_size = Vector2(70, 0)
	var cost_l := Kit.label(h, Pricing.format_money(int(d["cost"])), 16)
	cost_l.custom_minimum_size = Vector2(110, 0)
	var id: String = d["id"]
	var b: Button
	if is_equipment:
		if GameState.has_equipment(id):
			var done_l := Kit.label(h, "Comprado", 16, Color(0.5, 1, 0.6))
			done_l.custom_minimum_size = Vector2(170, 0)
			return
		b = Kit.button(h, "Comprar", func(): _buy_equipment(id))
		b.disabled = GameState.equipment_error(id) != ""
	else:
		b = Kit.button(h, "Comprar y colocar", func(): buy_furniture.emit(id))
		b.disabled = GameState.furniture_error(id) != ""
	b.custom_minimum_size = Vector2(170, 0)
	if b.disabled:
		b.tooltip_text = GameState.equipment_error(id) if is_equipment else GameState.furniture_error(id)
		if locked:
			b.text = "Bloqueado"


func _buy_equipment(id: String) -> void:
	if GameState.buy_equipment(id):
		message.emit("Has comprado: %s." % Furn.get_equipment(id)["name"])
	else:
		message.emit(GameState.equipment_error(id))
	refresh()
