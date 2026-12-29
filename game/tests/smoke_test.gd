extends SceneTree
## Juega una partida de forma automática: muebles, camión, ventas, vendedor, vitrina de ocasión,
## banco de trabajo, ampliación y guardado.
## Ejecutar: Godot --headless --path game -s res://tests/smoke_test.gd

const Pricing = preload("res://scripts/core/pricing.gd")
const Hood = preload("res://scripts/world/neighborhood.gd")
const ShellScript = preload("res://scripts/world/store_shell.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const TIMEOUT_MS := 180000

var main
var gs
var frame := 0
var step := 0
var failed := 0
var money_before := 0
var xp_before := 0
var lot_watch: WatchInstance
var used_case
var _t0 := 0


func _initialize() -> void:
	seed(7)
	gs = root.get_node("GameState")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))
	main = load("res://scenes/main.tscn").instantiate()
	main.robbery_chance = 0.0  # sin robos al azar en la prueba
	root.add_child(main)
	_t0 = Time.get_ticks_msec()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func _process(_delta: float) -> bool:
	frame += 1
	if Time.get_ticks_msec() - _t0 > TIMEOUT_MS:
		check(false, "tiempo agotado en el paso %d" % step)
		return _finish()
	match step:
		0:
			if frame < 5:
				return false
			_step_furniture()
			check(gs.order("kronel_basic", 1), "pedir una caja")
			check(get_nodes_in_group("boxes").is_empty() and main.truck != null, "la caja viene en camión")
			Engine.time_scale = 8.0
			step = 1
		1:
			var boxes := get_nodes_in_group("boxes")
			if boxes.size() == 1 and main.pending_deliveries.is_empty() and main.truck.state == main.truck.State.LEAVING:
				_step_stock(boxes[0])
				_step_bench()
				main._open_store()
				check(main.phase == main.Phase.OPEN, "tienda abierta")
				main._spawn_timer = 9999.0
				main.spawn_customer("buyer")
				step = 2
		2:
			var c = main.register.front_ready()
			if c:
				check(c.carrying_id == "kronel_basic", "el cliente camina, coge un reloj y hace cola")
				money_before = gs.money
				xp_before = gs.xp
				var bought: int = c.carrying_count
				main._open_checkout(c)
				check((main.card.active or main.cash.active) and main.player.frozen, "se abre la caja registradora")
				_pay(main.cash if main.cash.active else main.card)
				check(gs.money == money_before + 2900 * bought, "cobra el precio de los %d que lleva" % bought)
				check(gs.xp == xp_before + bought * gs.sale_xp(2900), "la venta da experiencia")
				gs.xp = 320  # nivel 3: aparecen vendedores
				gs.money += 10000000
				main.spawn_customer("seller")
				step = 3
		3:
			var c = main.register.front_ready()
			if c:
				check(c.is_seller(), "llega un vendedor al mostrador")
				main._open_checkout(c)
				var ui = main.seller_ui
				check(ui.visible, "se abre la ventana del vendedor")
				ui.check()
				check(c.offer["watch"].auth_checked == 1, "se comprueba con la lupa")
				var n: int = gs.used_inventory.size()
				xp_before = gs.xp
				check(ui.buy(), "compras el reloj")
				check(gs.used_inventory.size() == n + 1, "el reloj va al almacén")
				check(gs.xp >= xp_before + gs.XP_BUY_FROM_SELLER, "comprar da experiencia")
				check(not ui.visible and not main.player.frozen, "se cierra la ventana")
				_step_used_case()
				main.spawn_customer("buyer")
				step = 4
		4:
			var c = main.register.front_ready()
			if c:
				check(c.carrying_used == lot_watch, "el cliente coge el reloj usado")
				check(used_case.displayed().is_empty(), "la vitrina de ocasión queda vacía")
				money_before = gs.money
				main._open_checkout(c)
				_pay(main.cash if main.cash.active else main.card)
				check(gs.money == money_before + lot_watch.list_price, "cobra el reloj usado")
				check(not gs.used_inventory.has(lot_watch), "sale del inventario")
				_step_expansion()
				main.cases()[0].set_stock("vantor_sport", 3)
				main.clock = main.CLOSE_MINUTE
				step = 5
		5:
			if main.phase == main.Phase.SUMMARY:
				check(main.summary_ui.visible, "resumen del día visible")
				main.summary_ui.close_panel()
				check(gs.day == 2, "pasa al día 2")
				check(FileAccess.file_exists(gs.SAVE_PATH), "partida guardada")
				gs.load_game()
				check(gs.furniture.size() == 5, "muebles guardados (%d)" % gs.furniture.size())
				check(gs.expansion == 1, "ampliación guardada")
				check(gs.used_inventory.size() == 1, "reloj del vendedor guardado")
				var stocked := 0
				for f in gs.furniture:
					stocked += int(f.get("stock_count", 0))
				check(stocked == 3, "relojes en vitrinas guardados")
				return _finish()
	return false


