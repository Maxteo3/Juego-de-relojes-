extends Control
## Lo que se ve en cada prueba de autenticidad: la esfera por la lupa, la balanza, los tics, el
## número grabado, la esfera con luz negra o el movimiento. No dice si está bien: eso se mira.

const Sites = preload("res://scripts/core/brand_sites.gd")

var test := ""
var data := {}
var _t := 0.0
static var _fonts := {}  ## se guardan: si se sueltan al terminar de dibujar, las letras salen en blanco


func show_test(id: String, d: Dictionary) -> void:
	test = id
	data = d
	_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree() and test in ["peso", "sonido"]:
		_t += delta
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.08))
	var c := size / 2.0
	match test:
		"lupa":
			_loupe(c)
		"peso":
			_scale_view(c)
		"sonido":
			_sound()
		"serie":
			_serial(c)
		"uv":
			_ultraviolet(c)
		"calibre":
			_calibre(c)
		_:
			_write(c, "Elige una prueba", 20, Color(1, 1, 1, 0.5))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.86, 0.66, 0.3, 0.5), false, 2.0)


static func _font(kind: String) -> Font:
	if not _fonts.has(kind):
		_fonts[kind] = Sites.font(kind, true)
	return _fonts[kind]


## Texto centrado en `at`.
func _write(at: Vector2, text: String, px: int, color: Color, kind := "redonda", turn := 0.0) -> void:
	var f := _font(kind)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_set_transform(at, turn)
	draw_string(f, Vector2(-w / 2.0, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	draw_set_transform(Vector2.ZERO)


func _disc(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at, r, color, true, -1.0, true)


## La parte de arriba de la esfera, muy de cerca: puntos de los minutos y la marca.
func _loupe(c: Vector2) -> void:
	var r := size.y * 0.47
	_disc(c, r + 7.0, Color(0.72, 0.55, 0.26))
	_disc(c, r, Color(0.93, 0.91, 0.84))
	var rng := RandomNumberGenerator.new()
	rng.seed = data["seed"]
	var bad: bool = data["crooked"]
	var hub := c + Vector2(0, r * 2.2)
	for i in range(-5, 6):
		var a := i * 0.085
		var far := r * 2.85
		if bad:
			a += rng.randf_range(-0.022, 0.022)
			far += rng.randf_range(-7.0, 7.0)
		var p := hub + Vector2(sin(a), -cos(a)) * far
		if p.distance_to(c) < r - 8.0:
			_disc(p, 7.0 if i % 5 == 0 else 4.0, Color(0.13, 0.13, 0.15))
	var text: String = data["brand"]
	var f := _font("clasica")
	var px := mini(30, int(170.0 / text.length()))
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 3.0 * (text.length() - 1)
	var x := c.x - w / 2.0
	var odd := rng.randi_range(1, text.length() - 2)
	for i in text.length():
		var cw := f.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2(x + cw / 2.0, c.y + 12.0)
		var turn := 0.0
		if bad:
			at.y += rng.randf_range(-2.0, 2.0) + (5.0 if i == odd else 0.0)
			turn = 0.2 if i == odd else rng.randf_range(-0.05, 0.05)
		_write(at, text[i], px, Color(0.13, 0.13, 0.15), "clasica", turn)
		x += cw + 3.0
	_write(c + Vector2(0, 46), "AUTOMATIC" if not bad else "AUTOMATlC", 13, Color(0.35, 0.33, 0.32))
	draw_arc(c + Vector2(-r * 0.1, -r * 0.1), r * 0.8, PI * 1.05, PI * 1.35, 24, Color(1, 1, 1, 0.55), 5.0, true)


func _scale_view(c: Vector2) -> void:
	var s := Rect2(c - Vector2(150, 48), Vector2(300, 96))
	draw_rect(s.grow(10), Color(0.8, 0.8, 0.78))
	draw_rect(s, Color(0.62, 0.78, 0.62))
	var k := clampf(_t / 0.9, 0.0, 1.0)  # la cifra oscila y se queda quieta
	var g: float = data["grams"] * (1.0 + (1.0 - k) * 0.3 * cos(_t * 14.0))
	_write(c, ("%.1f g" % maxf(g, 0.0)).replace(".", ","), 54, Color(0.08, 0.14, 0.1), "tecnica")


## Dos segundos de sonido, con una marca por segundo.
func _sound() -> void:
	var left := 24.0
	var w := size.x - 48.0
	var mid := size.y * 0.46
	for s in 3:
		var x := left + w * s / 2.0
		draw_line(Vector2(x, 26), Vector2(x, size.y - 40), Color(1, 1, 1, 0.25), 1.0)
		_write(Vector2(clampf(x, 30, size.x - 30), size.y - 22), "%d s" % s, 14, Color(1, 1, 1, 0.6))
	var n: int = data["ticks"]
	var pts := PackedVector2Array()
	for i in int(w):
		var t := 2.0 * i / w
		var y := sin(i * 2.7) * 1.2
		if n > 0:
			var since := fposmod(t - 0.5 / n, 1.0 / n)
			y += sin(i * 1.9) * 58.0 * exp(-since * 38.0)
		pts.append(Vector2(left + i, mid + y))
	draw_polyline(pts, Color(0.4, 1.0, 0.6), 1.6, true)
	var head := left + fposmod(_t, 2.0) / 2.0 * w
	draw_line(Vector2(head, 20), Vector2(head, size.y - 40), Color(1, 0.8, 0.35, 0.8), 2.0)


func _serial(c: Vector2) -> void:
	var plate := Rect2(c - Vector2(170, 52), Vector2(340, 104))
	draw_rect(plate, Color(0.6, 0.61, 0.64))
	for i in 34:
		draw_line(plate.position + Vector2(0, 2 + i * 3), plate.position + Vector2(340, 2 + i * 3), Color(1, 1, 1, 0.06 + 0.05 * (i % 3)), 1.0)
	_write(c + Vector2(1.5, -30.5), "N.º DE SERIE", 14, Color(1, 1, 1, 0.5), "tecnica")
	_write(c + Vector2(0, -32), "N.º DE SERIE", 14, Color(0.2, 0.2, 0.23), "tecnica")
	_write(c + Vector2(1.5, 11.5), data["number"], 46, Color(1, 1, 1, 0.55), "tecnica")
	_write(c + Vector2(0, 10), data["number"], 46, Color(0.16, 0.16, 0.19), "tecnica")


func _ultraviolet(c: Vector2) -> void:
	var r := size.y * 0.42
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.03, 0.15))
	_disc(c, r, Color(0.13, 0.08, 0.24))
	draw_arc(c, r, 0, TAU, 64, Color(0.4, 0.3, 0.65), 3.0, true)
	var g: float = data["glow"]
	var lit := Color(0.3, 0.28, 0.42).lerp(Color(0.45, 1.0, 0.65), g)
	for i in 12:
		var p := c + Vector2.from_angle(TAU * i / 12.0) * r * 0.78
		var pr := 8.0 if i % 3 == 0 else 6.0
		for h in 5:
			_disc(p, pr + (5 - h) * 3.2, Color(lit, 0.1 * g))
		_disc(p, pr, lit)
	for h in [[-0.95, 0.42, 7.0], [0.95, 0.62, 5.0]]:
		var tip: Vector2 = c + Vector2(sin(h[0]), -cos(h[0])) * r * h[1]
		draw_line(c, tip, Color(lit, 0.25 * g), h[2] + 9.0, true)
		draw_line(c, tip, lit, h[2], true)


