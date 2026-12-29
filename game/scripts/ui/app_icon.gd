extends Button
## Icono de una app de la tablet o del ordenador: el dibujo, su nombre y, si hay algo pendiente, un aviso.

const SIDE := 92.0

var app := ""
var title := ""
var color := Color.WHITE
var badge := ""   ## texto del aviso rojo ("" = nada)
var note := ""    ## segunda línea, para lo que pide nivel


func _init() -> void:
	custom_minimum_size = Vector2(150, 146)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	mouse_entered.connect(_grow.bind(1.07))
	mouse_exited.connect(_grow.bind(1.0))
	button_down.connect(_grow.bind(0.94))
	button_up.connect(_grow.bind(1.0))


func _grow(k: float) -> void:
	pivot_offset = Vector2(size.x / 2.0, SIDE / 2.0)
	create_tween().tween_property(self, "scale", Vector2.ONE * k, 0.1)


func set_state(p_badge: String, p_note: String) -> void:
	if p_badge != badge or p_note != note:
		badge = p_badge
		note = p_note
		queue_redraw()


func _draw() -> void:
	var at := Vector2((size.x - SIDE) / 2.0, 4)
	var box := StyleBoxFlat.new()
	box.bg_color = color if note == "" else color.lerp(Color(0.35, 0.37, 0.42), 0.65)
	box.set_corner_radius_all(22)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 3)
	draw_style_box(box, Rect2(at, Vector2(SIDE, SIDE)))
	var shine := StyleBoxFlat.new()
	shine.bg_color = Color(1, 1, 1, 0.12)
	shine.corner_radius_top_left = 22
	shine.corner_radius_top_right = 22
	draw_style_box(shine, Rect2(at, Vector2(SIDE, SIDE * 0.5)))
	draw_set_transform(at + Vector2.ONE * SIDE / 2.0, 0.0, Vector2.ONE * SIDE / 100.0)
	_glyph(Color.WHITE, box.bg_color.darkened(0.25))
	draw_set_transform(Vector2.ZERO)
	var font := get_theme_default_font()
	_line(font, title, SIDE + 26, 16, Color.WHITE)
	if note != "":
		_line(font, note, SIDE + 44, 12, Color(1, 1, 1, 0.65))
	if badge != "":
		var c := at + Vector2(SIDE - 4, 6)
		var w := maxf(24.0, font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14)
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0.92, 0.25, 0.22)
		b.set_corner_radius_all(12)
		draw_style_box(b, Rect2(c - Vector2(w / 2.0, 12), Vector2(w, 24)))
		draw_string(font, c + Vector2(-w / 2.0, 5), badge, HORIZONTAL_ALIGNMENT_CENTER, w, 14)


func _line(font: Font, text: String, y: float, px: int, c: Color) -> void:
	draw_string_outline(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 5, Color(0, 0, 0, 0.45))
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, c)


