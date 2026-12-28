extends SceneTree
## Fotos de los clientes en varias posturas. Godot --path game -s res://tests/clientes_shots.gd -- <carpeta> <desde> <hasta>
func _initialize(): _run.call_deferred()
func _run():
	var a := OS.get_cmdline_user_args()
	var ids := []
	for g in ["mujer", "hombre"]:
		for i in range(1, 11): ids.append("persona_%s_%02d" % [g, i])
	ids = ids.slice(int(a[1]), int(a[2]))
	root.size = Vector2i(1600, 900)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.72, 0.75, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.7
	we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 30; root.add_child(cam)
	var rigs := []
	for id in ids:
		var t := Time.get_ticks_msec()
		var r := PersonLook.create(id)
		print(id, " ", Time.get_ticks_msec() - t, " ms  alto ", r.height() if r else -1.0)
		rigs.append(r); root.add_child(r); r.set_process(false)
	var shots := [["quieto", 0, 0.0, 0.0], ["reloj", PersonRig.Pose.HOLD, 0.45, 0.0], ["paso", 0, 1.2, 1.4], ["paso2", 0, 0.3, 1.4], ["atras", 0, PI, 1.4], ["piensa", PersonRig.Pose.THINK, 0.3, 0.0]]
	for s in shots:
		var i := 0
		for r in rigs:
			r.pose = s[1]; r.position = Vector3(0, 0, 0)
			for k in 60 + i * 5:
				if s[3] > 0: r.position += r.global_transform.basis.z * s[3] / 60.0
				r._process(1 / 60.0)
			r.position = Vector3((i - (rigs.size() - 1) / 2.0) * 0.95, 0, 0); r.rotation.y = s[2]; r.force_update_transform()
			i += 1
		cam.position = Vector3(0, 0.93, 4.9)
		await create_timer(0.3).timeout
		root.get_texture().get_image().save_png(a[0].path_join("v_%s_%s.png" % [a[1], s[0]]))
	quit()
