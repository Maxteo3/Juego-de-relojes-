extends "res://scripts/ui/panel_base.gd"
## Gestión de una vitrina de ocasión: poner relojes usados, retirarlos y fijar su precio.

const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

var case_node = null
var _list: VBoxContainer


func _ready() -> void:
	build("Vitrina de ocasión", Vector2(820, 520))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func open_for(c) -> void:
	case_node = c
	refresh()
	open_panel()


func close_panel() -> void:
	case_node = null
	super.close_panel()


func refresh() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	if case_node == null:
		return
	Kit.section(_list, "En la vitrina (%d/%d)" % [case_node.displayed().size(), case_node.capacity])
	for i in case_node.capacity:
		var w: WatchInstance = case_node.slots[i]
		if w == null:
			continue
		var row := _row(w)
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 99999
		spin.step = 1
		spin.value = w.list_price / 100.0
		spin.suffix = "€"
		spin.custom_minimum_size = Vector2(110, 0)
		var opinion := Kit.label(row, "", 13)
		opinion.custom_minimum_size = Vector2(190, 0)
		opinion.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		spin.value_changed.connect(func(v: float):
			_on_price(v, w)
			_show_opinion(opinion, w))
		_show_opinion(opinion, w)
		row.add_child(spin)
		Kit.button(row, "Retirar", _withdraw.bind(i))
	if case_node.displayed().is_empty():
		Kit.label(_list, "Vacía.", 15, Color(1, 1, 1, 0.6))
	Kit.section(_list, "En la caja fuerte")
	var stock := GameState.storage_watches()
	if stock.is_empty():
		Kit.label(_list, "No tienes relojes usados. Cómpralos a vendedores o en un lote.", 15, Color(1, 1, 1, 0.6))
	for w in stock:
		var row := _row(w)
		var b := Kit.button(row, "Poner en la vitrina", _put.bind(w))
		if not w.is_complete():
			b.disabled = true
			b.tooltip_text = "Le faltan piezas: móntalo en el banco"
		elif case_node.free_slot() < 0:
			b.disabled = true
			b.tooltip_text = "La vitrina está llena"
	var tip := Kit.label(_list, "Los clientes comparan tu precio con lo que aparenta valer el reloj. Si vendes una réplica como original, el cliente puede volver a reclamar.", 13, Color(1, 1, 1, 0.55))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD


func _row(w: WatchInstance) -> HBoxContainer:
	var card := Kit.card(_list, Color(0.15, 0.16, 0.2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	Kit.label(info, w.display_name(), 17)
	Kit.label(info, Rarity.name_of(w.model.id), 13, Rarity.color_of(w.model.id))
	var state := "Funciona" if w.is_running() else ("Incompleto" if not w.is_complete() else "No funciona")
	Kit.label(info, "%s · Autenticidad: %s · Vale aprox. %s" % [state, Authenticity.status_text(w),
		Pricing.format_money(Valuation.estimate(w))], 13, Color(1, 1, 1, 0.7))
	return row


## Los usados son únicos: aquí nunca se llevan varios.
func _show_opinion(l: Label, w: WatchInstance) -> void:
	var o := Pricing.opinion(w.list_price, int(Valuation.estimate(w, 50.0, true) * (1.0 + GameState.comfort())))
	l.text = String(o[0]).replace(" Se llevan varios", "")
	l.modulate = o[1]


func _on_price(v: float, w: WatchInstance) -> void:
	w.list_price = max(100, roundi(v * 100.0))


func _withdraw(i: int) -> void:
	case_node.remove_at(i)
	GameState.inventory_changed.emit()
	refresh()


func _put(w: WatchInstance) -> void:
	var i: int = case_node.free_slot()
	if i < 0 or not w.is_complete():
		return
	if w.list_price <= 0:
		w.list_price = max(100, Valuation.estimate(w))
	case_node.place(w, i, case_node.to_global(Vector3(0, 1.35, case_node.size.z / 2.0 + 0.5)))
	GameState.inventory_changed.emit()
	refresh()
