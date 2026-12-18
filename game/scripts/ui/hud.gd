extends Control
## Información en pantalla: dinero, nivel, día, hora, punto de mira, ayudas y avisos.

const Pricing = preload("res://scripts/core/pricing.gd")

var _money: Label
var _level: Label
var _xp_bar: ProgressBar
var _day: Label
var _clock: Label
var _status: Label
var _prompt: Label
var _toast: Label
var _mode: Label
var _toast_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := VBoxContainer.new()
	top.position = Vector2(16, 12)
	add_child(top)
	_money = _make_label(top, 26)
	_level = _make_label(top, 18)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(200, 10)
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.75, 0.2)
	_xp_bar.add_theme_stylebox_override("fill", fill)
	top.add_child(_xp_bar)
	_day = _make_label(top, 18)
	_clock = _make_label(top, 18)
	_status = _make_label(top, 16)

	var cross := _make_label(self, 22)
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_offsets(cross, -10, -16, 10, 16)

	_prompt = _make_label(self, 20)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_prompt, -360, 30, 360, 110)

	_toast = _make_label(self, 22)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD
	_offsets(_toast, -420, 16, 420, 90)
	_toast.modulate = Color(1, 0.95, 0.6)

	_mode = _make_label(self, 18)
	_mode.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_mode, -420, -120, 420, -84)
	_mode.modulate = Color(0.6, 1.0, 0.7)

	var help := _make_label(self, 15)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_offsets(help, 16, -70, 1000, -10)
	help.text = "WASD: moverse   Ratón: mirar   E: usar / coger   Clic: colocar reloj   M: mover mueble\nG: soltar caja   Esc: liberar ratón / cerrar menú"
	help.modulate = Color(1, 1, 1, 0.7)

	GameState.money_changed.connect(func(_m): refresh())
	GameState.xp_changed.connect(func(_x, _l): refresh())
	refresh()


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
	_money.text = Pricing.format_money(GameState.money)
	var next := GameState.xp_for_next()
	var cur := GameState.xp_for_current()
	if next < 0:
		_level.text = "Nivel %d (máximo)" % GameState.level()
		_xp_bar.value = 100
	else:
		_level.text = "Nivel %d · %d / %d XP" % [GameState.level(), GameState.xp, next]
		_xp_bar.value = 100.0 * (GameState.xp - cur) / max(1, next - cur)
	_day.text = "Día %d" % GameState.day


func set_clock(minutes: int) -> void:
	_clock.text = "%02d:%02d" % [minutes / 60, minutes % 60]


func set_status(text: String) -> void:
	_status.text = text


func set_prompt(text: String) -> void:
	_prompt.text = text


## Texto fijo abajo (p. ej. instrucciones del modo colocar). Vacío = oculto.
func set_mode(text: String) -> void:
	_mode.text = text


func toast(text: String, seconds: float = 3.0) -> void:
	_toast.text = text
	_toast_time = seconds


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""
