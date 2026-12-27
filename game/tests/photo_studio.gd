extends SceneTree
## Estudio de fotos: saca una imagen de cada modelo 3D del juego, por separado.
## Ejecutar con ventana: Godot --path game -s res://tests/photo_studio.gd
## Las fotos quedan en la carpeta "fotos_modelos" junto a la carpeta del juego.

## Con "-- relojes" solo fotografía los relojes.
const Furn = preload("res://scripts/core/furniture_catalog.gd")
var FurnitureScript: GDScript
var CaseScript: GDScript
var UsedCaseScript: GDScript
var TruckScript: GDScript
var CustomerScript: GDScript
var BoxScript: GDScript

var out_dir := ""
var cam: Camera3D
var floor_mi: MeshInstance3D
var count := 0


func _initialize() -> void:
	_run.call_deferred()


## El cliente pide esto a la tienda al nacer; en el estudio no camina.
func entry_path(_p) -> Array:
	return []


func _run() -> void:
	await process_frame
	FurnitureScript = load("res://scripts/world/furniture.gd")
	CaseScript = load("res://scripts/world/display_case.gd")
	UsedCaseScript = load("res://scripts/world/used_case.gd")
	TruckScript = load("res://scripts/world/delivery_truck.gd")
	CustomerScript = load("res://scripts/world/customer.gd")
	BoxScript = load("res://scripts/world/box.gd")
	out_dir = ProjectSettings.globalize_path("res://").path_join("../fotos_modelos").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_build_studio()
	# Relojes
	for m in [["diver_1968", "reloj_buceo_Nautel"], ["dress_1975", "reloj_vestir_Vellmont"], ["field_1962", "reloj_aviador_Marlowe"]]:
		await _watch_shots(m[0], m[1])
	if OS.get_cmdline_user_args().has("relojes"):
		quit()
		return
	# Herramientas y máquinas del banco
	for id in ["caseback_wrench", "bezel_knife", "crystal_press", "hand_levers", "loupe", "cleaner", "polisher", "oiler"]:
		var t := ToolProps.build(id)
		await _shot(t, "herramienta_" + id, Vector3(0.0, 0.0, 0.0), 0.75, 0.6)
	# Muebles
	var uid := 1
	for def in Furn.FURNITURE:
		var f
		match def["kind"]:
			"case":
				f = CaseScript.new()
			"used_case":
				f = UsedCaseScript.new()
			_:
				f = FurnitureScript.new()
		root.add_child(f)
		f.setup(def, uid)
		uid += 1
		if def["kind"] == "case":
			f.set_stock("kronel_basic", int(f.capacity))
		elif def["kind"] == "used_case":
			for i in 3:
				f.place(WatchFactory.create(load("res://data/watches/diver_1968.tres"), 20 + i, 0.3), i)
		root.remove_child(f)
		await _shot(f, "mueble_" + str(def["id"]), Vector3.ZERO, 0.6, 0.45)
	# Caja de pedido, camión y personas
	var box = BoxScript.new()
	root.add_child(box)
	box.setup("kronel_basic", 4)
	root.remove_child(box)
	await _shot(box, "caja_pedido", Vector3.ZERO, 0.7, 0.5)
	var truck = TruckScript.new()
	truck.setup(self)
	truck.position = Vector3.ZERO
	truck.set_process(false)
	await _shot(truck, "camion_reparto", Vector3.ZERO, 0.7, 0.3)
	for role in ["buyer", "seller"]:
		var c = CustomerScript.new()
		var offer := {}
		if role == "seller":
			offer = {"watch": WatchFactory.create(load("res://data/watches/field_1962.tres"), 3, 0.2), "asking": 10000}
		c.setup(self, role, offer)
		c.position = Vector3.ZERO
		c.set_process(false)
		# Las personas miran a -Z (hacia donde caminan): la foto se saca desde delante.
		await _shot(c, "persona_" + ("cliente" if role == "buyer" else "vendedor"), Vector3.ZERO, PI + 0.6, 0.25)
	print("FOTOS: %d en %s" % [count, out_dir])
	quit()


func _build_studio() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.62, 0.68, 0.76)
	sm.sky_horizon_color = Color(0.86, 0.87, 0.88)
	sm.ground_horizon_color = Color(0.7, 0.7, 0.7)
	sm.ground_bottom_color = Color(0.35, 0.35, 0.36)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	root.add_child(sun)
	floor_mi = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.78, 0.79, 0.8)
	fm.roughness = 0.9
	floor_mi.material_override = fm
	root.add_child(floor_mi)
	cam = Camera3D.new()
	cam.fov = 35.0
	root.add_child(cam)
	cam.make_current()


## Coloca el modelo sobre el suelo, encuadra la cámara y guarda la foto.
func _shot(node: Node3D, name: String, rot: Vector3, yaw: float, pitch: float, frame_only: Array = []) -> void:
	node.rotation = rot
	root.add_child(node)
	await process_frame
	var box := _aabb(node if frame_only.is_empty() else null, frame_only)
	var full := _aabb(node, [])
	floor_mi.position.y = full.position.y - 0.0005
	var center := box.get_center()
	var radius := box.size.length() / 2.0
	var dist := radius / sin(deg_to_rad(cam.fov) / 2.0) * 1.05
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.near = dist * 0.02
	cam.far = dist * 50.0
	cam.position = center + dir * dist
	cam.look_at(center, Vector3.UP)
	for i in 8:
		await process_frame
	count += 1
	var file := out_dir.path_join("%02d_%s.png" % [count, name])
	root.get_texture().get_image().save_png(file)
	print("guardada " + file)
	node.queue_free()
	await process_frame


func _aabb(node: Node3D, only: Array) -> AABB:
	var meshes: Array = []
	if node:
		meshes = node.find_children("*", "MeshInstance3D", true, false)
	for o in only:
		meshes.append_array(o.find_children("*", "MeshInstance3D", true, false))
	var first := true
	var box := AABB()
	for mi in meshes:
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Tres fotos por reloj: montado (sin la correa en el encuadre), despiece y fondo.
func _watch_shots(model_id: String, label: String) -> void:
	var w := WatchFactory.create(load("res://data/watches/%s.tres" % model_id), 7, 0.0)
	for p in w.parts.values():
		p.condition.dirt = 0.0
		p.condition.polish = 100.0
	# Montado
	var rig := _watch_rig(w, 0.0)
	var body: Array = []
	for c in rig.get_children():
		if c.slot != &"strap":
			body.append(c)
	await _shot(rig, label + "_montado", Vector3.ZERO, 0.35, 0.75, body)
	# Despiece: las piezas separadas en altura
	rig = _watch_rig(w, 0.012)
	await _shot(rig, label + "_despiece", Vector3.ZERO, 0.6, 0.3)
	# Fondo
	rig = _watch_rig(w, 0.0)
	body.clear()
	for c in rig.get_children():
		if c.slot != &"strap":
			body.append(c)
	await _shot(rig, label + "_fondo", Vector3(0, 0, PI), 0.35, 0.75, body)


func _watch_rig(w: WatchInstance, gap: float) -> Node3D:
	var rig := Node3D.new()
	var order := [&"strap", &"caseback", &"movement", &"case", &"crown", &"dial", &"hands", &"bezel", &"crystal"]
	for s in w.model.slots:
		var n := PartBuilder.build(w.part(s.slot), s)
		n.position = s.local_position
		if gap > 0.0:
			var k := order.find(s.slot) - 3
			n.position.y += k * gap
			if s.slot == &"crown":
				n.position.x += 0.012
		rig.add_child(n)
	return rig
