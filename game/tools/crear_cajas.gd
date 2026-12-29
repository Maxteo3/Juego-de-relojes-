extends SceneTree
## Dibuja lo impreso en las cajas de reparto, con los colores, letras y dibujos de la web de cada marca.
## Necesita ventana: Godot --path game -s res://tools/crear_cajas.gd   y después: --headless --import
## Cada PNG lleva frente, costado, tapa y fondo, en los sitios que dice scripts/world/box.gd.

const OUT := "res://assets/textures/cajas/"
const S := Vector2i(1152, 1024)
const Mark = preload("res://scripts/ui/brand_mark.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var sites = load("res://scripts/core/brand_sites.gd")
	var views := {}
	for id in sites.SITES:
		var v := SubViewport.new()
		v.size = S
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		for face in [["frente", Rect2(0, 0, 640, 512)], ["costado", Rect2(640, 0, 512, 512)], ["tapa", Rect2(0, 512, 640, 512)], ["fondo", Rect2(640, 512, 512, 512)]]:
			_face(v, id, sites.site(id), face[0], face[1])
		views[id] = v
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	for id in views:
		var im: Image = views[id].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(ProjectSettings.globalize_path(OUT + id + ".png"))
	print("CAJAS: %d" % views.size())
	quit()


func _face(v: Node, id: String, site: Dictionary, name: String, r: Rect2) -> void:
	var box := Control.new()
	box.position = r.position
	box.size = r.size
	box.clip_contents = true
	v.add_child(box)
	var bg := ColorRect.new()
	bg.color = Color.html(site["bg"])
	bg.size = r.size
	box.add_child(bg)
	if name != "fondo":
		var m = load("res://scripts/ui/web_motif.gd").new()
		m.kind = site["motif"]
		m.color = Color.html(site["accent"])
		m.size = r.size
		box.add_child(m)
	var art := Art.new()
	art.site = site
	art.face = name
	art.sites = load("res://scripts/core/brand_sites.gd")
	art.brand = load("res://scripts/core/catalog.gd").watch_name(id)
	art.family = id
	art.size = r.size
	box.add_child(art)
	if name == "frente":
		var p = load("res://scripts/ui/preview_3d.gd").new()
		p.setup(art.watch_rect().size)
		p.position = art.watch_rect().position
		p.size = art.watch_rect().size
		box.add_child(p)
		p.show_watch(id)


class Art:
	extends Control
	var site: Dictionary
	var face := ""
	var brand := ""
	var family := ""
	var sites
	var ink: Color
	var accent: Color
	var panel: Color
	var title: Font
	var plain: Font

	func watch_rect() -> Rect2:
		match site["layout"]:
			"centro":
				return Rect2(120, 128, 400, 290)
			"cartel":
				return Rect2(285, 165, 360, 310)
		return Rect2(305, 65, 360, 380)

	func _draw() -> void:
		ink = Color.html(site["ink"])
		accent = Color.html(site["accent"])
		panel = Color.html(site["panel"])
		title = sites.font(site["font"], true)
		plain = sites.font("redonda")
		match face:
			"frente":
				_front()
			"costado":
				_side()
			"tapa":
				_top()
			"fondo":
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.7, 0.54, 0.36))
				draw_rect(Rect2(0, size.y / 2 - 1.5, size.x, 3), Color(0.3, 0.2, 0.1, 0.7))
		_wear()

	## Una línea de texto que encoge hasta caber en `w`. `align`: 0 izquierda, 0.5 centro, 1 derecha.
	func _line(text: String, at: Vector2, w: float, px: int, color: Color, font: Font, align := 0.0) -> void:
		while px > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			px -= 1
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at - Vector2(tw * align, -px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	## Un párrafo que encoge hasta caber en `r`, centrado en alto.
	func _block(text: String, r: Rect2, px: int, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		var s := Vector2.INF
		while px > 9:
			s = font.get_multiline_string_size(text, align, r.size.x, px)
			var widest := 0.0
			for word in text.split(" "):
				widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
			if s.y <= r.size.y and widest <= r.size.x:
				break
			px -= 1
		draw_multiline_string(font, r.position + Vector2(0, (r.size.y - s.y) / 2.0 + font.get_ascent(px)), text, align, r.size.x, px, -1, color)

	func _front() -> void:
		var w := size.x
		var h := size.y
		# Barra de arriba, como el menú de la web.
		draw_rect(Rect2(0, 0, w, 76), panel)
		draw_rect(Rect2(0, 76, w, 3), accent)
		Mark.paint(self, family, Vector2(54, 38), 25, accent)
		_line(brand.get_slice(" ", 0).to_upper(), Vector2(94, 38), 270, 44, accent, title)
		_line(site["url"], Vector2(w - 28, 38), 200, 19, Color(ink, 0.8), plain, 1.0)
		match site["layout"]:
			"centro":
				_block(site["motto"], Rect2(40, 92, w - 80, 84), 58, ink, title, HORIZONTAL_ALIGNMENT_CENTER)
				_line(brand, Vector2(w / 2, 396), w - 80, 30, accent, title, 0.5)
			"cartel":
				_block(site["motto"], Rect2(28, 92, w - 56, 110), 74, ink, title)
				_line(brand, Vector2(30, 262), 280, 34, accent, title)
				_block(site["lead"], Rect2(30, 288, 270, 130), 21, Color(ink, 0.9), plain)
			_:
				_block(site["motto"], Rect2(30, 100, 310, 170), 54, ink, title)
				_line(brand, Vector2(30, 298), 290, 30, accent, title)
				_block(site["lead"], Rect2(30, 320, 290, 96), 20, Color(ink, 0.88), plain)
		# Abajo, las tres virtudes.
		draw_rect(Rect2(0, h - 82, w, 82), accent)
		var on := Color.BLACK if accent.get_luminance() > 0.45 else Color.WHITE
		for i in 3:
			var x := w * (i + 0.5) / 3.0
			_line(site["points"][i][0], Vector2(x, h - 42), w / 3.0 - 26, 25, on, title, 0.5)
			if i:
				draw_rect(Rect2(w * i / 3.0 - 1, h - 62, 2, 42), Color(on, 0.4))

	func _side() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(w / 2 - 55, 0, 110, 84), accent)  # la punta de la cinta
		draw_rect(Rect2(w / 2 - 55, 80, 110, 4), Color(0, 0, 0, 0.18))
		_line(brand.get_slice(" ", 0).to_upper(), Vector2(w / 2, 158), w - 70, 84, ink, title, 0.5)
		draw_rect(Rect2(w / 2 - 60, 212, 120, 4), accent)
		_line(brand, Vector2(w / 2, 246), w - 80, 30, accent, title, 0.5)
		# Etiqueta de transporte, siempre blanca.
		var tag := Rect2(36, 318, w - 72, 158)
		draw_rect(tag, Color(0.97, 0.96, 0.93))
		draw_rect(tag, Color(0, 0, 0, 0.25), false, 2.0)
		var dark := Color(0.12, 0.12, 0.14)
		var x := tag.position.x + 18
		var n := brand.hash()
		while x < tag.position.x + 200:  # código de barras
			var bar := 2.0 + float(n % 3) * 2.0
			draw_rect(Rect2(x, tag.position.y + 18, bar, 88), dark)
			x += bar + 3.0 + float(n / 3 % 2) * 3.0
			n = (n * 1103515245 + 12345) & 0x7fffffff
		_line(site["url"], Vector2(tag.position.x + 18, tag.end.y - 28), 190, 19, dark, plain)
		_glass(Vector2(tag.position.x + 272, tag.position.y + 60), dark)
		_arrows(Vector2(tag.position.x + 374, tag.position.y + 60), dark)
		_line("FRÁGIL", Vector2(tag.position.x + 272, tag.end.y - 28), 100, 19, dark, plain, 0.5)
		_line("ARRIBA", Vector2(tag.position.x + 374, tag.end.y - 28), 100, 19, dark, plain, 0.5)

	func _glass(c: Vector2, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-24, -42), c + Vector2(24, -42), c + Vector2(17, 0), c + Vector2(4, 12), c + Vector2(-4, 12), c + Vector2(-17, 0)]), color)
		draw_rect(Rect2(c + Vector2(-3, 10), Vector2(6, 26)), color)
		draw_rect(Rect2(c + Vector2(-19, 35), Vector2(38, 6)), color)
		draw_polyline(PackedVector2Array([c + Vector2(4, -42), c + Vector2(-4, -28), c + Vector2(5, -20), c + Vector2(-2, -8)]), Color(0.97, 0.96, 0.93), 3.0)

	func _arrows(c: Vector2, color: Color) -> void:
		for s: float in [-1.0, 1.0]:
			var a := c + Vector2(s * 22, 0)
			draw_colored_polygon(PackedVector2Array([a + Vector2(0, -42), a + Vector2(18, -14), a + Vector2(-18, -14)]), color)
			draw_rect(Rect2(a + Vector2(-6, -15), Vector2(12, 42)), color)
		draw_rect(Rect2(c + Vector2(-42, 35), Vector2(84, 6)), color)

	func _top() -> void:
		var w := size.x
		var h := size.y
		Mark.paint(self, family, Vector2(w / 2, 52), 34, accent)
		_line(brand.get_slice(" ", 0).to_upper(), Vector2(w / 2, 142), w - 90, 84, ink, title, 0.5)
		_line(site["motto"], Vector2(w / 2, h - 104), w - 80, 40, accent, title, 0.5)
		# Junta de las solapas y la cinta que las cierra, con la marca repetida.
		draw_rect(Rect2(0, h / 2 - 55, w, 110), accent)
		draw_rect(Rect2(0, h / 2 - 1.5, w, 3), Color(0, 0, 0, 0.3))
		for s: float in [-1.0, 1.0]:
			draw_rect(Rect2(0, h / 2 + s * 56 - 1, w, 2), Color(0, 0, 0, 0.25))
			for i in 4:
				var on := Color.BLACK if accent.get_luminance() > 0.45 else Color.WHITE
				_line(brand.get_slice(" ", 0).to_upper(), Vector2(w * (i + (0.5 if s < 0 else 0.25)) / 4.0, h / 2 + s * 28), 125, 24, Color(on, 0.75), title, 0.5)

	## Cantos gastados: asoma un poco el cartón, y algo de sombra hacia el borde.
	func _wear() -> void:
		var r := Rect2(Vector2.ZERO, size)
		for i in 8:
			draw_rect(r.grow(-2.0 * i - 1.0), Color(0, 0, 0, 0.05 * (1.0 - i / 8.0)), false, 2.0)
		draw_rect(r.grow(-1.5), Color(0.78, 0.62, 0.43, 0.75), false, 3.0)