## Movimiento: platina, ruedas, volante y los rubíes, repartidos sin taparse.
func _calibre(c: Vector2) -> void:
	var r := size.y * 0.47
	_disc(c, r, Color(0.66, 0.64, 0.6))
	for i in 14:  # rayas de Ginebra
		var x := -r + r * 2.0 * (i + 0.5) / 14.0
		var h := sqrt(maxf(r * r - x * x, 0.0)) * 0.97
		draw_line(c + Vector2(x, -h), c + Vector2(x, h), Color(1, 1, 1, 0.1 + 0.08 * (i % 2)), r / 9.0)
	for g in [[Vector2(-0.42, -0.2), 0.36, 26], [Vector2(0.38, -0.36), 0.27, 20], [Vector2(0.4, 0.34), 0.38, 0]]:
		var at: Vector2 = c + g[0] * r
		var gr: float = g[1] * r
		var brass := Color(0.82, 0.62, 0.3)
		for t in int(g[2]):
			draw_line(at, at + Vector2.from_angle(TAU * t / g[2]) * gr * 1.1, brass.darkened(0.15), 4.0, true)
		if g[2] == 0:  # el volante
			draw_arc(at, gr, 0, TAU, 48, brass, 6.0, true)
			draw_line(at - Vector2(gr, 0), at + Vector2(gr, 0), brass, 5.0, true)
			draw_arc(at, gr * 0.45, 0, TAU * 0.9, 32, Color(0.25, 0.35, 0.7), 1.5, true)
		else:
			_disc(at, gr, brass)
			_disc(at, gr * 0.72, brass.darkened(0.25))
			for t in 5:
				draw_line(at, at + Vector2.from_angle(TAU * t / 5.0) * gr * 0.8, brass, 5.0, true)
	var places := [Vector2(-0.42, -0.2), Vector2(0.38, -0.36), Vector2(0.4, 0.34), Vector2(-0.05, -0.72), Vector2(-0.76, 0.26),
		Vector2(0.02, 0.06), Vector2(0.78, -0.02), Vector2(-0.2, 0.42), Vector2(0.02, 0.8)]
	for i in mini(int(data["rubies"]), places.size()):
		var p: Vector2 = c + places[i] * r
		_disc(p, 9.0, Color(0.88, 0.7, 0.36))
		_disc(p, 6.5, Color(0.78, 0.05, 0.2))
		_disc(p + Vector2(-2, -2), 1.8, Color(1, 0.75, 0.8))
	_write(c + Vector2(-r * 0.42, r * 0.62), data["mark"], 15, Color(0.14, 0.12, 0.12), "tecnica")
