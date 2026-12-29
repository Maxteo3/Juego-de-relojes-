extends SceneTree
## Dibuja las cajas de los muebles: cartón con la imagen del mueble en el frente, los costados y la tapa.
## Necesita ventana: Godot --path game -s res://tools/crear_cajas_muebles.gd   y después: --headless --import
## Los sitios de cada cara son los de scripts/world/box.gd.

const OUT := "res://assets/textures/cajas/mueble_%s.png"
const S := Vector2i(1152, 1024)
const COLORS := {"Vitrinas": Color("1f4a72"), "Cajas": Color("7a2f2a"), "Taller": Color("3f5b3a"), "Decoración": Color("7b5321")}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var views := {}
	for f in load("res://scripts/core/furniture_catalog.gd").FURNITURE:
		var v := SubViewport.new()
		v.size = S
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		for face in [["frente", Rect2(0, 0, 640, 512), Rect2(120, 84, 400, 334)], ["costado", Rect2(640, 0, 512, 512), Rect2(76, 72, 360, 280)],
				["tapa", Rect2(0, 512, 640, 512), Rect2(140, 60, 360, 300)], ["fondo", Rect2(640, 512, 512, 512), Rect2()]]:
			var art := Art.new()
			art.def = f
			art.face = face[0]
			art.photo = face[2]
			art.tint = COLORS[f["category"]]
			art.font = load("res://scripts/core/brand_sites.gd").font("redonda", true)
			art.position = face[1].position
			art.size = face[1].size
			art.clip_contents = true
			v.add_child(art)
			if face[0] != "fondo":
				var p = load("res://scripts/ui/preview_3d.gd").new()
				p.setup(face[2].size)
				p.position = face[2].position
				p.size = face[2].size
				art.add_child(p)
				p.show_furniture(f["id"])
		views[f["id"]] = v
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	for id in views:
		var im: Image = views[id].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(ProjectSettings.globalize_path(OUT % id))
	print("CAJAS: %d" % views.size())
	quit()


class Art:
	extends Control
	const CARD := Color(0.76, 0.6, 0.41)
	const INK := Color(0.2, 0.14, 0.09)
	var def: Dictionary
	var face := ""
	var photo: Rect2
	var tint: Color
	var font: Font

	func _line(text: String, at: Vector2, w: float, px: int, color: Color) -> void:
		while px > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			px -= 1
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at - Vector2(tw / 2.0, -px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), CARD)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(def["id"] + face)
		for i in 260:  # fibras del cartón
			var at := Vector2(rng.randf() * w, rng.randf() * h)
			draw_line(at, at + Vector2(rng.randf_range(8, 40), 0), Color(0.3, 0.2, 0.1, 0.05), 1.5)
		if face == "fondo":
			draw_rect(Rect2(0, h / 2 - 1.5, w, 3), Color(0.3, 0.2, 0.1, 0.7))
		else:
			if face == "tapa":  # la cinta que cierra las solapas
				draw_rect(Rect2(0, h / 2 - 40, w, 80), Color(0.88, 0.78, 0.58))
			var label := photo.grow(14)
			draw_rect(label, Color(0.97, 0.95, 0.9))
			draw_rect(label, tint, false, 6.0)
			if face != "tapa":
				draw_rect(Rect2(0, 0, w, 44), tint)
				_line(String(def["category"]).to_upper(), Vector2(w / 2, 22), w - 60, 27, Color.WHITE)
			_line(String(def["name"]).to_upper(), Vector2(w / 2, label.end.y + 40), w - 50, 52, INK)
			if face == "costado":
				var s: Array = def["size"]
				_line("%.1f × %.1f × %.1f m" % [s[0], s[2], s[1]], Vector2(w / 2, h - 44), w - 60, 30, Color(INK, 0.75))
		for i in 8:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0 * i - 1.0), Color(0, 0, 0, 0.05 * (1.0 - i / 8.0)), false, 2.0)
