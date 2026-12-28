extends SceneTree
## Tiempo de arranque y memoria de vídeo, mirando a los cuatro lados y con el ordenador abierto.
## Con ventana: Godot --path game -s res://tests/startup_test.gd


func _initialize() -> void:
	_run.call_deferred()


func _mb(what: int) -> int:
	return int(Performance.get_monitor(what) / 1048576)


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_msec()
	var scene = load("res://scenes/main.tscn")
	var t1 := Time.get_ticks_msec()
	var main = scene.instantiate()
	root.add_child(main)
	var t2 := Time.get_ticks_msec()
	await process_frame
	await process_frame
	print("ARRANQUE motor %d ms, archivos %d ms, tienda %d ms, primeros cuadros %d ms, total %d ms" % [
		t0, t1 - t0, t2 - t1, Time.get_ticks_msec() - t2, Time.get_ticks_msec()])
	await create_timer(2.0).timeout
	var peak := 0
	for i in 4:
		main.player.position = Vector3(0, 0.1, 3.5)
		main.player.rotation.y = i * PI / 2
		await create_timer(1.0).timeout
		var v := _mb(Performance.RENDER_VIDEO_MEM_USED)
		peak = maxi(peak, v)
		print("MEMORIA %d°: %d MB (texturas %d)" % [i * 90, v, _mb(Performance.RENDER_TEXTURE_MEM_USED)])
	var pc = main.computer_ui
	pc.open_panel()
	for i in pc.tabs.get_tab_count():
		pc.tabs.current_tab = i
		var worst := 0
		var until := Time.get_ticks_msec() + 700
		var last := Time.get_ticks_msec()
		while Time.get_ticks_msec() < until:
			await process_frame
			worst = maxi(worst, Time.get_ticks_msec() - last)
			last = Time.get_ticks_msec()
		print("PESTAÑA %s: el cuadro más lento %d ms" % [pc.tabs.get_tab_title(i), worst])
		peak = maxi(peak, _mb(Performance.RENDER_VIDEO_MEM_USED))
	print("RESULTADO: arranque %.1f s, máximo %d MB de vídeo" % [t2 / 1000.0, peak])
	quit()
