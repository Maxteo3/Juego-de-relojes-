extends RefCounted
## Paredes, suelo, techo y luces del local. Cada ampliación añade 5 m de fondo.
## La fachada (con la puerta) está en z = 5 y no se mueve.

const Geo = preload("res://scripts/world/geo.gd")
const DEPTH_PER_EXPANSION := 5.0


static func back_z(expansion: int) -> float:
	return -5.0 - DEPTH_PER_EXPANSION * expansion


## Rectángulo interior utilizable (plano XZ).
static func interior(expansion: int) -> Rect2:
	var bz := back_z(expansion) + 0.1
	return Rect2(-5.9, bz, 11.8, 4.9 - bz)


static func build(parent: Node3D, expansion: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Shell"
	parent.add_child(root)
	var wall := Color(0.93, 0.9, 0.84)
	var bz := back_z(expansion)
	var depth := 5.0 - bz
	var cz := (5.0 + bz) / 2.0
	Geo.box_mesh(root, Vector3(12, 0.004, depth), Vector3(0, 0.0, cz), Color(0.55, 0.42, 0.3))
	var walls := [
		Geo.solid(root, Vector3(12, 3.2, 0.2), Vector3(0, 1.6, bz), wall),
		Geo.solid(root, Vector3(0.2, 3.2, depth), Vector3(-6, 1.6, cz), wall),
		Geo.solid(root, Vector3(0.2, 3.2, depth), Vector3(6, 1.6, cz), wall),
		Geo.solid(root, Vector3(5, 3.2, 0.2), Vector3(-3.5, 1.6, 5), Color(0.25, 0.3, 0.38)),
		Geo.solid(root, Vector3(5, 3.2, 0.2), Vector3(3.5, 1.6, 5), Color(0.25, 0.3, 0.38)),
		Geo.solid(root, Vector3(2, 0.8, 0.2), Vector3(0, 2.8, 5), Color(0.25, 0.3, 0.38)),
	]
	for w in walls:
		w.add_to_group("navmesh")
	# Escaparates (cristal en la fachada, solo decorativo)
	for x in [-3.5, 3.5]:
		Geo.box_mesh(root, Vector3(3.6, 1.6, 0.05), Vector3(x, 1.5, 5.11), Color(0.7, 0.85, 1.0, 0.35))
	Geo.solid(root, Vector3(12.2, 0.1, depth + 0.2), Vector3(0, 3.25, cz), Color(0.97, 0.97, 0.97))
	# Toldo y rótulo de la fachada
	Geo.box_mesh(root, Vector3(12.4, 0.08, 1.2), Vector3(0, 3.05, 5.65), Color(0.15, 0.3, 0.5))
	var sign_l := Geo.label(root, "TIC TAC STORE", Vector3(0, 3.6, 5.12), 96)
	sign_l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# Luces cada 4 m de fondo
	var z := 2.5
	while z > bz:
		for x in [-3.0, 3.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x, 2.8, z)
			l.omni_range = 6.5
			l.light_energy = 1.1
			l.light_color = Color(1, 0.95, 0.85)
			root.add_child(l)
		z -= 4.5
	return root
