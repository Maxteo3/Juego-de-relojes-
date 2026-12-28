extends SceneTree
## Modela el sofá, la lámpara y el reloj de pie, y los guarda como .glb con sus texturas en
## assets/models. Necesita ventana (la esfera del reloj se dibuja en un SubViewport).
##   Godot --path game -s res://tools/crear_muebles.gd -- [sofa|floor_lamp|floor_clock]
## Después hay que importar el proyecto: Godot --headless --path game --import

const DialArt = preload("res://tools/esfera_reloj.gd")
const N := 1024
const OUT := "res://assets/models/"

var _tex := {}


## ShapeKit con materiales propios (texturas que viajan dentro del .glb) y rejillas curvas.
class Kit extends ShapeKit:
	## metros que ocupa la textura de cada material
	const TILE := {"cuero": Vector2(0.4, 0.4), "nogal": Vector2(0.7, 0.35), "laton": Vector2(0.3, 0.3)}

	static func add_material(id: String, m: StandardMaterial3D) -> void:
		m.resource_name = id
		_mats[id] = m

	func _uvs(id: String, p: Array, out: Vector3) -> Array:
		var tile: Vector2 = TILE.get(id, Vector2.ONE)
		var n := out.normalized()
		var u := grain - n * grain.dot(n)
		u = u.normalized() if u.length() > 0.2 else (_frame(n)[0] as Vector3)
		var v := u.cross(n)
		var off := Vector2(_piece * 0.37, _piece * 0.61)
		return p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(u), q.dot(v)) / tile + off)

	## Superficie curva: `at` y `uv` por punto, normales suaves y sombra (0..1) por punto.
	## `flip` cambia el lado que se ve.
	func sheet(id: String, at: Array, uv: Array, shade: Array, flip := false) -> void:
		var st := _surface(id)
		var nu := at.size()
		var nv: int = at[0].size()
		var ns := []
		for i in nu:
			var row := []
			for j in nv:
				var du: Vector3 = at[mini(i + 1, nu - 1)][j] - at[maxi(i - 1, 0)][j]
				var dv: Vector3 = at[i][mini(j + 1, nv - 1)] - at[i][maxi(j - 1, 0)]
				var n := du.cross(dv).normalized()
				row.append(-n if flip else n)
			ns.append(row)
		for i in nu - 1:
			for j in nv - 1:
				var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
				# Godot dibuja las caras en sentido horario.
				for k: int in ([0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]):
					var a: int = q[k][0]
					var b: int = q[k][1]
					var s: float = shade[a][b]
					st.set_color(Color(s, s, s))
					st.set_uv(uv[a][b])
					st.set_normal(ns[a][b])
					st.add_vertex(at[a][b])

	## Moldura que rodea un rectángulo de medio ancho `h` (x, z): perfil de [saliente, altura].
	func molding(id: String, h: Vector2, y: float, profile: Array, color: Color) -> void:
		for side in 4:
			_piece += 1
			var a := PI / 2.0 * side
			var out := Vector3(sin(a), 0, cos(a)).round()
			var along := Vector3(cos(a), 0, -sin(a)).round()
			grain = along
			var depth := absf(out.x) * h.x + absf(out.z) * h.y
			var half := absf(along.x) * h.x + absf(along.z) * h.y
			var norm := []
			for i in profile.size() - 1:
				norm.append((out * (profile[i + 1][1] - profile[i][1]) + Vector3.UP * (profile[i][0] - profile[i + 1][0])).normalized())
			for i in norm.size():
				var na: Vector3 = norm[i]
				var nb: Vector3 = norm[i]
				if i > 0 and norm[i - 1].dot(na) > 0.6:
					na = (norm[i - 1] + na).normalized()
				if i < norm.size() - 1 and norm[i + 1].dot(nb) > 0.6:
					nb = (norm[i + 1] + nb).normalized()
				var p := []
				for e in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
					var o: float = profile[e[0]][0]
					p.append(out * (depth + o) + along * e[1] * (half + o) + Vector3.UP * (y + profile[e[0]][1]))
				quad(id, p, norm[i], color, [], [na, na, nb, nb])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	Kit.new()
	_leather()
	_walnut()
	_brass()
	for id in ["sofa", "floor_lamp", "floor_clock"]:
		if not only.is_empty() and not only.has(id):
			continue
		var node: Node3D
		match id:
			"sofa":
				node = _sofa()
			"floor_lamp":
				node = _lamp()
			"floor_clock":
				node = await _clock()
		_export(node, id)
		node.free()
	quit()


func _export(node: Node3D, id: String) -> void:
	node.name = "mueble_" + id
	var tris := 0
	for m in node.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			tris += m.mesh.surface_get_array_index_len(s) / 3
	var doc := GLTFDocument.new()
	doc.image_format = "Lossy WebP"
	doc.lossy_quality = 0.9
	var state := GLTFState.new()
	var err := doc.append_from_scene(node, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT + "mueble_%s.glb" % id))
	print("%s: %d triángulos, caja %s, error %d" % [id, tris, ModelLibrary.bounds(node, Transform3D.IDENTITY), err])


# ---------- Texturas (se repiten sin costura) ----------

func _noise(freq: float, seed_: int, type := FastNoiseLite.TYPE_SIMPLEX_SMOOTH, octaves := 4) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = octaves
	if type == FastNoiseLite.TYPE_CELLULAR:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var im := n.get_seamless_image(N, N)
	im.convert(Image.FORMAT_L8)
	return im.get_data()


func _texture(data: PackedByteArray, format: int, id: String) -> ImageTexture:
	var im := Image.create_from_data(N, N, false, format, data)
	im.generate_mipmaps()
	var t := ImageTexture.create_from_image(im)
	t.resource_name = id
	return t


func _normal(height: PackedByteArray, strength: float, id: String) -> ImageTexture:
	var im := Image.create_from_data(N, N, false, Image.FORMAT_L8, height)
	im.convert(Image.FORMAT_RGBA8)
	im.bump_map_to_normal_map(strength)
	im.convert(Image.FORMAT_RGB8)
	im.generate_mipmaps()
	var t := ImageTexture.create_from_image(im)
	t.resource_name = id
	return t


