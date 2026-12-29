class_name WorkbenchHUD
extends Control
## HUD del banco: herramientas (izq.), ficha chica junto al cursor al apuntar a algo, una línea
## con el reloj (abajo) y avisos (arriba).

const Pricing = preload("res://scripts/core/pricing.gd")
const KeyHints = preload("res://scripts/ui/key_hints.gd")

signal tool_selected(id: String)
signal change_watch_pressed
signal auth_pressed
signal rate_pressed
signal deliver_pressed
signal demo_pressed
signal speed_pressed
signal modes_pressed

var _tool_buttons: Dictionary = {}
var _part_panel: PanelContainer
var _part_box: VBoxContainer
var _summary: Label
var _toast: Label
var _toast_time := 0.0
var _hint: KeyHints
var auth_button: Button
var change_button: Button
var rate_button: Button
var deliver_button: Button
var demo_button: Button
var speed_button: Button
var _mechanism: Label
var _job: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Herramientas
	var tools_panel := _panel(0.55, 6)
	tools_panel.position = Vector2(10, 10)
	add_child(tools_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tools_panel.add_child(tv)
	var i := 1
	for t in WorkTools.ALL:
		var b := _small_button(tv, "%d  %s" % [i % 10, t["name"]])
		b.tooltip_text = t["hint"]
		b.toggle_mode = true
		var id: String = t["id"]
		b.pressed.connect(func(): tool_selected.emit(id))
		_tool_buttons[id] = b
		i += 1
	tv.add_child(HSeparator.new())
	change_button = _small_button(tv, "Cambiar reloj")
	change_button.pressed.connect(_on_change_pressed)
	_small_button(tv, "M  Modos").pressed.connect(func(): modes_pressed.emit())
	auth_button = _small_button(tv, "Autenticidad")
	auth_button.pressed.connect(_on_auth_pressed)
	rate_button = _small_button(tv, "T  Ajustar marcha")
	rate_button.pressed.connect(func(): rate_pressed.emit())
	demo_button = _small_button(tv, "G  Probar función")
	demo_button.pressed.connect(func(): demo_pressed.emit())
	demo_button.visible = false
	speed_button = _small_button(tv, "Z  Tiempo ×1")
	speed_button.tooltip_text = "Acelera el mecanismo para ver girar las ruedas lentas"
	speed_button.pressed.connect(func(): speed_pressed.emit())
	deliver_button = _small_button(tv, "Entregar encargo")
	deliver_button.modulate = Color(0.6, 1, 0.7)
	deliver_button.pressed.connect(func(): deliver_pressed.emit())
	deliver_button.visible = false

	# Ficha de la pieza: sigue al cursor
	_part_panel = _panel(0.75, 8)
	_part_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_part_panel)
	_part_box = VBoxContainer.new()
	_part_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_part_box.add_theme_constant_override("separation", 1)
	_part_panel.add_child(_part_box)
	_part_panel.visible = false
	_hint = KeyHints.new()
	add_child(_hint)

	# El reloj, en una línea
	_summary = _label(self, "", 12)
	_summary.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_summary, -400, -30, 400, -10)
	_summary.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_summary.add_theme_constant_override("outline_size", 4)

	# El mecanismo: si anda, cómo late el volante y la cuerda que le queda.
	_mechanism = _label(self, "", 12)
	_mechanism.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mechanism.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_offsets(_mechanism, -420, -74, -12, -34)
	_mechanism.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_mechanism.add_theme_constant_override("outline_size", 4)

	# El encargo: de quién es y lo que falta, en una línea encima del resumen.
	_job = _label(self, "", 13)
	_job.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_job.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_job, -500, -50, 500, -30)
	_job.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_job.add_theme_constant_override("outline_size", 4)

	_toast = _label(self, "", 14)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_toast, -420, 16, 420, 50)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)


func set_tool(id: String) -> void:
	for k in _tool_buttons:
		_tool_buttons[k].button_pressed = (k == id)


func toast(text: String, error := false, seconds := 2.5) -> void:
	_toast.text = text
	_toast.modulate = Color(1, 0.55, 0.45) if error else Color(1, 0.95, 0.6)
	_toast_time = seconds


func is_toasting() -> bool:
	return _toast_time > 0.0


## Lo que está haciendo el mecanismo del reloj del banco.
func set_mechanism(train: GearTrain) -> void:
	speed_button.text = "Z  Tiempo ×%d" % int(train.speed)
	var line := "Parado: " + train.stopped_by()
	if train.is_going():
		line = "Cuarzo: un pulso por segundo" if train.quartz else "Volante %d° · %d golpes" % [roundi(train.amplitude()), train.beats]
	if not train.quartz:
		line += "\nCuerda %d h  ·  K: dar cuerda  ·  J/L: poner en hora" % roundi(train.reserve_hours())
	else:
		line += "\nJ/L: poner en hora"
	if _mechanism.text != line:
		_mechanism.text = line
	_mechanism.modulate = Color(1, 1, 1, 0.85) if train.is_going() else Color(1, 0.7, 0.55)


func _on_change_pressed() -> void:
	change_watch_pressed.emit()


func _on_auth_pressed() -> void:
	auth_pressed.emit()


