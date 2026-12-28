extends SceneTree
## Dibuja los billetes del juego en assets/textures/billetes. Necesita ventana.
##   Godot --path game -s res://tools/crear_billetes.gd
## Recuerdan a los euros (color, tamaño, arcos, estrellas y banda plateada), pero el dibujo es
## propio y los firma el "Banco de Relojería": es dinero de juguete, no una copia.

const Banknote = preload("res://scripts/world/banknote.gd")
const WIDTH := 1024


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var dir := ProjectSettings.globalize_path(Banknote.DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for cents: int in Banknote.SIZES:
		var mm: Vector2 = Banknote.SIZES[cents]
		var px := Vector2i(WIDTH, int(roundf(WIDTH * mm.y / mm.x / 4.0)) * 4)
		var view := SubViewport.new()
		view.size = px * 2
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var art := Art.new()
		art.value = cents / 100
		art.size = Vector2(view.size)
		view.add_child(art)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(px.x, px.y, Image.INTERPOLATE_LANCZOS)
		im.save_png(dir.path_join("billete_%d.png" % art.value))
		view.free()
		print("billete de ", cents / 100)
	quit()


class Art extends Control:
	## [tono principal, tono de contraste]
	const INK := {
		5: [Color(0.42, 0.47, 0.47), Color(0.62, 0.5, 0.36)],
		10: [Color(0.76, 0.27, 0.22), Color(0.88, 0.55, 0.3)],
		20: [Color(0.16, 0.38, 0.66), Color(0.36, 0.62, 0.72)],
		50: [Color(0.85, 0.45, 0.12), Color(0.72, 0.3, 0.16)],
		100: [Color(0.2, 0.52, 0.27), Color(0.5, 0.66, 0.3)],
		200: [Color(0.72, 0.56, 0.1), Color(0.6, 0.42, 0.16)],
		500: [Color(0.46, 0.27, 0.58), Color(0.68, 0.36, 0.56)],
	}

	var value := 5
	var u := 1.0   ## 1/100 del alto
	var w := 0.0   ## ancho en esas unidades
	var ink: Color
	var ink2: Color
	var paper: Color
	var serif: Font
	var sans: Font

	func _draw() -> void:
		u = size.y / 100.0
		w = size.x / u
		ink = INK[value][0]
		ink2 = INK[value][1]
		paper = Color(0.965, 0.95, 0.905).lerp(ink, 0.1)
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
		serif = f
		var g := SystemFont.new()
		g.font_names = PackedStringArray(["Arial", "Segoe UI", "sans-serif"])
		g.font_weight = 700
		sans = g
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
		draw_rect(Rect2(0, 0, w, 100), paper)
		_wash()
		_guilloche()
		_stars()
		_gate(Vector2(w * 0.565, 90.0))
		_watermark()
		_strip()
		_texts()
		# Orla de papel sin imprimir.
		for r in [Rect2(0, 0, w, 2.6), Rect2(0, 97.4, w, 2.6), Rect2(0, 0, 2.6, 100), Rect2(w - 2.6, 0, 2.6, 100)]:
			draw_rect(r, Color(0.965, 0.95, 0.905))

	func _a(c: Color, a: float) -> Color:
		return Color(c.r, c.g, c.b, a)

	func _line(pts: PackedVector2Array, c: Color, width: float) -> void:
		draw_polyline(pts, c, width, true)

	## Fondo que pasa de un tono al otro, más claro a la izquierda (marca de agua).
	func _wash() -> void:
		var stops := [[0.0, _a(ink, 0.1)], [0.2, _a(ink, 0.16)], [0.42, _a(ink2, 0.42)], [0.62, _a(ink, 0.5)], [0.84, _a(ink2, 0.36)], [1.0, _a(ink, 0.3)]]
		for i in stops.size() - 1:
			var x0: float = stops[i][0] * w
			var x1: float = stops[i + 1][0] * w
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 100), Vector2(x0, 100)]),
				PackedColorArray([stops[i][1], stops[i + 1][1], stops[i + 1][1], stops[i][1]]))

	## Líneas finas onduladas y rosetones, como los fondos de seguridad.
	func _guilloche() -> void:
		for i in 46:
			var pts := PackedVector2Array()
			for s in 161:
				var x := w * s / 160.0
				var y := i * 2.25 - 2.0 + sin(x * 0.075 + i * 0.13) * 5.0 + sin(x * 0.021 - i * 0.05) * 7.0
				pts.append(Vector2(x, y))
			_line(pts, _a(ink if i % 2 else ink2, 0.3), 0.32)
		for e in [[Vector2(w * 0.36, 40.0), 27.0], [Vector2(w * 0.8, 66.0), 24.0]]:
			for r in 9:
				var pts := PackedVector2Array()
				for s in 241:
					var t := TAU * s / 240.0
					var rad: float = e[1] * (0.62 + 0.3 * sin(t * 9.0 + r * TAU / 9.0))
					pts.append(e[0] + Vector2(cos(t), sin(t)) * rad)
				_line(pts, _a(ink2 if r % 2 else ink, 0.38), 0.3)

	func _star(at: Vector2, r: float, c: Color) -> void:
		var p := PackedVector2Array()
		for i in 10:
			p.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.4))
		draw_colored_polygon(p, c)

	## Arco de estrellas grandes que cruza el billete.
	func _stars() -> void:
		var c := Vector2(w * 0.4, 62.0)
		for i in 12:
			var a := TAU * i / 12.0 - 0.2
			_star(c + Vector2(cos(a) * 45.0, sin(a) * 39.0), 5.2, Color(0.98, 0.86, 0.35, 0.62) if value != 200 else Color(1.0, 0.95, 0.7, 0.7))

	# ---------- Portada: un estilo de arquitectura por valor ----------

	func _box(x: float, y: float, bw: float, bh: float, c: Color) -> void:
		draw_rect(Rect2(x, y, bw, bh), c)

	## Contorno de un vano de medio ancho `h`, con arranque a `spring` y apuntado `point`.
	func _arch(c: Vector2, h: float, spring: float, point := 0.0) -> PackedVector2Array:
		var p := PackedVector2Array([c + Vector2(-h, 0)])
		if point <= 0.0:
			for i in 25:
				var a := PI + PI * i / 24.0
				p.append(c + Vector2(cos(a) * h, -spring + sin(a) * h))
		else:
			var r := h * (1.0 + point)
			var top := acos((r - h) / r)
			for i in 13:
				var a := PI + top * i / 12.0
				p.append(c + Vector2(r - h + cos(a) * r, -spring + sin(a) * r))
			for i in range(12, -1, -1):
				var a := top * i / 12.0
				p.append(c + Vector2(h - r + cos(a) * r, -spring - sin(a) * r))
		p.append(c + Vector2(h, 0))
		return p

	func _column(x: float, y0: float, y1: float, cw: float) -> void:
		var dark := ink.darkened(0.35)
		_box(x - cw / 2.0, y0, cw, y1 - y0, paper.lerp(ink, 0.35))
		for i in 4:
			_box(x - cw / 2.0 + cw * (i + 0.45) / 4.0, y0, cw * 0.1, y1 - y0, _a(dark, 0.65))
		_box(x + cw * 0.28, y0, cw * 0.22, y1 - y0, _a(dark, 0.35))
		for e in [[y0 - 1.6, 1.6], [y1 - 1.6, 1.6]]:
			_box(x - cw * 0.75, e[0], cw * 1.5, e[1], paper.lerp(ink, 0.5))
			_box(x - cw * 0.75, e[0] + e[1] - 0.4, cw * 1.5, 0.4, dark)

	func _gate(c: Vector2) -> void:
		var dark := ink.darkened(0.4)
		var mid := paper.lerp(ink, 0.6)
		var pale := paper.lerp(ink, 0.22)
		var bw := 27.0
		var top := 24.0
		_box(c.x - bw - 4.0, c.y - 3.0, bw * 2 + 8, 3.0, mid)
		_box(c.x - bw - 2.0, c.y - 5.6, bw * 2 + 4, 2.6, pale)
		var base := c + Vector2(0, -5.6)
		var h := base.y - top
		var wall := PackedVector2Array([Vector2(c.x - bw, base.y), Vector2(c.x - bw, top + 12), Vector2(c.x + bw, top + 12), Vector2(c.x + bw, base.y)])
		draw_polygon(wall, PackedColorArray([mid, pale, pale.lerp(mid, 0.4), mid]))
		# Sillares.
		if value < 200:
			for r in 12:
				var y := top + 12 + r * (h - 12) / 12.0
				_box(c.x - bw, y, bw * 2, 0.3, _a(dark, 0.4))
				for q in 8:
					_box(c.x - bw + q * 6.75 + (3.4 if r % 2 else 0.0), y, 0.3, (h - 12) / 12.0, _a(dark, 0.4))
		var sky := PackedColorArray()
		var point := 0.55 if value == 20 else 0.0
		var spring := 27.0 if value != 20 else 21.0
		var open_w := 13.0
		for step in 4:  # arquivoltas
			var o := _arch(base, open_w + 5.4 - step * 1.8, spring, point)
			draw_colored_polygon(o, [mid, pale, dark, paper.lerp(ink2, 0.12)][step])
		var door := _arch(base, open_w, spring, point)
		for p in door:
			sky.append(paper.lerp(ink2, clampf((p.y - top) / h, 0.0, 1.0) * 0.6))
		draw_polygon(door, sky)
		_line(door, dark, 0.5)
		match value:
			5:
				for s: float in [-1, 1]:
					_column(c.x + s * 23.0, top + 14, base.y, 5.0)
				_box(c.x - bw - 2, top + 6, bw * 2 + 4, 6.4, pale)
				_box(c.x - bw - 3, top + 4.6, bw * 2 + 6, 1.6, mid)
				for i in 19:
					_box(c.x - bw + i * 3.0 - 0.5, top + 7.6, 1.1, 3.2, _a(dark, 0.6))
			10:
				for s: float in [-1, 1]:
					_column(c.x + s * 24.0, top + 14, base.y, 3.4)
					_column(c.x + s * 19.8, top + 14, base.y, 3.4)
				for i in 9:
					var a := _arch(Vector2(c.x - bw + 3 + i * 6.0, top + 13), 2.4, 2.4)
					draw_colored_polygon(a, _a(dark, 0.55))
				_box(c.x - bw - 2, top + 5, bw * 2 + 4, 2.4, mid)
			20:
				# Vidriera con parteluces y rosetón.
				for x: float in [-6.5, 0.0, 6.5]:
					_box(c.x + x - 0.4, base.y - spring - 4.0, 0.8, spring + 4.0, dark)
				for s: float in [-1, 1]:
					_line(_arch(base + Vector2(s * 6.5, 0), 6.0, spring - 4.0, 0.5), dark, 0.6)
				var r := base + Vector2(0, -spring - 9.0)
				draw_arc(r, 5.4, 0, TAU, 48, dark, 0.8, true)
				for i in 8:
					draw_arc(r + Vector2.from_angle(TAU * i / 8.0) * 3.2, 1.5, 0, TAU, 20, dark, 0.4, true)
				for s: float in [-1, 1]:
					var x := c.x + s * 24.0
					_box(x - 2.4, top + 6, 4.8, base.y - top - 6, pale)
					draw_colored_polygon(PackedVector2Array([Vector2(x - 3, top + 6), Vector2(x + 3, top + 6), Vector2(x, top - 8)]), mid)
				draw_colored_polygon(PackedVector2Array([Vector2(c.x - 20, top + 12), Vector2(c.x + 20, top + 12), Vector2(c.x, top - 6)]), _a(mid, 0.55))
				_line(_arch(base, open_w, spring, point), dark, 0.8)
			50:
				for s: float in [-1, 1]:
					_column(c.x + s * 22.8, top + 14, base.y, 5.4)
				_box(c.x - bw - 2, top + 8, bw * 2 + 4, 4.4, pale)
				var ped := PackedVector2Array([Vector2(c.x - bw - 3, top + 8), Vector2(c.x + bw + 3, top + 8), Vector2(c.x, top - 7)])
				draw_colored_polygon(ped, mid)
				draw_colored_polygon(PackedVector2Array([Vector2(c.x - bw + 5, top + 6.4), Vector2(c.x + bw - 5, top + 6.4), Vector2(c.x, top - 4)]), pale)
				_clock(Vector2(c.x, top + 2.6), 2.9, dark)
			100:
				for s: float in [-1, 1]:
					_column(c.x + s * 24.4, top + 14, base.y, 3.6)
					_column(c.x + s * 19.6, top + 16, base.y, 3.6)
					var v := PackedVector2Array()
					for i in 50:
						var a := i / 49.0 * TAU * 1.5
						v.append(Vector2(c.x + s * (14.0 + cos(a) * 6.0 * (1.0 - i / 56.0)), top + 4.0 + sin(a) * 5.0 * (1.0 - i / 56.0)))
					_line(v, dark, 0.9)
				_box(c.x - bw - 2, top + 9, bw * 2 + 4, 3.6, pale)
				_box(c.x - bw - 3, top + 8, bw * 2 + 6, 1.2, mid)
				_clock(Vector2(c.x, top + 1.0), 6.0, dark)
			200:
				# Hierro y vidrio: cúpula con radios.
				var o := c + Vector2(0, -30.0)
				var dome := PackedVector2Array()
				for i in 41:
					var a := PI + PI * i / 40.0
					dome.append(o + Vector2(cos(a) * (bw + 1), sin(a) * 34.0))
				draw_colored_polygon(dome, pale)
				for r in [1.0, 0.8, 0.6, 0.4]:
					var arc := PackedVector2Array()
					for p in dome:
						arc.append(o + (p - o) * r)
					_line(arc, dark, 0.7)
				for i in 13:
					draw_line(o, dome[mini(i * 40 / 12, 40)], _a(dark, 0.8), 0.5, true)
				for i in 9:
					_box(c.x - bw + i * 6.65, o.y, 0.7, 24.4, dark)
				_box(c.x - bw - 1, o.y - 0.8, bw * 2 + 2, 1.8, dark)
				_box(c.x - bw, o.y + 12.0, bw * 2, 0.8, dark)
			500:
				# Torres modernas de vidrio.
				for e in [[-27.0, 17.0, 12.0], [-9.0, 18.0, -6.0], [10.0, 17.0, 6.0]]:
					var y: float = top + e[2]
					_box(c.x + e[0], y, e[1], base.y - y, pale)
					for r in int((base.y - y) / 3.6):
						for q in 5:
							_box(c.x + e[0] + 0.9 + q * (e[1] - 1.2) / 5.0, y + 1.0 + r * 3.6, (e[1] - 1.2) / 5.0 - 0.7, 2.6,
								_a(dark, 0.45 + 0.35 * absf(sin(r * 1.7 + q * 2.3))))
		if value != 500 and value != 200:
			_clock(base + Vector2(0, -spring + 4.0), 5.6, dark)

	func _clock(at: Vector2, r: float, dark: Color) -> void:
		draw_circle(at, r, dark)
		draw_circle(at, r * 0.86, paper)
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0)
			draw_line(at + d * r * 0.64, at + d * r * 0.8, dark, r * 0.07, true)
		draw_line(at, at + Vector2(-0.42, -0.26) * r, dark, r * 0.11, true)
		draw_line(at, at + Vector2(0.48, -0.36) * r, dark, r * 0.08, true)

	## Zona clara con un reloj de bolsillo tenue, como la marca de agua.
	func _watermark() -> void:
		var at := Vector2(w * 0.125, 60.0)
		for i in 7:
			draw_circle(at, 25.0 - i * 1.6, _a(Color(0.975, 0.965, 0.93), 0.24), true, -1.0, true)
		var c := _a(ink.darkened(0.2), 0.2)
		draw_arc(at, 13.5, 0, TAU, 64, c, 1.7, true)
		draw_arc(at + Vector2(0, -17.6), 3.0, 0, TAU, 32, c, 1.1, true)
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0)
			draw_line(at + d * 9.6, at + d * 11.8, c, 0.8, true)
		draw_line(at, at + Vector2(-5, -4), c, 1.2, true)
		draw_line(at, at + Vector2(6, -6.6), c, 0.9, true)

	## Banda plateada con reflejos, estrellas y el valor.
	func _strip() -> void:
		var x := w * 0.885
		var sw := w * 0.062
		for i in 60:
			var t := i / 60.0
			var c := Color.from_hsv(fmod(0.5 + t * 0.9, 1.0), 0.13, 0.82 + 0.12 * sin(t * 21.0))
			_box(x, i * 100.0 / 60.0, sw, 100.0 / 60.0 + 0.1, c)
		_box(x, 0, 0.4, 100, Color(0.55, 0.56, 0.6))
		_box(x + sw - 0.4, 0, 0.4, 100, Color(0.55, 0.56, 0.6))
		var m := x + sw / 2.0
		_clock(Vector2(m, 24.0), sw * 0.36, Color(0.36, 0.38, 0.45))
		_center(serif, str(value), Vector2(m, 56.0), 9.0 if value < 100 else 6.8, Color(0.36, 0.38, 0.45))
		for i in 4:
			_star(Vector2(m, 68.0 + i * 7.5), 2.2, Color(0.45, 0.47, 0.55))

	func _center(f: Font, text: String, at: Vector2, s: float, c: Color) -> void:
		_text(f, text, at, s, c, 0.5)

	## Las letras se piden a tamaño real y se reducen, para que salgan nítidas.
	func _text(f: Font, text: String, at: Vector2, s: float, c: Color, anchor := 0.0) -> void:
		var fs := int(s * u)
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(at * u - Vector2(tw * anchor, 0))
		draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))

	func _texts() -> void:
		var dark := ink.darkened(0.45)
		# Escudo: estrellas en círculo sobre azul.
		_box(6.5, 7.0, 17.0, 11.4, Color(0.12, 0.22, 0.52))
		for i in 12:
			_star(Vector2(15.0, 12.7) + Vector2.from_angle(TAU * i / 12.0) * 4.1, 0.95, Color(1.0, 0.85, 0.2))
		_text(sans, "BANCO DE RELOJERÍA", Vector2(26.5, 11.4), 4.0, dark)
		_text(sans, "TIC TAC · DINERO DE JUEGO", Vector2(26.5, 16.8), 3.2, _a(dark, 0.8))
		# Valor grande, con sombra, y "EURO".
		var at := Vector2(w * 0.225, 72.0)
		var big := 46.0 if value < 100 else 37.0
		_text(sans, str(value), at + Vector2(0.9, 0.9), big, _a(paper, 0.9))
		_text(sans, str(value), at, big, ink.darkened(0.25))
		_text(sans, "EURO", Vector2(w * 0.23, 88.0), 12.0, dark)
		# Valor pequeño arriba a la derecha y abajo a la izquierda.
		_text(sans, str(value), Vector2(w * 0.868, 19.0), 15.0, dark, 1.0)
		_text(sans, str(value), Vector2(6.5, 93.0), 10.0, dark)
		_text(sans, "TT%d-%05d" % [value, value * 137 + 1968], Vector2(w * 0.868, 94.0), 3.6, dark, 1.0)
