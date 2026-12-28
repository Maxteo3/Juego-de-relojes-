extends "res://scripts/ui/panel_base.gd"
## Resumen al cerrar la tienda.

const Pricing = preload("res://scripts/core/pricing.gd")

signal next_day_pressed

var _text: Label


func _ready() -> void:
	build("Fin del día", Vector2(480, 400))
	_text = label(body, "", 20)
	var next := Button.new()
	next.text = "Guardar y empezar el día siguiente"
	next.pressed.connect(close_panel)
	body.add_child(next)


func show_summary() -> void:
	var s := GameState.day_stats
	_text.text = "Día %d\n\nRelojes vendidos: %d\nEncargos entregados: %d\nIngresos: %s\nGastos (pedidos, sueldos, muebles…): %s\nBalance del día: %s\nClientes que se fueron sin comprar: %d (%d por el precio)\nExperiencia ganada: %d XP\n\nDinero total: %s\nNivel %d (%d XP)" % [
		GameState.day, s["sales"], s["jobs"], Pricing.format_money(s["revenue"]),
		Pricing.format_money(s["spent"]), Pricing.format_money(GameState.profit_today()),
		s["lost"], s["lost_price"], s["xp"], Pricing.format_money(GameState.money), GameState.level(), GameState.xp]
	open_panel()


## Cerrar el resumen (botón o Esc) pasa al día siguiente.
func close_panel() -> void:
	if visible:
		super.close_panel()
		next_day_pressed.emit()
