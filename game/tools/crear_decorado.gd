extends SceneTree
## Dibuja los papeles pintados y los pisos de la remodelación en assets/textures/decorado.
##   Godot --headless --path game -s res://tools/crear_decorado.gd
## Todas se repiten sin costura. Las grises toman el color que les pone core/decor.gd.

const DIR := "res://assets/textures/decorado"
const N := 512

var _fine: PackedFloat32Array   ## ruido fino, 0 a 1
var _soft: PackedFloat32Array   ## manchas grandes
var _grain: PackedFloat32Array  ## veta a lo largo de x


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_fine = _noise(0.09, 3)
	_soft = _noise(0.009, 4)
	_grain = _noise(0.03, 3)
	_paint("papel_rayas", _stripes)
	_paint("papel_engranajes", _gears)
	_paint("papel_abanicos", _fans)
	_paint("paneles", _panels, true)
	_paint("damero", _checker)
	_paint("espiga", _herringbone, true)
	_paint("marmol", _marble)
	_paint("cemento", _concrete)
	_paint("alfombra", _carpet)
	quit()


func _noise(freq: float, octaves: int) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = 7 + octaves
	n.frequency = freq
	n.fractal_octaves = octaves
	var im := n.get_seamless_image(N, N)
	var out := PackedFloat32Array()
	out.resize(N * N)
	for i in N * N:
		out[i] = im.get_pixel(i % N, i / N).r
	return out


func _at(map: PackedFloat32Array, x: float, y: float) -> float:
	return map[posmod(int(y), N) * N + posmod(int(x), N)]


## `call(x, y)` devuelve el color; en alfa va la altura, si lleva relieve.
func _paint(id: String, call: Callable, relief := false) -> void:
	var im := Image.create(N, N, false, Image.FORMAT_RGB8)
	var h := PackedFloat32Array()
	h.resize(N * N)
	for y in N:
		for x in N:
			var c: Color = call.call(x, y)
			h[y * N + x] = c.a
			im.set_pixel(x, y, Color(c.r, c.g, c.b))
	im.save_png(DIR.path_join(id + ".png"))
	if relief:
		var nm := Image.create(N, N, false, Image.FORMAT_RGB8)
		for y in N:
			for x in N:
				var dx := _at(h, x - 1, y) - _at(h, x + 1, y)
				var dy := _at(h, x, y + 1) - _at(h, x, y - 1)
				var n := Vector3(dx * 3.0, dy * 3.0, 1.0).normalized() * 0.5 + Vector3.ONE * 0.5
				nm.set_pixel(x, y, Color(n.x, n.y, n.z))
		nm.save_png(DIR.path_join(id + "_n.png"))
	print(id)


static func _grey(v: float, height := 1.0) -> Color:
	return Color(v, v, v, height)


## Línea suave: 1 en el centro y 0 a `w` de distancia.
static func _line(d: float, w: float) -> float:
	return clampf(1.0 - (absf(d) - w * 0.5) / 1.2, 0.0, 1.0)


func _stripes(x: int, y: int) -> Color:
	var u := fposmod(float(x), 128.0)
	var v := 1.0 if u < 64.0 else 0.84
	v -= 0.22 * maxf(_line(u - 10.0, 2.5), _line(u - 54.0, 2.5))
	return _grey(v - 0.05 * _at(_fine, x, y))


## Engranajes grandes y chicos, alternados, con su eje.
func _gears(x: int, y: int) -> Color:
	var v := 0.88 - 0.05 * _at(_fine, x, y)
	var ink := 0.0
	for g in [[128, 128, 84, 16], [384, 384, 84, 16], [384, 128, 54, 12], [128, 384, 54, 12], [256, 256, 26, 8], [0, 0, 26, 8], [256, 0, 26, 8], [0, 256, 26, 8]]:
		var d := Vector2(fposmod(x - g[0] + 256.0, 512.0) - 256.0, fposmod(y - g[1] + 256.0, 512.0) - 256.0)
		var r: float = g[2]
		var l := d.length()
		if l > r * 1.2:
			continue
		var a := d.angle()
		var tooth := r * (1.0 + 0.075 * clampf(cos(a * g[3]) * 3.0, -1.0, 1.0))
		ink = maxf(ink, _line(l - tooth, 3.0))
		ink = maxf(ink, _line(l - r * 0.78, 2.0))
		ink = maxf(ink, _line(l - r * 0.2, 2.5))
		if l > r * 0.2 and l < r * 0.78:  # radios
			var k := fposmod(a + PI / 5.0, TAU / 5.0) - PI / 5.0
			ink = maxf(ink, _line(l * sin(k), r * 0.09))
	return _grey(v - 0.3 * ink)


## Abanicos art déco dorados sobre azul noche.
func _fans(x: int, y: int) -> Color:
	var best := 0.0
	var gold := 0.0
	# De arriba abajo: cada fila tapa a la anterior.
	for row in range(-1, 6):
		var cy := row * 64.0 + 128.0
		var cx := 64.0 if posmod(row, 2) == 0 else 0.0
		var d := Vector2(fposmod(x - cx + 64.0, 128.0) - 64.0, fposmod(float(y), 256.0) - cy)
		var l := d.length()
		if l > 65.0 or d.y > 0.0:
			continue
		gold = 0.0
		for r in [63.0, 50.0, 37.0, 24.0]:
			gold = maxf(gold, _line(l - r, 2.6 if r > 60.0 else 1.4))
		if l > 24.0 and l < 50.0:
			var k := fposmod(d.angle() + PI / 18.0, PI / 9.0) - PI / 18.0
			gold = maxf(gold, _line(l * sin(k), 1.2) * 0.8)
		if l < 10.0:
			gold = 1.0
		best = gold
	var f := _at(_fine, x, y) * 0.03
	return Color(0.1 + f, 0.15 + f, 0.25 + f).lerp(Color(0.8, 0.62, 0.33), best * 0.9)


