extends PanelContainer
## Base de las ventanas: centrada, con título y botón cerrar.

signal closed

var body: VBoxContainer
var _title: Label


func build(title: String, min_size: Vector2) -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = min_size
	offset_left = -min_size.x / 2
	offset_right = min_size.x / 2
	offset_top = -min_size.y / 2
	offset_bottom = min_size.y / 2
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.11, 0.14, 0.96)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(18)
	add_theme_stylebox_override("panel", style)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	_title = Label.new()
	_title.text = title
	_title.add_theme_font_size_override("font_size", 26)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var close := Button.new()
	close.text = "Cerrar (Esc)"
	close.pressed.connect(close_panel)
	head.add_child(close)
	visible = false


func open_panel() -> void:
	visible = true


func close_panel() -> void:
	if visible:
		visible = false
		closed.emit()


static func label(parent: Node, text: String, size: int = 18) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l
