extends RefCounted
## Junta muchas piezas (cajas, tubos, perfiles, hojas...) en una sola malla con una superficie por
## material, para que un objeto con mucho detalle se dibuje de pocas veces. El color de cada pieza
## va en los vértices y tiñe la textura; las texturas se miden en metros, así no se estiran.
##
##   var k := MeshKit.new()
##   k.box("ladrillo", Vector3(4, 3, 0.2), Vector3(0, 1.5, 0), Color.SALMON)
##   k.build(padre, Vector3.ZERO)

const DIR := "res://assets/textures/"
## material: [textura, metros que ocupa, rugosidad, metal]
const MATS := {
	"liso": ["", 1.0, 0.75, 0.0],
	"metal": ["", 1.0, 0.35, 0.7],
	"pintura": ["", 1.0, 0.22, 0.25],
	"goma": ["", 1.0, 0.95, 0.0],
	"vidrio": ["", 1.0, 0.08, 0.3],
	"ventana": ["", 1.0, 0.08, 0.3],        # de noche se encienden (day_light.gd)
	"ventana_tarde": ["", 1.0, 0.08, 0.3],
	"transparente": ["", 1.0, 0.05, 0.1],
	"luz": ["", 1.0, 1.0, 0.0],
	"ladrillo": ["ladrillo", 1.0, 0.9, 0.0],
	"revoque": ["revoque", 2.0, 0.95, 0.0],
	"tejas": ["tejas", 1.8, 0.85, 0.0],
	"asfalto": ["asfalto", 3.0, 0.95, 0.0],
	"baldosas": ["baldosas", 2.4, 0.9, 0.0],
	"tablas": ["tablas", 0.8, 0.55, 0.0],
	"corteza": ["corteza", 0.9, 0.95, 0.0],
	"pasto": ["pasto", 2.5, 1.0, 0.0],
	"hojas": ["hojas", 1.0, 0.9, 0.0],
	"cuero": ["", 0.45, 0.55, 0.0],
	"papel_rayas": ["decorado/papel_rayas", 0.64, 0.9, 0.0],
	"papel_engranajes": ["decorado/papel_engranajes", 1.1, 0.9, 0.0],
	"papel_abanicos": ["decorado/papel_abanicos", 1.7, 0.7, 0.0],
	"paneles": ["decorado/paneles", 1.6, 0.5, 0.0],
	"damero": ["decorado/damero", 1.2, 0.22, 0.0],
	"espiga": ["decorado/espiga", 0.8, 0.45, 0.0],
	"marmol": ["decorado/marmol", 1.8, 0.15, 0.0],
	"cemento": ["decorado/cemento", 3.0, 0.4, 0.0],
	"alfombra": ["decorado/alfombra", 1.2, 1.0, 0.0],
}

static var _mats := {}
static var _pbr := false

var xf := Transform3D.IDENTITY  ## se aplica a todo lo que se añada después
var _st := {}


static func material(id: String) -> StandardMaterial3D:
	if _mats.has(id):
		return _mats[id]
	var d: Array = MATS[id]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = d[2]
	m.metallic = d[3]
	if d[0] != "":
		m.albedo_texture = load(DIR + d[0] + ".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if ResourceLoader.exists(DIR + d[0] + "_n.png"):
			m.normal_enabled = true
			m.normal_texture = load(DIR + d[0] + "_n.png")
			if id == "revoque":
				m.normal_scale = 0.3
	match id:
		"hojas":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"transparente":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"cuero":  # el mismo del sofá
			m.albedo_texture = load("res://assets/models/mueble_sofa_cuero_albedo.webp")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/models/mueble_sofa_cuero_normal.webp")
		"ventana", "ventana_tarde":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.74, 0.4) if id == "ventana" else Color(1.0, 0.86, 0.62)
			m.emission_energy_multiplier = 0.0
		"luz":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(2.6, 2.6, 2.6)  # más que blanco, para que se vea encendida
	_mats[id] = m
	_rough_map(id, m)
	return m


## Mapas de rugosidad (tools/crear_pbr.gd): donde la superficie está gastada o hay junta, brilla distinto.
static func set_pbr(on: bool) -> void:
	_pbr = on
	for id: String in _mats:
		_rough_map(id, _mats[id])


