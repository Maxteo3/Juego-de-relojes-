extends SceneTree
## Fotos de la calle y del local, para revisar los modelos.
## Ejecutar con ventana: Godot --path game -s res://tests/street_shots.gd  (quedan en fotos_modelos/calle)

const SHOTS := [["1_fachada", Vector3(-3.5, 1.7, 13.5), Vector3(0.5, 1.7, 5.0)], ["2_casas", Vector3(-3.0, 1.7, 7.0), Vector3(3.0, 2.6, 24.0)],
	["3_casa_de_cerca", Vector3(-3.5, 1.9, 15.0), Vector3(-6.0, 2.6, 21.0)], ["4_panaderia", Vector3(-9.5, 1.7, 10.5), Vector3(-14.0, 2.0, 5.0)],
	["5_floreria", Vector3(9.0, 1.7, 10.0), Vector3(13.0, 1.9, 5.0)], ["6_vereda", Vector3(4.0, 1.7, 7.0), Vector3(20.0, 2.0, 8.2)],
	["7_interior", Vector3(0.0, 1.65, -4.0), Vector3(0.6, 1.3, 5.0)], ["8_interior_fondo", Vector3(3.5, 1.65, 4.2), Vector3(-2.5, 1.0, -5.0)],
	["9_auto", Vector3(-4.2, 1.3, 10.6), Vector3(-1.2, 0.6, 13.6)], ["10_auto_atras", Vector3(7.0, 1.4, 10.8), Vector3(3.8, 0.6, 13.6)]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/calle").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var t := Time.get_ticks_msec()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	print("montar el juego: %d ms" % (Time.get_ticks_msec() - t))
	await create_timer(0.5).timeout
	main.hud.visible = false
	main.player.set_physics_process(false)
	main.player.set_process(false)
	var street = main.get_node("Calle")
	street.set_process(false)
	for i in 2:
		var car: Node3D = street.spawn_car()
		car.position.x = -1.2 + i * 5.0
	for s in SHOTS:
		main.player.camera.global_position = s[1]
		main.player.camera.look_at(s[2])
		await create_timer(0.15).timeout
		root.get_texture().get_image().save_png(out.path_join(s[0] + ".png"))
	# La puerta abierta: las hojas no deben atravesar la fachada.
	main.player.global_position = Vector3(0, 0.1, 6.0)
	main.player.camera.global_position = Vector3(1.2, 1.7, 9.0)
	main.player.camera.look_at(Vector3(0.3, 1.4, 5.0))
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(out.path_join("11_puerta_abierta.png"))
	quit()