## Paneles de madera: marco, moldura y centro.
func _panels(x: int, y: int) -> Color:
	var u := fposmod(float(x), 256.0)
	var edge := minf(minf(u, 256.0 - u) , minf(float(y), 512.0 - y) )
	var frame := 34.0
	var h := 1.0
	var tone := 0.86
	if edge < 1.5:
		h = 0.4
		tone = 0.5
	elif edge > frame and edge < frame + 12.0:
		h = 1.0 - (edge - frame) / 12.0
		tone = 0.62 + 0.2 * h
	elif edge >= frame + 12.0 and edge < frame + 30.0:
		h = (edge - frame - 12.0) / 18.0
		tone = 0.7 + 0.2 * h
	elif edge >= frame + 30.0:
		tone = 0.94
	# La veta sube en los largueros y el centro, y va de lado en los travesaños.
	var rail := edge < frame and minf(float(y), 512.0 - y) < minf(u, 256.0 - u)
	var g := _at(_grain, x * 0.12 + 80.0, y * 1.5) if rail else _at(_grain, y * 0.12, x * 1.5)
	return _grey(clampf(tone * (0.8 + 0.4 * g), 0.0, 1.0), h)


func _marble_tone(x: float, y: float, k := 1.0) -> float:
	var w := _at(_soft, x, y)
	var q := _at(_soft, x * 1.0 + w * 90.0, y + w * 60.0 + 130.0)
	var vein := pow(1.0 - clampf(absf(q - 0.5) * 11.0, 0.0, 1.0), 2.0)
	var q2 := _at(_grain, x + w * 120.0, y + 40.0)
	var thin := pow(1.0 - clampf(absf(q2 - 0.5) * 14.0, 0.0, 1.0), 3.0)
	return 0.95 - k * (0.32 * vein + 0.12 * thin + 0.1 * absf(w - 0.5))


func _joint(x: int, y: int, size: float) -> float:
	var u := fposmod(float(x), size)
	var v := fposmod(float(y), size)
	return _line(minf(minf(u, size - u), minf(v, size - v)), 2.0)


func _checker(x: int, y: int) -> Color:
	var dark := (x / 256 + y / 256) % 2 == 1
	var m := _marble_tone(x, y)
	var c := Color(0.09, 0.09, 0.1).lerp(Color(0.6, 0.6, 0.62), clampf((0.93 - m) * 1.3, 0.0, 1.0)) if dark else Color(m, m * 0.985, m * 0.955)
	return c.lerp(Color(0.45, 0.44, 0.42), _joint(x, y, 256.0))


func _marble(x: int, y: int) -> Color:
	var m := _marble_tone(x, y)
	return Color(m, m * 0.99, m * 0.97).lerp(Color(0.68, 0.66, 0.63), _joint(x, y, 256.0) * 0.8)


## Parqué: tablillas de 4 × 1 en espiga.
func _herringbone(x: int, y: int) -> Color:
	const W := 64.0
	var i := int(x / W)
	var j := int(y / W)
	var d := posmod(i - j, 8)
	var along: float
	var across: float
	var id: int
	if d < 4:
		along = d * W + fmod(x, W)
		across = fmod(y, W)
		id = posmod(i - d, 8) * 17 + j * 5
	else:
		along = (7 - d) * W + fmod(y, W)
		across = fmod(x, W)
		id = i * 13 + posmod(j - (7 - d), 8) * 7 + 3
	var tone := 0.78 + 0.2 * fposmod(sin(id * 12.9898) * 43758.5, 1.0)
	var g := _at(_grain, along * 0.15 + id * 37.0, across * 2.2 + id * 11.0)
	var gap := minf(minf(along, 4.0 * W - along), minf(across, W - across))
	var h := clampf(gap / 3.0, 0.0, 1.0)
	return _grey(clampf(tone * (0.8 + 0.4 * g) * (0.45 + 0.55 * h), 0.0, 1.0), h)


func _concrete(x: int, y: int) -> Color:
	return _grey(0.86 + 0.13 * (_at(_soft, x, y) - 0.5) + 0.08 * (_at(_fine, x, y) - 0.5))


func _carpet(x: int, y: int) -> Color:
	var weave := 0.5 + 0.5 * sin(x * TAU / 8.0) * sin(y * TAU / 8.0)
	var v := 0.74 + 0.16 * weave + 0.16 * (_at(_fine, x * 3, y * 3) - 0.5)
	# Rombos apenas más claros.
	var a := absf(fposmod(x, 128.0) - 64.0) + absf(fposmod(y, 128.0) - 64.0)
	return _grey(clampf(v + 0.2 * _line(a - 64.0, 6.0) + 0.14 * clampf(8.0 - a, 0.0, 1.0), 0.0, 1.0))
