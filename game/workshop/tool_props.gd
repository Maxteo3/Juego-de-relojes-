class_name ToolProps
extends RefCounted
## Modelos 3D de las herramientas del banco (a escala real, en metros).
## Se usan sobre la alfombrilla de la mesa y en la mano (pegadas a la cámara).

const STEEL := Color(0.78, 0.79, 0.82)
const DARK := Color(0.12, 0.12, 0.13)
const BRASS := Color(0.80, 0.62, 0.30)
const WOOD := Color(0.40, 0.21, 0.10)
const RED := Color(0.66, 0.12, 0.10)
## Tamaño de la zona clicable de cada herramienta o máquina.
const SIZES := {"cleaner": Vector3(0.16, 0.11, 0.12), "polisher": Vector3(0.13, 0.08, 0.1), "oiler": Vector3(0.05, 0.07, 0.05)}


static var _meshes := {}  ## cada herramienta se modela una vez y se comparte


static func build(id: String) -> Node3D:
	var real := ModelLibrary.instance("herramienta_" + id, SIZES.get(id, Vector3(0.05, 0.04, 0.11)))
	if real:
		real.name = "Tool_" + id
		return real
	var root := Node3D.new()
	root.name = "Tool_" + id
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(id)
	root.add_child(mi)
	return root


static func _mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		var k := ShapeKit.new()
		match id:
			"caseback_wrench": _wrench(k)
			"bezel_knife": _knife(k)
			"crystal_press": _press(k)
			"hand_levers": _levers(k)
			"loupe": _loupe(k)
			"screwdriver": _driver(k)
			"cleaner": _cleaner(k)
			"polisher": _polisher(k)
			"oiler": _oiler(k)
			"oiler_pen": _pen(k, Transform3D.IDENTITY)
			_: k.rbox("metal", Vector3(0.02, 0.01, 0.06), Vector3(0, 0.005, 0), STEEL)
		_meshes[id] = k.mesh()
	return _meshes[id]


## Llave ajustable de tres garras: barra con dos carros que corren y un brazo lateral.
static func _wrench(k: ShapeKit) -> void:
	k.slab("metal", ShapeKit.rounded(0.012, 0.104, 0.0055, 5), 0.0045, Vector3(0, 0.002, 0), STEEL)
	k.slab("liso", ShapeKit.rounded(0.0035, 0.074, 0.0016), 0.0002, Vector3(0, 0.0065, 0), DARK)
	# Empuñadura de goma en un extremo, con estrías.
	k.rbox("goma", Vector3(0.0155, 0.0085, 0.026), Vector3(0, 0.0043, 0.038), RED, 0.0025)
	for i in 5:
		k.rbox("goma", Vector3(0.0162, 0.0092, 0.0016), Vector3(0, 0.0043, 0.029 + i * 0.0045), RED.darkened(0.25), 0.0006)
	for z: float in [-0.036, 0.008]:
		k.rbox("metal", Vector3(0.019, 0.0095, 0.013), Vector3(0, 0.0052, z), STEEL.darkened(0.12), 0.0016)
		# Garra: vástago torneado con punta.
		k.turn("metal", [[0.0034, 0.0], [0.0034, 0.0022], [0.0021, 0.0028], [0.0021, 0.0075], [0.0011, 0.0092], [0.0, 0.0092]],
			Vector3(0, 0.0099, z), Vector3.UP, BRASS, 14)
		k.knurl("metal", 0.0044, 0.0055, Vector3(0.0093, 0.0052, z), Vector3.RIGHT, BRASS.darkened(0.1), 16)
	# Husillo roscado que une los dos carros.
	k.tube("metal", Vector3(-0.0072, 0.0052, -0.03), Vector3(-0.0072, 0.0052, 0.002), 0.0013, 0.0013, STEEL, 8)
	k.coil("metal", Vector3(-0.0072, 0.0052, -0.029), Vector3(-0.0072, 0.0052, 0.0015), 0.0013, 0.0004, 14, STEEL.darkened(0.3), 6)
	k.knurl("metal", 0.0042, 0.006, Vector3(-0.0072, 0.0052, -0.017), Vector3.BACK, BRASS, 16)
	k.screw(0.0024, Vector3(0, 0.0064, -0.047), Vector3.UP)


