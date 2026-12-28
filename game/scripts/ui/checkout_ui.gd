extends "res://scripts/ui/panel_base.gd"
## Cobro con tarjeta: teclear el importe. El efectivo se cobra en el mostrador (cash_checkout.gd).

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
var customer = null
var total := 0

var _info: Label
var _feedback: Label
var _card_input: LineEdit


func _ready() -> void:
	build("Datáfono", Vector2(560, 300))
	_info = label(body, "", 20)
	label(body, "Teclea el importe en el datáfono (ej. 29,90):")
	_card_input = LineEdit.new()
	_card_input.custom_minimum_size = Vector2(200, 0)
	_card_input.text_submitted.connect(func(_t): _confirm_card())
	body.add_child(_card_input)
	var charge := Button.new()
	charge.text = "Cobrar con tarjeta"
	charge.pressed.connect(_confirm_card)
	body.add_child(charge)
	_feedback = label(body, "", 18)
	_feedback.modulate = Color(1, 0.6, 0.5)


func open_for(c) -> void:
	customer = c
	total = c.price
	_card_input.text = ""
	_feedback.text = ""
	c.start_checkout()
	_info.text = "Artículo: %s\nTotal: %s\nEl cliente paga con tarjeta." % [c.carrying_name(), Pricing.format_money(total)]
	open_panel()
	_card_input.grab_focus()


func close_panel() -> void:
	if visible and customer and is_instance_valid(customer):
		customer.cancel_checkout()
	customer = null
	super.close_panel()


func _confirm_card() -> void:
	if Pricing.parse_money(_card_input.text) == total:
		_complete()
	else:
		_feedback.text = "Importe incorrecto. El total es %s." % Pricing.format_money(total)


func _complete() -> void:
	var c = customer
	var w: WatchInstance = c.carrying_used
	GameState.record_sale(c.carrying_id, total)
	if w and Authenticity.complaint_roll(w, total, randf()):
		GameState.complaints.append({"name": w.display_name(), "price": total})
	customer = null
	visible = false
	c.finish_checkout()
	closed.emit()
