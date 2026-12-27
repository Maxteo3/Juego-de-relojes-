extends SceneTree
## Lámina con los objetos del interior y del taller, uno por casilla.
## Godot --path game -s res://tests/object_studio.gd -- [herramientas|interior|banco]
## Guarda fotos_modelos/objetos_<grupo>.png

const TILE := Vector2i(640, 480)
var cam: Camera3D
var floor_mi: MeshInstance3D
var shots: Array[Image] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var group: String = a[0] if a.size() else "herramientas"
	root.size = TILE
	_studio()
	match group:
		"herramientas":
			for id in ["caseback_wrench", "bezel_knife", "crystal_press", "hand_levers", "loupe", "cleaner", "polisher", "oiler", "oiler_pen"]:
				await _shot(ToolProps.build(id), 0.65, 0.6)
		"interior":
			await _interior()
		"banco":
			await _bench()
	var cols := 3
	var rows := ceili(shots.size() / float(cols))
	var sheet := Image.create(TILE.x * cols, TILE.y * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		shots[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % cols, i / cols) * TILE)
	var file := ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/objetos_%s.png" % group).simplify_path()
	sheet.save_png(file)
	print("LAMINA ", file)
	quit()


func _interior() -> void:
	var sign_node = load("res://scripts/world/open_sign.gd").new()
	root.add_child(sign_node)
	root.remove_child(sign_node)
	await _shot(sign_node, 0.4, 0.2, true)
	var s2 = load("res://scripts/world/open_sign.gd").new()
	root.add_child(s2)
	s2.set_open(true)
	await create_timer(1.3).timeout
	root.remove_child(s2)
	await _shot(s2, -0.3, 0.1, true)
	var door := AutoDoor.new()
	root.add_child(door)
	door.setup(null)
	root.remove_child(door)
	await _shot(door, 0.35, 0.1, true)
	for t in ["case_small", "case_medium", "case_wall", "case_island"]:
		var f = load("res://scripts/world/display_case.gd").new()
		root.add_child(f)
		f.setup(load("res://scripts/core/furniture_catalog.gd").get_def(t), 1)
		f.set_stock("kronel_basic", 3)
		f.open_glass(0.0 if t != "case_small" else 99.0)
		await create_timer(0.6).timeout
		root.remove_child(f)
		await _shot(f, 0.5, 0.4, true)
	root.get_node("Luz").queue_free()
	root.get_node("Sol").queue_free()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	main.hud.visible = false
	var c := Camera3D.new()
	c.fov = 45.0
	root.add_child(c)
	for v in [[Vector3(4.2, 1.6, -1.2), Vector3(5.5, 1.05, -1.8)], [Vector3(-0.6, 1.6, 1.2), Vector3(0.5, 1.2, 5.0)]]:
		c.position = v[0]
		c.look_at(v[1])
		c.make_current()
		await _grab()
	# Desde la calle: puerta cerrada, abierta (con alguien delante) y de cerca.
	for v in [[Vector3(1.5, 1.6, 9.5), Vector3(0.3, 1.5, 5.0), 0.0], [Vector3(-1.5, 1.6, 9.0), Vector3(0, 1.4, 5.0), 3.2], [Vector3(0.9, 1.6, 6.9), Vector3(0.1, 1.5, 5.1), 0.0]]:
		main.player.position = Vector3(0, 0.1, 1.0 + v[2])
		main.player.frozen = true
		c.position = v[0]
		c.look_at(v[1])
		c.make_current()
		await create_timer(2.0).timeout
		await _grab()


func _bench() -> void:
	root.get_node("Luz").queue_free()
	root.get_node("Sol").queue_free()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	root.get_node("GameState").add_used_watch(WatchFactory.create(load("res://data/watches/diver_1968.tres"), 5, 0.3))
	main._enter_bench()
	var b = main.bench
	main.hud.visible = false
	b._ui_layer.visible = false
	var c := Camera3D.new()
	c.fov = 45.0
	c.near = 0.01
	b.add_child(c)
	for v in [[Vector3(0.0, 1.45, 0.85), Vector3(0, 0.8, 0)], [Vector3(0.75, 1.3, 0.7), Vector3(0.1, 0.85, -0.05)],
			[Vector3(-0.2, 1.05, 0.5), Vector3(-0.2, 0.78, 0.2)], [Vector3(-0.45, 1.0, 0.15), Vector3(-0.2, 0.8, -0.2)],
			[Vector3(0.24, 1.0, 0.5), Vector3(0.24, 0.8, 0.17)]]:
		c.look_at_from_position(b.to_global(v[0]), b.to_global(v[1]))
		c.make_current()
		await _grab()
	b.select_tool("bezel_knife")
	b.cam.camera.make_current()
	await create_timer(0.8).timeout
	await _grab()


func _grab() -> void:
	for i in 6:
		await process_frame
	shots.append(root.get_texture().get_image())
	shots[-1].resize(TILE.x, TILE.y)


func _studio() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.7, 0.72, 0.75)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.93, 1.0)
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	we.name = "Luz"
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	root.add_child(sun)
	floor_mi = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.44, 0.46)
	floor_mi.material_override = fm
	root.add_child(floor_mi)
	cam = Camera3D.new()
	cam.fov = 35.0
	root.add_child(cam)


## Los objetos pequeños se amplían: la sombra y la cámara no llevan bien los milímetros.
func _shot(node: Node3D, yaw: float, pitch: float, still := false) -> void:
	root.add_child(node)
	if still:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	node.position = Vector3.ZERO
	var box := ModelLibrary.bounds(node, Transform3D.IDENTITY)
	var k := 1.5 / box.size.length()
	node.scale = Vector3.ONE * k
	floor_mi.position.y = box.position.y * k - 0.002
	var center := box.get_center() * k
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = center + dir * 2.6
	cam.look_at(center)
	cam.make_current()
	await _grab()
	node.queue_free()
	await process_frame