## Cuchilla de bisel: mango de madera torneada, virola de latón y hoja corta afilada.
static func _knife(k: ShapeKit) -> void:
	var y := 0.0075
	k.turn("madera", [[0.0, 0.0], [0.0042, 0.0], [0.0062, 0.0022], [0.0073, 0.008], [0.0072, 0.018], [0.0060, 0.032],
		[0.0052, 0.042], [0.0055, 0.050], [0.0062, 0.056], [0.0056, 0.060], [0.0, 0.060]], Vector3(0, y, 0.053), Vector3.FORWARD, WOOD, 24)
	for z: float in [0.045, 0.0425, 0.040]:
		k.turn("pintura", [[0.0070, 0.0], [0.0076, 0.0004], [0.0070, 0.0008]], Vector3(0, y, z), Vector3.FORWARD, WOOD.darkened(0.45), 24)
	k.turn("metal", [[0.0, 0.0], [0.0060, 0.0], [0.0060, 0.004], [0.0052, 0.0052], [0.0052, 0.008], [0.0040, 0.0095], [0.0, 0.0095]],
		Vector3(0, y, -0.007), Vector3.FORWARD, BRASS, 24)
	# Hoja en cuña: gruesa por el lomo y fina en el filo.
	var a := [Vector2(-0.0042, -0.016), Vector2(0.0042, -0.016), Vector2(0.0056, -0.030), Vector2(0.0056, -0.046), Vector2(-0.0030, -0.051), Vector2(-0.0048, -0.044)]
	k.slab("metal", PackedVector2Array(a), 0.0014, Vector3(0, y - 0.0007, 0), STEEL)
	var e0 := Vector3(0.0056, y, -0.0455)
	var e1 := Vector3(-0.0030, y, -0.0505)
	for s: float in [-1.0, 1.0]:
		var up := Vector3(0, 0.0007 * s, 0)
		k.quad("metal", [e0 + up, e1 + up, e1 + Vector3(-0.0008, 0, -0.0024), e0 + Vector3(0.0002, 0, -0.0024)], Vector3(0.2, s, -0.4), STEEL.lightened(0.5))
	k.rbox("metal", Vector3(0.0095, 0.0032, 0.0035), Vector3(0, y, -0.0185), STEEL.darkened(0.25), 0.0008)


## Prensa de cristales: base de fundición, dos columnas, puente, husillo con volante y sufrideras.
static func _press(k: ShapeKit) -> void:
	var iron := Color(0.16, 0.19, 0.22)
	k.rbox("pintura", Vector3(0.044, 0.007, 0.036), Vector3(0, 0.0045, 0), iron, 0.0018)
	for x: float in [-0.018, 0.018]:
		for z: float in [-0.014, 0.014]:
			k.turn("goma", [[0.0, 0.0], [0.003, 0.0], [0.0034, 0.0014], [0.0, 0.0014]], Vector3(x, 0, z), Vector3.UP, DARK, 10)
		k.turn("metal", [[0.0040, 0.0], [0.0040, 0.0016], [0.0022, 0.0022], [0.0022, 0.031]], Vector3(x * 0.88, 0.008, 0), Vector3.UP, STEEL, 16)
		k.turn("metal", [[0.0034, 0.0], [0.0034, 0.0022], [0.0024, 0.0034], [0.0, 0.0036]], Vector3(x * 0.88, 0.0455, 0), Vector3.UP, BRASS, 6)
	k.rbox("pintura", Vector3(0.042, 0.0075, 0.012), Vector3(0, 0.0418, 0), iron, 0.0018)
	k.turn("pintura", [[0.0, 0.0], [0.0066, 0.0], [0.0066, 0.0105], [0.0056, 0.0115], [0.0, 0.0115]], Vector3(0, 0.0365, 0), Vector3.UP, iron.lightened(0.08), 20)
	k.tube("metal", Vector3(0, 0.030, 0), Vector3(0, 0.055, 0), 0.0026, 0.0026, STEEL, 14)
	k.coil("metal", Vector3(0, 0.0482, 0), Vector3(0, 0.0530, 0), 0.0026, 0.0004, 4, STEEL.darkened(0.35))
	# Sufrideras de nailon: la de abajo fija, la de arriba en el husillo.
	k.turn("liso", [[0.0, 0.0], [0.0105, 0.0], [0.0118, 0.0012], [0.0118, 0.0042], [0.0098, 0.0052], [0.0092, 0.0040], [0.0, 0.0036]],
		Vector3(0, 0.008, 0), Vector3.UP, Color(0.93, 0.91, 0.85), 28)
	k.turn("liso", [[0.0, 0.0008], [0.0078, 0.0], [0.0096, 0.0012], [0.0104, 0.0048], [0.0060, 0.0062], [0.0, 0.0062]],
		Vector3(0, 0.0245, 0), Vector3.UP, Color(0.22, 0.42, 0.68), 28)
	# Volante con tres radios y pomo.
	var rim := []
	for i in 25:
		rim.append(Vector3(cos(TAU * i / 24.0) * 0.0135, 0.0555, sin(TAU * i / 24.0) * 0.0135))
	k.rod("pintura", rim, 0.0014, RED, 8)
	for i in 3:
		var d := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		k.tube("metal", Vector3(0, 0.0555, 0), Vector3(0, 0.0555, 0) + d * 0.013, 0.0009, 0.0009, STEEL, 6, false)
	k.turn("metal", [[0.0, 0.0], [0.0036, 0.0], [0.0036, 0.0036], [0.0022, 0.0048], [0.0, 0.005]], Vector3(0, 0.0535, 0), Vector3.UP, BRASS, 18)
	k.turn("goma", [[0.0012, 0.0], [0.0021, 0.0016], [0.0023, 0.0038], [0.0014, 0.0054], [0.0, 0.0057]], Vector3(0.0135, 0.0562, 0), Vector3.UP, DARK, 12)