func _surface_mat(id: String, albedo: PackedByteArray, height: PackedByteArray, bump: float, rough: PackedByteArray, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _texture(albedo, Image.FORMAT_RGB8, id + "_albedo")
	m.normal_enabled = true
	m.normal_texture = _normal(height, bump, id + "_normal")
	m.roughness = 1.0
	m.roughness_texture = _texture(rough, Image.FORMAT_L8, id + "_roughness")
	m.metallic = metal
	Kit.add_material(id, m)
	return m


func _put(d: PackedByteArray, i: int, c: Color) -> void:
	d[i * 3] = int(clampf(c.r, 0, 1) * 255.0)
	d[i * 3 + 1] = int(clampf(c.g, 0, 1) * 255.0)
	d[i * 3 + 2] = int(clampf(c.b, 0, 1) * 255.0)


## Cuero coñac: poro fino, brillo en lo alto del grano y tono desigual.
func _leather() -> void:
	var pore := _noise(0.1, 3, FastNoiseLite.TYPE_CELLULAR)
	var cloud := _noise(0.006, 8)
	var fine := _noise(0.05, 12)
	var alb := PackedByteArray()
	alb.resize(N * N * 3)
	var h := PackedByteArray()
	h.resize(N * N)
	var r := PackedByteArray()
	r.resize(N * N)
	var lo := Color(0.2, 0.075, 0.035)
	var hi := Color(0.5, 0.23, 0.11)
	for i in N * N:
		var p := smoothstep(0.0, 0.45, pore[i] / 255.0)
		var c := cloud[i] / 255.0
		var f := fine[i] / 255.0
		_put(alb, i, lo.lerp(hi, clampf(0.28 + p * 0.3 + (c - 0.5) * 0.3 + (f - 0.5) * 0.12, 0, 1)))
		h[i] = int(clampf(p * 0.75 + f * 0.25, 0, 1) * 255.0)
		r[i] = int(clampf(0.6 - p * 0.14 + (c - 0.5) * 0.18, 0, 1) * 255.0)
	_surface_mat("cuero", alb, h, 2.2, r)


## Nogal barnizado: la veta corre a lo largo de U.
func _walnut() -> void:
	var warp := _noise(0.004, 21)
	var fiber := _noise(0.007, 22)
	var pore := _noise(0.06, 23, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2)
	var alb := PackedByteArray()
	alb.resize(N * N * 3)
	var h := PackedByteArray()
	h.resize(N * N)
	var r := PackedByteArray()
	r.resize(N * N)
	var lo := Color(0.17, 0.082, 0.042)
	var hi := Color(0.47, 0.27, 0.15)
	for y in N:
		for x in N:
			var i := y * N + x
			var w := warp[i] / 255.0
			var ring := 0.5 + 0.5 * sin(TAU * (y * 7.0 / N + w * 2.2))
			var f := fiber[((y * 28) % N) * N + x] / 255.0
			var p := smoothstep(0.66, 0.78, pore[((y * 16) % N) * N + x] / 255.0)
			_put(alb, i, lo.lerp(hi, clampf(0.3 + ring * 0.26 + (f - 0.5) * 0.6 + (w - 0.5) * 0.25, 0, 1)).darkened(p * 0.4))
			h[i] = int(clampf(0.7 + (f - 0.5) * 0.25 - p * 0.45, 0, 1) * 255.0)
			r[i] = int(clampf(0.36 + p * 0.25 + (f - 0.5) * 0.12, 0, 1) * 255.0)
	_surface_mat("nogal", alb, h, 0.8, r)


## Latón pulido con algo de pátina.
func _brass() -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.86, 0.64, 0.3)
	m.metallic = 0.75
	m.roughness = 0.3
	Kit.add_material("laton", m)


## Lino de la pantalla: trama de hilos y luz que se apaga hacia los bordes.
func _linen() -> void:
	var cloud := _noise(0.02, 31)
	var slub := _noise(0.03, 32)
	var alb := PackedByteArray()
	alb.resize(N * N * 3)
	var glow := PackedByteArray()
	glow.resize(N * N * 3)
	var h := PackedByteArray()
	h.resize(N * N)
	for y in N:
		var v := float(y) / N
		var lit := exp(-pow((v - 0.55) / 0.38, 2.0))
		for x in N:
			var i := y * N + x
			var warp := 0.5 + 0.5 * sin(TAU * x / 8.0)
			var weft := 0.5 + 0.5 * sin(TAU * y / 8.0)
			var t := maxf(warp * (0.75 + 0.25 * weft), weft * 0.85)
			t *= 0.8 + 0.4 * (slub[((y * 16) % N) * N + x] / 255.0)
			t = clampf(t, 0, 1)
			var c := 0.93 + 0.12 * (cloud[i] / 255.0 - 0.5)
			_put(alb, i, Color(0.9, 0.83, 0.69) * (0.72 + 0.28 * t) * c)
			_put(glow, i, Color(1.0, 0.78, 0.48) * (0.6 + 0.4 * t) * (0.3 + 0.7 * lit) * c)
			h[i] = int(t * 255.0)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _texture(alb, Image.FORMAT_RGB8, "lino_albedo")
	m.normal_enabled = true
	m.normal_texture = _normal(h, 1.2, "lino_normal")
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = _texture(glow, Image.FORMAT_RGB8, "lino_luz")
	m.emission_energy_multiplier = 0.4
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.add_material("lino", m)


# ---------- Sofá Chesterfield de dos plazas (1,7 x 0,85 x 0,8) ----------

const PATH_X := 0.75    ## eje del brazo
const PATH_BACK := -0.3 ## eje del respaldo
const PATH_FRONT := 0.36
const CORNER := 0.17
const TUFT := Vector2(0.135, 0.13)  ## separación entre botones


