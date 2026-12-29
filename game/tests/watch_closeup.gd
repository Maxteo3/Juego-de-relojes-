extends SceneTree
## Primeros planos de los relojes: esfera y fondo, vistos desde arriba. Con "simples" al final, los
## demás modelos, con el fondo abierto (y en puentes.png, también sin puentes ni rotor).
## Godot --path game -s res://tests/watch_closeup.gd -- <carpeta> [zoom x z]  -> esferas.png y fondos.png

const N := 600


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var simple := args.has("simples")
	args.erase("simples")
	var ids: Array = WatchDisplay.NEW_WATCHES.keys() + ["diver_1968", "dress_1975", "field_1962"] if simple else WatchDisplay.FULL_WATCHES
	var out: String = args[0]
	# Opcional: acercar (0.4 = más cerca) y mirar a un costado (x, z en milímetros).
	var zoom := float(args[1]) if args.size() > 1 else 1.0
	var look := Vector3(float(args[2]), 0, float(args[3])) / 1000.0 if args.size() > 3 else Vector3.ZERO
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main._enter_bench()
	var bench = main.bench
	bench._ui_layer.visible = false
	main.ui_layer.visible = false
	bench.cam.enabled = false
	bench.set_process_unhandled_input(false)
	bench.set_physics_process(false)  # sin resaltar la pieza bajo el ratón
	var cam := Camera3D.new()
	cam.fov = 20.0
	cam.near = 0.01
	cam.environment = bench.cam.camera.environment  # la misma luz que ve el jugador
	bench.add_child(cam)
	cam.make_current()
	for view in ["esferas", "fondos", "puentes"] if simple else ["esferas", "fondos"]:
		var back: bool = view != "esferas"
		var sheet := Image.create(N * 4, N * ceili(ids.size() / 4.0), false, Image.FORMAT_RGB8)
		var i := 0
		for id: String in ids:
			bench.set_watch(load("res://workshop/modes.gd").sample(id))
			if back:
				if simple:
					for s in [&"strap", &"caseback"] + ([&"rotor", &"bridge"] if view == "puentes" else []):
						if bench.watch.part(s):
							bench.watch.remove(s)
							bench.nodes[s].visible = false
				bench.flip()
				await create_timer(0.7).timeout
			var at: Vector3 = bench.rig.global_position
			cam.look_at_from_position(at + Vector3(0.004, 0.125, 0.045) * zoom, at + look)
			await create_timer(0.3).timeout
			var img := root.get_texture().get_image()
			var s := img.get_height()
			img = img.get_region(Rect2i((img.get_width() - s) / 2, 0, s, s))
			img.resize(N, N, Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, N, N), Vector2i(i % 4, i / 4) * N)
			i += 1
		sheet.save_png(out.path_join(view + ".png"))
	print("LISTO")
	quit()
