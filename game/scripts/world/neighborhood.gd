extends RefCounted
## Barrio alrededor de la tienda: acera, calle, casas, tiendas vecinas, árboles y farolas.
## Todo el suelo transitable está a y = 0 (sin escalones). La calle va a lo largo de X.

const Geo = preload("res://scripts/world/geo.gd")

const SIDEWALK_Z := Vector2(5.0, 8.6)  ## acera de la tienda
const ROAD_Z := Vector2(8.6, 15.4)
const LANE_Z := 10.6  ## carril del camión
const WALK_Z := 7.6  ## por donde caminan los peatones
const DELIVERY_RECT := Rect2(-5.3, 5.25, 3.4, 1.6)  ## zona de entrega en la acera


static func build(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "Neighborhood"
	parent.add_child(root)
	var ground := Geo.solid(root, Vector3(200, 0.2, 200), Vector3(0, -0.1, 0), Color(0.36, 0.5, 0.3))
	ground.add_to_group("navmesh")
	# Acera, bordillo, calle y acera de enfrente
	Geo.box_mesh(root, Vector3(120, 0.006, SIDEWALK_Z.y - SIDEWALK_Z.x), Vector3(0, 0.003, (SIDEWALK_Z.x + SIDEWALK_Z.y) / 2), Color(0.72, 0.72, 0.7))
	Geo.box_mesh(root, Vector3(120, 0.012, 0.2), Vector3(0, 0.006, ROAD_Z.x), Color(0.85, 0.85, 0.82))
	Geo.box_mesh(root, Vector3(200, 0.004, ROAD_Z.y - ROAD_Z.x), Vector3(0, 0.002, (ROAD_Z.x + ROAD_Z.y) / 2), Color(0.18, 0.18, 0.2))
	var mid := (ROAD_Z.x + ROAD_Z.y) / 2
	for i in range(-20, 21):
		Geo.box_mesh(root, Vector3(2.2, 0.006, 0.15), Vector3(i * 5.0, 0.004, mid), Color(0.95, 0.9, 0.6))
	Geo.box_mesh(root, Vector3(120, 0.006, 3.0), Vector3(0, 0.003, ROAD_Z.y + 1.5), Color(0.72, 0.72, 0.7))
	# Zona de entrega (amarilla) en la acera, a la izquierda de la puerta
	var dr := DELIVERY_RECT
	Geo.box_mesh(root, Vector3(dr.size.x, 0.01, dr.size.y), Vector3(dr.get_center().x, 0.006, dr.get_center().y), Color(0.95, 0.78, 0.1))
	# Casas al otro lado de la calle
	var house_colors := [Color(0.85, 0.75, 0.6), Color(0.7, 0.8, 0.85), Color(0.9, 0.85, 0.8), Color(0.78, 0.6, 0.55), Color(0.8, 0.82, 0.7)]
	var i := 0
	for x in range(-42, 43, 12):
		_house(root, Vector3(x, 0, 24.5), house_colors[i % house_colors.size()])
		i += 1
	# Tiendas vecinas a ambos lados (dejan un callejón de 2 m)
	_shop(root, Vector3(-13.0, 0, -5.0), Vector3(10, 5.5, 20), Color(0.82, 0.66, 0.5), Color(0.7, 0.2, 0.2))
	_shop(root, Vector3(13.0, 0, -5.0), Vector3(10, 4.5, 20), Color(0.65, 0.7, 0.62), Color(0.2, 0.5, 0.3))
	_shop(root, Vector3(-27.0, 0, -5.0), Vector3(14, 7.0, 20), Color(0.6, 0.6, 0.66), Color(0.25, 0.3, 0.6))
	_shop(root, Vector3(27.0, 0, -5.0), Vector3(14, 6.0, 20), Color(0.86, 0.8, 0.66), Color(0.6, 0.45, 0.15))
	# Árboles y farolas en el borde de la acera
	for x in [-34.0, -22.0, -12.0, 12.0, 22.0, 34.0]:
		_tree(root, Vector3(x, 0, 8.25))
	for x in [-28.0, -8.0, 8.0, 28.0]:
		_lamp(root, Vector3(x, 0, 8.3))


static func _house(root: Node3D, pos: Vector3, color: Color) -> void:
	Geo.solid(root, Vector3(9, 5, 7), pos + Vector3(0, 2.5, 0), color)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(9.6, 2.2, 7.6)
	roof.mesh = pm
	roof.position = pos + Vector3(0, 6.1, 0)
	roof.material_override = Geo.mat(Color(0.55, 0.25, 0.2))
	root.add_child(roof)
	Geo.box_mesh(root, Vector3(1.1, 2.1, 0.1), pos + Vector3(0, 1.05, -3.52), Color(0.35, 0.22, 0.14))
	for wx in [-2.8, 2.8]:
		for wy in [1.6, 3.6]:
			Geo.box_mesh(root, Vector3(1.4, 1.1, 0.1), pos + Vector3(wx, wy, -3.52), Color(0.25, 0.35, 0.5))


static func _shop(root: Node3D, pos: Vector3, size: Vector3, color: Color, awning: Color) -> void:
	Geo.solid(root, size, pos + Vector3(0, size.y / 2, 0), color)
	var front := pos.z + size.z / 2
	Geo.box_mesh(root, Vector3(size.x * 0.7, 1.6, 0.1), Vector3(pos.x, 1.5, front + 0.05), Color(0.3, 0.4, 0.5, 0.8))
	Geo.box_mesh(root, Vector3(size.x * 0.9, 0.08, 1.2), Vector3(pos.x, 3.0, front + 0.6), awning)


static func _tree(root: Node3D, pos: Vector3) -> void:
	Geo.solid(root, Vector3(0.25, 2.4, 0.25), pos + Vector3(0, 1.2, 0), Color(0.4, 0.27, 0.15))
	var leaves := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.4
	sm.height = 2.6
	leaves.mesh = sm
	leaves.position = pos + Vector3(0, 3.2, 0)
	leaves.material_override = Geo.mat(Color(0.22, 0.48, 0.2))
	root.add_child(leaves)


static func _lamp(root: Node3D, pos: Vector3) -> void:
	Geo.solid(root, Vector3(0.12, 4.0, 0.12), pos + Vector3(0, 2.0, 0), Color(0.15, 0.15, 0.17))
	Geo.box_mesh(root, Vector3(0.9, 0.08, 0.12), pos + Vector3(0, 3.95, 0.4), Color(0.15, 0.15, 0.17))
	Geo.box_mesh(root, Vector3(0.35, 0.12, 0.25), pos + Vector3(0, 3.88, 0.8), Color(1.0, 0.95, 0.75))
