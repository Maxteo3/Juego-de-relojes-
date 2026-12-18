class_name WorkbenchHUD
extends Control
## HUD del banco: herramientas (izq.), pieza (der.), resumen del reloj (abajo), avisos (arriba).

const Pricing = preload("res://scripts/core/pricing.gd")

signal tool_selected(id: String)
signal change_watch_pressed
signal auth_pressed

var _tool_buttons: Dictionary = {}
var _part_panel: PanelContainer
var _part_box: VBoxContainer
var _summary: Label
var _toast: Label
var _toast_time := 0.0
var _mode: Label
var _view: Label
var _hint: Label
var auth_button: Button
var change_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Herramientas
	var tools_panel := _panel()
	tools_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_offsets(tools_panel, 12, 12, 262, 580)
	add_child(tools_panel)
	var tv := VBoxContainer.new()
	tools_panel.add_child(tv)
	_label(tv, "Herramientas", 18)
	var i := 1
	for t in WorkTools.ALL:
		var b := Button.new()
		b.text = "%d  %s" % [i, t["name"]]
		b.tooltip_text = t["hint"]
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		var id: String = t["id"]
		b.pressed.connect(func(): tool_selected.emit(id))
		tv.add_child(b)
		_tool_buttons[id] = b
		i += 1
	_mode = _label(tv, "", 14)
	_mode.modulate = Color(1, 1, 1, 0.7)
	_view = _label(tv, "", 14)
	_view.modulate = Color(0.7, 0.9, 1.0)
	tv.add_child(HSeparator.new())
	change_button = Button.new()
	change_button.text = "Cambiar reloj (C)"
	change_button.focus_mode = Control.FOCUS_NONE
	change_button.pressed.connect(_on_change_pressed)
	tv.add_child(change_button)
	auth_button = Button.new()
	auth_button.text = "Comprobar autenticidad"
	auth_button.focus_mode = Control.FOCUS_NONE
	auth_button.pressed.connect(_on_auth_pressed)
	tv.add_child(auth_button)

	# Panel de pieza
	_part_panel = _panel()
	_part_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_offsets(_part_panel, -312, 12, -12, 400)
	add_child(_part_panel)
	_part_box = VBoxContainer.new()
	_part_panel.add_child(_part_box)
	_part_panel.visible = false

	# Resumen del reloj
	var bottom := _panel()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_offsets(bottom, 12, -118, -12, -12)
	add_child(bottom)
	var bv := VBoxContainer.new()
	bottom.add_child(bv)
	_summary = _label(bv, "", 17)
	var help := _label(bv, "Clic izq.: desmontar / montar / coger herramienta · Clic der. + arrastrar: girar · Rueda: zoom · WASD: moverse por la mesa · Doble clic: enfocar
V: cambiar vista · R: dar la vuelta al reloj · X: vista explosionada · F: centrar · 1–9: herramientas y máquinas · B: recambio · C: cambiar reloj · Esc: salir", 13)
	help.modulate = Color(1, 1, 1, 0.6)

	_hint = _label(self, "", 18)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_hint, -300, -160, 300, -128)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)

	_toast = _label(self, "", 20)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offsets(_toast, -420, 16, 420, 50)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)


func set_tool(id: String) -> void:
	for k in _tool_buttons:
		_tool_buttons[k].button_pressed = (k == id)
	if id == WorkTools.LOUPE:
		_mode.text = "Modo: inspección"
	elif WorkTools.is_machine(id):
		_mode.text = "Modo: restauración (piezas desmontadas)"
	else:
		_mode.text = "Modo: desmontaje / montaje"


func toast(text: String, error := false, seconds := 2.5) -> void:
	_toast.text = text
	_toast.modulate = Color(1, 0.55, 0.45) if error else Color(1, 0.95, 0.6)
	_toast_time = seconds


func _on_change_pressed() -> void:
	change_watch_pressed.emit()


func _on_auth_pressed() -> void:
	auth_pressed.emit()


func set_view_name(text: String) -> void:
	_view.text = "Vista: %s (V)" % text


## Texto bajo el centro (p. ej. "Clic: coger la lupa"). Vacío = oculto.
func set_hint(text: String) -> void:
	_hint.text = text


func set_summary(w: WatchInstance, exploded: bool, flipped: bool) -> void:
	auth_button.disabled = w == null
	if w == null:
		_summary.text = "No hay ningún reloj en el banco. Compra un lote en el ordenador o a un vendedor, y pulsa C para traerlo."
		return
	var total := w.model.slots.size()
	var views := []
	if exploded:
		views.append("vista explosionada")
	if flipped:
		views.append("boca abajo")
	_summary.text = "%s · Piezas: %d/%d · Funciona: %s · Originalidad: %d %% · Autenticidad: %s · Valor estimado: %s%s" % [
		w.model.full_name(), w.parts.size(), total, "Sí" if w.is_running() else "No",
		roundi(w.originality() * 100), Authenticity.status_text(w), Pricing.format_money(Valuation.estimate(w)),
		("  [" + ", ".join(views) + "]") if not views.is_empty() else ""]


func show_part(w: WatchInstance, slot: StringName, hint: String, hint_ok := true) -> void:
	for c in _part_box.get_children():
		c.queue_free()
	var p := w.part(slot)
	if p == null:
		_part_panel.visible = false
		return
	_part_panel.visible = true
	var c := p.condition
	_label(_part_box, p.display_name(), 20)
	var where := "Montada" if w.is_installed(slot) else "En la bandeja"
	_label(_part_box, where + " · " + ("Original" if c.is_original else "No original"), 14)
	if p.def.tool_required != &"":
		_label(_part_box, "Herramienta: " + WorkTools.name_of(String(p.def.tool_required)), 14)
	if c.revealed:
		_bar("Integridad", c.integrity, false)
		_bar("Suciedad", c.dirt, true)
		_bar("Pulido", c.polish, false)
		if p.def.allowed_actions.has(&"lubricate"):
			_bar("Lubricación", c.lubrication, false)
		var g := _label(_part_box, "Estado: " + c.grade(), 16)
		if c.hidden_defect:
			var d := _label(_part_box, "DEFECTO: " + c.defect_note, 15)
			d.modulate = Color(1, 0.5, 0.4)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD
	else:
		_label(_part_box, "Estado aparente: " + c.grade(true), 16)
		_bar("Suciedad", c.dirt, true)
		_bar("Pulido", c.polish, false)
		if p.def.allowed_actions.has(&"lubricate"):
			_bar("Lubricación", c.lubrication, false)
		var n := _label(_part_box, "Sin inspeccionar (usa la Lupa, tecla 6)", 14)
		n.modulate = Color(1, 1, 1, 0.6)
	if hint != "":
		var h := _label(_part_box, hint, 15)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD
		h.modulate = Color(0.6, 1, 0.6) if hint_ok else Color(1, 0.6, 0.5)


func hide_part() -> void:
	_part_panel.visible = false


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _bar(title: String, value: float, inverse: bool) -> void:
	var row := HBoxContainer.new()
	_part_box.add_child(row)
	var l := _label(row, title, 14)
	l.custom_minimum_size = Vector2(90, 0)
	var bar := ProgressBar.new()
	bar.value = value
	bar.custom_minimum_size = Vector2(150, 16)
	bar.show_percentage = false
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var good := (100.0 - value) / 100.0 if inverse else value / 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1, 0.3, 0.25).lerp(Color(0.35, 0.9, 0.4), good)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	_label(row, "%d" % roundi(value), 14)


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.09, 0.11, 0.85)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(12)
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
