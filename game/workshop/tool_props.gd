class_name ToolProps
extends RefCounted
## Modelos 3D de las herramientas del banco (a escala real, en metros).
## Se usan sobre la alfombrilla de la mesa y en la mano (pegadas a la cámara).

const STEEL := Color(0.78, 0.79, 0.82)
const DARK := Color(0.12, 0.12, 0.13)
## Tamaño de la zona clicable de cada herramienta o máquina.
const SIZES := {"cleaner": Vector3(0.16, 0.11, 0.12), "polisher": Vector3(0.13, 0.08, 0.1), "oiler": Vector3(0.05, 0.07, 0.05)}


static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Tool_" + id
	match id:
		"caseback_wrench":
			_box(root, Vector3(0.016, 0.005, 0.1), Vector3.ZERO, STEEL, 1.0, 0.3)
			for z in [-0.045, 0.045]:
				_cyl(root, 0.0025, 0.01, Vector3(0, 0.006, z), DARK, 0.8, 0.3)
			_box(root, Vector3(0.02, 0.008, 0.03), Vector3(0, 0.002, 0), Color(0.8, 0.15, 0.12), 0.0, 0.6)
		"bezel_knife":
			_cyl(root, 0.006, 0.065, Vector3(0, 0.006, 0.02), Color(0.45, 0.28, 0.15), 0.0, 0.6, Vector3(PI / 2, 0, 0))
			_box(root, Vector3(0.008, 0.0015, 0.035), Vector3(0, 0.006, -0.03), STEEL, 1.0, 0.15)
		"crystal_press":
			_box(root, Vector3(0.04, 0.012, 0.045), Vector3(0, 0.006, 0), DARK, 0.6, 0.4)
			_box(root, Vector3(0.008, 0.045, 0.008), Vector3(0, 0.03, -0.015), DARK, 0.6, 0.4)
			_box(root, Vector3(0.008, 0.008, 0.035), Vector3(0, 0.052, 0), DARK, 0.6, 0.4)
			_cyl(root, 0.012, 0.006, Vector3(0, 0.044, 0.01), Color(0.3, 0.55, 0.9), 0.0, 0.4)
		"hand_levers":
			for s in [-1, 1]:
				var arm := _box(root, Vector3(0.006, 0.004, 0.08), Vector3(s * 0.006, 0.003, 0), STEEL, 1.0, 0.25)
				arm.rotation = Vector3(0, s * 0.12, 0)
			_cyl(root, 0.004, 0.012, Vector3(0, 0.003, 0.03), Color(0.9, 0.75, 0.2), 0.0, 0.5, Vector3(0, 0, PI / 2))
		"loupe":
			_cyl(root, 0.014, 0.02, Vector3(0, 0.01, 0), DARK, 0.2, 0.5)
			_cyl(root, 0.011, 0.002, Vector3(0, 0.021, 0), Color(0.7, 0.85, 1.0, 0.4), 0.0, 0.05)
		"cleaner":
			_box(root, Vector3(0.16, 0.1, 0.12), Vector3(0, 0.05, 0), Color(0.75, 0.76, 0.78), 0.8, 0.35)
			_box(root, Vector3(0.13, 0.004, 0.09), Vector3(0, 0.101, 0), Color(0.4, 0.65, 0.85, 0.75), 0.0, 0.05)
			_box(root, Vector3(0.05, 0.02, 0.004), Vector3(-0.03, 0.035, 0.061), Color(0.1, 0.1, 0.12), 0.0, 0.4)
			_cyl(root, 0.006, 0.006, Vector3(0.045, 0.035, 0.062), Color(0.2, 0.8, 0.3), 0.0, 0.3, Vector3(PI / 2, 0, 0))
		"polisher":
			_box(root, Vector3(0.07, 0.03, 0.1), Vector3(0, 0.015, 0), DARK, 0.4, 0.5)
			_cyl(root, 0.022, 0.07, Vector3(0, 0.055, 0), Color(0.25, 0.35, 0.6), 0.5, 0.4, Vector3(0, 0, PI / 2))
			for s in [-1, 1]:
				_cyl(root, 0.03, 0.014, Vector3(s * 0.045, 0.055, 0), Color(0.92, 0.9, 0.84), 0.0, 0.9, Vector3(0, 0, PI / 2))
		"oiler":
			_cyl(root, 0.018, 0.022, Vector3(0, 0.011, 0), Color(0.85, 0.65, 0.2), 0.9, 0.25)
			_cyl(root, 0.012, 0.004, Vector3(0, 0.024, 0), Color(0.3, 0.2, 0.05, 0.9), 0.0, 0.1)
			_cyl(root, 0.003, 0.06, Vector3(0.012, 0.045, 0), Color(0.2, 0.5, 0.8), 0.0, 0.4, Vector3(0, 0, -0.35))
		"oiler_pen":
			_cyl(root, 0.004, 0.06, Vector3(0, 0, 0.01), Color(0.2, 0.5, 0.8), 0.0, 0.4, Vector3(PI / 2, 0, 0))
			_cyl(root, 0.0008, 0.025, Vector3(0, 0, -0.03), STEEL, 1.0, 0.2, Vector3(PI / 2, 0, 0))
		_:
			_box(root, Vector3(0.02, 0.01, 0.06), Vector3.ZERO, STEEL, 1.0, 0.3)
	return root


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


static func _mat(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, metallic: float, rough: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = _mat(color, metallic, rough)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, color: Color, metallic: float, rough: float, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	mi.mesh = c
	mi.material_override = _mat(color, metallic, rough)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi
