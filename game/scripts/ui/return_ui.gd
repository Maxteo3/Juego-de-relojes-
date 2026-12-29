extends "res://scripts/ui/panel_base.gd"
## Devolver un mueble que está en su caja: qué es y cuánto te dan.

signal returned(box)

const Pricing = preload("res://scripts/core/pricing.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")

var box = null
var _view: Preview
var _name: Label
var _text: Label
var _money: Label
var _ok: Button


func _ready() -> void:
	build("Devolver", Vector2(560, 300))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	_view = Preview.new()
	_view.setup(Vector2(210, 190))
	_view.spin = true
	row.add_child(_view)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	row.add_child(v)
	_name = Kit.label(v, "", 22)
	_text = Kit.label(v, "", 15, Color(1, 1, 1, 0.75))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_money = Kit.label(v, "", 24, Color(0.55, 1.0, 0.62))
	_ok = Kit.button(v, "", confirm)
	_ok.custom_minimum_size.y = 42


func open_for(b) -> void:
	box = b
	_view.show_furniture(b.type)
	_name.text = b.def()["name"]
	_text.text = "Ya lo usaste: te devuelven el %d %% de lo que cuesta." % roundi(b.USED_REFUND * 100) if b.used else "Está sin usar: te devuelven todo lo que pagaste."
	_money.text = "+ " + Pricing.format_money(b.refund())
	_ok.text = "Devolver por %s" % Pricing.format_money(b.refund())
	open_panel()


func confirm() -> void:
	if not visible or not is_instance_valid(box):
		return
	var b = box
	box = null
	close_panel()
	returned.emit(b)
