extends "res://scripts/ui/panel_base.gd"
## Cobro: efectivo (dar el cambio exacto) o tarjeta (teclear el importe).

const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const DENOMS: Array = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000]

var customer = null
var total := 0
var paid := 0
var given := 0
var by_card := false

var _info: Label
var _given_l: Label
var _feedback: Label
var _cash_box: VBoxContainer
var _card_box: VBoxContainer
var _card_input: LineEdit
var _confirm: Button


func _ready() -> void:
	build("Caja registradora", Vector2(720, 420))
	_info = label(body, "", 20)
	_cash_box = VBoxContainer.new()
	body.add_child(_cash_box)
	_given_l = label(_cash_box, "", 20)
	var grid := GridContainer.new()
	grid.columns = 6
	_cash_box.add_child(grid)
	for d in DENOMS:
		var b := Button.new()
		b.text = Pricing.format_money(d)
		b.custom_minimum_size = Vector2(100, 40)
		b.pressed.connect(func(): _add(d))
		grid.add_child(b)
	var row := HBoxContainer.new()
	_cash_box.add_child(row)
	var clear := Button.new()
	clear.text = "Recoger el cambio (empezar de nuevo)"
	clear.pressed.connect(_clear_given)
	row.add_child(clear)
	_confirm = Button.new()
	_confirm.text = "Entregar cambio"
	_confirm.pressed.connect(_confirm_cash)
	row.add_child(_confirm)

	_card_box = VBoxContainer.new()
	body.add_child(_card_box)
	label(_card_box, "Teclea el importe en el datáfono (ej. 29,90):")
	_card_input = LineEdit.new()
	_card_input.custom_minimum_size = Vector2(200, 0)
	_card_input.text_submitted.connect(func(_t): _confirm_card())
	_card_box.add_child(_card_input)
	var charge := Button.new()
	charge.text = "Cobrar con tarjeta"
	charge.pressed.connect(_confirm_card)
	_card_box.add_child(charge)
	_feedback = label(body, "", 18)
	_feedback.modulate = Color(1, 0.6, 0.5)


func open_for(c) -> void:
	customer = c
	total = c.price
	by_card = randf() < 0.4
	paid = total if by_card else Pricing.cash_offered(total)
	given = 0
	_card_input.text = ""
	_feedback.text = ""
	_cash_box.visible = not by_card
	_card_box.visible = by_card
	c.start_checkout()
	_refresh()
	open_panel()
	if by_card:
		_card_input.grab_focus()


func close_panel() -> void:
	if visible and customer and is_instance_valid(customer):
		customer.cancel_checkout()
	customer = null
	super.close_panel()


func _clear_given() -> void:
	given = 0
	_refresh()


func _add(cents: int) -> void:
	given += cents
	_feedback.text = ""
	_refresh()


func _refresh() -> void:
	var lines := "Artículo: %s\nTotal: %s" % [customer.carrying_name(), Pricing.format_money(total)]
	if by_card:
		lines += "\nEl cliente paga con tarjeta."
	else:
		lines += "\nEl cliente te da: %s\nCambio a devolver: %s" % [Pricing.format_money(paid), Pricing.format_money(Pricing.change_due(paid, total))]
	_info.text = lines
	_given_l.text = "Cambio que estás dando: " + Pricing.format_money(given)


func _confirm_cash() -> void:
	var due := Pricing.change_due(paid, total)
	if given == due:
		_complete()
	elif given < due:
		_feedback.text = "Falta cambio: %s" % Pricing.format_money(due - given)
	else:
		_feedback.text = "Estás dando de más: %s" % Pricing.format_money(given - due)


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