## Pareja de palancas: varilla con mango forrado y punta curva y plana como una cucharilla.
static func _levers(k: ShapeKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.xf = Transform3D(Basis(Vector3.UP, s * 0.07), Vector3(s * 0.0085, 0, 0))
		var y := 0.0042
		k.turn("goma", [[0.0, 0.0], [0.0030, 0.0], [0.0040, 0.0014], [0.0040, 0.034], [0.0030, 0.0365], [0.0, 0.0365]],
			Vector3(0, y, 0.052), Vector3.FORWARD, Color(0.85, 0.62, 0.12), 18)
		for i in 6:
			k.turn("goma", [[0.0038, 0.0], [0.0043, 0.0006], [0.0038, 0.0012]], Vector3(0, y, 0.046 - i * 0.0046), Vector3.FORWARD, Color(0.55, 0.38, 0.06), 18)
		k.turn("metal", [[0.0032, 0.0], [0.0034, 0.0015], [0.0024, 0.004], [0.0, 0.004]], Vector3(0, y, 0.0156), Vector3.FORWARD, BRASS, 18)
		k.rod("metal", [Vector3(0, y, 0.013), Vector3(0, y, -0.006), Vector3(0, y - 0.0003, -0.022), Vector3(0, y - 0.0012, -0.032), Vector3(0, y - 0.0012, -0.040)],
			0.0019, STEEL, 10, 0.0012)
		# Punta plana, con la muesca que abraza el eje de las agujas.
		k.slab("metal", PackedVector2Array([Vector2(-0.0014, 0.0), Vector2(0.0014, 0.0), Vector2(0.0036, -0.006), Vector2(0.0034, -0.0125),
			Vector2(0.0010, -0.0135), Vector2(0.0008, -0.0100), Vector2(-0.0008, -0.0100), Vector2(-0.0010, -0.0135), Vector2(-0.0034, -0.0125), Vector2(-0.0036, -0.006)]),
			0.0009, Vector3(0, y - 0.0016, -0.0385), STEEL.lightened(0.15), Vector3(-0.16, 0, 0))
	k.xf = Transform3D.IDENTITY


## Destornillador de relojero: cuerpo moleteado fino, anillo de color, cabeza giratoria y punta.
static func _driver(k: ShapeKit) -> void:
	var y := 0.0052
	k.turn("metal", [[0.0, 0.0], [0.0050, 0.0], [0.0050, 0.0030], [0.0026, 0.0044], [0.0, 0.0044]], Vector3(0, y, 0.054), Vector3.FORWARD, STEEL, 20)
	k.turn("metal", [[0.0, 0.0], [0.0034, 0.0], [0.0036, 0.004], [0.0036, 0.052], [0.0024, 0.060], [0.0014, 0.064], [0.0, 0.064]], Vector3(0, y, 0.050), Vector3.FORWARD, BRASS, 20)
	for i in 3:
		k.knurl("metal", 0.0039, 0.011, Vector3(0, y, 0.0385 - i * 0.0135), Vector3.FORWARD, BRASS.darkened(0.12), 24)
	k.turn("pintura", [[0.0037, 0.0], [0.0041, 0.0006], [0.0041, 0.0034], [0.0037, 0.0040]], Vector3(0, y, 0.0475), Vector3.FORWARD, RED, 20)
	k.turn("metal", [[0.0, 0.0], [0.0011, 0.0], [0.0011, 0.022], [0.0, 0.022]], Vector3(0, y, -0.013), Vector3.FORWARD, STEEL, 12)
	k.rbox("metal", Vector3(0.0019, 0.0006, 0.006), Vector3(0, y, -0.037), STEEL.lightened(0.2), 0.0002)


## Lupa de ojo: copa hueca de baquelita, anillo de latón y lente abombada.
static func _loupe(k: ShapeKit) -> void:
	k.turn("pintura", [[0.0118, 0.0], [0.0165, 0.0], [0.0172, 0.0010], [0.0166, 0.0040], [0.0142, 0.0110], [0.0132, 0.0165], [0.0132, 0.0205]],
		Vector3.ZERO, Vector3.UP, Color(0.09, 0.085, 0.09), 36)
	k.knurl("metal", 0.0142, 0.0042, Vector3(0, 0.0165, 0), Vector3.UP, BRASS, 40)
	k.turn("metal", [[0.0138, 0.0], [0.0138, 0.0030], [0.0130, 0.0040], [0.0118, 0.0040], [0.0112, 0.0018]], Vector3(0, 0.0205, 0), Vector3.UP, BRASS.lightened(0.1), 36)
	k.turn("liso", [[0.0112, 0.0], [0.0, 0.0]], Vector3(0, 0.0209, 0), Vector3.UP, Color(0.05, 0.07, 0.09), 36)
	k.turn("transparente", [[0.0114, 0.0], [0.0095, 0.0013], [0.0062, 0.0022], [0.0030, 0.0026], [0.0, 0.0027]], Vector3(0, 0.0222, 0), Vector3.UP, Color(0.72, 0.87, 0.97, 0.45), 32)
	# Aumentos grabados: tres puntos claros en la copa.
	for i in 3:
		k.turn("liso", [[0.0006, 0.0], [0.0, 0.0002]], Vector3((i - 1) * 0.0024, 0.0100, 0.01445), Vector3(0, 0.33, 1), Color(0.92, 0.9, 0.82), 8)


## Limpiador ultrasónico: cuba de acero con agua y cesta, panel con pantalla, botones y mandos.
static func _cleaner(k: ShapeKit) -> void:
	var inox := Color(0.80, 0.81, 0.83)
	for x: float in [-0.066, 0.066]:
		for z: float in [-0.046, 0.046]:
			k.turn("goma", [[0.0, 0.0], [0.006, 0.0], [0.0068, 0.005], [0.0, 0.005]], Vector3(x, 0, z), Vector3.UP, DARK, 12)
	k.rbox("pintura", Vector3(0.158, 0.020, 0.118), Vector3(0, 0.0145, 0), Color(0.13, 0.15, 0.18), 0.004)
	k.rbox("metal", Vector3(0.152, 0.072, 0.112), Vector3(0, 0.0585, 0), inox, 0.004)
	# Borde de la cuba (marco) y, dentro, paredes, agua y cesta.
	for s: float in [-1.0, 1.0]:
		k.rbox("metal", Vector3(0.160, 0.007, 0.014), Vector3(0, 0.0965, s * 0.053), inox.lightened(0.1), 0.002)
		k.rbox("metal", Vector3(0.014, 0.007, 0.094), Vector3(s * 0.073, 0.0965, 0), inox.lightened(0.1), 0.002)
		k.rbox("pintura", Vector3(0.018, 0.010, 0.034), Vector3(s * 0.0745, 0.080, 0), DARK, 0.003)
	k.box("metal", Vector3(0.134, 0.001, 0.094), Vector3(0, 0.0945, 0), Color(0.42, 0.50, 0.56))
	for i in 9:
		k.box("metal", Vector3(0.0012, 0.0012, 0.084), Vector3(-0.056 + i * 0.014, 0.0954, 0), inox)
	for i in 6:
		k.box("metal", Vector3(0.122, 0.0012, 0.0012), Vector3(0, 0.0958, -0.040 + i * 0.016), inox)
	k.box("transparente", Vector3(0.134, 0.0008, 0.094), Vector3(0, 0.0975, 0), Color(0.35, 0.66, 0.86, 0.42))
	for s: float in [-1.0, 1.0]:
		k.rod("metal", [Vector3(s * 0.058, 0.096, -0.018), Vector3(s * 0.058, 0.106, -0.016), Vector3(s * 0.058, 0.109, -0.008),
			Vector3(s * 0.058, 0.109, 0.008), Vector3(s * 0.058, 0.106, 0.016), Vector3(s * 0.058, 0.096, 0.018)], 0.0015, STEEL, 8)
	# Panel frontal.
	k.rbox("pintura", Vector3(0.128, 0.042, 0.004), Vector3(0, 0.058, 0.0565), Color(0.10, 0.12, 0.15), 0.0014)
	k.box("luz", Vector3(0.040, 0.017, 0.0006), Vector3(-0.036, 0.063, 0.0587), Color(0.03, 0.10, 0.10))
	_digits(k, "05:00", Vector3(-0.036, 0.063, 0.0592), 0.0105, Color(0.35, 0.95, 0.85))
	for i in 3:
		var c: Color = [Color(0.2, 0.75, 0.3), Color(0.85, 0.65, 0.15), Color(0.8, 0.2, 0.18)][i]
		k.turn("liso", [[0.0042, 0.0], [0.0042, 0.0012], [0.0034, 0.0020], [0.0, 0.0022]], Vector3(-0.050 + i * 0.014, 0.0455, 0.0585), Vector3.BACK, c, 16)
	for x: float in [0.014, 0.043]:
		for i in 9:
			var a := deg_to_rad(-135.0 + i * 33.75)
			k.box("liso", Vector3(0.0008, 0.0024, 0.0004), Vector3(x + sin(a) * 0.0122, 0.058 + cos(a) * 0.0122, 0.0587), Color(0.85, 0.87, 0.9), Vector3(0, 0, -a))
		k.knurl("goma", 0.0092, 0.0075, Vector3(x, 0.058, 0.0585), Vector3.BACK, Color(0.24, 0.26, 0.29), 20)
		k.box("liso", Vector3(0.0014, 0.0062, 0.0004), Vector3(x, 0.0610, 0.0662), Color(0.95, 0.95, 0.95))
	for i in 5:
		k.rbox("liso", Vector3(0.0006, 0.0025, 0.050), Vector3(0.0762, 0.040 + i * 0.006, 0), Color(0.12, 0.13, 0.15), 0.0002)
	k.rod("goma", [Vector3(-0.055, 0.022, -0.056), Vector3(-0.055, 0.022, -0.066), Vector3(-0.060, 0.006, -0.076), Vector3(-0.085, 0.0032, -0.082), Vector3(-0.130, 0.0032, -0.084)], 0.0026, DARK, 8)


## Pulidora de banco: motor con aletas, base de fundición y dos discos de algodón con su protector.
static func _polisher(k: ShapeKit) -> void:
	var paint := Color(0.13, 0.30, 0.42)
	var y := 0.055
	k.rbox("pintura", Vector3(0.076, 0.012, 0.092), Vector3(0, 0.008, 0), paint.darkened(0.35), 0.003)
	for x: float in [-0.030, 0.030]:
		for z: float in [-0.037, 0.037]:
			k.turn("goma", [[0.0, 0.0], [0.005, 0.0], [0.0055, 0.0025], [0.0, 0.0025]], Vector3(x, 0, z), Vector3.UP, DARK, 10)
			k.screw(0.0032, Vector3(x, 0.014, z), Vector3.UP)
	k.rbox("pintura", Vector3(0.044, 0.024, 0.036), Vector3(0, 0.024, 0), paint, 0.005)
	k.turn("pintura", [[0.0, -0.029], [0.0150, -0.029], [0.0200, -0.026], [0.0215, -0.021], [0.0215, 0.021], [0.0200, 0.026], [0.0150, 0.029], [0.0, 0.029]],
		Vector3(0, y, 0), Vector3.RIGHT, paint, 32)
	for i in 7:
		k.turn("pintura", [[0.0210, 0.0], [0.0232, 0.0006], [0.0232, 0.0018], [0.0210, 0.0024]], Vector3(-0.0162 + i * 0.005, y, 0), Vector3.RIGHT, paint.lightened(0.08), 32)
	for s: float in [-1.0, 1.0]:
		var ax := Vector3.RIGHT * s
		k.turn("metal", [[0.0, 0.0], [0.0042, 0.0], [0.0042, 0.036], [0.0032, 0.0375], [0.0, 0.0375]], Vector3(s * 0.026, y, 0), ax, STEEL, 14)
		# Disco: capas de algodón con el canto redondeado.
		for i in 3:
			k.turn("goma", [[0.0060, 0.0], [0.0262, 0.0], [0.0282, 0.0012], [0.0286, 0.0024], [0.0282, 0.0036], [0.0262, 0.0048], [0.0060, 0.0048]],
				Vector3(s * (0.0385 + i * 0.0043), y, 0), ax, Color(0.93, 0.90, 0.80).darkened(0.05 * (i % 2)), 32)
		k.turn("metal", [[0.0105, 0.0], [0.0105, 0.0012], [0.0, 0.0012]], Vector3(s * 0.0519, y, 0), ax, STEEL, 20)
		k.turn("metal", [[0.0062, 0.0], [0.0062, 0.0042], [0.0050, 0.0052], [0.0, 0.0052]], Vector3(s * 0.0531, y, 0), ax, BRASS, 6)
		# Protector: media cinta por detrás del disco.
		for i in 9:
			var a0 := deg_to_rad(-10.0 + i * 15.0)
			var a1 := deg_to_rad(5.0 + i * 15.0)
			var p := []
			for e in [[a0, -0.009], [a1, -0.009], [a1, 0.009], [a0, 0.009]]:
				p.append(Vector3(s * 0.0452 + e[1], y + sin(e[0]) * 0.0325, -cos(e[0]) * 0.0325))
			var out := Vector3(0, sin((a0 + a1) / 2.0), -cos((a0 + a1) / 2.0))
			k.quad("pintura", p, out, paint.darkened(0.15))
			k.quad("pintura", p.map(func(q: Vector3) -> Vector3: return q - out * 0.0012), -out, paint.darkened(0.5))
	# Interruptor y testigo.
	k.rbox("goma", Vector3(0.022, 0.011, 0.002), Vector3(0, 0.0255, 0.0187), DARK, 0.0008)
	k.rbox("liso", Vector3(0.0085, 0.0075, 0.003), Vector3(-0.004, 0.0255, 0.0197), RED, 0.0008, Vector3(0.18, 0, 0))
	k.turn("luz", [[0.0018, 0.0], [0.0012, 0.0010], [0.0, 0.0012]], Vector3(0.0065, 0.0255, 0.0196), Vector3.BACK, Color(0.35, 0.95, 0.45), 10)
	k.rod("goma", [Vector3(0.012, 0.010, -0.045), Vector3(0.012, 0.009, -0.053), Vector3(0.018, 0.004, -0.064), Vector3(0.050, 0.0028, -0.074), Vector3(0.100, 0.0028, -0.078)], 0.0024, DARK, 8)


## Aceitera: pie torneado de latón con cazoleta de aceite, tapa de vidrio y el lápiz en su agujero.
static func _oiler(k: ShapeKit) -> void:
	k.turn("metal", [[0.0, 0.0], [0.0215, 0.0], [0.0225, 0.0015], [0.0225, 0.0040], [0.0205, 0.0056], [0.0180, 0.0062], [0.0165, 0.0090],
		[0.0165, 0.0130], [0.0185, 0.0152], [0.0185, 0.0172], [0.0130, 0.0178], [0.0122, 0.0140], [0.0, 0.0130]], Vector3.ZERO, Vector3.UP, BRASS, 36)
	k.turn("transparente", [[0.0126, 0.0], [0.0, 0.0002]], Vector3(0, 0.0166, 0), Vector3.UP, Color(0.86, 0.60, 0.12, 0.8), 28)
	# Tapa de vidrio apoyada de lado, con pomo.
	k.xf = Transform3D(Basis(Vector3.BACK, 0.24), Vector3(-0.0060, 0.0192, 0))
	k.turn("transparente", [[0.0124, 0.0], [0.0128, 0.0030], [0.0110, 0.0072], [0.0065, 0.0098], [0.0, 0.0106]], Vector3.ZERO, Vector3.UP, Color(0.78, 0.90, 0.95, 0.30), 28)
	k.turn("metal", [[0.0016, 0.0], [0.0016, 0.0014], [0.0030, 0.0030], [0.0026, 0.0050], [0.0, 0.0058]], Vector3(0, 0.0102, 0), Vector3.UP, BRASS, 16)
	k.xf = Transform3D.IDENTITY
	_pen(k, Transform3D(Basis(Vector3.BACK, -0.32) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0265, 0.0400, 0.004)))


