extends RefCounted
## Barrio alrededor de la tienda: acera, calle, casas, tiendas vecinas, árboles y farolas.
## Todo el suelo transitable está a y = 0 (sin escalones). La calle va a lo largo de X.
## Cada objeto es una sola malla (ver mesh_kit.gd); las colisiones son cajas simples aparte.

const Geo = preload("res://scripts/world/geo.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Parts = preload("res://scripts/world/building_parts.gd")

const SIDEWALK_Z := Vector2(5.0, 8.6)  ## acera de la tienda
const ROAD_Z := Vector2(8.6, 15.4)
const LANE_Z := 10.6  ## carril del camión
const WALK_Z := 7.6  ## por donde caminan los peatones
const DELIVERY_RECT := Rect2(-5.3, 5.25, 3.4, 1.6)  ## zona de entrega en la acera

const IRON := Color(0.1, 0.12, 0.13)
const STONE := Color(0.8, 0.78, 0.74)


static func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Neighborhood"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # siempre el mismo barrio
	var ground := _collider(root, Vector3(200, 0.2, 200), Vector3(0, -0.1, 0))
	ground.add_to_group("navmesh")
	_ground(root)
	# Casas al otro lado de la calle, mirando hacia la tienda
	var walls := [Color(0.93, 0.83, 0.66), Color(0.74, 0.84, 0.88), Color(0.95, 0.91, 0.85), Color(0.88, 0.7, 0.62), Color(0.84, 0.87, 0.74)]
	var roofs := [Color(0.72, 0.36, 0.27), Color(0.42, 0.44, 0.48), Color(0.62, 0.42, 0.32)]
	var accents := [Color(0.16, 0.34, 0.3), Color(0.55, 0.16, 0.14), Color(0.18, 0.28, 0.45), Color(0.4, 0.26, 0.15)]
	var i := 0
	for x in range(-42, 43, 12):
		_house(root, Vector3(x, 0, 24.5), walls[i % 5], roofs[i % 3], accents[i % 4], i % 2 == 1, rng)
		i += 1
	# Tiendas vecinas a ambos lados (entre ellas y la nuestra queda el terreno para ampliar: ver store_shell.gd)
	_shop(root, Vector3(-15.0, 0, -5.0), Vector3(10, 5.5, 20), Color(0.8, 0.45, 0.34), Color(0.7, 0.16, 0.15), "PANADERÍA", rng)
	_shop(root, Vector3(15.0, 0, -5.0), Vector3(10, 4.5, 20), Color(0.86, 0.8, 0.7), Color(0.16, 0.45, 0.28), "FLORERÍA", rng)
	_shop(root, Vector3(-29.0, 0, -5.0), Vector3(14, 7.0, 20), Color(0.66, 0.6, 0.6), Color(0.2, 0.26, 0.55), "LIBROS", rng)
	_shop(root, Vector3(29.0, 0, -5.0), Vector3(14, 6.0, 20), Color(0.84, 0.62, 0.42), Color(0.62, 0.42, 0.12), "ALMACÉN", rng)
	# Árboles y farolas en el borde de la acera
	var trunk := _trunk_mesh(rng)
	var crowns := [_crown_mesh(rng, Color(0.38, 0.56, 0.24)), _crown_mesh(rng, Color(0.46, 0.6, 0.24))]
	i = 0
	for x in [-34.0, -22.0, -12.0, 12.0, 22.0, 34.0]:
		_tree(root, Vector3(x, 0, 8.25), trunk, crowns[i % 2], i * 1.7)
		i += 1
	var lamp := _lamp_mesh()
	for x in [-28.0, -8.0, 8.0, 28.0]:
		_collider(root, Vector3(0.12, 4.0, 0.12), Vector3(x, 2.0, 8.3))
		_mesh(root, lamp, Vector3(x, 0, 8.3))


## Cuerpo invisible con forma de caja.
static func _collider(parent: Node, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	Geo.box_shape(body, size)
	return body


static func _mesh(parent: Node, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _flat(k: MeshKit, id: String, r: Rect2, y: float, color: Color) -> void:
	k.quad(id, [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)], Vector3.UP, color)


static func _ground(root: Node3D) -> void:
	var k := MeshKit.new()
	_flat(k, "pasto", Rect2(-100, -100, 200, 200), 0.0, Color(0.42, 0.56, 0.3))
	_flat(k, "baldosas", Rect2(-60, SIDEWALK_Z.x, 120, SIDEWALK_Z.y - SIDEWALK_Z.x), 0.006, Color(0.86, 0.84, 0.8))
	_flat(k, "baldosas", Rect2(-60, ROAD_Z.y, 120, 3.0), 0.006, Color(0.86, 0.84, 0.8))
	_flat(k, "asfalto", Rect2(-100, ROAD_Z.x, 200, ROAD_Z.y - ROAD_Z.x), 0.004, Color(0.36, 0.37, 0.4))
	# Cordón de granito, en tramos
	for z in [ROAD_Z.x, ROAD_Z.y]:
		for x in range(-60, 60, 2):
			_flat(k, "revoque", Rect2(x + 0.01, z - 0.12, 1.98, 0.24), 0.011, STONE.darkened(0.05 * (absi(x / 2) % 3)))
	# Pintura: línea central y senda peatonal frente a la tienda
	var paint := Color(0.92, 0.9, 0.82)
	var mid := (ROAD_Z.x + ROAD_Z.y) / 2
	for i in range(-20, 21):
		if absi(i) > 0:
			_flat(k, "asfalto", Rect2(i * 5.0 - 1.1, mid - 0.07, 2.2, 0.14), 0.01, Color(1.0, 0.9, 0.5).lightened(0.2))
	for i in 7:
		_flat(k, "asfalto", Rect2(-1.6, ROAD_Z.x + 0.35 + i * 0.93, 3.2, 0.5), 0.01, paint.lightened(0.5))
	# Tapas de alcantarilla
	for x in [-9.0, 17.0]:
		k.lathe("metal", [[0.38, 0.0], [0.36, 0.012], [0.3, 0.012], [0.28, 0.008], [0.0, 0.008]], Vector3(x, 0.002, 12.6), Vector3.UP, Color(0.3, 0.3, 0.31), 24)
	# Zona de entrega: borde amarillo y rayas, a la izquierda de la puerta
	var dr := DELIVERY_RECT
	var yellow := Color(0.95, 0.74, 0.1)
	for e in [Rect2(dr.position, Vector2(dr.size.x, 0.1)), Rect2(dr.position.x, dr.end.y - 0.1, dr.size.x, 0.1),
			Rect2(dr.position, Vector2(0.1, dr.size.y)), Rect2(dr.end.x - 0.1, dr.position.y, 0.1, dr.size.y)]:
		_flat(k, "revoque", e, 0.014, yellow)
	var area := PackedVector2Array([dr.position, Vector2(dr.end.x, dr.position.y), dr.end, Vector2(dr.position.x, dr.end.y)])
	var x := dr.position.x - dr.size.y
	while x < dr.end.x:
		var band := PackedVector2Array([Vector2(x, dr.end.y), Vector2(x + 0.14, dr.end.y), Vector2(x + 0.14 + dr.size.y, dr.position.y), Vector2(x + dr.size.y, dr.position.y)])
		for poly in Geometry2D.intersect_polygons(area, band):
			for j in range(1, poly.size() - 1):
				k.tri("revoque", Vector3(poly[0].x, 0.012, poly[0].y), Vector3(poly[j].x, 0.012, poly[j].y), Vector3(poly[j + 1].x, 0.012, poly[j + 1].y), Vector3.UP, yellow)
		x += 0.5
	var mi := k.build(root)
	mi.name = "Suelo"
	mi.layers = 8  # STREET_LAYER de store_shell.gd


## Casa de dos plantas (9 x 5 x 7 m más el tejado). `hip`: tejado a cuatro aguas.
static func _house(root: Node3D, pos: Vector3, wall: Color, roof: Color, accent: Color, hip: bool, rng: RandomNumberGenerator) -> void:
	_collider(root, Vector3(9, 5, 7), pos + Vector3(0, 2.5, 0))
	var k := MeshKit.new()
	k.xf = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)  # se dibuja mirando a +Z y se gira
	var w := Parts.WHITE
	k.box("ladrillo", Vector3(9.12, 0.6, 7.12), Vector3(0, 0.3, 0), Color(0.72, 0.5, 0.42), Vector3.ZERO, "y-")
	k.box("revoque", Vector3(9, 4.4, 7), Vector3(0, 2.8, 0), wall, Vector3.ZERO, "y-y+")
	k.box("liso", Vector3(9.1, 0.14, 7.1), Vector3(0, 2.75, 0), w)
	for sx in [-1.0, 1.0]:
		for y in range(0, 11):  # piedras de esquina alternadas
			k.box("revoque", Vector3(0.5 if y % 2 == 0 else 0.34, 0.36, 0.1), Vector3(sx * (4.54 - (0.25 if y % 2 == 0 else 0.17)), 0.8 + y * 0.4, 3.5), w, Vector3.ZERO, "z-")
	# Tejado
	var e := Vector2(4.95, 3.95)  # alero
	var y0 := 4.88
	var top := 7.15
	var c := [Vector3(-e.x, y0, e.y), Vector3(e.x, y0, e.y), Vector3(e.x, y0, -e.y), Vector3(-e.x, y0, -e.y)]
	k.quad("liso", c, Vector3.DOWN, w.darkened(0.12))
	if hip:
		var r0 := Vector3(-1.6, top, 0)
		var r1 := Vector3(1.6, top, 0)
		k.quad("tejas", [c[0], c[1], r1, r0], Vector3(0, e.y, top - y0), roof)
		k.quad("tejas", [c[2], c[3], r0, r1], Vector3(0, e.y, y0 - top), roof)
		k.tri("tejas", c[1], c[2], r1, Vector3(top - y0, e.x - 1.6, 0), roof)
		k.tri("tejas", c[3], c[0], r0, Vector3(y0 - top, e.x - 1.6, 0), roof)
		for q in [[r0, r1], [c[0], r0], [c[3], r0], [c[1], r1], [c[2], r1]]:
			k.tube("tejas", q[0], q[1], 0.09, 0.09, roof.lightened(0.08), 6, false)
	else:
		var f := Vector3(0, top, e.y)
		var b := Vector3(0, top, -e.y)
		k.quad("tejas", [c[1], c[2], b, f], Vector3(top - y0, e.x, 0), roof)
		k.quad("tejas", [c[3], c[0], f, b], Vector3(y0 - top, e.x, 0), roof)
		k.tube("tejas", f, b, 0.1, 0.1, roof.lightened(0.08), 6)
		k.tri("revoque", Vector3(-4.6, 4.95, 3.5), Vector3(4.6, 4.95, 3.5), Vector3(0, top - 0.1, 3.5), Vector3.BACK, wall)
		k.tri("revoque", Vector3(-4.6, 4.95, -3.5), Vector3(4.6, 4.95, -3.5), Vector3(0, top - 0.1, -3.5), Vector3.FORWARD, wall)
		var slope := atan2(top - y0, e.x)
		var l := Vector2(e.x, top - y0).length()
		for sx in [-1.0, 1.0]:  # tablas del frente del tejado
			k.box("liso", Vector3(l, 0.2, 0.06), Vector3(sx * e.x / 2.0, (y0 + top) / 2.0 - 0.06, e.y), w, Vector3(0, 0, -sx * slope))
		k.lathe("liso", [[0.42, 0.0], [0.42, 0.05], [0.32, 0.05]], Vector3(0, 5.75, 3.5), Vector3.BACK, w, 20)
		k.lathe("vidrio", [[0.33, 0.0], [0.33, 0.02], [0.0, 0.02]], Vector3(0, 5.75, 3.5), Vector3.BACK, Parts.DARK_GLASS, 20)
	for z in [e.y, -e.y] if hip else []:
		k.tube("metal", Vector3(-e.x, y0, z), Vector3(e.x, y0, z), 0.07, 0.07, w.darkened(0.2), 6)
	k.tube("metal", Vector3(4.42, 0.1, 3.62), Vector3(4.42, 4.9, 3.62), 0.045, 0.045, w.darkened(0.2), 6, false)
	# Chimenea
	k.box("ladrillo", Vector3(0.7, 2.0, 0.6), Vector3(2.6, 6.7, -1.0), Color(0.72, 0.45, 0.37), Vector3.ZERO, "y-")
	k.box("revoque", Vector3(0.86, 0.14, 0.76), Vector3(2.6, 7.74, -1.0), STONE)
	k.lathe("liso", [[0.13, 0.0], [0.11, 0.35], [0.0, 0.35]], Vector3(2.6, 7.8, -1.0), Vector3.UP, Color(0.6, 0.35, 0.28), 10)
	# Entrada con dos escalones y alero
	Parts.door(k, Vector3(0, 0.3, 3.5), Vector2(1.05, 2.1), accent)
	k.box("revoque", Vector3(2.0, 0.3, 0.7), Vector3(0, 0.15, 3.85), STONE, Vector3.ZERO, "y-z-")
	k.box("revoque", Vector3(2.4, 0.15, 0.4), Vector3(0, 0.075, 4.4), STONE, Vector3.ZERO, "y-z-")
	k.quad("tejas", [Vector3(-1.2, 3.05, 3.5), Vector3(1.2, 3.05, 3.5), Vector3(1.3, 2.72, 4.35), Vector3(-1.3, 2.72, 4.35)], Vector3(0, 0.85, 0.33), roof)
	k.quad("liso", [Vector3(-1.2, 2.7, 3.5), Vector3(1.2, 2.7, 3.5), Vector3(1.3, 2.7, 4.35), Vector3(-1.3, 2.7, 4.35)], Vector3.DOWN, w)
	k.box("liso", Vector3(2.62, 0.12, 0.05), Vector3(0, 2.7, 4.35), w)
	for sx in [-1.0, 1.0]:
		k.tube("liso", Vector3(sx * 1.1, 0.0, 4.2), Vector3(sx * 1.1, 2.7, 4.2), 0.07, 0.06, w, 10, false)
	# Ventanas
	for wx in [-2.8, 2.8]:
		Parts.window(k, Vector3(wx, 1.65, 3.52), Vector2(1.3, 1.25), w, accent)
		Parts.window(k, Vector3(wx, 3.85, 3.52), Vector2(1.2, 1.15), w, accent)
	Parts.window(k, Vector3(0, 3.9, 3.52), Vector2(0.8, 1.0), w)
	# Camino, jardineras y setos
	_flat(k, "baldosas", Rect2(-0.65, 4.55, 1.3, 1.55), 0.012, Color(0.85, 0.8, 0.72))
	for sx in [-1.0, 1.0]:
		k.foliage(Vector3(sx * 2.8, 0.42, 5.75), Vector3(1.75, 0.5, 0.42), 34, 0.62, Color(0.3, 0.48, 0.22), rng)
		k.foliage(Vector3(sx * 2.8, 0.4, 3.95), Vector3(1.0, 0.38, 0.3), 14, 0.5, Color(0.36, 0.52, 0.24), rng)
		for j in 7:
			k.lathe("liso", [[0.05, 0.0], [0.05, 0.02], [0.0, 0.05]], Vector3(sx * 2.8 + (j - 3) * 0.27, 0.72 + rng.randf() * 0.1, 4.12 + rng.randf() * 0.1), Vector3(0, 0.6, 0.8), accent.lightened(0.45) if j % 2 else Color(0.95, 0.85, 0.4), 6)
	k.build(root, pos)


## Negocio vecino con vidriera de verdad (hueco, estantes y mercadería), toldo y cartel.
static func _shop(root: Node3D, pos: Vector3, size: Vector3, wall: Color, awning: Color, title: String, rng: RandomNumberGenerator) -> void:
	_collider(root, size, pos + Vector3(0, size.y / 2, 0))
	var k := MeshKit.new()
	var h := size / 2.0
	var w := Parts.WHITE
	var f := h.z
	k.box("ladrillo", size, Vector3(0, h.y, 0), wall, Vector3.ZERO, "y-z+")
	var hx := Vector2(-h.x + 0.9, h.x - 2.6)
	var hy := Vector2(0.55, 2.55)
	Parts.wall_with_hole(k, "ladrillo", Vector2(-h.x, h.x), Vector2(0, size.y), hx, hy, f, Vector3.BACK, wall)
	# Interior de la vidriera
	Parts.reveal(k, "tablas", hx, hy, f - 0.7, f, Color(0.75, 0.58, 0.42))
	k.quad("liso", [Vector3(hx.x, hy.x, f - 0.7), Vector3(hx.y, hy.x, f - 0.7), Vector3(hx.y, hy.y, f - 0.7), Vector3(hx.x, hy.y, f - 0.7)], Vector3.BACK, Color(0.86, 0.74, 0.55))
	k.box("tablas", Vector3(hx.y - hx.x, 0.04, 0.3), Vector3((hx.x + hx.y) / 2.0, 1.55, f - 0.54), Color(0.7, 0.5, 0.34), Vector3.ZERO, "z-x-x+")
	_goods(k, title, hx, [hy.x, 1.57], f, rng)
	k.quad("transparente", [Vector3(hx.x, hy.x, f - 0.04), Vector3(hx.y, hy.x, f - 0.04), Vector3(hx.y, hy.y, f - 0.04), Vector3(hx.x, hy.y, f - 0.04)], Vector3.BACK, Color(0.7, 0.82, 0.9, 0.16))
	# Marco de la vidriera, zócalo y puerta
	var trim := awning.darkened(0.25)
	var n := int(round((hx.y - hx.x) / 2.0))
	for i in n + 1:
		k.box("liso", Vector3(0.09, hy.y - hy.x, 0.1), Vector3(lerpf(hx.x, hx.y, float(i) / n), (hy.x + hy.y) / 2.0, f), trim, Vector3.ZERO, "y-y+")
	for y in [hy.x, hy.y]:
		k.box("liso", Vector3(hx.y - hx.x + 0.2, 0.12, 0.16), Vector3((hx.x + hx.y) / 2.0, y, f + 0.03), trim, Vector3.ZERO, "z-")
	k.box("liso", Vector3(hx.y - hx.x + 0.1, 0.46, 0.05), Vector3((hx.x + hx.y) / 2.0, 0.25, f + 0.02), trim, Vector3.ZERO, "z-y-")
	Parts.door(k, Vector3(h.x - 1.5, 0, f + 0.02), Vector2(1.1, 2.3), trim, true)
	# Pilares, cartel, cornisa y toldo
	for sx in [-1.0, 1.0]:
		k.box("revoque", Vector3(0.45, size.y, 0.14), Vector3(sx * (h.x - 0.22), h.y, f + 0.05), w.darkened(0.05), Vector3.ZERO, "z-y-")
	k.box("liso", Vector3(size.x - 1.0, 0.62, 0.12), Vector3(0, 3.42, f + 0.05), trim, Vector3.ZERO, "z-")
	k.box("metal", Vector3(size.x - 0.94, 0.04, 0.15), Vector3(0, 3.74, f + 0.05), Color(0.85, 0.7, 0.4), Vector3.ZERO, "z-")
	k.box("revoque", Vector3(size.x + 0.2, 0.18, 0.4), Vector3(0, size.y - 0.12, f + 0.05), w)
	k.box("revoque", Vector3(size.x + 0.4, 0.12, 0.55), Vector3(0, size.y + 0.02, f + 0.08), w)
	Parts.awning(k, Vector3(0, 3.1, f + 0.08), size.x - 1.0, 1.1, 0.35, awning, w)
	if size.y >= 5.4:
		var cols := int(size.x / 2.6)
		for i in cols:
			Parts.window(k, Vector3((i - (cols - 1) / 2.0) * 2.5, (3.75 + size.y - 0.25) / 2.0, f + 0.02), Vector2(1.1, minf(1.7, size.y - 4.6)), w)
	var front := k.build(root, pos)
	front.name = title.capitalize()
	front.add_to_group("beside_store")
	var l := Geo.label(root, title, pos + Vector3(0, 3.42, f + 0.12), 96)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.modulate = Color(1.0, 0.93, 0.75)
	l.outline_size = 0
	l.add_to_group("beside_store")


## Mercadería en los dos niveles de la vidriera, según el negocio.
static func _goods(k: MeshKit, title: String, hx: Vector2, levels: Array, f: float, rng: RandomNumberGenerator) -> void:
	for lv in 2:
		var y: float = levels[lv]
		var z := f - (0.4 if lv == 0 else 0.54)
		var x := hx.x + 0.25
		while x < hx.y - 0.2:
			match title:
				"PANADERÍA":
					var bread := Color(0.8, 0.52, 0.24).lightened(rng.randf() * 0.2)
					if rng.randf() < 0.5:
						k.tube("revoque", Vector3(x - 0.05, y + 0.07, z - 0.14), Vector3(x + 0.12, y + 0.07, z + 0.14), 0.06, 0.05, bread, 8)
					else:
						k.lathe("revoque", [[0.13, 0.0], [0.15, 0.05], [0.1, 0.12], [0.0, 0.14]], Vector3(x, y, z), Vector3.UP, bread, 12)
					x += 0.32
				"FLORERÍA":
					var pot := Color(0.75, 0.42, 0.28)
					k.lathe("liso", [[0.07, 0.0], [0.1, 0.16], [0.11, 0.16], [0.11, 0.2], [0.0, 0.2]], Vector3(x, y, z), Vector3.UP, pot, 10)
					k.foliage(Vector3(x, y + 0.33, z), Vector3(0.14, 0.15, 0.13), 7, 0.28, Color(0.36, 0.56, 0.26), rng)
					var petal: Color = [Color(0.9, 0.3, 0.4), Color(0.98, 0.8, 0.3), Color(0.75, 0.45, 0.85), Color(0.98, 0.95, 0.92)][rng.randi() % 4]
					for j in 5:
						k.lathe("liso", [[0.035, 0.0], [0.045, 0.02], [0.0, 0.04]], Vector3(x + rng.randf_range(-0.12, 0.12), y + rng.randf_range(0.36, 0.52), z + rng.randf_range(0.02, 0.12)), Vector3(0, 0.6, 0.8), petal, 6)
					x += 0.42
				"LIBROS":
					var hh := rng.randf_range(0.24, 0.34)
					var ww := rng.randf_range(0.04, 0.08)
					k.box("liso", Vector3(ww, hh, 0.2), Vector3(x, y + hh / 2.0, z), Color.from_hsv(rng.randf(), 0.55, rng.randf_range(0.35, 0.75)), Vector3.ZERO, "z-y-")
					x += ww + (0.004 if rng.randf() > 0.1 else 0.3)
				_:
					var c := Color.from_hsv(rng.randf(), 0.6, rng.randf_range(0.5, 0.85))
					if rng.randf() < 0.5:
						k.tube("metal", Vector3(x, y, z), Vector3(x, y + 0.22, z), 0.07, 0.07, c, 10)
					else:
						k.box("liso", Vector3(0.18, 0.28, 0.1), Vector3(x, y + 0.14, z), c, Vector3.ZERO, "z-y-")
					x += 0.24


static func _trunk_mesh(rng: RandomNumberGenerator) -> Mesh:
	var k := MeshKit.new()
	var bark := Color(0.62, 0.5, 0.4)
	k.lathe("corteza", [[0.24, 0.0], [0.17, 0.18], [0.145, 0.6]], Vector3.ZERO, Vector3.UP, bark, 12)
	k.tube("corteza", Vector3(0, 0.57, 0), Vector3(0.03, 1.52, 0.02), 0.147, 0.13, bark, 12, false)
	k.tube("corteza", Vector3(0.03, 1.5, 0.02), Vector3(0, 2.35, 0), 0.13, 0.11, bark, 12, false)
	for i in 6:
		var a := i * TAU / 6.0 + rng.randf() * 0.5
		var m := Vector3(cos(a) * 0.45, rng.randf_range(2.75, 3.0), sin(a) * 0.45)
		k.tube("corteza", Vector3(0, 2.0 + 0.06 * i, 0), m, 0.075, 0.05, bark, 7, false)
		k.tube("corteza", m, m + Vector3(cos(a) * 0.5, 0.6, sin(a) * 0.5), 0.05, 0.02, bark, 6, false)
	# Alcorque: tierra y borde de hierro en la acera
	_flat(k, "pasto", Rect2(-0.5, -0.33, 1.0, 0.66), 0.012, Color(0.42, 0.32, 0.22))
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(1.08, 0.03, 0.05), Vector3(0, 0.012, s * 0.35), IRON)
		k.box("metal", Vector3(0.05, 0.03, 0.7), Vector3(s * 0.52, 0.012, 0), IRON)
	return k.mesh()


