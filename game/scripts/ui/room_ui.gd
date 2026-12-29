extends "res://scripts/ui/panel_base.gd"
## En la puerta de una instalación clausurada: qué es, qué nivel pide y cuánto cuesta abrirla.

signal bought(id: String)

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")

var room := ""
var _desc: Label
var _need: Label
var _err: Label
var _buy: Button


func _ready() -> void:
	build("", Vector2(520, 270))
	_desc = Kit.label(body, "", 17)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_need = Kit.label(body, "", 17, Color(0.7, 0.85, 1.0))
	_err = Kit.label(body, "", 16, Color(1, 0.6, 0.5))
	_buy = Kit.button(body, "", buy)
	_buy.custom_minimum_size.y = 42


func open_for(id: String) -> void:
	room = id
	var r := Furn.get_room(id)
	_title.text = "%s: clausurado" % r["name"] if id == "storage" else "%s: clausurada" % r["name"]
	_desc.text = r["desc"]
	_need.text = "Nivel necesario: %d (tienes %d)   ·   Dinero: %s" % [r["level"], GameState.level(), Pricing.format_money(GameState.money)]
	var err := GameState.room_error(id)
	_err.text = err
	_err.visible = err != ""
	_buy.text = "Pagar %s y abrir" % Pricing.format_money(int(r["cost"]))
	_buy.disabled = err != ""
	open_panel()


func buy() -> void:
	if GameState.buy_room(room):
		close_panel()
		bought.emit(room)