## Punto de la planta en U y dirección hacia fuera, a `s` metros del frente del brazo izquierdo.
func _u_path(s: float) -> Array:
	var arm := PATH_FRONT - PATH_BACK - CORNER
	var arc := CORNER * PI / 2.0
	var back := 2.0 * (PATH_X - CORNER)
	if s <= arm:
		return [Vector3(-PATH_X, 0, PATH_FRONT - s), Vector3.LEFT]
	s -= arm
	if s <= arc:
		var a := s / CORNER
		var o := Vector3(-cos(a), 0, -sin(a))
		return [Vector3(-PATH_X + CORNER, 0, PATH_BACK + CORNER) + o * CORNER, o]
	s -= arc
	if s <= back:
		return [Vector3(-PATH_X + CORNER + s, 0, PATH_BACK), Vector3.FORWARD]
	s -= back
	if s <= arc:
		var a := s / CORNER
		var o := Vector3(sin(a), 0, -cos(a))
		return [Vector3(PATH_X - CORNER, 0, PATH_BACK + CORNER) + o * CORNER, o]
	s -= arc
	return [Vector3(PATH_X, 0, PATH_BACK + CORNER + s), Vector3.RIGHT]


func _u_length() -> float:
	return 2.0 * (PATH_FRONT - PATH_BACK - CORNER) + CORNER * PI + 2.0 * (PATH_X - CORNER)


## Corte del brazo/respaldo (hacia fuera, altura), de dentro abajo a fuera abajo.
func _roll_profile() -> PackedVector2Array:
	var c := Curve2D.new()
	c.bake_interval = 0.004
	c.add_point(Vector2(-0.045, 0.12))
	c.add_point(Vector2(-0.05, 0.56), Vector2(0.004, -0.1), Vector2(-0.004, 0.06))
	var center := Vector2(0.0, 0.748)
	for i in 9:
		var a := deg_to_rad(lerpf(205.0, -35.0, i / 8.0))
		var d := Vector2.from_angle(a)
		var tan := Vector2(d.y, -d.x) * 0.1 * 0.18
		c.add_point(center + d * 0.1, -tan, tan)
	c.add_point(Vector2(0.05, 0.63), Vector2(0.004, 0.03), Vector2(-0.002, -0.05))
	c.add_point(Vector2(0.05, 0.12))
	return c.get_baked_points()


## Capitoné: cuánto se hunde (metros) y sombra. `u`, `v` en metros sobre la piel.
func _tuft(u: float, v: float, amount: float) -> Vector2:
	var a := u / TUFT.x + v / TUFT.y
	var b := u / TUFT.x - v / TUFT.y
	var fold := minf(absf(sin(PI * a)), absf(sin(PI * b)))
	var near := Vector2((a - roundf(a) + b - roundf(b)) / 2.0 * TUFT.x, (a - roundf(a) - b + roundf(b)) / 2.0 * TUFT.y).length()
	var hole := exp(-pow(near / 0.02, 2.0))
	var puff := pow(fold, 0.45)
	var depth := (1.0 - puff) * 0.011 + hole * 0.014
	return Vector2(depth * amount, 1.0 - amount * (0.38 * (1.0 - pow(fold, 0.3)) + 0.3 * hole))


func _sofa() -> Node3D:
	var k := Kit.new()
	var prof := _roll_profile()
	var length := _u_length()
	var total := 0.0
	var along := PackedFloat32Array([0.0])
	for i in range(1, prof.size()):
		total += prof[i].distance_to(prof[i - 1])
		along.append(total)
	# Del corte se toman puntos más juntos en la parte capitoné (hasta lo alto del rollo).
	var tuft_end := 0.76
	var ts := PackedFloat32Array()
	var t := 0.0
	while t < total:
		ts.append(t)
		t += 0.0105 if t > 0.27 and t < tuft_end + 0.08 else 0.03
	ts.append(total)
	var steps := 250
	var at := []
	var uv := []
	var shade := []
	var ends := [PackedVector3Array(), PackedVector3Array()]
	for i in steps + 1:
		var s := length * i / steps
		var pd := _u_path(s)
		var row := []
		var row_uv := []
		var row_sh := []
		for j in ts.size():
			var p := _along(prof, along, ts[j])
			var p2 := _along(prof, along, minf(ts[j] + 0.004, total))
			var p1 := _along(prof, along, maxf(ts[j] - 0.004, 0.0))
			var dir := (p2 - p1).normalized()
			var n := Vector2(-dir.y, dir.x)  # hacia fuera de la piel
			var u := s - length / 2.0
			# El capitoné se borra cerca del frente del brazo y al pasar el rollo.
			var amount := smoothstep(tuft_end + 0.06, tuft_end - 0.05, ts[j])
			amount *= smoothstep(0.0, 0.05, minf(s, length - s))
			var d := _tuft(u, ts[j] - 0.34, amount)
			var q := p - n * d.x
			var w: Vector3 = pd[0] + pd[1] * q.x + Vector3.UP * q.y
			row.append(w)
			row_uv.append(Vector2(s, ts[j]) / 0.4)
			var ao := lerpf(0.45, 1.0, smoothstep(0.38, 0.6, p.y)) if ts[j] < 0.59 else lerpf(0.6, 1.0, smoothstep(0.12, 0.4, p.y))
			row_sh.append(d.y * ao)
			if i == 0:
				ends[0].append(w)
			elif i == steps:
				ends[1].append(w)
		at.append(row)
		uv.append(row_uv)
		shade.append(row_sh)
	k.sheet("cuero", at, uv, shade, _faces_in(at))
	_tuft_buttons(k, prof, along, length, tuft_end)
	for e in 2:
		_arm_front(k, ends[e])
	# Bastidor bajo los cojines y su fila de tachuelas.
	_pillow(k, Vector3(1.42, 0.19, 0.62), Vector3(0, 0.205, 0.045), 0.025, 0.0, 0.0, 0.8)
	for i in 47:
		_stud(k, Vector3(-0.69 + 0.03 * i, 0.135, 0.3565), Vector3.BACK)
	# Cojines con vivo.
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(sx * 0.342, 0.368, 0.06)
		var size := Vector3(0.676, 0.15, 0.62)
		_pillow(k, size, c, 0.045, 0.022, sx, 1.0)
		for sy: float in [-1.0, 1.0]:
			var ring := []
			for p in ShapeKit.rounded(size.x - 0.012, size.z - 0.012, 0.05, 5):
				ring.append(c + Vector3(p.x, sy * (size.y / 2.0 - 0.021), p.y))
			ring.append(ring[0])
			k.rod("cuero", ring, 0.0055, Color(0.72, 0.72, 0.72), 7)
	# Patas torneadas.
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.29, 0.29]:
			k.turn("nogal", [[0.0, 0.0], [0.017, 0.0], [0.02, 0.008], [0.017, 0.018], [0.03, 0.04], [0.036, 0.062], [0.032, 0.084], [0.021, 0.096], [0.034, 0.104], [0.036, 0.122], [0.0, 0.122]],
				Vector3(sx * 0.74, 0, z), Vector3.UP, Color(0.6, 0.6, 0.6), 20)
	var root := Node3D.new()
	k.build(root).name = "Sofa"
	return root