static func _rough_map(id: String, m: StandardMaterial3D) -> void:
	if not MATS.has(id):  # añadido por otro archivo
		return
	var name: String = MATS[id][0] if MATS[id][0] != "" else id
	var path := DIR + name + "_r.png"
	var has := ResourceLoader.exists(path)
	m.roughness_texture = load(path) if _pbr and has else null
	# El mapa va de 0 a 1 alrededor de 0,5: así la rugosidad media no cambia.
	m.roughness = minf(1.0, MATS[id][2] * (1.6 if _pbr and has else 1.0))


func _surface(id: String) -> SurfaceTool:
	if not _st.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[id] = st
	return _st[id]


## Cuadrilátero a-b-c-d (seguidos por el borde). `out`: hacia dónde mira. Con `normals`, liso.
func quad(id: String, p: Array, out: Vector3, color: Color, uvs := [], normals := []) -> void:
	var st := _surface(id)
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) + (p[2] - p[0]).cross(p[3] - p[0]).dot(out) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	if uvs.is_empty():
		uvs = _uvs(id, p, out)
	for i: int in order:
		st.set_color(color)
		st.set_uv(uvs[i])
		st.set_normal((xf.basis * (out if normals.is_empty() else normals[i])).normalized())
		st.add_vertex(xf * p[i])


func tri(id: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color) -> void:
	quad(id, [a, b, c, c], out, color)


## Textura en metros, vista de frente a la cara y con lo de arriba hacia arriba.
func _uvs(id: String, p: Array, out: Vector3) -> Array:
	var n := out.normalized()
	var u := Vector3.RIGHT if absf(n.y) > 0.98 else Vector3.UP.cross(n).normalized()
	var v := u.cross(n).normalized()  # hacia abajo
	var m: float = MATS[id][1]
	return p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(u), q.dot(v)) / m)


## Caja centrada en `pos`. `skip`: caras que no se ven ("y-" la de abajo, "z-" la de atrás...).
func box(id: String, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO, skip := "") -> void:
	var h := size / 2.0
	var b := Basis.from_euler(rot)
	for a in 3:
		for s: float in [-1.0, 1.0]:
			if skip.contains("xyz"[a] + ("+" if s > 0.0 else "-")):
				continue
			var n := Vector3.ZERO
			n[a] = s
			var c := []
			for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var q := Vector3.ZERO
				q[a] = s * h[a]
				q[(a + 1) % 3] = e[0] * h[(a + 1) % 3]
				q[(a + 2) % 3] = e[1] * h[(a + 2) % 3]
				c.append(pos + b * q)
			quad(id, c, b * n, color)


## Tubo de `a` a `b` con radios distintos en cada punta. `caps`: tapas.
func tube(id: String, a: Vector3, b: Vector3, ra: float, rb: float, color: Color, sides := 10, caps := true) -> void:
	var dir := (b - a).normalized()
	var u := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := dir.cross(u)
	var m: float = MATS[id][1]
	var l := a.distance_to(b) / m
	var turns := maxf(1.0, roundf(TAU * maxf(ra, rb) / m))
	for i in sides:
		var n0 := u * cos(TAU * i / sides) + w * sin(TAU * i / sides)
		var n1 := u * cos(TAU * (i + 1) / sides) + w * sin(TAU * (i + 1) / sides)
		var t0 := turns * i / sides
		var t1 := turns * (i + 1) / sides
		quad(id, [a + n0 * ra, a + n1 * ra, b + n1 * rb, b + n0 * rb], n0 + n1, color,
			[Vector2(t0, l), Vector2(t1, l), Vector2(t1, 0), Vector2(t0, 0)], [n0, n1, n1, n0])
		if caps:
			if ra > 0.001:
				tri(id, a, a + n0 * ra, a + n1 * ra, -dir, color)
			if rb > 0.001:
				tri(id, b, b + n0 * rb, b + n1 * rb, dir, color)


## Torneado alrededor de `axis`: perfil de [radio, avance]. Sirve para ruedas, bases y macetas.
func lathe(id: String, profile: Array, pos: Vector3, axis: Vector3, color: Color, sides := 16) -> void:
	for i in profile.size() - 1:
		var p: Array = profile[i]
		var q: Array = profile[i + 1]
		var flat := absf(q[1] - p[1]) < 0.0005
		if not flat:
			_cone(id, pos + axis * p[1], pos + axis * q[1], p[0], q[0], axis, color, sides)
		else:
			_ring(id, pos + axis * p[1], p[0], q[0], axis, color, sides)


