extends "res://scripts/ui/panel_base.gd"
## Un cliente quiere dejarte su reloj para que se lo arregles.

const Pricing = preload("res://scripts/core/pricing.gd")
const Jobs = preload("res://scripts/core/jobs.gd")

var customer = null
var _info: Label
var _warn: Label
var _accept: Button


func _ready() -> void:
	build("Encargo de reparación", Vector2(520, 330))
	_info = label(body, "", 17)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warn = label(body, "", 14)
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warn.modulate = Color(1, 0.7, 0.55)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_accept = Button.new()
	_accept.text = "Aceptar encargo"
	_accept.pressed.connect(accept)
	row.add_child(_accept)
	var no := Button.new()
	no.text = "Ahora no puedo"
	no.pressed.connect(reject)
	row.add_child(no)


func open_for(c) -> void:
	customer = c
	c.start_checkout()
	var j: Dictionary = c.offer["job"]
	var lines := ["%s te deja su %s (%s):" % [j["client"], j["watch"].display_name(), Rarity.name_of(j["watch"].model.id).to_lower()]]
	for id in j["needs"]:
		lines.append("  •  " + Jobs.need_name(id))
	var days: int = int(j["due"]) - GameState.day
	lines.append("\nPlazo: %d días   ·   Paga %s   ·   +%d XP" % [days, Pricing.format_money(j["pay"]), j["xp"]])
	_info.text = "\n".join(lines)
	_accept.disabled = not GameState.can_take_job()
	_warn.text = "Ya tienes %d encargos: entrega uno antes de aceptar otro." % GameState.jobs.size() if _accept.disabled else ""
	open_panel()


func close_panel() -> void:
	if visible and customer and is_instance_valid(customer):
		customer.cancel_checkout()
	customer = null
	super.close_panel()


func accept() -> bool:
	if customer == null or not GameState.accept_job(customer.offer["job"]):
		return false
	_finish(true, "¡Gracias! Lo dejo en sus manos.")
	return true


func reject() -> void:
	if customer:
		_finish(false, "Bueno, probaré en otro sitio.")


func _finish(ok: bool, text: String) -> void:
	var c = customer
	customer = null
	visible = false
	c.finish_seller(ok, text)
	closed.emit()
