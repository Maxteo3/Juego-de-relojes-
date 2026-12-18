extends VBoxContainer
## Pantalla "Licencias": una licencia por marca de reloj. Se habilitan por nivel y se pagan.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal message(text: String)

var _grid: GridContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var intro := Kit.label(self, "Para vender una marca nueva necesitas su licencia de distribución. Las marcas más caras piden más nivel.", 14, Color(1, 1, 1, 0.75))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	add_child(_grid)


func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for w in Catalog.WATCHES:
		var id: String = w["id"]
		var owned := GameState.has_license(id)
		var need := int(w["license_level"])
		var locked := GameState.level() < need
		var bg := Color(0.12, 0.2, 0.14) if owned else (Color(0.13, 0.13, 0.15) if locked else Color(0.16, 0.17, 0.24))
		var border := Color(0.4, 0.9, 0.5) if owned else (Color(0, 0, 0, 0) if locked else Color(0.95, 0.75, 0.25))
		var card := Kit.card(_grid, bg, border)
		card.custom_minimum_size = Vector2(310, 150)
		var v := VBoxContainer.new()
		card.add_child(v)
		Kit.label(v, w["name"], 22, Catalog.watch_color(id).lightened(0.35) if not locked else Color(0.6, 0.6, 0.6))
		Kit.label(v, "Gama %s · venta ~%s" % [w["tier"], Pricing.format_money(int(w["market"]))], 14, Color(1, 1, 1, 0.7))
		Kit.label(v, "Nivel necesario: %d" % need, 15, Color(1, 0.6, 0.5) if locked else Color(1, 1, 1))
		if owned:
			Kit.label(v, "Licencia comprada", 17, Color(0.5, 1, 0.6))
		elif locked:
			Kit.label(v, "Bloqueada hasta el nivel %d" % need, 16, Color(0.65, 0.65, 0.65))
		else:
			var cost := int(w["license_cost"])
			var b := Kit.button(v, "Comprar licencia · %s" % Pricing.format_money(cost), func(): _buy(id))
			b.disabled = GameState.money < cost


func _buy(id: String) -> void:
	if GameState.buy_license(id):
		message.emit("¡Licencia de %s comprada! Ya puedes pedir sus cajas." % Catalog.watch_name(id))
	else:
		message.emit(GameState.license_error(id))
	refresh()
