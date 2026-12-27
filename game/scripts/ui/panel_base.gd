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
	resized.connect(func() -> void: pivot_offset = size / 2.0)


func open_panel() -> void:
	if not visible:
		# Aparece creciendo un poco desde el centro.
		visible = true
		modulate.a = 0.0
		scale = Vector2.ONE * 0.92
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, 0.14)
		tw.tween_property(self, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
