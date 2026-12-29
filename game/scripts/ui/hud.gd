extends Control
## Lo justo en pantalla: dinero, una línea con nivel, día y hora, el punto de mira, lo que se
## puede hacer con lo que se mira y los avisos.

const Pricing = preload("res://scripts/core/pricing.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")
const Crosshair = preload("res://scripts/ui/crosshair.gd")

var _money: Label
var _info: Label  ## nivel, día, hora y si está cerrada
var _xp_bar: ProgressBar
var _clock := ""
var _status := ""
var _cross: Crosshair
var _prompt: KeyHints
var _toast: Label
var _mode: KeyHints
var _toast_time := 0.0
var _money_shown := 0.0  ## lo que marca el contador, que corre hasta el dinero real
var _money_tw: Tween
var _toast_tw: Tween
var _xp_tw: Tween
var _ready_done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new()
	top.position = Vector2(14, 10)
	top.add_theme_constant_override("separation", 1)
	add_child(top)
	_money = _make_label(top, 18)
	_info = _make_label(top, 12)
	_info.modulate = Color(1, 1, 1, 0.8)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(110, 3)
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.75, 0.2)
	_xp_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.35)
	_xp_bar.add_theme_stylebox_override("background", back)
	top.add_child(_xp_bar)

	_cross = Crosshair.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cross)
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_offsets(_cross, -12, -12, 12, 12)

	_prompt = KeyHints.new()
	add_child(_prompt)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_offsets(_prompt, -200, 20, 200, 60)

	_toast = _make_label(self, 14)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD
	_offsets(_toast, -300, 16, 300, 60)
	_toast.modulate = Color(1, 0.95, 0.6)

	# Al llevar una caja o colocar un mueble: qué se puede hacer, abajo.
	_mode = KeyHints.new()
	add_child(_mode)
	_mode.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_offsets(_mode, -250, -52, 250, -14)

	# Recordatorio de la tablet, abajo a la derecha.
	var tablet := KeyHints.new()
	add_child(tablet)
	tablet.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_offsets(tablet, -130, -44, -10, -10)
	tablet.show_text("Tab: Tablet")

	GameState.money_changed.connect(func(_m): refresh())
	GameState.xp_changed.connect(func(_x, _l): refresh())
	refresh()
	_ready_done = true


func _offsets(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func _make_label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func refresh() -> void:
	_roll_money()
	var next := GameState.xp_for_next()
	var cur := GameState.xp_for_current()
	if next < 0:
		_fill_xp(100.0)
	else:
		_fill_xp(100.0 * (GameState.xp - cur) / max(1, next - cur))
	_refresh_info()


func _refresh_info() -> void:
	var parts := ["Nivel %d" % GameState.level(), "Día %d" % GameState.day, _clock]
	if _status != "":
		parts.append(_status)
	_info.text = " · ".join(parts)


## El dinero corre hasta la cifra nueva, con un destello verde (entra) o rojo (sale).
func _roll_money() -> void:
	var to := float(GameState.money)
	if not _ready_done:
		_set_money(to)
		return
	if _money_tw:
		_money_tw.kill()
	if is_equal_approx(to, _money_shown):
		_set_money(to)
		return
	_money.modulate = Color(0.5, 1.0, 0.55) if to > _money_shown else Color(1.0, 0.55, 0.5)
	_money.pivot_offset = Vector2(0, _money.size.y / 2.0)
	_money.scale = Vector2.ONE * 1.12
	_money_tw = create_tween().set_parallel(true)
	_money_tw.tween_method(_set_money, _money_shown, to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_money_tw.tween_property(_money, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_money_tw.tween_property(_money, "modulate", Color.WHITE, 0.9)


func _set_money(v: float) -> void:
	_money_shown = v
	_money.text = Pricing.format_money(roundi(v))


func _fill_xp(v: float) -> void:
	if _xp_tw:
		_xp_tw.kill()
	if not _ready_done or v < _xp_bar.value:
		_xp_bar.value = v
		return
	_xp_tw = create_tween()
	_xp_tw.tween_property(_xp_bar, "value", v, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_clock(minutes: int) -> void:
	var t := "%02d:%02d" % [minutes / 60, minutes % 60]
	if t != _clock:
		_clock = t
		_refresh_info()


func set_status(text: String) -> void:
	_status = text
	_refresh_info()


func set_prompt(text: String) -> void:
	_prompt.show_text(text)
	_cross.active = not KeyHints.parse(text)["keys"].is_empty()


## Acciones abajo (llevando una caja o colocando un mueble). Vacío = oculto.
func set_mode(text: String) -> void:
	_mode.show_text(text)


func toast(text: String, seconds: float = 3.0) -> void:
	_toast.text = text
	_toast_time = seconds
	# Baja desde arriba y aparece.
	if _toast_tw:
		_toast_tw.kill()
	_toast.modulate.a = 0.0
	_toast.position.y = -8.0
	_toast_tw = create_tween().set_parallel(true)
	_toast_tw.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tw.tween_property(_toast, "position:y", 16.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time < 0.3:
			_toast.modulate.a = minf(_toast.modulate.a, maxf(_toast_time / 0.3, 0.0))
		if _toast_time <= 0.0:
			_toast.text = ""
