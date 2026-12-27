extends SceneTree
## Fotos de un modelo importado (.glb) desde varios ángulos. Ejecutar con ventana:
## Godot --path game -s res://tests/model_viewer.gd -- res://assets/models/reloj_nautel.glb
var cam: Camera3D
var count := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var path: String = OS.get_cmdline_user_args()[0]
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.62, 0.68, 0.76)
	sm.sky_horizon_color = Color(0.86, 0.87, 0.88)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var model: Node3D = load(path).instantiate()
	root.add_child(model)
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	print("AABB ", box)
	cam = Camera3D.new()
	cam.fov = 35
	root.add_child(cam)
	var c := box.get_center()
	var dist := box.size.length() / 2.0 / sin(deg_to_rad(17.5)) * 0.75
	cam.near = dist * 0.01
	for v in [[0.35, 0.8, 1.0], [0.0, 1.45, 0.55], [1.2, 0.25, 1.0], [0.6, -0.9, 0.8]]:
		var dir := Vector3(sin(v[0]) * cos(v[1]), sin(v[1]), cos(v[0]) * cos(v[1]))
		cam.position = c + dir * dist * v[2]
		cam.look_at(c, Vector3.UP if absf(v[1]) < 1.4 else Vector3.FORWARD)
		for i in 6:
			await process_frame
		count += 1
		root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/modelo_%d.png" % count)
	print("listo")
	quit()
