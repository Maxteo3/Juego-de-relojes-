extends SceneTree
## La pantalla de carga sale enseguida, no se congela y acaba en la tienda.
## Godot --headless --path game -s res://tests/boot_test.gd   (con ventana: -- <carpeta> para la foto)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := 0
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")
	await process_frame
	await process_frame
	var seen := Time.get_ticks_msec()
	var frames := 0
	var args := OS.get_cmdline_user_args()
	while Time.get_ticks_msec() - t0 < 60000 and (current_scene == null or current_scene.name == "Carga"):
		await process_frame
		frames += 1
		if frames == 60 and args.size() > 0:
			root.get_texture().get_image().save_png(args[0].path_join("carga.png"))
	await process_frame
	var ok: bool = current_scene != null and current_scene.get("player") != null
	if not ok:
		failed += 1
		print("FALLO: no se llega a la tienda")
	if frames < 10:
		failed += 1
		print("FALLO: la pantalla de carga se congela (%d cuadros)" % frames)
	print("RESULTADO: %d fallos (se ve a los %d ms, tienda a los %d ms, %d cuadros)" % [failed, seen, Time.get_ticks_msec(), frames])
	quit(failed)