## Lápiz aceitero: mango torneado con anillos, virola y aguja con la punta en pala. Mira a -Z.
static func _pen(k: ShapeKit, at: Transform3D) -> void:
	var blue := Color(0.12, 0.34, 0.62)
	k.xf = at
	k.turn("pintura", [[0.0, 0.0], [0.0022, 0.0], [0.0034, 0.0014], [0.0036, 0.006], [0.0028, 0.020], [0.0027, 0.030], [0.0036, 0.042], [0.0037, 0.050], [0.0028, 0.0545], [0.0, 0.0545]],
		Vector3(0, 0, 0.037), Vector3.FORWARD, blue, 20)
	for i in 4:
		k.turn("metal", [[0.0034, 0.0], [0.0040, 0.0004], [0.0034, 0.0008]], Vector3(0, 0, -0.0035 - i * 0.0021), Vector3.FORWARD, BRASS, 20)
	k.turn("metal", [[0.0026, 0.0], [0.0026, 0.0032], [0.0010, 0.0080], [0.0, 0.0080]], Vector3(0, 0, -0.0172), Vector3.FORWARD, BRASS, 18)
	k.rod("metal", [Vector3(0, 0, -0.024), Vector3(0, 0, -0.0405)], 0.0006, STEEL, 8, 0.0003)
	k.slab("metal", PackedVector2Array([Vector2(-0.0003, 0), Vector2(0.0003, 0), Vector2(0.0009, -0.0016), Vector2(0, -0.0032), Vector2(-0.0009, -0.0016)]), 0.0003, Vector3(0, -0.00015, -0.040), STEEL)
	k.xf = Transform3D.IDENTITY


