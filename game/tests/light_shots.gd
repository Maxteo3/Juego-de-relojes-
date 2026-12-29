extends SceneTree
## La tienda a distintas horas. Con ventana: Godot --path game -s res://tests/light_shots.gd -- <carpeta>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var gs = root.get_node("GameState")
	gs.reset()
	main.hud.visible = false
	main.player.set_physics_process(false)
	main.player.set_process(false)
	for c in main.cases():
		c.set_stock("kronel_basic", 4)
	var views := {"calle": [Vector3(5, 1.7, 15.5), Vector3(0, 2.2, 5)], "enfrente": [Vector3(0, 1.7, 6.0), Vector3(-3, 3.5, 20)], "salon": [Vector3(1.2, 1.7, 4.0), Vector3(-1.5, 1.0, -2.5)]}
	for h in [9.0, 13.0, 18.0, 18.75, 19.5, 21.0]:
		main.clock = h * 60.0
		for v in views:
			main.player.camera.global_position = views[v][0]
			main.player.camera.look_at(views[v][1])
			await create_timer(0.25).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("luz_%s_%02d.png" % [v, roundi(h * 10)]))
	# Cuánto cuesta cambiar el cielo.
	main.clock = 600.0
	main.phase = main.Phase.OPEN
	main._spawn_timer = 9999.0
	var worst := 0
	var sum := 0
	for i in 300:
		var t := Time.get_ticks_usec()
		await process_frame
		var d := Time.get_ticks_usec() - t
		worst = maxi(worst, d)
		sum += d
	print("CUADRO: medio %.1f ms, peor %.1f ms" % [sum / 300000.0, worst / 1000.0])
	quit()