func _along(prof: PackedVector2Array, along: PackedFloat32Array, t: float) -> Vector2:
	var i := clampi(along.bsearch(t), 1, prof.size() - 1)
	return prof[i - 1].lerp(prof[i], clampf(inverse_lerp(along[i - 1], along[i], t), 0, 1))


## La piel tiene que verse por fuera: mira la normal en lo alto del respaldo.
func _faces_in(at: Array) -> bool:
	var i: int = at.size() / 2
	var best := 0
	for j in at[i].size():
		if at[i][j].y > at[i][best].y:
			best = j
	var n: Vector3 = (at[i + 1][best] - at[i - 1][best]).cross(at[i][best + 1] - at[i][best - 1])
	return n.y < 0.0


func _tuft_buttons(k: Kit, prof: PackedVector2Array, along: PackedFloat32Array, length: float, tuft_end: float) -> void:
	# Hay botón donde a y b son enteros: u = (a+b)/2 · TUFT.x, v = (a-b)/2 · TUFT.y
	for r in range(-6, 7):
		var v := 0.34 + r * 0.5 * TUFT.y
		if v < 0.29 or v > tuft_end - 0.06:
			continue
		for c in range(-60, 61):
			if posmod(c + r, 2) != 0:
				continue
			var s := length / 2.0 + c * 0.5 * TUFT.x
			if s < 0.05 or s > length - 0.05:
				continue
			var pd := _u_path(s)
			var p := _along(prof, along, v)
			var dir := (_along(prof, along, v + 0.004) - _along(prof, along, v - 0.004)).normalized()
			var n := Vector2(-dir.y, dir.x)
			var q := p - n * 0.024
			var axis: Vector3 = pd[1] * n.x + Vector3.UP * n.y
			k.turn("cuero", [[0.011, 0.0], [0.0105, 0.004], [0.007, 0.007], [0.0, 0.008]], pd[0] + pd[1] * q.x + Vector3.UP * q.y, axis, Color(0.8, 0.8, 0.8), 10)


## Tapa del brazo: panel abombado, vivo y tachuelas siguiendo el contorno.
func _arm_front(k: Kit, edge: PackedVector3Array) -> void:
	var mid := Vector3.ZERO
	for p in edge:
		mid += p
	mid /= edge.size()
	var flat := PackedVector2Array()
	for p in edge:
		flat.append(Vector2(p.x, p.y))
	k.grain = Vector3.UP
	var z := edge[0].z
	var ids := Geometry2D.triangulate_polygon(flat)
	var inner := Geometry2D.offset_polygon(flat, -0.012)
	for i in range(0, ids.size(), 3):
		k.tri("cuero", edge[ids[i]], edge[ids[i + 1]], edge[ids[i + 2]], Vector3.BACK, Color(0.7, 0.7, 0.7))
	if not inner.is_empty():
		var poly: PackedVector2Array = inner[0]
		var tri := Geometry2D.triangulate_polygon(poly)
		var lift := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, z + 0.008)
		for i in range(0, tri.size(), 3):
			k.tri("cuero", lift.call(poly[tri[i]]), lift.call(poly[tri[i + 1]]), lift.call(poly[tri[i + 2]]), Vector3.BACK, Color(0.95, 0.95, 0.95))
		var loop := []
		for p in poly:
			loop.append(Vector3(p.x, p.y, z + 0.005))
		loop.append(loop[0])
		k.rod("cuero", loop, 0.0055, Color(0.72, 0.72, 0.72), 7)
		var studs := Geometry2D.offset_polygon(flat, -0.026)
		if not studs.is_empty():
			var c := Curve2D.new()
			for p in studs[0]:
				c.add_point(p)
			c.add_point(studs[0][0])
			var n := int(c.get_baked_length() / 0.024)
			for i in n:
				var p := c.sample_baked(c.get_baked_length() * i / n)
				_stud(k, Vector3(p.x, p.y, z + 0.008), Vector3.BACK)


func _stud(k: Kit, at: Vector3, axis: Vector3) -> void:
	k.turn("laton", [[0.0065, 0.0], [0.0055, 0.003], [0.003, 0.0048], [0.0, 0.0052]], at, axis, Color(0.85, 0.85, 0.85), 8)


