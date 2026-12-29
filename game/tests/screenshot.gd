extends SceneTree
## Guarda capturas del juego en user:// (para revisar el aspecto). Ejecutar con ventana.

var main
var gs
var frame := 0
var _seller


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	frame += 1
	match frame:
		3:
			gs = root.get_node("GameState")
			gs.money = 5000000
			gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1] + 100  # nivel 20
			_furnish()
			print("inicio t=", Time.get_ticks_msec())
			gs.licenses.append("lumea_rose")
			gs.order("lumea_rose", 1)
			_place_player(Vector3(5.0, 0.1, 6.6), PI / 2, -0.12)
		480:
			print("camion: ", main.truck.position if main.truck else "ninguno", " estado ", main.truck.state if main.truck else -1, " cajas ", get_nodes_in_group("boxes").size(), " t=", Time.get_ticks_msec())
			_shot("v2_1_calle_camion.png")
			_place_player(Vector3(-9.5, 0.1, 12.0), deg_to_rad(-140), -0.1)
		520:
			_shot("v2_2_barrio.png")
			_place_player(Vector3(0.5, 0.1, 3.6), 0.15, -0.2)
			main._open_store()
			for i in 3:
				main.spawn_customer("buyer")
		900:
			_shot("v2_3_interior.png")
			_place_player(Vector3(1.2, 0.1, 2.5), -0.94, -0.25)
		915:
			_shot("v2_3b_caja_y_ordenador.png")
			main._open_computer()
			main.computer_ui.tabs.current_tab = 0
		930:
			_shot("v2_4_pc_pedidos.png")
			main.computer_ui.tabs.current_tab = 1
		960:
			_shot("v2_5_pc_licencias.png")
			main.computer_ui.tabs.current_tab = 2
		990:
			_shot("v2_6_pc_muebles.png")
			main.computer_ui.tabs.current_tab = 3
		1020:
			_shot("v2_7_pc_ampliacion.png")
			main._on_buy_furniture("case_medium")
			_place_player(Vector3(-2.0, 0.1, 0.8), 0.6, -0.55)
		1060:
			_shot("v2_8_colocar.png")
			main.placement.cancel()
			_seller = main.spawn_customer("seller")
			main._open_checkout(_seller)
		1090:
			_shot("v2_9_vendedor.png")
			main.seller_ui.check()
		1110:
			_shot("v2_10_vendedor_comprobado.png")
			main.seller_ui.close_panel()
			main._open_used_case(main.used_cases()[0])
		1140:
			_shot("v2_11_vitrina_ocasion.png")
			main.used_case_ui.close_panel()
			main._enter_bench()
		1200:
			_shot("v2_12_banco.png")
			main.bench.select_tool("crystal_press")
			main.bench.set_view(5)
		1260:
			_shot("v2_13_banco_herramientas.png")
			quit()
			return true
	return false


func _furnish() -> void:
	for f in main.furniture_nodes():
		f.free()
	var items := [
		{"type": "case_small", "x": -3.5, "z": -4.55, "rot": 0, "stock": "kronel_basic", "n": 4},
		{"type": "case_medium", "x": -0.5, "z": -4.45, "rot": 0, "stock": "atria_chrono", "n": 7},
		{"type": "case_wall", "x": -5.6, "z": -2.2, "rot": 1, "stock": "solenne_classic", "n": 10},
		{"type": "case_island", "x": -2.0, "z": -1.2, "rot": 0, "stock": "mareva_tourbillon", "n": 5},
		{"type": "case_used", "x": 2.8, "z": -4.5, "rot": 0},
		{"type": "workbench", "x": -4.6, "z": 2.2, "rot": 0},
		{"type": "plant", "x": 5.5, "z": 4.4, "rot": 0},
		{"type": "customer_bench", "x": 2.6, "z": -2.6, "rot": 2},
	]
	for e in items:
		e["uid"] = gs.new_uid()
		var f = main.spawn_furniture(e)
		if e.has("stock"):
			f.set_stock(e["stock"], e["n"])
	gs.furniture.append({"uid": 1, "type": "workbench", "x": 0, "z": 0, "rot": 0})
	for i in 3:
		gs.buy_lot(100 + i)
	var uc = main.used_cases()[0]
	var w: Array = gs.storage_watches()
	uc.place(w[0], 0)
	uc.place(w[1], 2)
	main._sync_furniture()
	main._rebuild_nav()


func _place_player(p: Vector3, yaw: float, pitch: float) -> void:
	main.player.position = p
	main.player.rotation.y = yaw
	main.player._pitch = pitch
	main.player.camera.rotation.x = pitch


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OS.get_user_data_dir() + "/" + name)
	print("guardada " + OS.get_user_data_dir() + "/" + name)
