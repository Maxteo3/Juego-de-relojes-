extends Control
## Pantalla de carga: se ve enseguida y, mientras, los archivos del juego se leen en segundo plano.

const MAIN := "res://scenes/main.tscn"

var _bar: ProgressBar
var _shown := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.11)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	_label(col, "Tic Tac Store", 54, Color(0.95, 0.78, 0.4))
	_label(col, "Abriendo la tienda…", 18, Color(1, 1, 1, 0.7))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(360, 6)
	_bar.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.12)))
	_bar.add_theme_stylebox_override("fill", _flat(Color(0.95, 0.78, 0.4)))
	col.add_child(_bar)
	ResourceLoader.load_threaded_request(MAIN)


func _process(delta: float) -> void:
	var state := ResourceLoader.load_threaded_get_status(MAIN)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		# Godot no dice cuánto falta mientras lee los scripts: avanza cada vez más despacio.
		_shown += (0.85 - _shown) * delta * 0.7
		_bar.value = _shown
		return
	set_process(false)
	_bar.value = 1.0
	await get_tree().process_frame
	await get_tree().process_frame  # (que se vea la barra llena mientras se monta la tienda)
	var scene: PackedScene = ResourceLoader.load_threaded_get(MAIN) if state == ResourceLoader.THREAD_LOAD_LOADED else load(MAIN)
	get_tree().change_scene_to_packed(scene)


func _label(parent: Node, text: String, px: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _flat(color: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(3)
	return b