func _frame(axis: Vector3) -> Array:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	return [u, axis.cross(u)]


func _cone(id: String, a: Vector3, b: Vector3, ra: float, rb: float, axis: Vector3, color: Color, sides: int) -> void:
	var f := _frame(axis)
	var along := (b - a).dot(axis)  # hacia delante la cara mira hacia fuera; hacia atrás, hacia dentro
	for i in sides:
		var d0: Vector3 = f[0] * cos(TAU * i / sides) + f[1] * sin(TAU * i / sides)
		var d1: Vector3 = f[0] * cos(TAU * (i + 1) / sides) + f[1] * sin(TAU * (i + 1) / sides)
		var n0 := (d0 * along - axis * (rb - ra)).normalized()
		var n1 := (d1 * along - axis * (rb - ra)).normalized()
		quad(id, [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb], n0 + n1, color, [], [n0, n1, n1, n0])


## Corona plana entre dos radios: mira a +eje si el radio baja y a -eje si sube.
func _ring(id: String, c: Vector3, r0: float, r1: float, axis: Vector3, color: Color, sides: int) -> void:
	var f := _frame(axis)
	var n := axis * signf(r0 - r1)
	for i in sides:
		var d0: Vector3 = f[0] * cos(TAU * i / sides) + f[1] * sin(TAU * i / sides)
		var d1: Vector3 = f[0] * cos(TAU * (i + 1) / sides) + f[1] * sin(TAU * (i + 1) / sides)
		quad(id, [c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1], n, color)


## Piel lisa entre anillos con el mismo número de puntos (carrocerías). `caps`: cierra las puntas.
func loft(id: String, rings: Array, color: Color, caps := true) -> void:
	var n: int = rings[0].size()
	var mid := []
	for r: Array in rings:
		var c := Vector3.ZERO
		for q: Vector3 in r:
			c += q
		mid.append(c / n)
	var normals := []
	for i in rings.size():
		var row := []
		for j in n:
			var along: Vector3 = rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
			var around: Vector3 = rings[i][(j + 1) % n] - rings[i][(j - 1 + n) % n]
			var o := along.cross(around).normalized()
			row.append(o if o.dot(rings[i][j] - mid[i]) >= 0.0 else -o)
		normals.append(row)
	for i in rings.size() - 1:
		for j in n:
			var j2 := (j + 1) % n
			var nn := [normals[i][j], normals[i][j2], normals[i + 1][j2], normals[i + 1][j]]
			quad(id, [rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]], nn[0] + nn[1] + nn[2] + nn[3], color, [], nn)
	if caps:
		for e in [0, rings.size() - 1]:
			var out: Vector3 = mid[e] - mid[1 if e == 0 else e - 1]
			for j in n:
				tri(id, mid[e], rings[e][j], rings[e][(j + 1) % n], out, color)


## Masa de hojas: `count` ramilletes repartidos por un elipsoide, iluminados como una bola.
func foliage(center: Vector3, radius: Vector3, count: int, size: float, color: Color, rng: RandomNumberGenerator) -> void:
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var a := i * 2.39996 + rng.randf() * 0.5
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var p := center + d * radius * rng.randf_range(0.55, 0.9)
		var face := (d + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.4, 0.7), rng.randf_range(-0.7, 0.7))).normalized()
		var f := _frame(face)
		var spin := rng.randf() * TAU
		var u: Vector3 = (f[0] * cos(spin) + f[1] * sin(spin)) * size * rng.randf_range(0.8, 1.2) / 2.0
		var v := face.cross(u)
		# Más oscuro abajo y adentro, para dar volumen sin sombras.
		var c := color.darkened(clampf(0.28 - d.y * 0.3, 0.0, 0.5)).lightened(rng.randf() * 0.08)
		var n := (d + Vector3(0, 0.35, 0)).normalized()
		quad("hojas", [p - u - v, p + u - v, p + u + v, p - u + v], face, c,
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [n, n, n, n])


## Crea la malla. Devuelve el nodo (sin colisión).
func build(parent: Node, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.position = pos
	parent.add_child(mi)
	return mi


func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for id: String in _st:
		var st: SurfaceTool = _st[id]
		st.index()
		if material(id).normal_enabled:
			st.generate_tangents()
		st.set_material(material(id))
		st.commit(am)
	return am