## Cifras de siete segmentos (y ":") hechas con barritas luminosas, mirando a +Z.
static func _digits(k: ShapeKit, text: String, center: Vector3, h: float, color: Color) -> void:
	const SEG := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg"}
	var w := h * 0.5
	var t := h * 0.12
	var x := center.x - (text.length() - 1) * h * 0.36
	for c in text:
		var o := Vector3(x, center.y, center.z)
		if c == ":":
			for s: float in [-1.0, 1.0]:
				k.box("luz", Vector3(t, t, 0.0002), o + Vector3(0, s * h * 0.2, 0), color)
		else:
			for g in String(SEG.get(c, "")):
				var p: Array = {"a": [0, 0.5, 1], "g": [0, 0, 1], "d": [0, -0.5, 1], "f": [-0.5, 0.25, 0], "b": [0.5, 0.25, 0], "e": [-0.5, -0.25, 0], "c": [0.5, -0.25, 0]}[g]
				k.box("luz", Vector3(w * 0.8, t, 0.0002) if p[2] == 1 else Vector3(t, h * 0.42, 0.0002), o + Vector3(p[0] * w, p[1] * h, 0), color)
		x += h * 0.72


## Herramienta colocada en la mesa: clicable (meta "tool_id").
static func build_prop(id: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("tool_id", id)
	body.add_child(build(id))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = SIZES.get(id, Vector3(0.05, 0.04, 0.11))
	cs.shape = sh
	cs.position = Vector3(0, sh.size.y / 2.0, 0)
	body.add_child(cs)
	return body

