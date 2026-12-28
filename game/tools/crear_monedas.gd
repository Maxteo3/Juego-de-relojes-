extends SceneTree
## Dibuja las monedas del juego en assets/textures/monedas. Necesita ventana.
##   Godot --path game -s res://tools/crear_monedas.gd
## Primero se dibuja el relieve en grises y luego se ilumina como metal acuñado. Como los
## billetes, recuerdan a los euros pero el dibujo (la esfera de un reloj) es propio.

const Coin = preload("res://scripts/world/coin.gd")
const N := 512
const COPPER := Color(0.8, 0.46, 0.3)
const GOLD := Color(0.88, 0.7, 0.32)
const SILVER := Color(0.8, 0.81, 0.83)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var dir := ProjectSettings.globalize_path(Coin.DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for cents: int in Coin.SIZES:
		var view := SubViewport.new()
		view.size = Vector2i(N, N) * 2
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var art := Relief.new()
		art.cents = cents
		art.size = Vector2(view.size)
		view.add_child(art)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		view.free()
		_strike(im, cents).save_png(dir.path_join("moneda_%d.png" % cents))
		print("moneda de ", cents)
	quit()


## Convierte el relieve en metal: luz desde arriba a la izquierda, brillo y pátina en lo hundido.
func _strike(im: Image, cents: int) -> Image:
	im.convert(Image.FORMAT_L8)
	im.resize(N, N, Image.INTERPOLATE_LANCZOS)
	# Un poco de desenfoque redondea los cantos del relieve.
	var soft: Image = im.duplicate()
	soft.resize(N / 3, N / 3, Image.INTERPOLATE_LANCZOS)
	soft.resize(N, N, Image.INTERPOLATE_CUBIC)
	var a := im.get_data()
	var b := soft.get_data()
	var h := PackedFloat32Array()
	h.resize(N * N)
	for i in N * N:
		h[i] = (a[i] * 0.45 + b[i] * 0.55) / 255.0
	var noise := FastNoiseLite.new()
	noise.seed = cents
	noise.frequency = 0.02
	var light := Vector3(-0.5, -0.6, 0.62).normalized()
	var half := (light + Vector3(0, 0, 1)).normalized()
	var out := PackedByteArray()
	out.resize(N * N * 3)
	for y in N:
		for x in N:
			var i := y * N + x
			var dx := h[y * N + mini(x + 1, N - 1)] - h[y * N + maxi(x - 1, 0)]
			var dy := h[mini(y + 1, N - 1) * N + x] - h[maxi(y - 1, 0) * N + x]
			var n := Vector3(-dx * 5.0, -dy * 5.0, 1.0).normalized()
			var p := Vector2(x - N / 2.0, y - N / 2.0) / (N / 2.0)
			var r := p.length()
			var base := COPPER if cents <= 5 else GOLD
			if cents >= 100:
				base = (SILVER if cents == 100 else GOLD) if r < Relief.CORE else (GOLD if cents == 100 else SILVER)
			# Brillo circular del metal acuñado.
			var sheen := 0.09 * cos(2.0 * (p.angle() + 0.9)) * smoothstep(0.0, 0.4, r) + noise.get_noise_2d(x, y) * 0.06
			var lit := 0.4 + 0.72 * maxf(n.dot(light), 0.0) + sheen
			var patina := lerpf(0.66, 1.15, smoothstep(0.25, 0.75, h[i]))
			var spec := 0.42 * pow(maxf(n.dot(half), 0.0), 26.0) * smoothstep(0.3, 0.8, h[i])
			var c := base * lit * patina
			out[i * 3] = int(clampf(c.r + spec * 0.5, 0, 1) * 255.0)
			out[i * 3 + 1] = int(clampf(c.g + spec * 0.47, 0, 1) * 255.0)
			out[i * 3 + 2] = int(clampf(c.b + spec * 0.4, 0, 1) * 255.0)
	return Image.create_from_data(N, N, false, Image.FORMAT_RGB8, out)


## Relieve en grises: cuanto más claro, más sobresale. Unidades: el radio mide 100.
class Relief extends Control:
	const CORE := 0.7  ## radio del núcleo en las bicolores
	const FIELD := Color(0.32, 0.32, 0.32)
	const HIGH := Color(0.85, 0.85, 0.85)

	var cents := 1
	var u := 1.0
	var font: Font  ## se guarda: si se libera antes de pintar, las letras salen como cuadrados

	func _draw() -> void:
		u = size.x / 200.0
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		var c := size / 2.0
		draw_set_transform(c, 0.0, Vector2(u, u))
		draw_circle(Vector2.ZERO, 93.0, FIELD)
		var two := cents >= 100
		if two:
			draw_arc(Vector2.ZERO, CORE * 100.0, 0, TAU, 160, Color(0.05, 0.05, 0.05), 1.6)
		# Doce estrellas alrededor.
		for i in 12:
			_star(Vector2.from_angle(TAU * i / 12.0 - PI / 2.0) * (81.5 if two else 82.5), 8.0 if two else 6.6)
		# De fondo, la esfera de un reloj en relieve suave (al lado del valor parecía un cero).
		var low := Color(0.45, 0.45, 0.45)
		var r := 64.0 if two else 70.0
		draw_arc(Vector2.ZERO, r, 0, TAU, 160, low, 1.6)
		for i in 60:
			var d := Vector2.from_angle(TAU * i / 60.0)
			draw_line(d * (r - (9.0 if i % 5 == 0 else 4.5)), d * r, low, 2.4 if i % 5 == 0 else 1.1)
		# Valor grande en el centro y la unidad debajo.
		var text := str(cents / 100 if two else cents)
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Arial", "Segoe UI", "sans-serif"])
		f.font_weight = 800
		font = f
		var s := 94.0 if text.length() == 1 else 82.0
		_text(f, text, Vector2(0, 20.0 if text.length() == 1 else 16.0), s)
		_text(f, "EURO" if two else "CENT", Vector2(0, 45.0), 23.0 if two else 26.0)

	func _star(at: Vector2, r: float) -> void:
		var p := PackedVector2Array()
		for i in 10:
			p.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.42))
		draw_colored_polygon(p, HIGH)

	func _text(f: Font, text: String, at: Vector2, s: float) -> void:
		var fs := int(s * u)
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(size / 2.0 + at * u - Vector2(w / 2.0, 0))
		draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.95, 0.95))
		draw_set_transform(size / 2.0, 0.0, Vector2(u, u))
