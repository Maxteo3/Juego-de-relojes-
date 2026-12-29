extends SceneTree
## Capturas de la pantalla: qué se ve al apuntar a cada cosa, en la calle y en el banco.
## Ejecutar con ventana: Godot --path game -s res://tests/hud_shots.gd
## Quedan en "fotos_modelos/pantalla". No guarda la partida.

var main
var gs
var out := ""


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _wait(0.5)
	gs = root.get_node("GameState")
	out = ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/pantalla").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	for f in main.furniture_nodes():
		f.free()
	gs.money = 5000000
	gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1] + 100  # nivel 20
	var c = main.spawn_furniture({"uid": 901, "type": "case_medium", "x": -2.0, "z": -2.0, "rot": 0})
	c.set_stock("kronel_basic", 5)
	main.spawn_furniture({"uid": 902, "type": "workbench", "x": -4.5, "z": 2.0, "rot": 0})
	main._sync_furniture()
	gs.buy_lot(100)
	main.hud.refresh()
	_look(Vector3(0, 0.1, 3.0), Vector3(0.0, 1.9, -5.0))
	await _wait(7.0)
	await _shot("1_nada")
	_look(Vector3(-2.0, 0.1, -0.4), c.global_position + Vector3(0, 0.8, 0))
	await _shot("2_vitrina")
	_look(Vector3(3.0, 0.1, -8.2), Vector3(3.0, 0.9, -9.45))
	await _shot("3_ordenador")
	var b = main._make_box("kronel_basic", 3)
	_look(b.position + Vector3(0, 0.1 - b.position.y, 1.2), b.position)
	await _shot("4_caja")
	main.player.pick_up(b)
	_look(Vector3(-2.0, 0.1, -0.4), c.global_position + Vector3(0, 0.8, 0))
	await _shot("5_con_caja")
	main.player.drop_box()
	main.start_move(c)
	await _shot("6_mover")
	main.placement.cancel()
	var car: Node3D = main.get_node("Calle").spawn_car()
	car.position.x = 6.0
	_look(Vector3(0.0, 0.1, 7.0), Vector3(0.5, 1.0, 13.6))
	await _shot("7_calle", 0.45)
	main._enter_bench()
	await _wait(1.0)
	Input.warp_mouse(Vector2(640, 300))
	await _shot("8_banco_pieza")
	main.bench.set_view(5)
	await _shot("9_banco_herramientas", 1.2)
	quit()


func _look(pos: Vector3, at: Vector3) -> void:
	var p = main.player
	p.position = pos
	p.velocity = Vector3.ZERO
	var d := at - (pos + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.camera.rotation.x = p._pitch


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(n: String, wait := 0.7) -> void:
	await _wait(wait)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("captura ", n)
