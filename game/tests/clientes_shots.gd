extends SceneTree
## Fotos de clientes al azar y de cerca. Godot --path game -s res://tests/clientes_shots.gd -- <carpeta>
const FIT := Vector3(0.6, 1.8, 0.5)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	seed(11)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.75, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.7
	we.environment = e
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	for page in 2:
		var all := []
		for i in 14:
			var r := PersonLook.create(PersonLook.pick(0.35), FIT)
			root.add_child(r)
			r.position = Vector3((i % 7 - 3) * 0.85, 0 if i < 7 else -2.1, 0)
			r.rotation.y = 0.0 if page == 0 else [0.0, 0.7, PI].pick_random()
			all.append(r)
		cam.position = Vector3(0, -0.1, 8.3)
		cam.rotation = Vector3.ZERO
		await create_timer(0.7).timeout
		root.get_texture().get_image().save_png(out.path_join("clientes_%d.png" % page))
		for r in all:
			r.free()
	# De cerca: todos los accesorios en los dos cuerpos.
	var k := 0
	for x in [["persona_cliente", ["glasses"], 0.0, 0], ["persona_cliente", ["beanie", "scarf"], 0.85, 5], ["persona_cliente", ["visor", "glasses"], 0.4, 4],
			["persona_cliente", [], 0.85, 0], ["persona_vendedor", ["glasses"], 0.0, 1], ["persona_vendedor", [], 0.0, 5]]:
		var l := PersonLook._roll(0.0 if x[0] == "persona_cliente" else 1.0)
		l["height"] = 1.0
		l["girth"] = 1.0
		l["beard"] = x[2]
		l["skin"] = PersonLook.SKINS[x[3]]
		l["hair"] = PersonLook.HAIRS[k % 7]
		l["extras"] = x[1].map(func(n): return [n, Color("8a2f35") if n != "glasses" else Color("1a1a1c")])
		for side in 2:
			var r := PersonLook.create(l, FIT)
			root.add_child(r)
			r.position = Vector3((k - 2.5) * 0.42, -0.5 * side, 0)
			r.rotation.y = 1.0 * side
		k += 1
	cam.position = Vector3(0, 1.32, 2.55)
	await create_timer(0.7).timeout
	root.get_texture().get_image().save_png(out.path_join("clientes_cara.png"))
	quit()
