extends "res://scripts/ui/tabs/shop_view.gd"
## Tienda mayorista: cajas de relojes nuevos (con licencia) y lotes de usados.

const Catalog = preload("res://scripts/core/catalog.gd")

var boxes := 1
var _lot_btn: Button
var _lot_info: Label


func _ready() -> void:
	super._ready()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_footer.add_child(row)
	_lot_btn = Kit.button(row, "Comprar lote sorpresa · %s" % Pricing.format_money(GameState.LOT_COST), _buy_lot)
	_lot_info = Kit.label(row, "", 13, Color(1, 1, 1, 0.7))
	_lot_info.clip_text = true
	_lot_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _categories() -> Array:
	var out: Array = []
	for w in Catalog.WATCHES:
		if not out.has(w["tier"]):
			out.append(w["tier"])
	return out


func _items() -> Array:
	return Catalog.WATCHES.map(func(w): return {"id": w["id"], "name": w["name"], "category": w["tier"], "data": w})


func _fill_preview(p, item: Dictionary) -> void:
	p.show_watch(item["id"])


## Sin licencia el reloj se ve ennegrecido.
func _picture_tint(item: Dictionary) -> Color:
	return Color.WHITE if GameState.has_license(item["id"]) else Color(0.07, 0.07, 0.08)


func _card_info(item: Dictionary) -> Array:
	var id: String = item["id"]
	if GameState.has_license(id):
		return ["Caja %s" % Pricing.format_money(GameState.box_cost(id)), Color(0.6, 1, 0.65), GameState.money >= GameState.box_cost(id)]
	return ["Sin licencia", Color(1, 0.6, 0.5), false]


func _fill_detail(box: VBoxContainer, item: Dictionary) -> void:
	var id: String = item["id"]
	var w: Dictionary = item["data"]
	var has := GameState.has_license(id)
	_text(box, w["name"], 20, Catalog.watch_color(id).lightened(0.3))
	_text(box, "Gama %s · caja de %d · mercado %s" % [w["tier"], int(w["box"]), Pricing.format_money(int(w["market"]))], 13, Color(1, 1, 1, 0.7))
	if not has:
		_text(box, "Necesitas la licencia (nivel %d). Cómprala en la pestaña Licencias." % int(w["license_level"]), 14, Color(1, 0.6, 0.5))
		return
	var price_row := HBoxContainer.new()
	box.add_child(price_row)
	Kit.label(price_row, "Tu precio (€)", 14)
	var spin := SpinBox.new()
	spin.min_value = 0.01
	spin.max_value = 99999
	spin.step = 0.01
	spin.value = GameState.get_price(id) / 100.0
	price_row.add_child(spin)
	var margin := _text(box, "", 14)
	var show_margin := func():
		var m := GameState.get_price(id) - int(w["cost"])
		margin.text = "Margen por reloj: %s" % Pricing.format_money(m)
		margin.modulate = Color(0.5, 1, 0.5) if m > 0 else Color(1, 0.5, 0.5)
	show_margin.call()
	spin.value_changed.connect(func(v: float):
		GameState.set_price(id, roundi(v * 100.0))
		show_margin.call())
	var qty := HBoxContainer.new()
	box.add_child(qty)
	Kit.label(qty, "Cajas", 14)
	Kit.button(qty, "  −  ", func(): boxes = maxi(boxes - 1, 1); refresh())
	Kit.label(qty, str(boxes), 18)
	Kit.button(qty, "  +  ", func(): boxes = mini(boxes + 1, 10); refresh())
	var total := GameState.box_cost(id) * boxes
	var buy := Kit.button(box, "Pedir %d relojes · %s" % [int(w["box"]) * boxes, Pricing.format_money(total)], func(): _order(id))
	buy.custom_minimum_size = Vector2(0, 38)
	buy.disabled = GameState.money < total


func select(id: String) -> void:
	boxes = 1
	super.select(id)


func refresh() -> void:
	super.refresh()
	var err := GameState.lot_error()
	_lot_btn.disabled = err != ""
	_lot_info.text = err if err != "" else "Un reloj usado al azar, para el banco."


func _order(id: String) -> void:
	if GameState.order(id, boxes):
		message.emit("Pedido hecho: el camión traerá %d caja(s) de %s." % [boxes, Catalog.watch_name(id)])
	else:
		message.emit("No tienes dinero suficiente.")
	refresh()


func _buy_lot() -> void:
	var w := GameState.buy_lot(randi())
	if w:
		message.emit("Lote comprado: %s. Lo tienes en el banco de relojero." % w.display_name())
	refresh()
