class_name QuartzBuilder
extends RefCounted
## Lo que un reloj de cuarzo tiene en lugar de muelle, escape y volante: la pila, el motor paso a
## paso y el circuito con su bobina. Mismos sitios y misma orientación que en CalibreBuilder (la
## cara buena mira hacia abajo, al fondo); la platina, las ruedas y los puentes son los suyos.

const B := preload("res://workshop/part_builder.gd")
const C := preload("res://workshop/calibre_builder.gd")
const COPPER := Color(0.78, 0.36, 0.16)
const BOARD := Color(0.03, 0.24, 0.13)
const DARK := Color(0.05, 0.05, 0.06)


static func build(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	match part.def.category:
		PartDef.Category.BARREL: _battery(n, part)
		PartDef.Category.ESCAPEMENT: _motor(n, part)
		PartDef.Category.BALANCE: _circuit(n, part, look)


## La pila de botón: asoma por la ventana del puente.
static func _battery(n: PartNode, part: PartInstance) -> void:
	var can := B._st()
	B._lathe(can, B._v2([0.0041, 0.0, 0.0041, 0.0021, 0.0039, 0.0023, 0.0036, 0.0023, 0.0035, 0.0022, 0.0, 0.0022]), 56, C._down(0.0))
	var m := C._color(part, null, 1.0, 0.16)
	B._grain(m, "brushed", 260.0, 0.25)
	n.add_mesh(can.commit(), m)
	var plus := B._st()
	for turn: float in [0.0, PI / 2.0]:
		B._box(plus, Vector3(0.0014, 0.00004, 0.00030), Transform3D(Basis(Vector3.UP, turn), Vector3(0, -0.00222, -0.0017)))
	n.add_mesh(plus.commit(), C._color(part, DARK, 0.2, 0.5))
	B._label(n, "1,55 V", Vector3(0, -0.00224, 0.0003), B._down_basis(), 0.0012, DARK, true)
	B._label(n, "SR626", Vector3(0, -0.00224, 0.0019), B._down_basis(), 0.0008, DARK, true)
	n.add_cylinder_collider(0.0041, 0.0023, Vector3(0, -0.00115, 0))


## Motor paso a paso: con cada pulso del circuito el imán, de seis polos, gira un sexto de vuelta
## entre las dos zapatas del estátor. Su piñón de ocho dientes mueve la cuarta rueda.
static func _motor(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var steel := B._st()
	# Dos zapatas con el hueco redondo del imán en medio.
	for s: float in [-1.0, 1.0]:
		var poly := PackedVector2Array()
		for i in 13:
			poly.append(Vector2.from_angle(deg_to_rad(lerpf(-78.0, 78.0, i / 12.0)) + (0.0 if s > 0 else PI)) * 0.0020)
		poly.append(Vector2(s * 0.0047, s * 0.0014))
		poly.append(Vector2(s * 0.0047, -s * 0.0014))
		B._bevel(steel, poly, 0.0004, 0.00010, C._down(-0.0009))
	n.add_mesh(steel.commit(), C._color(part, B.STEEL, 1.0, 0.24))
	# El imán, mitad de cada color, y el piñón que empuja las ruedas.
	for e in [[0, Color(0.72, 0.08, 0.07)], [1, Color(0.10, 0.20, 0.62)]]:
		var poles := B._st()
		for k in 3:
			var poly := PackedVector2Array([Vector2.ZERO])
			for i in 7:
				poly.append(Vector2.from_angle((k * 2 + e[0] + i / 6.0) * PI / 3.0) * 0.0016)
			B._bevel(poles, poly, 0.0006, 0.00005, C._down(-0.0009))
		moving.append([n.add_mesh(poles.commit(), C._color(part, e[1], 0.3, 0.3)), WatchHands.MOTOR, 0.0])
	var pinion := B._st()
	C._gear(pinion, Vector2.ZERO, -0.00046, 0.000418, GearTrain.PINION[4], 0.00028, C._mesh_phase(0.0, GearTrain.TEETH[3], (C.ESCAPE - C.FOURTH).angle(), GearTrain.PINION[4]))
	B._cyl(pinion, 0.0002, 0.0014, B._xf(Vector3(0, -0.0009, 0)), 14)
	moving.append([n.add_mesh(pinion.commit(), C._color(part, C.GEAR, 1.0, 0.15)), WatchHands.MOTOR, 0.0])
	var screws := B._st()
	var slots := B._st()
	for s: float in [-1.0, 1.0]:
		C._screw(screws, slots, Vector2(s * 0.0036, 0.0), -0.0013, 0.0007)
	n.add_mesh(screws.commit(), C._color(part, C.BLUED))
	n.add_mesh(slots.commit(), C._color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	n.add_cylinder_collider(0.0046, 0.0010, Vector3(0, -0.0011, 0))


## Circuito impreso: ocupa la mitad de arriba de la platina, con hueco para el motor. Lleva la bobina
## de cobre, el cristal de cuarzo en su cápsula, el chip y las pistas doradas.
static func _circuit(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	# Todo se escribe en coordenadas de la platina y se lleva al centro de la pieza.
	var o := -C.BALANCE
	var shape := PackedVector2Array([Vector2.ZERO])
	for i in 41:
		shape.append(Vector2.from_angle(deg_to_rad(lerpf(193.0, 319.0, i / 40.0))) * 0.0150)
	for hole: PackedVector2Array in [B._circle(Vector2.ZERO, 0.0046, 40), B._circle(C.FOURTH, 0.0047, 40),
			B._v2([-0.0018, -0.0020, 0.0088, -0.0020, 0.0088, -0.0090, 0.0080, -0.0098, -0.0010, -0.0098, -0.0018, -0.0090])]:
		shape = Geometry2D.clip_polygons(shape, hole)[0]
	var board := B._st()
	B._bevel(board, Transform2D(0.0, o) * shape, 0.0004, 0.00008, C._down(0.0))
	n.add_mesh(board.commit(), C._color(part, BOARD, 0.0, 0.35))
	# Pistas: arcos que siguen el borde y bajan a la bobina, al motor y a la pila.
	var tracks := B._st()
	for t in [[0.0123, 198.0, 262.0], [0.0117, 203.0, 256.0], [0.0111, 208.0, 250.0], [0.0123, 278.0, 312.0], [0.0117, 283.0, 309.0]]:
		var path: Array = []
		for i in 13:
			path.append(Vector2.from_angle(deg_to_rad(lerpf(t[1], t[2], i / 12.0))) * t[0] + o)
		_track(tracks, path)
	for path in [[Vector2(-0.0132, -0.0040), Vector2(-0.0112, -0.0042), Vector2(-0.0100, -0.0036), Vector2(-0.0062, -0.0036)], [Vector2(-0.0046, -0.0101), Vector2(-0.0034, -0.0088), Vector2(-0.0034, -0.0058)]]:
		_track(tracks, path.map(func(q: Vector2) -> Vector2: return q + o))
	for q: Vector2 in [Vector2(-0.0062, -0.0036), Vector2(-0.0034, -0.0058), Vector2(-0.0034, -0.0076)]:
		B._cyl(tracks, 0.00042, 0.00006, B._xf(Vector3(q.x + o.x, -0.00041, q.y + o.y)), 16)
	for k in 6:  # contactos de prueba
		var q := Vector2.from_angle(deg_to_rad(286.0 + k * 4.4)) * 0.0133 + o
		B._cyl(tracks, 0.00034, 0.00006, B._xf(Vector3(q.x, -0.00041, q.y)), 14)
	n.add_mesh(tracks.commit(), C._color(part, C.GEAR, 1.0, 0.2))
	# Bobina: un carrete acostado con el alambre vuelta a vuelta.
	var lie := Basis(Vector3.UP, 0.72) * Basis(Vector3.BACK, PI / 2.0)
	var at := Vector2(-0.0077, -0.0070) + o
	var coil := Vector3(at.x, -0.0014, at.y)
	var wire := B._st()
	var prof := PackedVector2Array()
	for k in 49:
		prof.append(Vector2(0.00116 if k % 2 else 0.00134, lerpf(-0.0030, 0.0030, k / 48.0)))
	B._lathe(wire, prof, 18, Transform3D(lie, coil))
	n.add_mesh(wire.commit(), C._color(part, COPPER, 0.75, 0.3))
	var dark := B._st()
	for s: float in [-1.0, 1.0]:
		B._cyl(dark, 0.00155, 0.0005, Transform3D(lie, coil + lie * Vector3(0, s * 0.0032, 0)), 24)
	# El chip, con sus patitas, y dos componentes chicos.
	var legs := B._st()
	var chip := Transform3D(Basis(Vector3.UP, 0.16), Vector3(-0.0016 + o.x, 0.0, -0.0115 + o.y))
	B._bevel(dark, B._v2([-0.0013, -0.0010, 0.0013, -0.0010, 0.0013, 0.0010, -0.0013, 0.0010]), 0.0007, 0.00012, chip * C._down(-0.0004))
	for k in 5:
		for s: float in [-1.0, 1.0]:
			B._box(legs, Vector3(0.00022, 0.0002, 0.0007), chip * B._xf(Vector3(-0.0010 + k * 0.0005, -0.0005, s * 0.0012)))
	for e in [[Vector2(0.0098, -0.0082), 0.8], [Vector2(-0.0128, -0.0058), 0.35]]:
		var xf := Transform3D(Basis(Vector3.UP, e[1]), Vector3(e[0].x + o.x, -0.00065, e[0].y + o.y))
		B._box(dark, Vector3(0.0009, 0.0005, 0.0007), xf)
		B._box(legs, Vector3(0.0014, 0.00042, 0.00062), xf)
	n.add_mesh(dark.commit(), C._color(part, DARK, 0.1, 0.35))
	# El cristal: una cápsula de metal que vibra 32 768 veces por segundo.
	var tilt := Basis(Vector3.UP, -0.32) * Basis(Vector3.BACK, PI / 2.0)
	B._lathe(legs, B._v2([0.0, -0.0019, 0.0007, -0.0019, 0.0008, -0.0017, 0.0008, 0.0017, 0.0007, 0.0019, 0.0, 0.0019]), 20, Transform3D(tilt, Vector3(0.0036 + o.x, -0.0011, -0.0114 + o.y)))
	n.add_mesh(legs.commit(), C._color(part, B.STEEL, 1.0, 0.14))
	var screws := B._st()
	var slots := B._st()
	for q: Vector2 in [Vector2.from_angle(deg_to_rad(197.0)) * 0.0139, Vector2.from_angle(deg_to_rad(314.0)) * 0.0139]:
		C._screw(screws, slots, q + o, -0.0004, 0.0007)
	n.add_mesh(screws.commit(), C._color(part, C.BLUED))
	n.add_mesh(slots.commit(), C._color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	C._arc_text(n, String(look["brand"]) + " QUARTZ", 0.0141, -0.00045, 0.02, 0.0012, Color(0.93, 0.95, 0.9))
	for l in n.get_children():
		if l is Label3D:
			l.position += Vector3(o.x, 0, o.y)
	n.add_cylinder_collider(0.0049, 0.0021, Vector3(0, -0.00105, 0))
	n.add_box_collider(Vector3(0.0170, 0.0010, 0.0040), Vector3(0.0010 + o.x, -0.0005, -0.0122 + o.y))


## Pista dorada: una cinta plana que mira al fondo.
static func _track(st: SurfaceTool, path: Array) -> void:
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var s := (b - a).normalized().orthogonal() * 0.0001
		var y := -0.00043
		B._quad(st, Vector3(a.x - s.x, y, a.y - s.y), Vector3(b.x - s.x, y, b.y - s.y), Vector3(b.x + s.x, y, b.y + s.y), Vector3(a.x + s.x, y, a.y + s.y), Vector3.DOWN)
