extends Control
## Dibujo de la esfera del reloj de pie (placa de latón, aro plateado y números romanos).
## Lo usa crear_muebles.gd.

const ROMAN := ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]

var font: Font


## Imagen cuadrada de `n` píxeles (dibujada al doble para suavizar los bordes).
func render(tree: SceneTree, n: int) -> Image:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	f.font_weight = 700
	font = f
	var view := SubViewport.new()
	view.size = Vector2i(n, n) * 2
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(view)
	size = Vector2(view.size)
	view.add_child(self)
	for i in 4:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var im := view.get_texture().get_image()
	view.queue_free()
	im.convert(Image.FORMAT_RGB8)
	im.resize(n, n, Image.INTERPOLATE_LANCZOS)
	return im


func _draw() -> void:
	var c := size / 2.0
	var u := size.x / 344.0  # un milímetro de la placa
	var ink := Color(0.09, 0.08, 0.1)
	var gold := Color(0.72, 0.53, 0.24)
	draw_rect(Rect2(Vector2.ZERO, size), gold)
	for i in 90:  # cepillado
		var y := size.y * i / 90.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 0.9, 0.6, 0.05 + 0.05 * (i % 3)), u)
	# Volutas en las esquinas.
	for q in 4:
		var s := Vector2(1 if q % 2 else -1, 1 if q > 1 else -1)
		var o := c + s * 146.0 * u
		for turn in 3:
			var pts := PackedVector2Array()
			for i in 40:
				var a := i / 39.0 * TAU * 1.4
				var r := (1.0 - i / 46.0) * (19.0 - turn * 2.0) * u
				var p := Vector2(cos(a), sin(a)) * r
				var shift: Vector2 = [Vector2.ZERO, Vector2(-32, 8), Vector2(8, -32)][turn]
				pts.append(o + (p + shift * u) * s)
			draw_polyline(pts, Color(0.38, 0.24, 0.07), 3.4 * u, true)
			draw_polyline(pts, Color(0.98, 0.84, 0.5), 1.7 * u, true)
		draw_circle(o, 5.0 * u, Color(0.98, 0.84, 0.5))
	# Aro de las horas.
	draw_circle(c, 152.0 * u, Color(0.93, 0.91, 0.85))
	draw_circle(c, 88.0 * u, Color(0.8, 0.63, 0.33))
	for r: float in [150.0, 141.0, 88.5]:
		draw_arc(c, r * u, 0, TAU, 200, ink, 0.9 * u, true)
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0 - PI / 2.0)
		draw_line(c + d * 141.0 * u, c + d * 150.0 * u, ink, (2.6 if i % 5 == 0 else 0.9) * u, true)
	for i in 12:
		draw_set_transform(c, TAU * i / 12.0)
		var fs := int(33.0 * u)
		var w := font.get_string_size(ROMAN[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(-w / 2.0, -103.0 * u), ROMAN[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_set_transform(c, TAU * (i + 0.5) / 12.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -99) * u, Vector2(2.4, -94) * u, Vector2(0, -89) * u, Vector2(-2.4, -94) * u]), ink)
	draw_set_transform(Vector2.ZERO)
	# Centro grabado con rayos.
	for i in 72:
		var d := Vector2.from_angle(TAU * i / 72.0)
		draw_line(c + d * 14.0 * u, c + d * (82.0 if i % 2 else 66.0) * u, Color(0.5, 0.33, 0.12, 0.45), 1.1 * u, true)
	draw_arc(c, 82.0 * u, 0, TAU, 160, Color(0.45, 0.3, 0.1), 1.2 * u, true)
	var name_size := int(15.0 * u)
	var plate := Rect2(c + Vector2(-37, 30) * u, Vector2(74, 21) * u)
	draw_rect(plate, Color(0.93, 0.91, 0.85))
	draw_rect(plate, ink, false, 0.9 * u)
	var tw := font.get_string_size("TIC TAC", HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	draw_string(font, c + Vector2(-tw / 2.0, 46.0 * u), "TIC TAC", HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, ink)
