extends RefCounted
## Monedas acuñadas, con canto estriado. Las dibuja tools/crear_monedas.gd.

const DIR := "res://assets/textures/monedas/"
## céntimos: diámetro en milímetros
const SIZES := {1: 16.25, 2: 18.75, 5: 21.25, 10: 19.75, 20: 22.25, 50: 24.25, 100: 23.25, 200: 25.75}
## Más grandes que las de verdad, para leerlas y acertar con el ratón.
const ZOOM := 2.2
const THICK := 0.0045
const SIDES := 48

static var _mats := {}


## Moneda tumbada con la cara en y = 0, que se lee desde -Z mirando a +Z (el lado del cajero).
## `extra`: cuántas asoman por debajo, para que el hueco del cajón parezca lleno.
static func build(cents: int, extra := 0) -> MeshInstance3D:
	# Un importe que no es de moneda se dibuja con la mayor que quepa en él.
	var value := 1
	for v: int in SIZES:
		if v <= cents:
			value = v
	var r: float = SIZES[value] / 2000.0 * ZOOM
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(st, r, Transform3D.IDENTITY)
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	for i in extra:
		var a := TAU * i / extra + rng.randf_range(-0.4, 0.4)
		var at := Vector3(cos(a), 0, sin(a)) * minf(0.0375 - r, r * 0.6)
		_disc(st, r, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)), at + Vector3(0, -THICK * (1.0 + 0.12 * i), 0)))
	st.index()
	st.set_material(_material(value))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	return m


static func _disc(st: SurfaceTool, r: float, xf: Transform3D) -> void:
	var under := Color(0.62, 0.62, 0.62) if xf.origin.y < 0.0 else Color.WHITE  # las de abajo, en sombra
	for i in SIDES:
		var a := Vector2.from_angle(TAU * i / SIDES)
		var b := Vector2.from_angle(TAU * (i + 1) / SIDES)
		for p: Vector2 in [Vector2.ZERO, a, b]:
			_vertex(st, xf, p, r, 0.0, under, 0.985)
		# Canto: estrías claras y oscuras alternadas.
		var side := under * (0.72 if i % 2 else 0.5)
		side.a = 1.0
		for e in [[a, 0.0], [a, -THICK], [b, -THICK], [a, 0.0], [b, -THICK], [b, 0.0]]:
			_vertex(st, xf, e[0], r, e[1], side, 0.95)


## `p` en el círculo unidad; `edge` acerca la textura para no salirse del borde.
static func _vertex(st: SurfaceTool, xf: Transform3D, p: Vector2, r: float, y: float, c: Color, edge: float) -> void:
	st.set_color(c)
	st.set_uv(Vector2(0.5 - p.x * 0.5 * edge, 0.5 - p.y * 0.5 * edge))
	st.add_vertex(xf * Vector3(p.x * r, y, p.y * r))


static func _material(value: int) -> StandardMaterial3D:
	if not _mats.has(value):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + "moneda_%d.png" % value)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# La luz del metal ya va en el dibujo (ver banknote.gd: los focos lo quemaban).
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[value] = m
	return _mats[value]
