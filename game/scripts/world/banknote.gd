extends RefCounted
## Billetes de papel, con el tamaño de verdad y algo de curva. Los dibuja tools/crear_billetes.gd.

const DIR := "res://assets/textures/billetes/"
## céntimos: [largo, alto] en milímetros
const SIZES := {500: Vector2(120, 62), 1000: Vector2(127, 67), 2000: Vector2(133, 72), 5000: Vector2(140, 77),
	10000: Vector2(147, 77), 20000: Vector2(153, 77), 50000: Vector2(160, 82)}
const COLS := 12
const ROWS := 4

static var _mats := {}


## Billete tumbado que se lee desde -Z mirando a +Z (el lado del cajero en el cajón).
## `upright`: girado, con el lado corto hacia el cajero. `sheets`: cuántos hay en el fajo.
static func build(cents: int, upright := false, sheets := 1, curl := 0.004) -> MeshInstance3D:
	# Un importe que no es de billete se dibuja con el mayor que quepa en él.
	var value: int = SIZES.keys()[0]
	for v: int in SIZES:
		if v <= cents:
			value = v
	var s: Vector2 = SIZES[value] / 1000.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	for n in sheets:
		var xf := Transform3D(Basis(Vector3.UP, PI / 2.0 if upright else 0.0), Vector3(0, -0.0014 * n, 0))
		if n > 0:  # los de debajo asoman un poco
			xf = xf.rotated_local(Vector3.UP, rng.randf_range(-0.03, 0.03)).translated(Vector3(rng.randf_range(-0.0015, 0.0015), 0, rng.randf_range(-0.003, 0.003)))
		_sheet(st, s, curl, xf)
	st.index()
	st.generate_normals()
	st.set_material(_material(value))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	return m


static func _sheet(st: SurfaceTool, s: Vector2, curl: float, xf: Transform3D) -> void:
	for i in COLS:
		for j in ROWS:
			# Horario visto desde arriba.
			for e in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var uv := Vector2(float(i + e[0]) / COLS, float(j + e[1]) / ROWS)
				var x := uv.x * 2.0 - 1.0
				var y := curl * (x * x - 0.35) + curl * 0.35 * sin(x * 4.0 + uv.y * 2.0)
				st.set_uv(uv)
				st.add_vertex(xf * Vector3((0.5 - uv.x) * s.x, y, (0.5 - uv.y) * s.y))


static func _material(value: int) -> StandardMaterial3D:
	if not _mats.has(value):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + "billete_%d.png" % (value / 100))
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Sin sombras ni brillos: los focos de la tienda quemaban el dibujo y costaba leerlo.
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.93, 0.93, 0.93)
		_mats[value] = m
	return _mats[value]