## Lo que se puede hacer con la herramienta que está bajo el cursor. Vacío = oculto.
func set_hint(text: String) -> void:
	_hint.show_text(text)
	_hint.reset_size()
	_follow_cursor()


## La ficha y las acciones van pegadas al cursor, sin salirse de la pantalla.
func _follow_cursor() -> void:
	var m := get_local_mouse_position()
	for c: Control in [_part_panel, _hint]:
		var p := m + Vector2(20, 16)
		if p.x + c.size.x > size.x - 8.0:
			p.x = m.x - c.size.x - 16.0
		p.y = minf(p.y, size.y - c.size.y - 8.0)
		c.position = p.max(Vector2(8, 8))


## Encargo del reloj del banco ({} = el reloj es tuyo).
func set_job(job: Dictionary, left: Array) -> void:
	deliver_button.visible = not job.is_empty() and left.is_empty()
	if job.is_empty():
		_job.text = ""
		return
	_job.text = "Encargo de %s · %s" % [job["client"], "listo para entregar" if left.is_empty() else "falta: " + ", ".join(left)]
	_job.modulate = Color(0.6, 1, 0.7) if left.is_empty() else Color(1, 0.85, 0.55)


## Línea del modo que se está jugando (ocupa el lugar del encargo).
func set_mode(text: String, color := Color(0.75, 0.88, 1.0)) -> void:
	if _job.text != text:
		_job.text = text
	_job.modulate = color


func set_summary(w: WatchInstance, _exploded: bool, _flipped: bool) -> void:
	auth_button.disabled = w == null
	_mechanism.visible = w != null
	speed_button.visible = w != null
	demo_button.visible = w != null and Workbench.function_of(w) != ""
	if w == null:
		_summary.text = "Banco vacío"
		return
	var total := w.model.slots.size()
	var parts := [w.model.full_name(), Rarity.name_of(w.model.id), "%d/%d piezas" % [w.parts.size(), total],
		"Funciona" if w.is_running() else "No anda", "Original %d %%" % roundi(w.originality() * 100)]
	var auth := Authenticity.status_text(w)
	if w.auth_checked > 0:
		parts.append(auth)
	if w.regulated:
		parts.append("Marcha %+.0f s/día" % w.rate)
	parts.append("~" + Pricing.format_money(Valuation.estimate(w)))
	_summary.text = " · ".join(parts)


func show_part(w: WatchInstance, slot: StringName, hint: String, hint_ok := true) -> void:
	for c in _part_box.get_children():
		_part_box.remove_child(c)
		c.queue_free()
	var p := w.part(slot)
	if p == null:
		_part_panel.visible = false
		return
	_part_panel.visible = true
	var c := p.condition
	_label(_part_box, p.display_name(), 13)
	var state := c.grade(not c.revealed)
	if not c.revealed:
		state += " · sin inspeccionar"
	if not c.is_original:
		state += " · no original"
	state += " · %s g" % String.num(p.def.weight, 1 if p.def.weight >= 1.0 else 2).replace(".", ",")
	_label(_part_box, state, 11).modulate = Color(1, 1, 1, 0.7)
	# Solo lo que hay que arreglar.
	if c.revealed and c.integrity < 95.0:
		_bar("Integridad", c.integrity, false)
	if c.dirt > 5.0:
		_bar("Suciedad", c.dirt, true)
	if c.polish < 95.0:
		_bar("Pulido" if p.def.allowed_actions.has(&"polish") else "Brillo", c.polish, false)
	if p.def.allowed_actions.has(&"lubricate") and c.lubrication < 95.0:
		_bar("Aceite", c.lubrication, false)
	if c.revealed and c.hidden_defect:
		_label(_part_box, c.defect_note, 11).modulate = Color(1, 0.5, 0.4)
	if hint != "":
		var k := KeyHints.new()
		_part_box.add_child(k)
		k.show_text(hint)
		if not hint_ok:
			k.modulate = Color(1, 0.7, 0.6)
	_part_panel.reset_size()
	_follow_cursor()


func hide_part() -> void:
	_part_panel.visible = false


func _process(delta: float) -> void:
	if _part_panel.visible or _hint.text != "":
		_follow_cursor()
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _bar(title: String, value: float, inverse: bool) -> void:
	var row := HBoxContainer.new()
	_part_box.add_child(row)
	var l := _label(row, title, 11)
	l.custom_minimum_size = Vector2(58, 0)
	var bar := ProgressBar.new()
	bar.value = value
	bar.custom_minimum_size = Vector2(70, 4)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var good := (100.0 - value) / 100.0 if inverse else value / 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1, 0.3, 0.25).lerp(Color(0.35, 0.9, 0.4), good)
	bar.add_theme_stylebox_override("fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)


func _small_button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = false
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	var none := StyleBoxEmpty.new()
	none.set_content_margin_all(3)
	var on := StyleBoxFlat.new()
	on.bg_color = Color(1, 1, 1, 0.16)
	on.set_corner_radius_all(4)
	on.set_content_margin_all(3)
	for st in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, on)
	parent.add_child(b)
	return b


func _panel(alpha: float, margin: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.09, 0.11, alpha)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", s)
	return p


func _label(parent: Node, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _offsets(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b