static func _crown_mesh(rng: RandomNumberGenerator, color: Color) -> Mesh:
	var k := MeshKit.new()
	k.foliage(Vector3(0, 0.25, 0), Vector3(1.45, 1.2, 1.45), 80, 1.0, color, rng)
	k.foliage(Vector3(0, 0.15, 0), Vector3(0.9, 0.8, 0.9), 24, 1.1, color.darkened(0.35), rng)
	return k.mesh()


static func _tree(root: Node3D, pos: Vector3, trunk: Mesh, crown: Mesh, yaw: float) -> void:
	_collider(root, Vector3(0.25, 2.4, 0.25), pos + Vector3(0, 1.2, 0))
	_mesh(root, trunk, pos)
	# La copa cuelga de un pivote: street_life mece el pivote y ella conserva su giro.
	var pivot := Node3D.new()
	pivot.position = pos + Vector3(0, 3.2, 0)
	pivot.add_to_group("sway")
	root.add_child(pivot)
	_mesh(pivot, crown, Vector3.ZERO).rotation.y = yaw


## Farola de hierro con brazo curvo hacia la calle.
static func _lamp_mesh() -> Mesh:
	var k := MeshKit.new()
	k.lathe("metal", [[0.17, 0.0], [0.17, 0.12], [0.12, 0.16], [0.1, 0.5], [0.12, 0.54], [0.07, 0.62], [0.05, 2.2], [0.065, 2.24], [0.065, 2.3], [0.045, 2.34], [0.035, 3.7]], Vector3.ZERO, Vector3.UP, IRON, 14)
	var prev := Vector3(0, 3.65, 0)
	for i in range(1, 9):
		var a := PI * i / 8.0
		var q := Vector3(0, 3.65 + sin(a) * 0.4, 0.4 - cos(a) * 0.4)
		k.tube("metal", prev, q, 0.032, 0.03, IRON, 8, false)
		prev = q
	k.lathe("metal", [[0.15, -0.22], [0.22, -0.23], [0.22, -0.2], [0.06, -0.08], [0.05, -0.02], [0.03, 0.0]], Vector3(0, 3.68, 0.8), Vector3.UP, IRON, 16)
	k.lathe("luz", [[0.0, -0.33], [0.1, -0.31], [0.15, -0.22]], Vector3(0, 3.68, 0.8), Vector3.UP, Color(1.0, 0.95, 0.8), 14)
	return k.mesh()
