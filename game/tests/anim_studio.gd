extends SceneTree
## Estudio de animación: fotos de las personas con esqueleto automático en varias posturas
## (pasos de la caminata, quieta, sosteniendo un reloj, pagando) y un mapa de colores de qué
## hueso mueve cada parte; el camión frenando, abriendo la puerta trasera y descargando una
## caja que rebota. Ejecutar con ventana: Godot --path game -s res://tests/anim_studio.gd
## Las fotos quedan en "fotos_modelos/animacion".

const Geo = preload("res://scripts/world/geo.gd")
const TruckScript = preload("res://scripts/world/delivery_truck.gd")
const BoxScript = preload("res://scripts/world/box.gd")
const FIT := Vector3(0.6, 1.8, 0.5)
## Un color por hueso (AutoRig.PERSON_BONES).
const COLORS := [
	Color(0.95, 0.47, 0.47), Color(0.08, 0.80, 0.29), Color(0.51, 0.32, 0.65), Color(0.95, 0.84, 0.09),
	Color(0.40, 0.73, 0.80), Color(0.65, 0.06, 0.38), Color(0.59, 0.95, 0.47), Color(0.11, 0.08, 0.80),
	Color(0.65, 0.43, 0.32), Color(0.09, 0.95, 0.63), Color(0.77, 0.40, 0.80), Color(0.53, 0.65, 0.06),
	Color(0.47, 0.71, 0.95), Color(0.80, 0.08, 0.23), Color(0.32, 0.65, 0.35), Color(0.42, 0.09, 0.95),
	Color(0.80, 0.67, 0.40), Color(0.06, 0.65, 0.63), Color(0.95, 0.47, 0.83), Color(0.41, 0.80, 0.08),
	Color(0.32, 0.38, 0.65), Color(0.95, 0.20, 0.09), Color(0.40, 0.80, 0.57), Color(0.48, 0.06, 0.65),
]

var out_dir := ""
var cam: Camera3D
var count := 0
var pending_deliveries: Array = []  # el camión de prueba descarga de aquí
var _studio_boxes: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	out_dir = ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/animacion").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_build_studio()
	for id in ["persona_cliente", "persona_vendedor"]:
		var t0 := Time.get_ticks_msec()
		AutoRig.warm(id, FIT, "person")
		print("%s: esqueleto en %d ms" % [id, Time.get_ticks_msec() - t0])
		# Mapa de huesos, de frente y de lado.
		await _shot([_bone_map(id)], id + "_huesos_frente", Vector3(0, 0.95, 0), 0.0, 0.05, 3.2)
		await _shot([_bone_map(id)], id + "_huesos_lado", Vector3(0, 0.95, 0), PI / 2, 0.05, 3.2)
		# Caminata: cuatro momentos del paso, de lado.
		var walkers: Array = []
		for i in 4:
			var r := _rig(id, PersonRig.Pose.NORMAL, 1.0, i * PI / 2)
			r.position = Vector3(0, 0, -1.8 + i * 1.2)
			walkers.append(r)
		await _shot(walkers, id + "_caminando_lado", Vector3(0, 0.95, 0), PI / 2, 0.1, 6.2)
		var front := _rig(id, PersonRig.Pose.NORMAL, 1.0, PI / 2)
		await _shot([front], id + "_caminando_frente", Vector3(0, 0.95, 0), 0.35, 0.1, 3.2)
		# Posturas: quieta, mirando una vitrina, con un reloj en la mano, pagando.
		var poses: Array = []
		var i := 0
		for pose in [PersonRig.Pose.NORMAL, PersonRig.Pose.BROWSE, PersonRig.Pose.HOLD, PersonRig.Pose.PAY]:
			var r := _rig(id, pose, 0.0, 0.0)
			r.position = Vector3(-1.8 + i * 1.2, 0, 0)
			if pose == PersonRig.Pose.HOLD:
				var w := Geo.watch_model(r.hand, Color(0.8, 0.8, 0.82), "diver_1968")
				w.position = Vector3(0, 0, 0.035)
				w.rotation.x = PI / 2
				w.scale = Vector3.ONE * 1.3
			poses.append(r)
			i += 1
		await _shot(poses, id + "_posturas", Vector3(0, 0.95, 0), 0.5, 0.15, 6.2)
	# Planta meciéndose (dos momentos superpuestos no se ven: dos plantas).
	var p1 := AutoRig.plant("mueble_plant", Vector3(0.5, 1.3, 0.5))
	var p2 := AutoRig.plant("mueble_plant", Vector3(0.5, 1.3, 0.5))
	p2.position.x = 1.0
	await _shot([p1, p2], "planta", Vector3(0.5, 0.65, 0), 0.4, 0.15, 3.0)
	await _truck_sequence()
	print("FOTOS: %d en %s" % [count, out_dir])
	quit()


