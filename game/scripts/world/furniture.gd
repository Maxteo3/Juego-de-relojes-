extends StaticBody3D
## Mueble comprable y colocable. Su frente mira a +Z local.
## Las vitrinas (display_case.gd, used_case.gd) heredan de este script.

const Geo = preload("res://scripts/world/geo.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const FloorClock = preload("res://scripts/world/floor_clock.gd")

var uid := 0
var type_id := ""
var def: Dictionary = {}
var size := Vector3.ONE
var rot_steps := 0
## Acción al pulsar E (p. ej. entrar al banco de trabajo).
var on_use: Callable = Callable()
var _settle_tw: Tween


func setup(p_def: Dictionary, p_uid: int) -> void:
	def = p_def
	type_id = def["id"]
	uid = p_uid
	size = Furn.size_of(def)
	name = "%s_%d" % [type_id, uid]
	add_to_group("furniture")
	add_to_group("navmesh")
	Geo.box_shape(self, size, Vector3(0, size.y / 2.0, 0))
	_build_visual()
	_apply_model()


## Si hay un modelo realista "mueble_<tipo>", sustituye a las cajas de colores.
## Los huecos de los relojes se mantienen, y también las piezas marcadas con la meta
## "keep" (el vidrio y los cojines de las vitrinas).
func _apply_model() -> void:
	if type_id == "floor_clock":  # pone su modelo él mismo, para mover las agujas y el péndulo
		return
	# La planta no se estira (se deformarían las hojas) y lleva esqueleto: se mece despacio.
	var m: Node3D = AutoRig.plant("mueble_plant", _model_fit()) if type_id == "plant" else null
	if m == null:
		m = ModelLibrary.instance("mueble_" + type_id, _model_fit(), type_id != "plant")
	if m == null:
		return
	for c in get_children():
		if c is MeshInstance3D and not c.has_meta("keep"):
			c.visible = false
	add_child(m)


## Al colocarlo cae desde un palmo, se aplasta un poco y se asienta (solo lo que se ve: la
## colisión no se mueve).
func settle() -> void:
	if _settle_tw and _settle_tw.is_running():
		return
	var parts := []
	for c in get_children():
		if c is Node3D and not c is CollisionShape3D:
			parts.append([c, c.position, c.scale])
	var put := func(y: float, sq: float) -> void:
		var s := Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
		for p in parts:
			if is_instance_valid(p[0]):
				p[0].position = p[1] * s + Vector3(0, y, 0)
				p[0].scale = p[2] * s
	put.call(0.22, -0.04)
	_settle_tw = create_tween()
	_settle_tw.tween_method(func(t: float) -> void: put.call(0.22 * (1.0 - t * t), -0.04), 0.0, 1.0, 0.18)
	_settle_tw.tween_method(func(t: float) -> void: put.call(0.0, 0.07 * exp(-5.0 * t) * cos(t * 14.0) * (1.0 - t)), 0.0, 1.0, 0.55)
	_settle_tw.tween_callback(put.bind(0.0, 0.0))


## Caja (en metros) que llena el modelo realista. Las vitrinas la cambian para dejar sitio al vidrio.
func _model_fit() -> Vector3:
	return size


func set_rot_steps(r: int) -> void:
	rot_steps = posmod(r, 4)
	rotation = Vector3(0, rot_steps * PI / 2.0, 0)


func footprint() -> Rect2:
	return Furn.footprint(size, position, rot_steps)


## Lo que tiene que quedar libre a su alrededor.
func clear_zones() -> Array:
	return Furn.clear_zones(def, position, rot_steps)


## Donde se coloca un cliente para mirar el mueble.
func front_point() -> Vector3:
	var p := global_position + global_transform.basis.z * (size.z / 2.0 + 0.55)
	return Vector3(p.x, 0, p.z)


func to_save() -> Dictionary:
	return {"uid": uid, "type": type_id, "x": snappedf(position.x, 0.01),
		"z": snappedf(position.z, 0.01), "rot": rot_steps}


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	var bench: bool = def.get("kind") == "workbench"
	if player.held_watch:
		return "E: Abrir el reloj · Clic: Apoyar" if bench else ""
	if bench:
		return ("Clic: Agarrar · " if player.carry and player.carry.can_take_bench() else "") + "E: Restaurar · M: Mover · B: Guardar"
	return "M: Mover · B: Guardar"


## Clic con las manos libres o con un reloj: solo hace algo en el banco (las vitrinas lo cambian).
func take_watch(player) -> void:
	if def.get("kind") == "workbench":
		player.carry.take_from_bench()


func place_watch(player) -> void:
	if def.get("kind") == "workbench":
		player.carry.put_on_bench()


func interact(_player) -> void:
	if on_use.is_valid():
		on_use.call()


## Sofá de dos plazas: cojines redondeados, brazos y patas torneadas.
func _sofa() -> void:
	var k := MeshKit.new()
	var hide := Color(0.36, 0.17, 0.09)
	_cushion(k, Vector3(1.66, 0.2, 0.72), Vector3(0, 0.22, 0.02), hide.darkened(0.2), 0.04)
	for s in [-1.0, 1.0]:
		_cushion(k, Vector3(0.66, 0.17, 0.6), Vector3(s * 0.335, 0.4, 0.08), hide.lightened(0.05), 0.06)
		_cushion(k, Vector3(0.66, 0.42, 0.19), Vector3(s * 0.335, 0.63, -0.22), hide.lightened(0.05), 0.07)
		_cushion(k, Vector3(0.17, 0.44, 0.76), Vector3(s * 0.755, 0.4, 0.01), hide, 0.07)
		for z in [-0.3, 0.32]:
			k.tube("liso", Vector3(s * 0.74, 0.13, z), Vector3(s * 0.76, 0.0, z), 0.03, 0.018, Color(0.3, 0.18, 0.1), 10)
	_cushion(k, Vector3(1.66, 0.62, 0.13), Vector3(0, 0.52, -0.33), hide.darkened(0.08), 0.06)
	k.build(self)


## Bloque con las aristas redondeadas, por capas.
static func _cushion(k: MeshKit, s: Vector3, at: Vector3, color: Color, r: float) -> void:
	var rings := []
	for i in 9:
		var a := PI * i / 8.0
		var grow := r * (1.0 - sin(a))
		var y := (-cos(a)) * r + (s.y / 2.0 - r) * (-1.0 if i < 4 else (0.0 if i == 4 else 1.0))
		var ring := PackedVector3Array()
		for q in 24:
			var t := TAU * q / 24.0
			var c := Vector2(cos(t), sin(t))
			var hx := s.x / 2.0 - r
			var hz := s.z / 2.0 - r
			ring.append(at + Vector3(signf(c.x) * hx * minf(1.0, absf(c.x) * 4.0) + c.x * (r - grow), y, signf(c.y) * hz * minf(1.0, absf(c.y) * 4.0) + c.y * (r - grow)))
		rings.append(ring)
	k.loft("pintura", rings, color)


func _build_visual() -> void:
	match type_id:
		"workbench":
			var wood := Color(0.42, 0.28, 0.17)
			Geo.box_mesh(self, Vector3(size.x, 0.06, size.z), Vector3(0, size.y - 0.03, 0), wood)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					Geo.box_mesh(self, Vector3(0.06, size.y - 0.06, 0.06),
						Vector3(sx * (size.x / 2 - 0.05), (size.y - 0.06) / 2, sz * (size.z / 2 - 0.05)), wood.darkened(0.3))
			Geo.box_mesh(self, Vector3(size.x - 0.1, 0.4, 0.04), Vector3(0, size.y + 0.2, -size.z / 2 + 0.02), Color(0.3, 0.32, 0.3))
			Geo.box_mesh(self, Vector3(0.05, 0.5, 0.05), Vector3(0.6, size.y + 0.25, -0.25), Color(0.15, 0.15, 0.16))
			Geo.box_mesh(self, Vector3(0.18, 0.08, 0.18), Vector3(0.5, size.y + 0.48, -0.1), Color(0.15, 0.15, 0.16))
			Geo.box_mesh(self, Vector3(0.4, 0.01, 0.3), Vector3(-0.2, size.y + 0.005, 0.1), Color(0.12, 0.3, 0.2))
			Geo.box_mesh(self, Vector3(0.12, 0.03, 0.12), Vector3(0.1, size.y + 0.015, 0.05), Color(0.12, 0.12, 0.13))
		"plant":
			var pot := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.22
			cm.bottom_radius = 0.16
			cm.height = 0.4
			pot.mesh = cm
			pot.position = Vector3(0, 0.2, 0)
			pot.material_override = Geo.mat(Color(0.65, 0.35, 0.22))
			add_child(pot)
			var leaves := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.35
			sm.height = 0.8
			leaves.mesh = sm
			leaves.position = Vector3(0, 0.85, 0)
			leaves.material_override = Geo.mat(Color(0.2, 0.5, 0.22))
			add_child(leaves)
		"floor_clock":
			add_child(FloorClock.new())
		"floor_lamp":
			var k := MeshKit.new()
			var brass := Color(0.82, 0.64, 0.32)
			k.lathe("metal", [[0.16, 0.0], [0.16, 0.02], [0.05, 0.04], [0.013, 0.07], [0.011, 1.36], [0.0, 1.38]], Vector3.ZERO, Vector3.UP, brass, 28)
			k.lathe("luz", [[0.0, 1.38], [0.045, 1.42], [0.05, 1.47], [0.0, 1.53]], Vector3.ZERO, Vector3.UP, Color(1.0, 0.93, 0.75), 16)
			k.lathe("luz", [[0.215, 1.33], [0.14, 1.66]], Vector3.ZERO, Vector3.UP, Color(0.93, 0.82, 0.62), 32)
			k.lathe("metal", [[0.218, 1.325], [0.22, 1.34], [0.214, 1.342]], Vector3.ZERO, Vector3.UP, brass, 32)
			k.lathe("metal", [[0.143, 1.65], [0.145, 1.665], [0.138, 1.667]], Vector3.ZERO, Vector3.UP, brass, 32)
			k.build(self)
		"sofa":
			_sofa()
		"customer_bench":
			Geo.box_mesh(self, Vector3(size.x, 0.06, size.z), Vector3(0, 0.45, 0), Color(0.5, 0.33, 0.2))
			for sx in [-1, 1]:
				Geo.box_mesh(self, Vector3(0.06, 0.42, size.z - 0.05), Vector3(sx * (size.x / 2 - 0.08), 0.21, 0), Color(0.2, 0.2, 0.2))
		_:
			Geo.box_mesh(self, size, Vector3(0, size.y / 2, 0), Color(0.6, 0.6, 0.6))
