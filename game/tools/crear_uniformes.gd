extends SceneTree
## Dibuja los uniformes de los empleados en assets/textures/uniformes. Necesita ventana.
##   Godot --path game -s res://tools/crear_uniformes.gd
## Cada imagen son dos mitades: el delantero y la espalda, del cuello a las rodillas. El shader
## de las personas la proyecta sobre el cuerpo en reposo (person.gdshader, `uniform_tex`).

const DIR := "res://assets/textures/uniformes"
const SIDE := Vector2(1024, 2048)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for role: String in ["cajero", "repositor", "reparador"]:
		var view := SubViewport.new()
		view.size = Vector2i(2048, 2048)
		view.transparent_bg = true
		view.msaa_2d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		for back in 2:
			var clip := Control.new()
			clip.clip_contents = true
			clip.position = Vector2(SIDE.x * back, 0)
			clip.size = SIDE
			view.add_child(clip)
			var art := Art.new()
			art.role = role
			art.back = back == 1
			clip.add_child(art)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.fix_alpha_edges()
		im.save_png(dir.path_join("uniforme_%s.png" % role))
		view.free()
		print("uniforme de ", role)
	quit()


class Art extends Node2D:
	var role := ""
	var back := false
	var font: Font

	## De medidas del cuerpo (x desde el centro, altura; en alturas del cuerpo) a píxeles.
	func at(x: float, y: float) -> Vector2:
		return Vector2((x + 0.15) / 0.3 * 1024.0, (0.9 - y) / 0.6 * 2048.0)

	func shape(pts: Array, color: Color) -> void:
		var p := PackedVector2Array()
		for q: Array in pts:
			p.append(at(q[0], q[1]))
		draw_colored_polygon(p, color)

	func line(pts: Array, color: Color, w: float) -> void:
		var p := PackedVector2Array()
		for q: Array in pts:
			p.append(at(q[0], q[1]))
		draw_polyline(p, color, w, true)

	## Pespunte: puntadas sueltas a lo largo de la línea.
	func stitch(pts: Array, color: Color) -> void:
		for i in pts.size() - 1:
			var a := at(pts[i][0], pts[i][1])
			var b := at(pts[i + 1][0], pts[i + 1][1])
			var n := maxi(int(a.distance_to(b) / 17.0), 1)
			for j in n:
				draw_line(a.lerp(b, (j + 0.2) / n), a.lerp(b, (j + 0.8) / n), color, 3.5, true)

	func weave(x0: float, x1: float, y0: float, y1: float, color: Color, step: float, w: float) -> void:
		var a := at(x0, y0)
		var b := at(x1, y1)
		var y := a.y
		while y < b.y:
			draw_line(Vector2(a.x, y), Vector2(b.x, y), color, w)
			y += step

	func text(t: String, x: float, y: float, px: int, color: Color) -> void:
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at(x, y) - Vector2(w / 2.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

	## El reloj de la tienda, bordado.
	func logo(x: float, y: float, r: float, ring: Color, face: Color) -> void:
		var c := at(x, y)
		draw_circle(c, r, ring, true, -1.0, true)
		draw_circle(c, r * 0.8, face, true, -1.0, true)
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0)
			draw_line(c + d * r * 0.58, c + d * r * 0.7, ring, r * 0.08, true)
		draw_line(c, c + Vector2.from_angle(-PI * 0.8) * r * 0.4, ring, r * 0.11, true)
		draw_line(c, c + Vector2.from_angle(-PI * 0.2) * r * 0.58, ring, r * 0.09, true)

	func badge(x: float, y: float, t: String) -> void:
		var r := Rect2(at(x, y) - Vector2(105, 34), Vector2(210, 68))
		draw_rect(Rect2(r.position + Vector2(3, 6), r.size), Color(0, 0, 0, 0.35))
		draw_rect(r, Color("f4f1e8"))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 18)), Color("c79a3a"))
		text(t, x, y - 0.0062, 32, Color("23252c"))

	func _draw() -> void:
		font = ThemeDB.fallback_font
		match role:
			"cajero": _vest()
			"repositor": _apron(Color("24553f"), Color("e9b44c"))
			"reparador": _leather()

	## Chaleco burdeos con pajarita y placa dorada.
	func _vest() -> void:
		var cloth := Color("7a1f33")
		var dark := cloth.darkened(0.35)
		var gold := Color("d3a84a")
		if back:
			var satin := Color("4d1622")
			shape([[-0.098, 0.85], [0.098, 0.85], [0.09, 0.80], [0.094, 0.765], [0.112, 0.725], [0.15, 0.71], [0.15, 0.52], [-0.15, 0.52], [-0.15, 0.71], [-0.112, 0.725], [-0.094, 0.765], [-0.09, 0.80]], satin)
			weave(-0.088, 0.088, 0.835, 0.52, Color(1, 1, 1, 0.03), 9, 4)
			line([[0, 0.835], [0, 0.52]], dark, 5)
			line([[-0.15, 0.615], [0.15, 0.615]], dark, 34)
			draw_rect(Rect2(at(0, 0.615) - Vector2(38, 26), Vector2(76, 52)), gold, false, 9)
			logo(0, 0.735, 78, gold, satin)
			text("TIC TAC STORE", 0, 0.682, 50, gold)
			return
		# Los dos delanteros, con escote en V y picos abajo.
		for s: float in [-1.0, 1.0]:
			shape([[s * 0.15, 0.71], [s * 0.112, 0.725], [s * 0.094, 0.765], [s * 0.09, 0.80], [s * 0.098, 0.85], [s * 0.052, 0.85], [0, 0.70], [0, 0.545], [s * 0.03, 0.50], [s * 0.075, 0.525], [s * 0.15, 0.525]], cloth)
		weave(-0.15, 0.15, 0.70, 0.525, Color(0, 0, 0, 0.07), 8, 3)
		for i in 15:  # raya diplomática
			var x := -0.147 + i * 0.021
			if absf(x) > 0.004:
				line([[x, minf(0.84 if absf(x) < 0.088 else 0.71, 0.70 + absf(x) * 2.88)], [x, 0.53]], Color(1, 0.85, 0.8, 0.16), 3)
		for s: float in [-1.0, 1.0]:
			shape([[s * 0.052, 0.85], [s * 0.078, 0.85], [s * 0.05, 0.775], [s * 0.012, 0.70], [0, 0.70]], dark)
			line([[s * 0.052, 0.85], [0, 0.70]], cloth.lightened(0.2), 4)
			line([[s * 0.045, 0.592], [s * 0.095, 0.598]], dark, 22)
			stitch([[s * 0.045, 0.597], [s * 0.095, 0.603]], gold)
		line([[0, 0.70], [0, 0.545]], dark, 6)
		for i in 5:
			var c := at(-0.009, 0.688 - i * 0.031)
			draw_circle(c + Vector2(2, 4), 13, Color(0, 0, 0, 0.4), true, -1.0, true)
			draw_circle(c, 12, gold, true, -1.0, true)
			draw_circle(c, 6, gold.darkened(0.3), true, -1.0, true)
		# Botonadura de la camisa y pajarita.
		line([[0, 0.845], [0, 0.705]], Color(0.6, 0.6, 0.6, 0.6), 4)
		for i in 3:
			draw_circle(at(0, 0.80 - i * 0.032), 7, Color("b9b6ae"), true, -1.0, true)
		for s: float in [-1.0, 1.0]:
			shape([[0, 0.833], [s * 0.036, 0.846], [s * 0.038, 0.812], [0, 0.823]], Color("1d1f2a"))
			line([[s * 0.008, 0.829], [s * 0.03, 0.832]], Color(1, 1, 1, 0.12), 5)
		draw_rect(Rect2(at(0, 0.828) - Vector2(15, 21), Vector2(30, 42)), Color("32364a"))
		badge(0.078, 0.725, "CAJA")

	## Delantal verde con peto, tirantes y bolsillo.
	func _apron(cloth: Color, accent: Color) -> void:
		var dark := cloth.darkened(0.35)
		if back:
			for s: float in [-1.0, 1.0]:
				line([[s * 0.062, 0.86], [-s * 0.10, 0.60]], cloth, 46)
				stitch([[s * 0.056, 0.856], [-s * 0.106, 0.60]], accent)
			line([[-0.15, 0.578], [0.15, 0.578]], cloth, 52)
			for s: float in [-1.0, 1.0]:  # lazo
				shape([[0, 0.58], [s * 0.034, 0.60], [s * 0.040, 0.572], [0, 0.574]], dark)
				line([[0, 0.576], [s * 0.022, 0.515]], cloth, 24)
			draw_circle(at(0, 0.577), 20, cloth.lightened(0.15), true, -1.0, true)
			logo(0, 0.792, 62, Color("f4ead2"), cloth)
			return
		var body := [[-0.062, 0.775], [0.062, 0.775], [0.075, 0.68], [0.098, 0.60], [0.15, 0.585], [0.15, 0.468], [-0.15, 0.468], [-0.15, 0.585], [-0.098, 0.60], [-0.075, 0.68]]
		for s: float in [-1.0, 1.0]:
			line([[s * 0.052, 0.765], [s * 0.066, 0.87]], cloth, 46)
			stitch([[s * 0.058, 0.765], [s * 0.072, 0.87]], accent)
		shape(body, cloth)
		weave(-0.06, 0.06, 0.77, 0.47, Color(0, 0, 0, 0.06), 7, 3)
		line(body.slice(0, 5), dark, 9)
		line([body[0], body[9], body[8], body[7]], dark, 9)
		stitch([[-0.056, 0.768], [0.056, 0.768]], accent)
		line([[-0.15, 0.474], [0.15, 0.474]], dark, 30)
		for s: float in [-1.0, 1.0]:
			draw_circle(at(s * 0.053, 0.762), 14, Color("c9ccd1"), true, -1.0, true)
			draw_circle(at(s * 0.053, 0.762), 6, dark, true, -1.0, true)
		logo(0, 0.713, 74, accent, Color("f4ead2"))
		text("TIC TAC STORE", 0, 0.660, 42, Color("f4ead2"))
		# Bolsillo doble con lápiz, cúter y etiquetas.
		line([[-0.052, 0.64], [-0.052, 0.60]], Color("e2b23a"), 15)
		line([[-0.052, 0.647], [-0.052, 0.64]], Color("2b2b2b"), 8)
		line([[-0.037, 0.635], [-0.037, 0.60]], Color("c43c2f"), 20)
		shape([[0.02, 0.638], [0.055, 0.635], [0.052, 0.60], [0.02, 0.60]], Color("f1efe6"))
		shape([[-0.075, 0.618], [0.075, 0.618], [0.072, 0.552], [-0.072, 0.552]], cloth.lightened(0.07))
		stitch([[-0.071, 0.613], [0.071, 0.613], [0.068, 0.556], [-0.068, 0.556], [-0.071, 0.613]], accent)
		line([[0, 0.616], [0, 0.554]], dark, 6)

	## Mandil de cuero con remaches y herramientas de relojero.
	func _leather() -> void:
		var hide := Color("7b4a2a")
		var dark := hide.darkened(0.45)
		var thread := Color("e3c08c")
		var brass := Color("d0a348")
		if back:
			for s: float in [-1.0, 1.0]:
				line([[s * 0.066, 0.87], [-s * 0.10, 0.58]], dark, 54)
				line([[s * 0.066, 0.87], [-s * 0.10, 0.58]], hide, 44)
				stitch([[s * 0.058, 0.862], [-s * 0.107, 0.58]], thread)
			line([[-0.15, 0.572], [0.15, 0.572]], dark, 58)
			line([[-0.15, 0.572], [0.15, 0.572]], hide, 48)
			draw_circle(at(0, 0.752), 40, brass, true, -1.0, true)
			draw_circle(at(0, 0.752), 27, dark, true, -1.0, true)
			draw_rect(Rect2(at(0, 0.572) - Vector2(44, 34), Vector2(88, 68)), brass, false, 11)
			return
		for s: float in [-1.0, 1.0]:
			line([[s * 0.056, 0.77], [s * 0.066, 0.87]], dark, 54)
			line([[s * 0.056, 0.77], [s * 0.066, 0.87]], hide, 44)
		var body := [[-0.07, 0.785], [0.07, 0.785], [0.078, 0.69], [0.105, 0.60], [0.15, 0.59], [0.15, 0.40], [-0.15, 0.40], [-0.15, 0.59], [-0.105, 0.60], [-0.078, 0.69]]
		shape(body, hide)
		# Vetas y roces del cuero.
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		for i in 260:
			var x := rng.randf_range(-0.07, 0.07)
			var y := rng.randf_range(0.41, 0.775)
			line([[x, y], [x + rng.randf_range(-0.012, 0.012), y + rng.randf_range(-0.008, 0.004)]],
				(Color.WHITE if rng.randf() < 0.4 else Color.BLACK) * Color(1, 1, 1, rng.randf_range(0.03, 0.10)), rng.randf_range(2.0, 7.0))
		line(body.slice(0, 5), dark, 10)
		line([body[0], body[9], body[8], body[7]], dark, 10)
		stitch([[-0.064, 0.778], [0.064, 0.778], [0.071, 0.69], [0.098, 0.606]], thread)
		stitch([[-0.064, 0.778], [-0.071, 0.69], [-0.098, 0.606]], thread)
		logo(-0.032, 0.742, 46, thread, dark)
		text("TALLER", 0.022, 0.735, 44, thread)
		# Bolsillo del peto: destornilladores y pinzas.
		var tools := [Color("c43c2f"), Color("2f6db3"), Color("e2b23a"), Color("2e8b57")]
		for i in 4:
			var x := -0.045 + i * 0.019
			line([[x, 0.708], [x, 0.66]], tools[i], 17)
			line([[x, 0.712], [x, 0.708]], brass, 13)
		for s: float in [-1.0, 1.0]:
			line([[0.043 + s * 0.005, 0.715], [0.043, 0.66]], Color("cfd3d8"), 6)
		_pocket(-0.06, 0.06, 0.688, 0.632, hide, dark, thread, brass)
		line([[-0.15, 0.585], [0.15, 0.585]], dark, 34)
		line([[-0.15, 0.585], [0.15, 0.585]], hide.darkened(0.15), 26)
		shape([[-0.055, 0.566], [-0.022, 0.572], [-0.026, 0.53], [-0.05, 0.53]], Color("e9d9a6"))  # paño
		_pocket(-0.082, -0.006, 0.552, 0.472, hide, dark, thread, brass)
		_pocket(0.006, 0.082, 0.552, 0.472, hide, dark, thread, brass)

	func _pocket(x0: float, x1: float, y0: float, y1: float, hide: Color, dark: Color, thread: Color, brass: Color) -> void:
		shape([[x0 - 0.002, y0], [x1 + 0.002, y0], [x1 + 0.002, y1 - 0.002], [x0 - 0.002, y1 - 0.002]], dark)
		shape([[x0, y0], [x1, y0], [x1, y1], [x0, y1]], hide.lightened(0.08))
		stitch([[x0 + 0.004, y0], [x0 + 0.004, y1 + 0.004], [x1 - 0.004, y1 + 0.004], [x1 - 0.004, y0]], thread)
		for x in [x0 + 0.004, x1 - 0.004]:
			draw_circle(at(x, y0 - 0.004), 10, brass, true, -1.0, true)
			draw_circle(at(x, y0 - 0.004) - Vector2(2, 3), 4, Color(1, 1, 1, 0.5), true, -1.0, true)
