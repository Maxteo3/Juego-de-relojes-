extends RefCounted
## Dibujos de esfera y acabados de caja de los relojes de colección, hechos por código (una vez cada
## uno). Los grises se tiñen con el color de la pieza; los de WHITE ya vienen en color.

const N := 256
const WHITE := ["opal", "ember", "eclipse", "lava"]
const FACES := ["cane", "petals", "ice", "abyss", "scales", "ember", "meteorite", "opal", "eclipse", "infinity"]
## Acabado de caja: [dibujo ("" = ninguno), metros por repetición, metal, rugosidad, aclarado]
const SKINS := {
	"bronze": ["patina", 0.016, 0.85, 0.36, 0.3], "silver": ["", 0.0, 1.0, 0.13, 0.1], "lava": ["lava", 0.013, 0.1, 0.75, 0.0],
	"crown": ["", 0.0, 1.0, 0.14, 0.0], "scales": ["scales", 0.007, 0.85, 0.27, 0.25], "ember": ["flame", 0.015, 0.95, 0.2, 0.1],
	"meteorite": ["meteorite", 0.014, 0.8, 0.3, 0.3], "opal": ["opal", 0.016, 0.3, 0.12, 0.0], "void": ["", 0.0, 0.5, 0.3, 0.0],
	"infinity": ["", 0.0, 1.0, 0.12, 0.05],
}

static var _tex := {}


static func texture(kind: String) -> Texture2D:
	if not _tex.has(kind):
		var im := _draw(kind)
		im.generate_mipmaps()
		_tex[kind] = ImageTexture.create_from_image(im)
	return _tex[kind]


