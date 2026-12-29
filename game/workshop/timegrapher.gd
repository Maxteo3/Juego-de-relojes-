class_name Timegrapher
extends Control
## Minijuego del cronocomparador. El papel dibuja el tic y el tac del reloj:
## - si las líneas suben o bajan, adelanta o atrasa: se corrige con la palanca (A / D);
## - si las dos líneas están separadas, el tic-tac está descentrado: se junta con Q / E.
## Cuanto más rectas y juntas queden al fijar (Espacio), más precisión y más valor.

signal finished(precision: float, first: bool)
signal closed

const Levels = preload("res://scripts/core/levels.gd")
const RATE_RANGE := 180.0  ## s/día que mueve la palanca de punta a punta (a cada lado)
const BEAT_RANGE := 6.5
const PASS := 0.6
const STEP := 0.045  ## segundos entre puntos del papel

var watch: WatchInstance
var lever := 0.0  ## -1..1
var beat_lever := 0.0
var sfx: Sfx
var _rate0 := 0.0
var _beat0 := 0.0
var _shown_rate := 0.0
var _shown_beat := 0.0
var _phase := 0.0
var _points: Array = []  # [y del tic, y del tac]
var _t := 0.0
var _acc := 0.0
var _tick := 0.0
var _speed := Vector2.ZERO
var _shake := 0.0
var _paper: Control
var _state: Label
var _sliders: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.11, 0.14, 0.97)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	_label(v, "Ajustar la marcha", 20)
	_label(v, "Deja las dos líneas rectas y juntas.", 13).modulate = Color(1, 1, 1, 0.7)
	_paper = Control.new()
	_paper.custom_minimum_size = Vector2(600, 230)
	_paper.clip_contents = true
	_paper.draw.connect(_draw_paper)
	v.add_child(_paper)
	_state = _label(v, "", 14)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sliders = [_slider(v, "A / D  Marcha"), _slider(v, "Q / E  Centrar tic-tac")]
	_sliders[0].value_changed.connect(func(x: float) -> void: lever = x)
	_sliders[1].value_changed.connect(func(x: float) -> void: beat_lever = x)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	for b in [["Fijar (Espacio)", fix], ["Salir (Esc)", close]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = FOCUS_NONE
		btn.pressed.connect(b[1])
		row.add_child(btn)
	visible = false


## `level`: con el nivel, la aguja tiembla más y cuesta más leer el papel.
func open(w: WatchInstance, level := 1) -> void:
	watch = w
	_rate0 = w.rate
	_beat0 = w.beat
	lever = 0.0
	beat_lever = 0.0
	_speed = Vector2.ZERO
	_shown_rate = w.rate
	_shown_beat = w.beat
	_shake = lerpf(2.0, 9.0, clampf((Levels.stage(level) - 4.0) / 16.0, 0.0, 1.0))
	_points.clear()
	_phase = 0.0
	_state.text = ""
	_state.modulate = Color.WHITE
	for sl in _sliders:
		sl.set_value_no_signal(0.0)
	visible = true


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func rate_now() -> float:
	return _rate0 + lever * RATE_RANGE


func beat_now() -> float:
	return _beat0 + beat_lever * BEAT_RANGE


static func precision_of(rate: float, beat: float) -> float:
	return clampf(1.0 - absf(rate) / 40.0 * 0.7 - absf(beat) / 4.0 * 0.3, 0.0, 1.0)


static func grade(p: float) -> String:
	if p >= 0.93:
		return "¡Precisión de cronómetro!"
	if p >= 0.8:
		return "Muy bien ajustado"
	return "Ajuste correcto"


## Fija el ajuste. Si no alcanza, avisa y se puede seguir.
func fix() -> void:
	if not visible:
		return
	var p := precision_of(rate_now(), beat_now())
	if p < PASS:
		_state.text = "Todavía no: %s" % ("las líneas están torcidas" if absf(rate_now()) > 20.0 else "las líneas están separadas")
		_state.modulate = Color(1, 0.6, 0.5)
		if sfx:
			sfx.play_sfx("error")
		return
	var first := not watch.regulated
	watch.rate = rate_now()
	watch.beat = beat_now()
	watch.regulated = true
	watch.precision = p
	visible = false
	finished.emit(p, first)
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_SPACE, KEY_ENTER:
			fix()
		KEY_ESCAPE:
			close()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	# Las palancas arrancan despacio: un toque corto es un ajuste fino.
	var want := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)))
	for i in 2:
		_speed[i] = move_toward(_speed[i], want[i] * 0.45, delta * 0.35) if want[i] != 0.0 else 0.0
	if _speed != Vector2.ZERO:
		lever = clampf(lever + _speed.x * delta, -1.0, 1.0)
		beat_lever = clampf(beat_lever + _speed.y * delta, -1.0, 1.0)
		_sliders[0].set_value_no_signal(lever)
		_sliders[1].set_value_no_signal(beat_lever)
	advance(delta)


## El aparato tarda un momento en reflejar cada cambio, como los de verdad.
func advance(delta: float) -> void:
	_t += delta
	var k := 1.0 - exp(-delta * 3.0)
	_shown_rate = lerpf(_shown_rate, rate_now(), k)
	_shown_beat = lerpf(_shown_beat, beat_now(), k)
	_acc += delta
	while _acc >= STEP:
		_acc -= STEP
		var wobble := _shake * (sin(_t * 2.1) + 0.6 * sin(_t * 5.3))
		_phase = fposmod(_phase + (_shown_rate + wobble) * STEP * 0.012, 1.0)
		_points.append([_phase + randf_range(-0.004, 0.004), _phase + _shown_beat * 0.035 + randf_range(-0.004, 0.004)])
		if _points.size() > 150:
			_points.pop_front()
	_tick += delta
	if sfx and _tick > 0.4:
		_tick = 0.0
		sfx.play_sfx("tool")
	_paper.queue_redraw()


func _draw_paper() -> void:
	var r := Rect2(Vector2.ZERO, _paper.size)
	_paper.draw_rect(r, Color(0.03, 0.09, 0.07))
	for i in range(1, 6):
		var y := r.size.y * i / 6.0
		_paper.draw_line(Vector2(0, y), Vector2(r.size.x, y), Color(0.2, 0.5, 0.4, 0.25))
	for i in range(1, 12):
		var x := r.size.x * i / 12.0
		_paper.draw_line(Vector2(x, 0), Vector2(x, r.size.y), Color(0.2, 0.5, 0.4, 0.15))
	var n := _points.size()
	for i in n:
		var x := r.size.x - (n - i) * r.size.x / 150.0
		for j in 2:
			# Arriba = adelanta.
			var y := r.size.y * (1.0 - fposmod(float(_points[i][j]) + 0.5, 1.0))
			_paper.draw_circle(Vector2(x, y), 2.2, Color(0.45, 1.0, 0.75) if j == 0 else Color(1.0, 0.85, 0.4))


func _slider(parent: Node, title: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	_label(row, title, 13).custom_minimum_size = Vector2(170, 0)
	var sl := HSlider.new()
	sl.min_value = -1.0
	sl.max_value = 1.0
	sl.step = 0.0005
	sl.focus_mode = FOCUS_NONE
	sl.size_flags_horizontal = SIZE_EXPAND_FILL
	sl.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(sl)
	return sl


func _label(parent: Node, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l
