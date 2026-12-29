extends "res://scripts/ui/panel_base.gd"
## Ajustes de video (Esc sin otra ventana abierta).

signal changed

const Graphics = preload("res://scripts/core/graphics.gd")
const Kit = preload("res://scripts/ui/ui_kit.gd")
const ABOUT := [
	"La más fluida: sin suavizado de bordes ni efectos.",
	"Sombras de contacto, haces de luz, pasto, charcos con ondas y materiales con desgaste.",
	"Todo: bloom, corrección de color, oclusión y reflejos. Pide una placa mejor.",
]

var _buttons: Array[Button] = []
var _about: Label
var _blur: CheckButton
var _rain: CheckButton


func _ready() -> void:
	build("Ajustes de video", Vector2(520, 290))
	Kit.label(body, "Calidad", 15, Color(1, 1, 1, 0.7))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	var group := ButtonGroup.new()
	for i in Graphics.NAMES.size():
		var b := Button.new()
		b.text = Graphics.NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		b.pressed.connect(set_quality.bind(i))
		row.add_child(b)
		_buttons.append(b)
	_about = Kit.label(body, "", 13, Color(1, 1, 1, 0.6))
	_blur = _check("Desenfoque al girar la cámara", func(on: bool) -> void: Graphics.motion_blur = on)
	_rain = _check("Días de lluvia", func(on: bool) -> void: Graphics.rain = on)


func _check(text: String, set_it: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.toggled.connect(func(on: bool) -> void:
		set_it.call(on)
		_store())
	body.add_child(c)
	return c


func open_panel() -> void:
	_show()
	super.open_panel()


func set_quality(q: int) -> void:
	Graphics.quality = q
	_show()
	_store()


func _show() -> void:
	_buttons[Graphics.quality].set_pressed_no_signal(true)
	_about.text = ABOUT[Graphics.quality]
	_blur.set_pressed_no_signal(Graphics.motion_blur)
	_rain.set_pressed_no_signal(Graphics.rain)


func _store() -> void:
	Graphics.save_settings()
	changed.emit()
