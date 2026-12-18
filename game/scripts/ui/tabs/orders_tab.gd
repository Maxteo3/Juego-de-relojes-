extends VBoxContainer
## Pantalla "Pedidos y precios": cajas de relojes nuevos (con licencia) y lotes de usados.

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

signal message(text: String)

var _rows: Dictionary = {}
var _lot_btn: Button
var _lot_info: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for h in ["Modelo", "Gama", "Licencia", "Precio mercado", "Tu precio (€)", "Margen", "Pedido"]:
		Kit.label(grid, h, 15, Color(0.7, 0.8, 1.0))
	for w in Catalog.WATCHES:
		var id: String = w["id"]
		Kit.label(grid, w["name"], 16, Catalog.watch_color(id).lightened(0.3))
		Kit.label(grid, w["tier"], 16)
		var lic := Kit.label(grid, "", 15)
		Kit.label(grid, Pricing.format_money(int(w["market"])), 16)
		var spin := SpinBox.new()
		spin.min_value = 0.01
		spin.max_value = 99999
		spin.step = 0.01
		spin.value = GameState.get_price(id) / 100.0
		spin.custom_minimum_size = Vector2(120, 0)
		spin.value_changed.connect(_on_price.bind(id))
		grid.add_child(spin)
		var margin := Kit.label(grid, "", 16)
		var buy := Kit.button(grid, "", func(): _order(id))
		_rows[id] = {"lic": lic, "spin": spin, "margin": margin, "buy": buy}
	var tip := Kit.label(self, "Si el precio supera el de mercado, menos clientes compran. Con un 50 % más caro, nadie compra.", 13, Color(1, 1, 1, 0.6))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	Kit.section(self, "Relojes usados para el taller")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	_lot_btn = Kit.button(row, "Comprar lote sorpresa · %s" % Pricing.format_money(GameState.LOT_COST), _buy_lot)
	_lot_info = Kit.label(row, "", 14, Color(1, 1, 1, 0.7))


func refresh() -> void:
	for id in _rows:
		var r: Dictionary = _rows[id]
		var w := Catalog.get_watch(id)
		var has := GameState.has_license(id)
		r["lic"].text = "Sí" if has else "No"
		r["lic"].modulate = Color(0.5, 1, 0.5) if has else Color(1, 0.55, 0.45)
		r["spin"].editable = has
		r["buy"].disabled = not has
		r["buy"].text = ("Pedir caja x%d · %s" % [int(w["box"]), Pricing.format_money(GameState.box_cost(id))]) if has else "Necesitas la licencia"
		var m := GameState.get_price(id) - int(w["cost"])
		r["margin"].text = Pricing.format_money(m)
		r["margin"].modulate = Color(0.5, 1, 0.5) if m > 0 else Color(1, 0.5, 0.5)
	var err := GameState.lot_error()
	_lot_btn.disabled = err != ""
	_lot_info.text = err if err != "" else "Un reloj usado al azar: puede valer más o menos. Míralo en el banco."


func _on_price(v: float, id: String) -> void:
	GameState.set_price(id, roundi(v * 100.0))
	refresh()


func _order(id: String) -> void:
	if GameState.order(id, 1):
		message.emit("Pedido hecho: el camión traerá la caja de %s a la zona de entrega." % Catalog.watch_name(id))
	else:
		message.emit("No tienes dinero suficiente para esa caja.")
	refresh()


func _buy_lot() -> void:
	var w := GameState.buy_lot(randi())
	if w:
		message.emit("Lote comprado: %s. Lo tienes en el banco de relojero." % w.display_name())
	refresh()
