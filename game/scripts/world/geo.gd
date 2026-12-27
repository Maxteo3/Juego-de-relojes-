extends RefCounted
## Utilidades para crear geometría simple (prototipo sin arte final).


static func mat(color: Color, transparent: bool = false, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = 0.35 if metallic > 0.0 else 0.8
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Malla de caja sin colisión.
static func box_mesh(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, color.a < 1.0)
	mi.position = pos
	parent.add_child(mi)
	return mi


## Forma de colisión de caja centrada en pos.
static func box_shape(body: CollisionObject3D, size: Vector3, pos: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
	return cs


## Bloque sólido (pared, mueble) con malla y colisión.
static func solid(parent: Node, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	box_mesh(body, size, Vector3.ZERO, color)
	box_shape(body, size)
	return body


static func label(parent: Node, text: String, pos: Vector3, size: int = 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.004
	l.outline_size = 8
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	parent.add_child(l)
	return l


## Reloj completo (ver watch_display.gd). `stand`: sobre su cojín, para las vitrinas.
## Un modelo "reloj_<model_id>.glb" en assets/models tiene preferencia, salvo el del Nautel
## (agujas y letras pintadas en la esfera). Sin nada de eso, uno simple.
static func watch_model(parent: Node, color: Color, model_id := "", stand := false) -> Node3D:
	var own := model_id == "diver_1968" or not ModelLibrary.has("reloj_" + model_id)
	var real := WatchDisplay.create(model_id, stand) if own else null
	if real:
		parent.add_child(real)
		return real
	var root := Node3D.new()
	parent.add_child(root)
	if model_id != "":
		var m := ModelLibrary.instance("reloj_" + model_id, Vector3(0.09, 0.0, 0.22))
		if m:
			m.position.y = -0.005
			root.add_child(m)
			return root
	var strap := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.05, 0.01, 0.22)
	strap.mesh = sm
	strap.material_override = mat(Color(0.18, 0.12, 0.08))
	root.add_child(strap)
	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = 0.02
	face.mesh = cm
	face.position = Vector3(0, 0.012, 0)
	face.material_override = mat(color, false, 0.8)
	root.add_child(face)
	WatchHands.simple(root, 0.045, 0.022)
	return root
