extends "res://scripts/ui/panel_base.gd"
## Ventana para cambiar el precio desde la propia vitrina.

const Catalog = preload("res://scripts/core/catalog.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const PriceEditor = preload("res://scripts/ui/price_editor.gd")

var editor
var _box: HBoxContainer


func _ready() -> void:
	build("Precio de venta", Vector2(680, 330))
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 18)
	body.add_child(_box)
	Kit.label(body, "Vale para todas las vitrinas con este modelo.", 13, Color(1, 1, 1, 0.55))


func open_for(c) -> void:
	for ch in _box.get_children():
		_box.remove_child(ch)
		ch.queue_free()
	_title.text = Catalog.watch_name(c.watch_id)
	var p := Preview.new()
	p.spin = true
	p.setup(Vector2(250, 210))
	_box.add_child(p)
	p.show_watch(c.watch_id)
	editor = PriceEditor.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_child(editor)
	editor.setup(c.watch_id, c.tolerance)
	open_panel()
