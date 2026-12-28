extends RefCounted
## Paredes, suelo, techo y luces del local. Cada ampliación añade 5 m de fondo.
## La fachada (con la puerta) está en z = 5 y no se mueve.

const Geo = preload("res://scripts/world/geo.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Parts = preload("res://scripts/world/building_parts.gd")
const Decor = preload("res://scripts/core/decor.gd")
const StoreSign = preload("res://scripts/world/store_sign.gd")
const DEPTH_PER_EXPANSION := 5.0
const HOLE_Y := Vector2(0.7, 2.4)  ## alto de los escaparates


static func back_z(expansion: int) -> float:
	return -5.0 - DEPTH_PER_EXPANSION * expansion


## Rectángulo interior utilizable (plano XZ).
static func interior(expansion: int) -> Rect2:
	var bz := back_z(expansion) + 0.1
	return Rect2(-5.9, bz, 11.8, 4.9 - bz)


## `design`: estilos elegidos (ver core/decor.gd); lo que falte queda como de fábrica.
static func build(parent: Node, expansion: int, design := {}, store_name := Decor.DEFAULT_NAME) -> Node3D:
	var root := Node3D.new()
	root.name = "Shell"
	parent.add_child(root)
	var bz := back_z(expansion)
	var depth := 5.0 - bz
	var cz := (5.0 + bz) / 2.0
	# Colisiones: cajas simples. Los escaparates también cortan el paso.
	for w in [[Vector3(12, 3.2, 0.2), Vector3(0, 1.6, bz)], [Vector3(0.2, 3.2, depth), Vector3(-6, 1.6, cz)],
			[Vector3(0.2, 3.2, depth), Vector3(6, 1.6, cz)], [Vector3(5, 3.2, 0.2), Vector3(-3.5, 1.6, 5)],
			[Vector3(5, 3.2, 0.2), Vector3(3.5, 1.6, 5)], [Vector3(2, 0.8, 0.2), Vector3(0, 2.8, 5)],
			[Vector3(12.2, 0.1, depth + 0.2), Vector3(0, 3.25, cz)]]:
		var body := StaticBody3D.new()
		body.position = w[1]
		root.add_child(body)
		Geo.box_shape(body, w[0])
		if w[1].y < 3.2:
			body.add_to_group("navmesh")
	_interior(root, bz, Decor.chosen(design, "wall"), Decor.chosen(design, "floor"))
	_facade(root, bz, Decor.chosen(design, "front"))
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
	k.quad(mat, [Vector3(-5.9, 0, b), Vector3(5.9, 0, b), Vector3(5.9, top, b), Vector3(-5.9, top, b)], Vector3.BACK, wall)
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
		k.box(m[0], Vector3(11.8, m[2], m[3]), Vector3(0, m[1], b + m[3] / 2.0), m[4], Vector3.ZERO, "z-")
		for s in [-1.0, 1.0]:
			k.box(m[0], Vector3(m[3], m[2], depth), Vector3(s * (5.9 - m[3] / 2.0), m[1], cz), m[4])
			if m[1] < 1.0:  # el zócalo deja libre la puerta
				k.box(m[0], Vector3(4.9, m[2], m[3]), Vector3(s * 3.45, m[1], 4.9 - m[3] / 2.0), m[4], Vector3.ZERO, "z+")
	k.box("liso", Vector3(11.8, 0.12, 0.06), Vector3(0, 3.14, 4.87), Color(0.97, 0.95, 0.91), Vector3.ZERO, "z+")
	k.build(root).name = "Interior"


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