func _step_furniture() -> void:
	check(main.furniture_nodes().size() == 2 and main.cases().size() == 2, "empieza con 2 vitrinas pequeñas")
	var small := Furn.get_def("case_small")
	check(main.can_place(small, Vector3(-3.5, 0, 0.25), 0), "se puede colocar en un hueco libre")
	check(not main.can_place(small, Vector3(3.0, 0, 1.0), 0), "no se puede tapar el mostrador")
	check(not main.can_place(small, Vector3(0, 0, 4.2), 0), "no se puede tapar la puerta")
	check(not main.can_place(small, Vector3(-3.5, 0, -1.8), 0), "no se puede encima de otra vitrina")
	check(not main.can_place(small, Vector3(-3.5, 0, -8.0), 0), "no se puede fuera del local")
	var m: int = gs.money
	main._on_buy_furniture("case_small")
	check(main.placement.active, "modo colocar activo")
	main.placement.set_target(Vector3(-3.5, 0, 0.25))
	check(main.placement.valid and main.placement.confirm(), "coloca la vitrina")
	check(not main.placement.active and main.cases().size() == 3, "hay 3 vitrinas")
	check(gs.money == m - 12000, "la vitrina se paga una sola vez")
	var moved = main.cases()[2]
	main.start_move(moved)
	main.placement.set_target(Vector3(-3.5, 0, 0.5))
	main.placement.rotate_step()
	check(main.placement.confirm(), "mueve la vitrina")
	check(moved.position.is_equal_approx(Vector3(-3.5, 0, 0.5)) and moved.rot_steps == 1 and moved.visible, "nueva posición y giro")
	check(gs.money == m - 12000, "mover no cuesta dinero")
	check(gs.furniture.size() == 3, "estado de muebles actualizado")
	# El camino de los clientes no atraviesa muebles
	var path: Array = main.nav_path(main.door_inside, main.cases()[0].front_point())
	var clear := path.size() > 0
	for p in path:
		for f in main.furniture_nodes():
			if f.footprint().has_point(Vector2(p.x, p.z)):
				clear = false
	check(clear, "el camino esquiva los muebles (%d puntos)" % path.size())


func _step_stock(box) -> void:
	var r: Rect2 = Hood.DELIVERY_RECT
	check(r.grow(0.1).has_point(Vector2(box.position.x, box.position.z)), "la caja queda en la zona de entrega de fuera")
	main.player.pick_up(box)
	check(main.player.held_box == box, "el jugador coge la caja")
	var c0 = main.cases()[0]
	var c1 = main.cases()[1]
	for i in 4:
		c0.place_from_box(box, main.player)
	check(c0.count == 4 and c0.watch_id == "kronel_basic" and not c0.can_accept("kronel_basic"), "vitrina pequeña llena con 4")
	check(not c1.can_accept("vantor_sport") or c1.count == 0, "vitrina vacía acepta cualquiera")
	c1.place_from_box(box, main.player)
	c1.place_from_box(box, main.player)
	check(c1.count == 2 and main.player.held_box == null, "la caja vacía desaparece")
	check(not c1.can_accept("vantor_sport"), "no mezcla modelos")


func _step_bench() -> void:
	main._enter_bench()
	check(main.bench.active and main.player.frozen and not main.ui_layer.visible, "entra al banco")
	check(main.bench.watch == null, "sin relojes el banco está vacío")
	main._exit_bench()
	gs.xp = 100  # nivel 2: banco de relojero
	gs.money += 200000
	main._on_buy_furniture("workbench")
	main.placement.set_target(Vector3(-4.5, 0, 2.0))
	check(main.placement.confirm(), "coloca el banco de relojero")
	check(gs.has_workbench(), "tienes banco")
	lot_watch = gs.buy_lot(99)
	check(lot_watch != null, "compra un lote sorpresa")
	main._enter_bench()
	check(main.bench.watch == lot_watch and lot_watch.location == "bench", "el lote aparece en el banco")
	check(main.bench.tool_props.size() == 9, "herramientas y máquinas sobre la mesa")
	main.bench.select_tool("loupe")
	check(not main.bench.tool_props["loupe"].visible and main.bench._held != null, "la lupa pasa a la mano")
	main.bench.next_view()
	check(main.bench.view_index == 1, "cambia de vista")
	main._exit_bench()
	check(not main.bench.active and not main.player.frozen and main.player.camera.current, "vuelve a la tienda")


func _step_used_case() -> void:
	main._on_buy_furniture("case_used")
	main.placement.set_target(Vector3(2.0, 0, -1.85))
	check(main.placement.confirm(), "coloca una vitrina de ocasión")
	used_case = main.used_cases()[0]
	main._open_used_case(used_case)
	var ui = main.used_case_ui
	check(ui.visible, "se abre la gestión de la vitrina")
	lot_watch.list_price = 100
	ui._put(lot_watch)
	check(used_case.displayed() == [lot_watch] and lot_watch.location.begins_with("case:"), "el reloj está en la vitrina")
	ui.close_panel()
	for c in main.cases():
		c.set_stock("", 0)


func _step_expansion() -> void:
	gs.xp = gs.LEVEL_XP[gs.GATES[4] - 1]  # nivel 10
	var tab = main.computer_ui.expansion
	tab._buy()
	check(gs.expansion == 1, "compra la ampliación")
	check(ShellScript.interior(1).has_point(Vector2(0, -4)), "la tienda tiene más fondo")
	check(main.can_place(Furn.get_def("case_small"), Vector3(-4.5, 0, -4.5), 0), "se puede amueblar la ampliación")


func _pay(ui) -> void:
	if ui == main.card:
		ui.typed = ui.total + 1
		ui.confirm()
		check(ui.stage == "importe", "importe de tarjeta incorrecto no cobra")
		ui.typed = ui.total
		ui.confirm()
		ui.finish()  # sin esperar la animación
		check(not ui.active and not main.player.frozen, "venta cerrada")
	else:
		ui.receive()
		var due := Pricing.change_due(ui.paid, ui.total)
		ui._add(due + 1)
		ui._confirm_cash()
		check(ui.active, "cambio incorrecto no cierra la venta")
		ui._clear_given()
		ui._add(due)
		ui._confirm_cash()
		check(not ui.active and not main.player.frozen, "venta cerrada")


func _finish() -> bool:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))
	print("RESULTADO: %d fallos" % failed)
	Engine.time_scale = 1.0
	quit(1 if failed > 0 else 0)
	return true