## El camión de verdad (delivery_truck.gd) frenando, con la puerta abierta y descargando.
## Este estudio hace de "main": le da los pedidos y recibe las cajas.
func _truck_sequence() -> void:
	var t0 := Time.get_ticks_msec()
	TruckRig.warm()
	print("camion: piezas en %d ms" % (Time.get_ticks_msec() - t0))
	pending_deliveries = [{"id": "kronel_basic", "qty": 1}, {"id": "lumea_rose", "qty": 1}]
	var truck = TruckScript.new()
	truck.setup(self)
	root.add_child(truck)
	truck.position.x = truck.stop_x - 7.0
	var lane: float = truck.position.z
	# Frenando: el morro se hunde y las ruedas giran.
	await create_timer(0.75).timeout
	await _snap("camion_frenando", truck.position + Vector3(0, 1.3, 0), PI, 0.08, 8.5)
	while truck.state == truck.State.ARRIVING:
		await process_frame
	await create_timer(0.9).timeout
	var rear: Vector3 = truck.global_position + Vector3(-2.6, 1.3, 0)
	await _snap("camion_puerta_abierta", rear, -PI * 0.78, 0.1, 6.0)
	while _studio_boxes.is_empty():
		await process_frame
	await create_timer(0.42).timeout
	await _snap("camion_caja_saliendo", Vector3(rear.x + 0.6, 0.9, lane - 2.0), -PI * 0.75, 0.15, 7.0)
	while _studio_boxes.size() < 2:
		await process_frame
	await create_timer(0.82).timeout
	await _snap("camion_caja_rebotando", Vector3(rear.x + 1.0, 0.6, lane - 2.5), -PI * 0.7, 0.2, 6.5)
	while truck.state != truck.State.LEAVING:
		await process_frame
	await _snap("camion_puerta_cerrada", truck.global_position + Vector3(-2.6, 1.3, 0), -PI * 0.78, 0.1, 6.0)
	truck.queue_free()
	for b in _studio_boxes:
		b.queue_free()


func spawn_delivered_box(id: String, qty: int, from: Vector3, via := Vector3.INF) -> void:
	var b = BoxScript.new()
	root.add_child(b)
	b.setup(id, qty)
	var target := Vector3(from.x + 0.6 + _studio_boxes.size() * 0.8, 0.2, from.z - 4.3)
	var d := Vector2(target.x - via.x, target.z - via.z).length()
	b.fall_to(from, target, 0.5 + d * 0.06, clampf(0.35 + d * 0.07, 0.45, 0.85), via)
	_studio_boxes.append(b)


func truck_finished() -> void:
	pass


## Persona con la postura y el momento del paso fijos (sin moverse por la escena).
func _rig(id: String, pose: int, walk: float, phase: float) -> PersonRig:
	var r := AutoRig.person(id, FIT)
	r.frozen = true
	r.pose = pose
	r._walk = walk
	r._phase = phase
	for k in r._blend:
		r._blend[k] = 1.0 if k == pose else 0.0
	r._t = 1.0
	r._animate()
	return r


## Copia de la malla coloreada según el hueso que más mueve cada vértice.
func _bone_map(id: String) -> MeshInstance3D:
	var r := AutoRig.person(id, FIT)
	var src: ArrayMesh = (r.skel.get_node("Malla") as MeshInstance3D).mesh
	var a: Array = src.surface_get_arrays(0)
	var ids: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var cols := PackedColorArray()
	cols.resize(ids.size() / 4)
	for v in cols.size():
		var c := Color(0, 0, 0)
		for s in 4:
			c += COLORS[ids[v * 4 + s]] * ws[v * 4 + s]
		cols[v] = c
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
	b[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
	b[Mesh.ARRAY_COLOR] = cols
	b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	r.free()
	return mi


func _build_studio() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.85, 0.87, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-45), deg_to_rad(30), 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.75, 0.76, 0.78)
	floor_mi.material_override = fm
	root.add_child(floor_mi)
	cam = Camera3D.new()
	cam.fov = 35.0
	root.add_child(cam)
	cam.make_current()


func _shot(nodes: Array, name: String, center: Vector3, yaw: float, pitch: float, span: float) -> void:
	for n in nodes:
		root.add_child(n)
	await _snap(name, center, yaw, pitch, span, 8)
	for n in nodes:
		n.queue_free()
	await process_frame


## Foto de lo que haya en escena, con la cámara mirando a `center`.
func _snap(name: String, center: Vector3, yaw: float, pitch: float, span: float, wait := 1) -> void:
	var dist := span / 2.0 / tan(deg_to_rad(cam.fov) / 2.0)
	cam.position = center + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.look_at(center, Vector3.UP)
	for i in wait:
		await process_frame
	count += 1
	var file := out_dir.path_join("%02d_%s.png" % [count, name])
	root.get_texture().get_image().save_png(file)
	print("guardada " + file)
