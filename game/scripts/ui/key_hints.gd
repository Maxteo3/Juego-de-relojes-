extends VBoxContainer
## Acciones posibles, en chiquito: cada tecla en su cuadradito con lo que hace al lado.
## Se le pasa un texto con partes separadas por " · ": las que empiezan por una tecla
## ("E: cobrar") son acciones; el resto (nombre, precio) va debajo, más tenue.

const KEYS := ["Tab", "E", "M", "G", "R", "B", "C", "X", "Clic", "Esc", "1", "2", "3", "4", "5", "6", "7", "8", "9"]

var text := ""
var _tw: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 2)


## Devuelve {"keys": [[tecla, acción], ...], "info": [texto, ...]}.
static func parse(t: String) -> Dictionary:
	var keys := []
	var info := []
	for part in t.replace("\n", " · ").split(" · ", false):
		var i := part.find(": ")
		if i > 0 and KEYS.has(part.substr(0, i)):
			keys.append([part.substr(0, i), part.substr(i + 2)])
		else:
			info.append(part)
	return {"keys": keys, "info": info}


func show_text(t: String) -> void:
	if t == text:
		return
	var was_empty := text == ""
	text = t
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if t == "":
		return
	var p := parse(t)
	if not p["keys"].is_empty():
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 5)
		add_child(row)
		for k in p["keys"]:
			row.add_child(_chip(k[0]))
			row.add_child(small(k[1], 13))
	if not p["info"].is_empty():
		var l := small(" · ".join(p["info"]), 11)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate = Color(1, 1, 1, 0.9)
		add_child(l)
	if was_empty and is_inside_tree():
		if _tw:
			_tw.kill()
		modulate.a = 0.0
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 1.0, 0.12)


static func small(t: String, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _chip(key: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.09, 0.11, 0.85)
	s.set_corner_radius_all(4)
	s.content_margin_left = 5
	s.content_margin_right = 5
	p.add_theme_stylebox_override("panel", s)
	var l := small(key, 11)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_color", Color.WHITE)
	p.add_child(l)
	return p