## Viste la malla con el acabado: coordenadas proyectadas por la cara dominante (se repiten sin costura).
static func dress(st: SurfaceTool, m: StandardMaterial3D, finish: String) -> ArrayMesh:
	var mesh := st.commit()
	if not SKINS.has(finish):
		return mesh
	var d: Array = SKINS[finish]
	m.normal_enabled = false
	m.uv1_triplanar = false
	m.uv1_scale = Vector3.ONE
	m.metallic = d[2]
	m.roughness = maxf(m.roughness - 0.25, 0.0) + d[3]
	m.albedo_color = Color.WHITE if d[0] in WHITE else m.albedo_color.lightened(d[4])
	if d[0] == "":
		return mesh
	m.albedo_texture = texture(d[0])
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	for t in range(0, v.size(), 3):  # triángulo a triángulo, para que ninguno quede partido entre dos caras
		var f := (v[t + 1] - v[t]).cross(v[t + 2] - v[t]).abs()
		for i in range(t, t + 3):
			var p := v[i] / float(d[1])
			uv[i] = Vector2(p.x, p.z) if f.y >= f.x and f.y >= f.z else (Vector2(p.z, p.y) if f.x >= f.z else Vector2(p.x, p.y))
	arr[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _noise(freq: float, octaves: int, s: int) -> Image:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = freq
	n.fractal_octaves = octaves
	return n.get_seamless_image(N, N)


## Celdas que se repiten sin costura: distancia al borde y qué celda es, por píxel.
static func _cells(count: int, s: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var dots := PackedVector2Array()
	for i in count:
		dots.append(Vector2(rng.randf(), rng.randf()) * N)
	var edge := PackedFloat32Array()
	var who := PackedInt32Array()
	edge.resize(N * N)
	who.resize(N * N)
	for y in N:
		for x in N:
			var d0 := INF
			var d1 := INF
			var w := 0
			for i in count:
				var dx := absf(dots[i].x - x)
				var dy := absf(dots[i].y - y)
				dx = minf(dx, N - dx)
				dy = minf(dy, N - dy)
				var d := dx * dx + dy * dy
				if d < d0:
					d1 = d0
					d0 = d
					w = i
				elif d < d1:
					d1 = d
			edge[y * N + x] = sqrt(d1) - sqrt(d0)
			who[y * N + x] = w
	return [edge, who]


static func _hash(i: int) -> float:
	return fposmod(sin(i * 127.1 + 11.7) * 43758.5453, 1.0)


static func _draw(kind: String) -> Image:
	var im := Image.create(N, N, false, Image.FORMAT_RGB8)
	var cells := []
	var soft: Image
	match kind:
		"ice": cells = _cells(26, 3)
		"ember", "lava": cells = _cells(34 if kind == "ember" else 22, 8)
		"opal": cells = _cells(46, 5)
	if kind in ["patina", "flame", "ember", "lava", "opal", "ice"]:
		soft = _noise(0.022, 3, 9)
	for y in N:
		for x in N:
			var p := Vector2(x, y) - Vector2.ONE * N / 2.0
			var r := p.length() / (N / 2.0)
			var a := p.angle()
			var i := y * N + x
			var s := soft.get_pixel(x, y).r if soft else 0.0
			var v := 0.8
			var c := Color.TRANSPARENT  # con color propio, manda sobre v
			match kind:
				"cane":  # cañas paradas, con sus nudos
					var col := x / 16
					v = 0.55 + 0.42 * sin(PI * (x % 16 + 0.5) / 16.0)
					var knot := absf(fposmod(y + _hash(col) * 84.0, 84.0) - 42.0)
					v *= 0.62 if knot < 1.5 else (1.12 if knot < 4.0 else 1.0)
					v *= 0.80 + 0.08 * _hash(col + 40)
				"petals":  # tres coronas de pétalos, una sobre otra
					v = 0.40
					for ring: Array in [[1.02, 8, 0.0], [0.72, 7, 0.4], [0.42, 5, 0.1]]:
						var b: float = fposmod(a + ring[2], TAU / ring[1]) / (TAU / ring[1]) * 2.0 - 1.0
						var end: float = ring[0] * (0.74 + 0.26 * sqrt(maxf(0.0, 1.0 - b * b)))
						if r < end:
							var t: float = r / end
							v = 0.34 + 0.30 * t - 0.14 * pow(absf(b), 5.0) - (0.07 if absf(b) < 0.035 else 0.0)
							if end - r < 0.02:
								v = 0.80
				"ice":
					var e: float = cells[0][i]
					v = 0.48 + 0.20 * _hash(cells[1][i]) + 0.25 * (s - 0.5)
					v = lerpf(1.0, v, smoothstep(0.8, 3.0, e))
				"abyss":  # se apaga hacia abajo; ondas de luz arriba
					var deep := y / float(N)
					v = lerpf(1.0, 0.14, smoothstep(0.0, 0.95, deep))
					v += 0.10 * (1.0 - deep) * pow(0.5 + 0.5 * sin(y * 0.24 + 2.2 * sin(x * 0.05) + sin(x * 0.021 + 1.0)), 5.0)
				"scales":  # tejas redondas en filas corridas
					v = 0.0
					for k in [1, 0]:  # la fila de arriba tapa a la de abajo
						var row: int = floori(y / 16.0) - k
						var cx := fposmod(x + (16.0 if posmod(row, 2) else 0.0), 32.0) - 16.0
						var d := Vector2(cx, y - row * 16.0).length()
						if d < 17.5:
							v = (0.98 if d > 15.3 else 0.48 + 0.42 * d / 16.0)
					v = maxf(v, 0.3)
				"ember", "lava":
					var e: float = cells[0][i] + (s - 0.5) * 9.0
					var hot := 1.0 - smoothstep(0.0, 4.6 if kind == "ember" else 4.0, e)
					var rock := (0.10 if kind == "ember" else 0.085) + 0.10 * s
					c = Color(rock * 1.25, rock * 0.85, rock * 0.8).lerp(Color(0.95, 0.24, 0.03), hot).lerp(Color(1.0, 0.78, 0.25), pow(hot, 4.0))
					if kind == "ember":  # más vivas hacia el centro
						c = c.lerp(Color(0.42, 0.05, 0.02), 0.35 * (1.0 - r) * (1.0 - hot))
				"meteorite":  # láminas cruzadas en tres direcciones (los vectores son enteros: no hay costura)
					v = 0.36
					for q: Array in [[1, 0, 22], [1, 2, 46], [-1, 2, 46]]:
						var f: float = fposmod((q[0] * x + q[1] * y) / float(N), 1.0) * q[2]
						var band := int(f)
						var seg := int(fposmod((-q[1] * x + q[0] * y) / float(N), 1.0) * 5.0 + _hash(band + q[2]) * 5.0) % 5
						if _hash(band * 7 + seg * 31 + q[1] * 13 + q[0]) > 0.62:
							var inner: float = f - band
							v = (0.80 if inner < 0.14 or inner > 0.86 else 0.46 + 0.14 * _hash(band * 3 + seg + 5))
				"opal":  # escamas de luz que cambian de color
					var e: float = cells[0][i]
					var id: int = cells[1][i]
					var h := fposmod(0.42 + s * 0.9 + _hash(id) * 0.14, 1.0)
					c = Color.from_hsv(h, 0.30, 0.70 + 0.08 * (1.0 - smoothstep(0.0, 5.0, e)))
				"eclipse":  # disco negro y corona de rayos
					if r > 0.63:
						var ray := 0.5 + 0.28 * sin(a * 9.0 + 0.6) + 0.22 * sin(a * 23.0 + 2.0 * sin(a * 3.0))
						var glow := exp(-(r - 0.63) * lerpf(15.0, 4.5, ray))
						c = Color(1.0, 0.70, 0.24) * glow * 0.95
						c = c.lerp(Color(1.0, 0.95, 0.8), smoothstep(0.75, 1.0, glow))
					else:
						c = Color(0.012, 0.012, 0.018)
					c.a = 1.0
				"infinity":  # líneas de nivel alrededor de dos focos: forman un infinito
					var q := p / (N / 2.0)
					var f := sqrt((q - Vector2(0.46, 0)).length() * (q + Vector2(0.46, 0)).length())
					v = 0.70 + 0.25 * sin(f * 62.0) + 0.05 * cos(2.0 * a)
					if absf(f - 0.46) < 0.012:
						v = 1.25
				"patina":  # manchas verdosas donde el bronce se oxida
					var rust := smoothstep(0.52, 0.72, s)
					c = Color(1, 1, 1).lerp(Color(0.52, 0.86, 0.86), rust * 0.85) * (0.86 + 0.28 * (1.0 - absf(s - 0.5) * 2.0))
					c.a = 1.0
				"flame":  # lenguas de fuego que suben por el metal
					var w := 0.5 + 0.5 * sin(TAU * (3.0 * x / N) + 5.0 * s + 1.2 * sin(TAU * y / N))
					c = Color(1, 1, 1).lerp(Color(0.86, 0.46, 0.34), smoothstep(0.1, 1.0, w))
			im.set_pixel(x, y, c if c.a > 0.0 else Color(v, v, v))
	return im