## Bloque de cuero mullido: cantos de radio `r`, lomo `crown` y arrugas en las esquinas.
func _pillow(k: Kit, size: Vector3, center: Vector3, r: float, crown: float, seed_: float, tone: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(seed_ * 7.0) + 40
	noise.frequency = 5.0
	var h := size / 2.0
	var core := h - Vector3.ONE * r
	var shape := func(q: Vector3) -> Vector3:
		var c := q.clamp(-core, core)
		var d := q - c
		var p := c + (d.normalized() * r if d.length() > 0.0001 else Vector3.ZERO)
		if crown > 0.0:
			var e := Vector2(clampf(p.x / h.x, -1, 1), clampf(p.z / h.z, -1, 1))
			var dome := (1.0 - pow(absf(e.x), 3.0)) * (1.0 - pow(absf(e.y), 3.0))
			p.y += signf(p.y) * dome * crown * smoothstep(0.3, 0.9, absf(p.y) / h.y)
			# Hundido suave de sentarse y pliegues cerca de los bordes.
			if p.y > 0.0:
				p.y -= 0.009 * exp(-(pow((e.x) / 0.45, 2.0) + pow((e.y - 0.1) / 0.5, 2.0)))
				p.y += noise.get_noise_2d(p.x * 1.4, p.z * 3.0) * 0.007 * (0.4 + maxf(absf(e.x), absf(e.y)))
		return p
	for a in 3:
		var a1 := (a + 1) % 3
		var a2 := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var us := _marks(h[a1], r)
			var vs := _marks(h[a2], r)
			var at := []
			var uv := []
			var sh := []
			for u in us:
				var ra := []
				var rb := []
				var rc := []
				for v in vs:
					var q := Vector3.ZERO
					q[a] = s * h[a]
					q[a1] = u
					q[a2] = v
					var p: Vector3 = shape.call(q)
					ra.append(center + p)
					rb.append((Vector2(v, u) if a1 == 1 else Vector2(u, v)) / 0.4 + Vector2(a * 0.31 + seed_ * 0.17, s * 0.23))
					rc.append(tone * lerpf(0.62, 1.0, smoothstep(-0.9, 0.5, p.y / h.y)))
				at.append(ra)
				uv.append(rb)
				sh.append(rc)
			# (a1 × a2) apunta a +a: la cara positiva ya mira hacia fuera.
			k.sheet("cuero", at, uv, sh, s < 0.0)


## Divisiones de una cara: juntas en el canto redondeado y sueltas en el centro.
func _marks(h: float, r: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 5:
		out.append(-h + r * (1.0 - cos(PI / 2.0 * i / 5.0)) if i > 0 else -h)
	var n := maxi(2, int((h - r) * 2.0 / 0.028))
	for i in n + 1:
		out.append(lerpf(-h + r, h - r, float(i) / n))
	for i in range(4, -1, -1):
		out.append(-out[i])
	return out


# ---------- Lámpara de pie (0,45 x 1,7 x 0,45) ----------

func _lamp() -> Node3D:
	_linen()
	var k := Kit.new()
	var c := Color.WHITE
	# Base con molduras y columna con nudos.
	k.turn("laton", [[0.0, 0.0], [0.15, 0.0], [0.156, 0.006], [0.156, 0.014], [0.148, 0.02], [0.142, 0.021], [0.136, 0.028], [0.11, 0.036],
		[0.075, 0.043], [0.05, 0.054], [0.036, 0.07], [0.03, 0.078], [0.034, 0.084], [0.034, 0.092], [0.026, 0.098], [0.018, 0.112], [0.0135, 0.14]],
		Vector3.ZERO, Vector3.UP, c, 48)
	k.turn("laton", [[0.0135, 0.14], [0.0115, 0.62]], Vector3.ZERO, Vector3.UP, c, 20)
	for y: float in [0.62, 1.1]:
		k.turn("laton", [[0.0115, 0.0], [0.016, 0.004], [0.017, 0.01], [0.013, 0.014], [0.021, 0.026], [0.024, 0.038], [0.021, 0.05], [0.013, 0.062], [0.017, 0.066], [0.016, 0.072], [0.011, 0.076]],
			Vector3(0, y, 0), Vector3.UP, c, 24)
	k.turn("laton", [[0.011, 0.695], [0.0105, 1.1]], Vector3.ZERO, Vector3.UP, c, 20)
	k.turn("laton", [[0.0105, 1.175], [0.0105, 1.3], [0.02, 1.305], [0.024, 1.315], [0.02, 1.32], [0.017, 1.325], [0.017, 1.38], [0.0, 1.38]], Vector3.ZERO, Vector3.UP, c, 20)
	# Lira que sujeta la pantalla, y remate.
	for s: float in [-1.0, 1.0]:
		var pts := []
		for i in 13:
			var a := PI * i / 12.0
			pts.append(Vector3(s * sin(a) * 0.062, 1.33 + 0.315 * (i / 12.0), 0))
		k.rod("laton", pts, 0.0028, c, 6)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod("laton", [Vector3(0, 1.645, 0), Vector3(cos(a) * 0.136, 1.625, sin(a) * 0.136)], 0.0022, c, 6)
	k.turn("laton", [[0.012, 1.643], [0.013, 1.65], [0.006, 1.655], [0.01, 1.664], [0.0135, 1.675], [0.011, 1.686], [0.004, 1.694], [0.0, 1.7]], Vector3.ZERO, Vector3.UP, c, 20)
	# Cadenita del interruptor.
	for i in 17:
		k.turn("laton", [[0.0, -0.0028], [0.0028, 0.0], [0.0, 0.0028]], Vector3(0.045, 1.35 - 0.0072 * i, 0.02), Vector3.UP, c, 6)
	k.turn("laton", [[0.0, -0.014], [0.0055, -0.01], [0.004, 0.002], [0.0, 0.004]], Vector3(0.045, 1.225, 0.02), Vector3.UP, c, 10)
	# Bombilla.
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1, 0.95, 0.82)
	bulb.emission_enabled = true
	bulb.emission = Color(1, 0.86, 0.6)
	Kit.add_material("bombilla", bulb)
	k.turn("bombilla", [[0.012, 1.38], [0.016, 1.4], [0.028, 1.43], [0.031, 1.45], [0.026, 1.475], [0.013, 1.488], [0.0, 1.491]], Vector3.ZERO, Vector3.UP, c, 20)
	# Pantalla plisada: 60 pliegues de lino.
	var pleats := 60
	var per := 6
	var at := []
	var uv := []
	var sh := []
	for i in pleats * per + 1:
		var a := TAU * i / (pleats * per)
		var wave := 0.5 + 0.5 * cos(TAU * i / per)
		var ra := []
		var rb := []
		var rc := []
		for j in 9:
			var v := j / 8.0
			var r := lerpf(0.137, 0.2165, pow(v, 1.15)) + wave * 0.0042
			ra.append(Vector3(cos(a) * r, lerpf(1.63, 1.305, v), sin(a) * r))
			rb.append(Vector2(4.0 * i / (pleats * per), v))
			rc.append(lerpf(0.68, 1.0, wave))
		at.append(ra)
		uv.append(rb)
		sh.append(rc)
	var n: Vector3 = (at[1][4] - at[0][4]).cross(at[0][5] - at[0][3])
	k.sheet("lino", at, uv, sh, n.x < 0.0)
	# Ribetes.
	for e in [[1.305, 0.2215], [1.63, 0.142]]:
		var ring := []
		for i in 61:
			ring.append(Vector3(cos(TAU * i / 60.0) * e[1], e[0], sin(TAU * i / 60.0) * e[1]))
		k.rod("laton", ring, 0.0035, c, 8)
	var root := Node3D.new()
	k.build(root).name = "Lampara"
	return root


# ---------- Reloj de pie (0,55 x 2,1 x 0,4) ----------

const DIAL_Y := 1.63


func _clock() -> Node3D:
	var art := DialArt.new()
	var im: Image = await art.render(self, N)
	im.generate_mipmaps()
	var dial := StandardMaterial3D.new()
	dial.albedo_texture = ImageTexture.create_from_image(im)
	dial.albedo_texture.resource_name = "esfera"
	dial.roughness = 0.45
	Kit.add_material("esfera", dial)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.85, 0.93, 1.0, 0.1)
	glass.roughness = 0.05
	glass.metallic = 0.1
	Kit.add_material("cristal", glass)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.05, 0.06, 0.13)
	steel.metallic = 0.5
	steel.roughness = 0.3
	Kit.add_material("acero_azul", steel)

	var k := Kit.new()
	var w := Color.WHITE
	var dark := Color(0.62, 0.62, 0.62)
	# Zócalo con patas, panel en relieve y molduras.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.rbox("nogal", Vector3(0.12, 0.07, 0.12), Vector3(sx * 0.208, 0.035, sz * 0.133), dark, 0.012)
	k.rbox("nogal", Vector3(0.5, 0.05, 0.36), Vector3(0, 0.082, 0), dark, 0.004)
	k.molding("nogal", Vector2(0.24, 0.165), 0.1, [[0.034, 0.0], [0.034, 0.016], [0.028, 0.026], [0.014, 0.034], [0.008, 0.046], [0.0, 0.05]], w)
	k.rbox("nogal", Vector3(0.48, 0.36, 0.33), Vector3(0, 0.3, 0), w, 0.004)
	_panel(k, Vector3(0, 0.3, 0.165), Vector2(0.38, 0.25))
	k.molding("nogal", Vector2(0.21, 0.14), 0.475, [[0.052, 0.0], [0.052, 0.012], [0.042, 0.018], [0.03, 0.03], [0.012, 0.042], [0.008, 0.052], [0.0, 0.056]], w)
	_lid(k, 0.48, Vector2(0.255, 0.18))
	# Tronco: fondo, costados y puerta con marco.
	k.rbox("nogal", Vector3(0.42, 0.86, 0.02), Vector3(0, 0.94, -0.13), dark, 0.002)
	for s: float in [-1.0, 1.0]:
		k.rbox("nogal", Vector3(0.022, 0.86, 0.26), Vector3(s * 0.199, 0.94, -0.002), w, 0.003)
		k.rbox("nogal", Vector3(0.036, 0.86, 0.02), Vector3(s * 0.181, 0.94, 0.129), w, 0.003)
		# Columnas de esquina acanaladas con basas de latón.
		_column(k, Vector3(s * 0.196, 0.56, 0.139), 0.76, 0.0155)
		# Largueros de la puerta.
		k.rbox("nogal", Vector3(0.034, 0.8, 0.018), Vector3(s * 0.143, 0.94, 0.137), Color(0.9, 0.9, 0.9), 0.005)
		k.rbox("laton", Vector3(0.006, 0.03, 0.006), Vector3(0.162, 0.94 + s * 0.3, 0.145), w, 0.002)
	k.rbox("nogal", Vector3(0.32, 0.05, 0.018), Vector3(0, 0.555, 0.137), Color(0.9, 0.9, 0.9), 0.005)
	_door_arch(k, Vector3(0, 1.34, 0.128), 0.126, 0.16)
	k.box("cristal", Vector3(0.26, 0.76, 0.003), Vector3(0, 0.95, 0.134), w, Vector3.ZERO, "x+x-y+y-z-")
	k.turn("laton", [[0.007, 0.0], [0.007, 0.004], [0.004, 0.008], [0.008, 0.016], [0.006, 0.022], [0.0, 0.024]], Vector3(-0.143, 0.96, 0.146), Vector3.BACK, w, 14)
	# Dentro: dos pesas con sus cadenas.
	for e in [[-0.075, 0.86], [0.075, 1.0]]:
		k.rod("laton", [Vector3(e[0], 1.4, -0.06), Vector3(e[0], e[1] + 0.1, -0.06)], 0.002, w, 6)
		k.turn("laton", [[0.0, -0.1], [0.018, -0.098], [0.026, -0.09], [0.026, 0.08], [0.02, 0.09], [0.006, 0.094], [0.005, 0.105], [0.0, 0.108]], Vector3(e[0], e[1], -0.06), Vector3.UP, w, 22)
	# Cabeza.
	k.molding("nogal", Vector2(0.21, 0.14), 1.355, [[0.0, 0.0], [0.008, 0.006], [0.014, 0.02], [0.034, 0.034], [0.044, 0.04], [0.044, 0.054], [0.054, 0.056], [0.054, 0.066]], w)
	_lid(k, 1.42, Vector2(0.264, 0.194))
	_lid(k, 1.356, Vector2(0.21, 0.14))
	k.rbox("nogal", Vector3(0.46, 0.42, 0.24), Vector3(0, DIAL_Y, -0.035), w, 0.003)
	for s: float in [-1.0, 1.0]:
		_column(k, Vector3(s * 0.226, 1.422, 0.148), 0.4, 0.017)
		k.rbox("nogal", Vector3(0.045, 0.42, 0.022), Vector3(s * 0.19, DIAL_Y, 0.114), w, 0.004)
		k.rbox("nogal", Vector3(0.38, 0.032, 0.022), Vector3(0, DIAL_Y + s * 0.194, 0.114), w, 0.004)
	# Esfera: placa cuadrada con bisel de latón.
	var d := 0.172
	k.quad("esfera", [Vector3(-d, DIAL_Y + d, 0.092), Vector3(d, DIAL_Y + d, 0.092), Vector3(d, DIAL_Y - d, 0.092), Vector3(-d, DIAL_Y - d, 0.092)],
		Vector3.BACK, w, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	k.turn("laton", [[0.158, 0.0], [0.158, 0.008], [0.155, 0.011], [0.151, 0.008], [0.15, 0.0]], Vector3(0, DIAL_Y, 0.092), Vector3.BACK, w, 64)
	for s: float in [-1.0, 1.0]:
		k.rbox("laton", Vector3(0.006, 0.352, 0.008), Vector3(s * 0.169, DIAL_Y, 0.12), w, 0.002)
		k.rbox("laton", Vector3(0.332, 0.006, 0.008), Vector3(0, DIAL_Y + s * 0.175, 0.12), w, 0.002)
	k.quad("cristal", [Vector3(-0.168, DIAL_Y + 0.176, 0.119), Vector3(0.168, DIAL_Y + 0.176, 0.119), Vector3(0.168, DIAL_Y - 0.176, 0.119), Vector3(-0.168, DIAL_Y - 0.176, 0.119)], Vector3.BACK, w)
	# Cornisa, frontón de cuello de cisne y remates.
	k.molding("nogal", Vector2(0.235, 0.16), 1.822, [[0.0, 0.0], [0.004, 0.004], [0.008, 0.016], [0.022, 0.03], [0.03, 0.034], [0.03, 0.044], [0.04, 0.046], [0.04, 0.058], [0.034, 0.062]], w)
	_lid(k, 1.883, Vector2(0.269, 0.194))
	_lid(k, 1.823, Vector2(0.235, 0.16))
	for s: float in [-1.0, 1.0]:
		_swan(k, s)
		k.rbox("nogal", Vector3(0.045, 0.035, 0.045), Vector3(s * 0.235, 1.9, 0.15), w, 0.004)
		_finial(k, Vector3(s * 0.235, 1.917, 0.15), 0.8)
	k.rbox("nogal", Vector3(0.05, 0.085, 0.05), Vector3(0, 1.925, 0.145), w, 0.005)
	_finial(k, Vector3(0, 1.967, 0.145), 1.2)

	var root := Node3D.new()
	k.build(root).name = "Caja"
	# Partes móviles: cada una gira en su origen (las mueve floor_clock.gd).
	var p := Kit.new()
	p.rod("laton", [Vector3.ZERO, Vector3(0, -0.6, 0)], 0.004, w, 8)
	for s: float in [-1.0, 1.0]:
		p.rod("laton", [Vector3(s * 0.016, -0.2, 0), Vector3(s * 0.016, -0.58, 0)], 0.003, w, 8)
	for y: float in [-0.2, -0.58]:
		p.rbox("laton", Vector3(0.044, 0.01, 0.008), Vector3(0, y, 0), w, 0.002)
	p.turn("laton", [[0.0, -0.01], [0.04, -0.008], [0.068, -0.003], [0.073, 0.0], [0.068, 0.004], [0.062, 0.005], [0.058, 0.004], [0.04, 0.01], [0.018, 0.013], [0.0, 0.0135]], Vector3(0, -0.65, 0), Vector3.BACK, w, 48)
	p.turn("laton", [[0.004, 0.0], [0.006, 0.006], [0.003, 0.012], [0.0, 0.014]], Vector3(0, -0.722, 0), Vector3.DOWN, w, 12)
	var pend := p.build(root, Vector3(0, 1.4, 0.03))
	pend.name = "Pendulo"
	var hour := _hand(root, 0.083, 0.0095, 0.099)
	hour.name = "AgujaHoras"
	hour.rotation.z = -TAU * (10.0 + 9.0 / 60.0) / 12.0
	var minute := _hand(root, 0.124, 0.007, 0.103)
	minute.name = "AgujaMinutos"
	minute.rotation.z = -TAU * 9.0 / 60.0
	return root


## Tapa horizontal (por arriba y por abajo) para cerrar las molduras.
func _lid(k: Kit, y: float, h: Vector2) -> void:
	k.grain = Vector3.RIGHT
	k.box("nogal", Vector3(h.x * 2.0, 0.002, h.y * 2.0), Vector3(0, y, 0), Color(0.85, 0.85, 0.85), Vector3.ZERO, "x+x-z+z-")


## Panel en relieve con marco biselado, mirando a +Z.
func _panel(k: Kit, at: Vector3, s: Vector2) -> void:
	for e: float in [-1.0, 1.0]:
		k.rbox("nogal", Vector3(s.x, 0.02, 0.014), at + Vector3(0, e * (s.y / 2.0 - 0.01), 0.004), Color(0.8, 0.8, 0.8), 0.006)
		k.rbox("nogal", Vector3(0.02, s.y, 0.014), at + Vector3(e * (s.x / 2.0 - 0.01), 0, 0.004), Color(0.8, 0.8, 0.8), 0.006)
	k.rbox("nogal", Vector3(s.x - 0.07, s.y - 0.07, 0.022), at + Vector3(0, 0, 0.002), Color(1.0, 1.0, 1.0), 0.011)


## Columna acanalada con basa y capitel de latón.
func _column(k: Kit, foot: Vector3, height: float, r: float) -> void:
	var w := Color.WHITE
	k.turn("laton", [[r * 1.45, 0.0], [r * 1.45, 0.006], [r * 1.2, 0.01], [r * 1.35, 0.016], [r * 1.05, 0.024]], foot, Vector3.UP, w, 18)
	k.turn("laton", [[r * 1.05, -0.024], [r * 1.3, -0.016], [r * 1.15, -0.01], [r * 1.45, -0.006], [r * 1.45, 0.0]], foot + Vector3.UP * height, Vector3.UP, w, 18)
	var at := []
	var uv := []
	var sh := []
	var n := 72
	for i in n + 1:
		var a := TAU * i / n
		var flute := pow(absf(sin(a * 6.0)), 0.7)
		var rr := r * (0.86 + 0.14 * flute)
		var ra := []
		var rb := []
		var rc := []
		for j in 2:
			ra.append(foot + Vector3(cos(a) * rr, 0.02 + (height - 0.04) * j, sin(a) * rr))
			rb.append(Vector2(height * j / 0.7, r * a / 0.35 + 0.3))
			rc.append(0.55 + 0.4 * flute)
		at.append(ra)
		uv.append(rb)
		sh.append(rc)
	var nn: Vector3 = (at[1][0] - at[0][0]).cross(at[0][1] - at[0][0])
	k.sheet("nogal", at, uv, sh, nn.x < 0.0)


## Cabecero de la puerta con hueco en arco.
func _door_arch(k: Kit, base: Vector3, half: float, outer: float) -> void:
	var o := PackedVector2Array([Vector2(-outer, 0.0), Vector2(-outer, -0.13), Vector2(-half, -0.13)])
	for i in 17:
		var a := PI - PI * i / 16.0
		o.append(Vector2(cos(a) * half, -0.13 + sin(a) * 0.095))
	o.append_array([Vector2(half, -0.13), Vector2(outer, -0.13), Vector2(outer, 0.0)])
	var clean := PackedVector2Array()
	for p in o:
		if clean.is_empty() or clean[-1].distance_to(p) > 0.0005:
			clean.append(p)
	k.grain = Vector3.RIGHT
	# slab() trabaja tumbado (x, z): se pone de pie girándolo.
	var flat := PackedVector2Array()
	for p in clean:
		flat.append(Vector2(p.x, -p.y))
	k.slab("nogal", flat, 0.018, base, Color(0.9, 0.9, 0.9), Vector3(PI / 2.0, 0, 0))


## Medio frontón: moldura en S que sube hacia el centro y acaba en roseta.
func _swan(k: Kit, s: float) -> void:
	var c := Curve2D.new()
	c.bake_interval = 0.006
	c.add_point(Vector2(0.262, 1.892), Vector2.ZERO, Vector2(-0.07, 0.004))
	c.add_point(Vector2(0.135, 1.945), Vector2(0.045, -0.03), Vector2(-0.03, 0.02))
	c.add_point(Vector2(0.068, 1.99), Vector2(0.03, 0.012), Vector2.ZERO)
	var pts := c.get_baked_points()
	for layer in [[0.014, 0.172, 1.0], [0.022, 0.158, 0.8]]:
		var rail := []
		for p in pts:
			rail.append(Vector3(p.x * s, p.y - (0.0 if layer[0] < 0.02 else 0.012), layer[1]))
		k.rod("nogal", rail, layer[0], Color.WHITE * layer[2], 12)
	# Tablero que rellena por debajo de la curva.
	k.grain = Vector3.RIGHT
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		for z in [[0.158, Vector3.BACK], [0.13, Vector3.FORWARD]]:
			k.quad("nogal", [Vector3(a.x * s, 1.884, z[0]), Vector3(b.x * s, 1.884, z[0]), Vector3(b.x * s, b.y, z[0]), Vector3(a.x * s, a.y, z[0])], z[1], Color(0.9, 0.9, 0.9))
	var e := pts[pts.size() - 1]
	k.turn("laton", [[0.027, 0.0], [0.027, 0.006], [0.022, 0.01], [0.017, 0.008], [0.011, 0.014], [0.0, 0.017]], Vector3(e.x * s, e.y - 0.004, 0.176), Vector3.BACK, Color.WHITE, 28)
	k.turn("nogal", [[0.0, -0.045], [0.03, -0.045], [0.03, 0.0], [0.0, 0.0]], Vector3(e.x * s, e.y - 0.004, 0.176), Vector3.BACK, Color(0.8, 0.8, 0.8), 28)


func _finial(k: Kit, at: Vector3, s: float) -> void:
	var prof := []
	for e in [[0.014, 0.0], [0.014, 0.005], [0.007, 0.01], [0.006, 0.018], [0.013, 0.027], [0.019, 0.04], [0.019, 0.05], [0.012, 0.064], [0.006, 0.072], [0.008, 0.078], [0.005, 0.088], [0.0, 0.11]]:
		prof.append([e[0] * s, e[1] * s])
	k.turn("laton", prof, at, Vector3.UP, Color.WHITE, 24)


## Aguja calada estilo Breguet, apuntando a las 12.
func _hand(root: Node3D, length: float, width: float, z: float) -> Node3D:
	var k := Kit.new()
	var c := Color.WHITE
	var ring := length * 0.68
	var r := width * 1.25
	k.box("acero_azul", Vector3(width * 0.62, ring - r + 0.018, 0.0016), Vector3(0, (ring - r - 0.018) / 2.0, 0), c)
	var pts := []
	for i in 25:
		pts.append(Vector3(cos(TAU * i / 24.0) * r, ring + sin(TAU * i / 24.0) * r, 0))
	k.rod("acero_azul", pts, 0.0014, c, 6)
	k.tri("acero_azul", Vector3(-width * 0.42, ring + r, 0.0008), Vector3(width * 0.42, ring + r, 0.0008), Vector3(0, length, 0.0008), Vector3.BACK, c)
	k.turn("laton", [[0.0085, -0.001], [0.0085, 0.0015], [0.0, 0.003]], Vector3.ZERO, Vector3.BACK, c, 20)
	return k.build(root, Vector3(0, DIAL_Y, z))
