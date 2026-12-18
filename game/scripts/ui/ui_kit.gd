extends RefCounted
## Utilidades de interfaz compartidas por las pantallas del ordenador.


static func label(parent: Node, text: String, size := 16, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	parent.add_child(l)
	return l


static func card(parent: Node, bg: Color, border := Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(8)
	s.set_content_margin_all(12)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", s)
	parent.add_child(p)
	return p


static func button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


static func section(parent: Node, text: String) -> void:
	var l := label(parent, text, 20, Color(0.7, 0.85, 1.0))
	l.add_theme_constant_override("outline_size", 0)
	parent.add_child(HSeparator.new())