## Dibujos en un cuadro de -50 a 50.
func _glyph(w: Color, dark: Color) -> void:
	match app:
		"orders":  # caja
			draw_rect(Rect2(-27, -14, 54, 40), w)
			draw_colored_polygon(PackedVector2Array([Vector2(-27, -17), Vector2(-20, -30), Vector2(20, -30), Vector2(27, -17)]), w)
			draw_rect(Rect2(-6, -30, 12, 28), dark)
			draw_rect(Rect2(8, 12, 13, 4), dark)
			draw_rect(Rect2(8, 18, 13, 3), dark)
		"jobs":  # planilla con tildes
			draw_rect(Rect2(-22, -26, 44, 56), w)
			draw_rect(Rect2(-11, -32, 22, 11), dark)
			for i in 3:
				var y := -11.0 + i * 14.0
				draw_polyline(PackedVector2Array([Vector2(-16, y), Vector2(-12, y + 4), Vector2(-5, y - 5)]), dark, 3.5, true)
				draw_rect(Rect2(1, y - 2, 15, 4), dark)
		"auction":  # martillo
			draw_set_transform_matrix(get_canvas_pen() * Transform2D(-0.7, Vector2(2, -4)))
			draw_rect(Rect2(-17, -24, 34, 20), w)
			draw_rect(Rect2(-22, -27, 7, 26), w)
			draw_rect(Rect2(15, -27, 7, 26), w)
			draw_rect(Rect2(-4, -4, 8, 40), w)
			draw_set_transform_matrix(get_canvas_pen())
			draw_rect(Rect2(-30, 24, 34, 7), w)
		"licenses":  # diploma con sello
			draw_rect(Rect2(-30, -25, 60, 42), w)
			for i in 3:
				draw_rect(Rect2(-22, -16 + i * 9, 34 - i * 8, 4), dark)
			draw_colored_polygon(PackedVector2Array([Vector2(8, 14), Vector2(8, 34), Vector2(15, 28), Vector2(22, 34), Vector2(22, 14)]), Color(1.0, 0.8, 0.3))
			draw_circle(Vector2(15, 11), 11, Color(1.0, 0.8, 0.3), true, -1, true)
			draw_circle(Vector2(15, 11), 6, dark, true, -1, true)
		"staff":  # dos personas
			for p in [[Vector2(13, -10), 9.0, Color(w, 0.6)], [Vector2(-8, -12), 12.0, w]]:
				draw_circle(p[0], p[1], p[2], true, -1, true)
				var r: float = p[1] * 1.75
				var pts := PackedVector2Array()
				for i in 17:
					pts.append(p[0] + Vector2(-cos(PI * i / 16.0) * r, p[1] + 4 + r - sin(PI * i / 16.0) * r))
				draw_colored_polygon(pts, p[2])
		"furniture":  # sillón
			for s in [[Rect2(-22, -24, 44, 30), 9], [Rect2(-31, -6, 15, 30), 7], [Rect2(16, -6, 15, 30), 7], [Rect2(-20, 6, 40, 16), 4]]:
				var b := StyleBoxFlat.new()
				b.bg_color = w
				b.border_color = dark
				b.set_border_width_all(2)
				b.set_corner_radius_all(s[1])
				draw_style_box(b, s[0])
			draw_rect(Rect2(-26, 24, 6, 7), w)
			draw_rect(Rect2(20, 24, 6, 7), w)
		"expansion":  # plano con flecha
			draw_polyline(PackedVector2Array([Vector2(4, 28), Vector2(-28, 28), Vector2(-28, -8), Vector2(6, -8), Vector2(6, 6)]), w, 5.0)
			draw_polyline(PackedVector2Array([Vector2(-28, 10), Vector2(-14, 10)]), w, 5.0)
			draw_line(Vector2(2, 2), Vector2(24, -20), Color(1.0, 0.85, 0.35), 6.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(32, -29), Vector2(30, -8), Vector2(11, -27)]), Color(1.0, 0.85, 0.35))
		"remodel":  # rodillo
			draw_rect(Rect2(-28, -28, 48, 19), w)
			draw_polyline(PackedVector2Array([Vector2(20, -19), Vector2(29, -19), Vector2(29, -1), Vector2(0, -1), Vector2(0, 8)]), w, 4.5)
			draw_rect(Rect2(-5, 8, 10, 24), w)
		"levels":  # barras y estrella
			for i in 3:
				draw_rect(Rect2(-28 + i * 20, 14 - i * 13, 15, 14 + i * 13), w)
			var star := PackedVector2Array()
			for i in 10:
				star.append(Vector2(-14, -18) + Vector2(sin(TAU * i / 10.0), -cos(TAU * i / 10.0)) * (13.0 if i % 2 == 0 else 5.5))
			draw_colored_polygon(star, Color(1.0, 0.85, 0.35))


## La posición del dibujo (para poder girar una parte y volver).
func get_canvas_pen() -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * SIDE / 100.0, 0.0, Vector2((size.x - SIDE) / 2.0, 4) + Vector2.ONE * SIDE / 2.0)
