extends RefCounted
## Paredes, suelo, techo y luces del local. Delante, el salón (cada ampliación le añade 5 m de fondo) y
## detrás de él el almacén (izquierda) y la oficina (derecha), que se corren hacia atrás al ampliar.
## La fachada (con la puerta) está en z = 5 y no se mueve.

const Geo = preload("res://scripts/world/geo.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Parts = preload("res://scripts/world/building_parts.gd")
const Decor = preload("res://scripts/core/decor.gd")
const StoreSign = preload("res://scripts/world/store_sign.gd")
const DEPTH_PER_EXPANSION := 5.0
const HOLE_Y := Vector2(0.7, 2.4)  ## alto de los escaparates
const ROOM_DEPTH := 5.0  ## fondo de la oficina y del almacén
const DOOR := Vector2(1.15, 2.15)  ## ancho y alto de sus puertas
const STORE_DOOR_X := -4.875
const OFFICE_DOOR_X := 4.375
## Capas de luz: cada malla admite pocas luces, así que el salón y las habitaciones no se las mezclan.
const ROOM_LAYER := 2
const HALL_LAYER := 4


static func back_z(expansion: int) -> float:
	return -5.0 - DEPTH_PER_EXPANSION * expansion


## Rectángulo interior utilizable (plano XZ).
static func interior(expansion: int) -> Rect2:
	var bz := back_z(expansion) + 0.1
	return Rect2(-5.9, bz, 11.8, 4.9 - bz)


## Interior del almacén y de la oficina (plano XZ).
static func storage(expansion: int) -> Rect2:
	var bz := back_z(expansion)
	return Rect2(-5.9, bz - ROOM_DEPTH + 0.1, 5.8, ROOM_DEPTH - 0.2)


static func office(expansion: int) -> Rect2:
	var bz := back_z(expansion)
	return Rect2(0.1, bz - ROOM_DEPTH + 0.1, 5.8, ROOM_DEPTH - 0.2)


## Lo que ocupan las paredes de dentro (sin los huecos de las puertas).
static func inner_walls(expansion: int) -> Array:
	var bz := back_z(expansion)
	var out: Array = [Rect2(-0.1, bz - ROOM_DEPTH, 0.2, ROOM_DEPTH)]
	var x := -6.0
	for d: float in [STORE_DOOR_X, OFFICE_DOOR_X]:
		out.append(Rect2(x, bz - 0.1, d - DOOR.x / 2.0 - x, 0.2))
		x = d + DOOR.x / 2.0
	out.append(Rect2(x, bz - 0.1, 6.0 - x, 0.2))
	return out


## `design`: estilos elegidos (ver core/decor.gd); lo que falte queda como de fábrica.
static func build(parent: Node, expansion: int, design := {}, store_name := Decor.DEFAULT_NAME) -> Node3D:
	var root := Node3D.new()
	root.name = "Shell"
	parent.add_child(root)
	var bz := back_z(expansion)
	var far := bz - ROOM_DEPTH
	var depth := 5.0 - far
	var cz := (5.0 + far) / 2.0
	# Colisiones: cajas simples. Los escaparates también cortan el paso.
	var solid := [[Vector3(12, 3.2, 0.2), Vector3(0, 1.6, far)], [Vector3(0.2, 3.2, depth), Vector3(-6, 1.6, cz)],
			[Vector3(0.2, 3.2, depth), Vector3(6, 1.6, cz)], [Vector3(5, 3.2, 0.2), Vector3(-3.5, 1.6, 5)],
			[Vector3(5, 3.2, 0.2), Vector3(3.5, 1.6, 5)], [Vector3(2, 0.8, 0.2), Vector3(0, 2.8, 5)],
			[Vector3(12.2, 0.1, depth + 0.2), Vector3(0, 3.25, cz)]]
	for r: Rect2 in inner_walls(expansion):
		solid.append([Vector3(r.size.x, 3.2, r.size.y), Vector3(r.get_center().x, 1.6, r.get_center().y)])
	for x in [STORE_DOOR_X, OFFICE_DOOR_X]:  # dinteles
		solid.append([Vector3(DOOR.x, 3.2 - DOOR.y, 0.2), Vector3(x, (3.2 + DOOR.y) / 2.0, bz)])
	for w in solid:
		var body := StaticBody3D.new()
		body.position = w[1]
		root.add_child(body)
		Geo.box_shape(body, w[0])
		if w[1].y < 3.2:
			body.add_to_group("navmesh")
	_interior(root, bz, Decor.chosen(design, "wall"), Decor.chosen(design, "floor"))
	_rooms(root, bz, Decor.chosen(design, "wall"), Decor.chosen(design, "floor"))
	_corners(root, bz)
	_facade(root, far, Decor.chosen(design, "front"))
	StoreSign.build(root, Decor.chosen(design, "sign")["id"], Decor.sign_color(design), store_name)
	var light := Decor.chosen(design, "light")
	# Luces cada 4 m de fondo, cada una con su plafón
	var lamps := MeshKit.new()
	var z := 2.5
	while z > bz:
		for x in [-3.0, 3.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x, 2.8, z)
			l.omni_range = 6.5
			l.light_energy = light["energy"]
			l.light_color = light["color"]
			l.light_cull_mask = 0xFFFFF & ~ROOM_LAYER
			root.add_child(l)
			lamps.lathe("metal", [[0.24, -0.09], [0.27, -0.08], [0.27, 0.0]], Vector3(x, 3.2, z), Vector3.UP, Color(0.75, 0.62, 0.38), 24)
			lamps.lathe("luz", [[0.0, -0.13], [0.14, -0.12], [0.245, -0.085]], Vector3(x, 3.2, z), Vector3.UP, (light["color"] as Color).lightened(0.4), 24)
		z -= 4.5
	lamps.build(root).name = "Plafones"
	return root


static func _interior(root: Node3D, bz: float, wall_style: Dictionary, floor_style: Dictionary) -> void:
	var k := MeshKit.new()
	var wall: Color = wall_style["color"]
	var mat: String = wall_style["mat"]
	var wood := Color(0.62, 0.42, 0.27)
	var b := bz + 0.1
	var top := 3.2
	k.quad(floor_style["mat"], [Vector3(-6, 0.006, b), Vector3(6, 0.006, b), Vector3(6, 0.006, 5.1), Vector3(-6, 0.006, 5.1)], Vector3.UP, floor_style["color"])
	k.quad("liso", [Vector3(-6, top, b), Vector3(6, top, b), Vector3(6, top, 5), Vector3(-6, top, 5)], Vector3.DOWN, Color(0.98, 0.97, 0.95))
	for e in _back_halves():
		Parts.wall_with_hole(k, mat, e[0], Vector2(0, top), e[1], Vector2(0, DOOR.y), b, Vector3.BACK, wall)
		_door_frame(k, e[1], bz, wood)
	for s in [-1.0, 1.0]:
		k.quad(mat, [Vector3(s * 5.9, 0, b), Vector3(s * 5.9, 0, 4.9), Vector3(s * 5.9, top, 4.9), Vector3(s * 5.9, top, b)], Vector3(-s, 0, 0), wall)
		# Fachada vista desde dentro, con el hueco del escaparate
		var x := Vector2(1.0, 5.9) if s > 0.0 else Vector2(-5.9, -1.0)
		Parts.wall_with_hole(k, mat, x, Vector2(0, top), _hole_x(s), HOLE_Y, 4.9, Vector3.FORWARD, wall)
	k.quad(mat, [Vector3(-1, 2.4, 4.9), Vector3(1, 2.4, 4.9), Vector3(1, top, 4.9), Vector3(-1, top, 4.9)], Vector3.FORWARD, wall)
	# Zócalo de madera y moldura del techo
	var depth := 4.9 - b
	var cz := (4.9 + b) / 2.0
	for m in [["liso", 0.07, 0.14, 0.02, wood], ["liso", 3.14, 0.12, 0.06, Color(0.97, 0.95, 0.91)]]:
		for x: Vector2 in ([Vector2(-5.9, 5.9)] if m[1] > 1.0 else _between_doors()):
			k.box(m[0], Vector3(x.y - x.x, m[2], m[3]), Vector3((x.x + x.y) / 2.0, m[1], b + m[3] / 2.0), m[4], Vector3.ZERO, "z-")
		for s in [-1.0, 1.0]:
			k.box(m[0], Vector3(m[3], m[2], depth), Vector3(s * (5.9 - m[3] / 2.0), m[1], cz), m[4])
			if m[1] < 1.0:  # el zócalo deja libre la puerta
				k.box(m[0], Vector3(4.9, m[2], m[3]), Vector3(s * 3.45, m[1], 4.9 - m[3] / 2.0), m[4], Vector3.ZERO, "z+")
	k.box("liso", Vector3(11.8, 0.12, 0.06), Vector3(0, 3.14, 4.87), Color(0.97, 0.95, 0.91), Vector3.ZERO, "z+")
	var mi := k.build(root)
	mi.name = "Interior"
	mi.layers = HALL_LAYER


## Penumbra de los rincones: franjas que se aclaran al alejarse de cada arista.
static func _corners(root: Node3D, bz: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var far := bz - ROOM_DEPTH + 0.1
	for r: Array in [[Vector2(-5.9, 5.9), Vector2(bz + 0.1, 4.9)], [Vector2(-5.9, -0.1), Vector2(far, bz - 0.1)], [Vector2(0.1, 5.9), Vector2(far, bz - 0.1)]]:
		var lo := Vector3(r[0].x, 0.0, r[1].x)
		var hi := Vector3(r[0].y, 3.2, r[1].y)
		var mid := (lo + hi) / 2.0
		for axis in 3:
			for u in 2:
				for v in 2:
					# La arista paralela a `axis`, y sus dos caras hacia dentro.
					var p := lo
					var a := (axis + 1) % 3
					var b := (axis + 2) % 3
					p[a] = hi[a] if u else lo[a]
					p[b] = hi[b] if v else lo[b]
					var q := p
					q[axis] = hi[axis]
					for face in [a, b]:
						var other: int = b if face == a else a
						var on := Vector3.ZERO  # se separa apenas de la cara
						on[face] = signf(mid[face] - p[face]) * (0.012 if face != 1 or p.y > 1.0 else 0.014)
						var out := Vector3.ZERO
						out[other] = signf(mid[other] - p[other])
						_shade(st, p + on, q + on, out)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -1
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = "Penumbra"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _shade(st: SurfaceTool, p: Vector3, q: Vector3, out: Vector3) -> void:
	const STEPS := [[0.0, 0.22], [0.14, 0.15], [0.4, 0.07], [0.95, 0.0]]
	for i in STEPS.size() - 1:
		var a: Array = STEPS[i]
		var b: Array = STEPS[i + 1]
		for v in [[p, a], [q, a], [q, b], [p, a], [q, b], [p, b]]:
			st.set_color(Color(0.1, 0.07, 0.05, v[1][1]))
			st.add_vertex(v[0] + out * v[1][0])


## Las dos mitades de la pared del fondo: [tramo, hueco de su puerta].
static func _back_halves() -> Array:
	return [[Vector2(-5.9, 0.0), _door_x(STORE_DOOR_X)], [Vector2(0.0, 5.9), _door_x(OFFICE_DOOR_X)]]


static func _door_x(x: float) -> Vector2:
	return Vector2(x - DOOR.x / 2.0, x + DOOR.x / 2.0)


## Tramos de zócalo de la pared del fondo (dejan libres las puertas y su marco).
static func _between_doors() -> Array:
	var a := _door_x(STORE_DOOR_X)
	var b := _door_x(OFFICE_DOOR_X)
	return [Vector2(-5.9, a.x - 0.1), Vector2(a.y + 0.1, b.x - 0.1), Vector2(b.y + 0.1, 5.9)]


static func _door_frame(k: MeshKit, x: Vector2, bz: float, wood: Color) -> void:
	Parts.reveal(k, "liso", x, Vector2(0.0, DOOR.y), bz - 0.1, bz + 0.1, wood)
	for s in [-1.0, 1.0]:  # por los dos lados de la pared
		var z: float = bz + s * 0.115
		k.box("liso", Vector3(DOOR.x + 0.2, 0.1, 0.03), Vector3((x.x + x.y) / 2.0, DOOR.y + 0.05, z), wood)
		for side in [x.x - 0.05, x.y + 0.05]:
			k.box("liso", Vector3(0.1, DOOR.y, 0.03), Vector3(side, DOOR.y / 2.0, z), wood)


## El almacén, de cemento, y la oficina, con las paredes y el piso de la tienda.
static func _rooms(root: Node3D, bz: float, wall_style: Dictionary, floor_style: Dictionary) -> void:
	var top := 3.2
	var a := bz - 0.1
	var b := bz - ROOM_DEPTH + 0.1
	var cream := Color(0.97, 0.95, 0.91)
	for room in [
			{"x": Vector2(-5.9, -0.1), "door": _door_x(STORE_DOOR_X), "wall": ["revoque", Color(0.86, 0.87, 0.86)], "floor": ["cemento", Color(0.6, 0.6, 0.59)],
				"base": Color(0.35, 0.37, 0.4), "light": Color(0.95, 0.98, 1.0)},
			{"x": Vector2(0.1, 5.9), "door": _door_x(OFFICE_DOOR_X), "wall": [wall_style["mat"], wall_style["color"]], "floor": [floor_style["mat"], floor_style["color"]],
				"base": Color(0.62, 0.42, 0.27), "light": Color(1.0, 0.93, 0.82)}]:
		var k := MeshKit.new()
		var x: Vector2 = room["x"]
		var mat: String = room["wall"][0]
		var wall: Color = room["wall"][1]
		var cx := (x.x + x.y) / 2.0
		var cz := (a + b) / 2.0
		k.quad(room["floor"][0], [Vector3(x.x, 0.006, b), Vector3(x.y, 0.006, b), Vector3(x.y, 0.006, bz + 0.1), Vector3(x.x, 0.006, bz + 0.1)], Vector3.UP, room["floor"][1])
		k.quad("liso", [Vector3(x.x, top, b), Vector3(x.y, top, b), Vector3(x.y, top, a), Vector3(x.x, top, a)], Vector3.DOWN, Color(0.98, 0.97, 0.95))
		k.quad(mat, [Vector3(x.x, 0, b), Vector3(x.y, 0, b), Vector3(x.y, top, b), Vector3(x.x, top, b)], Vector3.BACK, wall)
		for s in [0, 1]:
			k.quad(mat, [Vector3(x[s], 0, b), Vector3(x[s], 0, a), Vector3(x[s], top, a), Vector3(x[s], top, b)], Vector3(1 - 2 * s, 0, 0), wall)
		Parts.wall_with_hole(k, mat, x, Vector2(0, top), room["door"], Vector2(0, DOOR.y), a, Vector3.FORWARD, wall)
		for m in [[0.07, 0.14, 0.02, room["base"]], [3.14, 0.12, 0.05, cream]]:
			k.box("liso", Vector3(x.y - x.x, m[1], m[2]), Vector3(cx, m[0], b + m[2] / 2.0), m[3], Vector3.ZERO, "z-")
			for s in [0, 1]:
				k.box("liso", Vector3(m[2], m[1], a - b), Vector3(x[s] + (1 - 2 * s) * m[2] / 2.0, m[0], cz), m[3])
			for e: Vector2 in [Vector2(x.x, room["door"].x - 0.1), Vector2(room["door"].y + 0.1, x.y)]:
				k.box("liso", Vector3(e.y - e.x, m[1], m[2]), Vector3((e.x + e.y) / 2.0, m[0], a - m[2] / 2.0), m[3], Vector3.ZERO, "z+")
		if x.x < 0.0:  # tubos fluorescentes
			for tx in [-1.5, 1.5]:
				k.box("metal", Vector3(1.3, 0.05, 0.16), Vector3(cx + tx, top - 0.03, cz), Color(0.8, 0.81, 0.83))
				k.tube("luz", Vector3(cx + tx - 0.6, top - 0.08, cz), Vector3(cx + tx + 0.6, top - 0.08, cz), 0.025, 0.025, Color(0.97, 0.99, 1.0), 10)
		else:
			k.lathe("metal", [[0.24, -0.09], [0.27, -0.08], [0.27, 0.0]], Vector3(cx, top, cz), Vector3.UP, Color(0.75, 0.62, 0.38), 24)
			k.lathe("luz", [[0.0, -0.13], [0.14, -0.12], [0.245, -0.085]], Vector3(cx, top, cz), Vector3.UP, Color(1.0, 0.97, 0.9), 24)
		var mi := k.build(root)
		mi.name = "Almacen" if x.x < 0.0 else "Oficina"
		mi.layers = ROOM_LAYER
		var l := OmniLight3D.new()
		l.position = Vector3(cx, 2.7, cz)
		l.omni_range = 6.0
		l.light_energy = 1.0
		l.light_color = room["light"]
		l.light_cull_mask = 0xFFFFF & ~HALL_LAYER
		root.add_child(l)


static func _facade(root: Node3D, bz: float, style: Dictionary) -> void:
	var k := MeshKit.new()
	var navy: Color = style["color"]
	var gold := Color(0.85, 0.68, 0.36)
	var cream: Color = style["trim"]
	var brick := Color(0.7, 0.5, 0.42)
	# Laterales y fondo de ladrillo (se ven desde los callejones)
	for s in [-1.0, 1.0]:
		k.quad("ladrillo", [Vector3(s * 6.1, 0, bz - 0.1), Vector3(s * 6.1, 0, 5.1), Vector3(s * 6.1, 4.1, 5.1), Vector3(s * 6.1, 4.1, bz - 0.1)], Vector3(s, 0, 0), brick)
	k.quad("ladrillo", [Vector3(-6.1, 0, bz - 0.1), Vector3(6.1, 0, bz - 0.1), Vector3(6.1, 3.4, bz - 0.1), Vector3(-6.1, 3.4, bz - 0.1)], Vector3.FORWARD, brick)
	for s in [-1.0, 1.0]:
		var hx := _hole_x(s)
		var x := Vector2(1.0, 6.1) if s > 0.0 else Vector2(-6.1, -1.0)
		Parts.wall_with_hole(k, "revoque", x, Vector2(0, 3.3), hx, HOLE_Y, 5.1, Vector3.BACK, navy)
		Parts.reveal(k, "liso", hx, HOLE_Y, 4.9, 5.1, cream)
		k.quad("transparente", [Vector3(hx.x, HOLE_Y.x, 5.03), Vector3(hx.y, HOLE_Y.x, 5.03), Vector3(hx.y, HOLE_Y.y, 5.03), Vector3(hx.x, HOLE_Y.y, 5.03)], Vector3.BACK, Color(0.75, 0.87, 1.0, 0.12))
		var c := (hx.x + hx.y) / 2.0
		for i in 4:
			k.box("metal", Vector3(0.05, HOLE_Y.y - HOLE_Y.x, 0.07), Vector3(lerpf(hx.x + 0.025, hx.y - 0.025, i / 3.0), (HOLE_Y.x + HOLE_Y.y) / 2.0, 5.03), gold, Vector3.ZERO, "y-y+")
		for y in [HOLE_Y.x, HOLE_Y.y]:
			k.box("metal", Vector3(3.15, 0.05, 0.07), Vector3(c, y, 5.03), gold)
			k.box("liso", Vector3(3.39, 0.1, 0.1), Vector3(c, y + (0.08 if y > 1.5 else -0.08), 5.12), cream, Vector3.ZERO, "z-")
		for side: float in [hx.x, hx.y]:
			k.box("liso", Vector3(0.1, 1.96, 0.1), Vector3(side + (0.07 if side > c else -0.07), (HOLE_Y.x + HOLE_Y.y) / 2.0, 5.12), cream, Vector3.ZERO, "z-")
		for i in 3:  # cuarterones bajo el escaparate
			k.box("liso", Vector3(0.95, 0.36, 0.03), Vector3(c + (i - 1) * 1.05, 0.36, 5.11), navy.lightened(0.1), Vector3.ZERO, "z-")
		for px in [5.9]:  # pilastras de las esquinas (junto a la puerta estorbarían a las hojas)
			k.box("liso", Vector3(0.28, 2.95, 0.1), Vector3(s * px, 1.475, 5.14), navy.lightened(0.05), Vector3.ZERO, "z-y-")
			k.box("liso", Vector3(0.36, 0.2, 0.16), Vector3(s * px, 0.1, 5.16), cream, Vector3.ZERO, "z-y-")
	k.quad("revoque", [Vector3(-1, 2.4, 5.1), Vector3(1, 2.4, 5.1), Vector3(1, 3.3, 5.1), Vector3(-1, 3.3, 5.1)], Vector3.BACK, navy)
	Parts.reveal(k, "liso", Vector2(-1, 1), Vector2(0.0, 2.4), 4.9, 5.1, cream)
	# Frente del cartel, cornisa y toldo
	k.box("revoque", Vector3(12.2, 0.95, 0.2), Vector3(0, 3.72, 5.0), navy)
	k.box("metal", Vector3(6.4, 0.04, 0.06), Vector3(0, 3.98, 5.12), gold)
	k.box("metal", Vector3(6.4, 0.04, 0.06), Vector3(0, 3.42, 5.12), gold)
	k.box("liso", Vector3(12.5, 0.14, 0.4), Vector3(0, 4.22, 5.02), cream)
	k.box("liso", Vector3(12.36, 0.1, 0.3), Vector3(0, 4.12, 5.02), cream.darkened(0.08))
	Parts.awning(k, Vector3(0, 3.3, 5.12), 12.3, 1.15, 0.42, style["awning"], cream)
	k.build(root).name = "Fachada"


static func _hole_x(side: float) -> Vector2:
	return Vector2(2.15, 5.3) if side > 0.0 else Vector2(-5.3, -2.15)
