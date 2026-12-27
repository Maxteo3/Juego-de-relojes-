extends SceneTree
## Mide la fluidez con la tienda en marcha (sin sincronía vertical).
## Ejecutar con ventana: Godot --path game -s res://tests/fps_test.gd
## Para comparar con el otro modo gráfico: añadir --rendering-method forward_plus

const SECONDS := 6.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var gs = root.get_node("GameState")
	gs.money = 5000000
	gs.xp = 1450
	for f in main.furniture_nodes():
		f.free()
	for i in 3:
		var c = main.spawn_furniture({"uid": 901 + i, "type": "case_medium", "x": -3.5 + i * 3.0, "z": -2.5, "rot": 0})
		c.set_stock("kronel_basic", 5)
	main._open_store()
	var people := []
	for i in 4:
		var c = main.spawn_customer()
		people.append(c)
	# Fijos en el sitio y siempre a la vista: es el caso exigente.
	process_frame.connect(func():
		for i in people.size():
			if is_instance_valid(people[i]):
				people[i].position = Vector3(-3.0 + i * 1.8, 0, 0.6))
	main.player.position = Vector3(0, 0.1, 3.5)
	main.player.rotation.y = 0.0
	await create_timer(4.0).timeout
	await _measure("tienda")
	main.player.position = Vector3(0, 0.1, -3.5)
	main.player.rotation.y = PI
	await _measure("hacia la calle")
	main.player.position = Vector3(-3.0, 0.1, 8.0)
	main.player.rotation.y = -PI / 2.0
	await _measure("en la vereda")
	for a in OS.get_cmdline_user_args():
		root.get_texture().get_image().save_png(a)
	quit()


func _measure(view: String) -> void:
	await create_timer(0.5).timeout
	var times: Array[float] = []
	var end := Time.get_ticks_msec() + int(SECONDS * 1000)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() < end:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var total := 0.0
	for x in times:
		total += x
	times.sort()
	print("RESULTADO %s, %s: %.0f fps de media, peor 1%%: %.0f fps" % [RenderingServer.get_current_rendering_method(), view,
		1000.0 * times.size() / total, 1000.0 / times[int(times.size() * 0.99)]])
