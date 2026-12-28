extends SceneTree
## Precio frente al mercado: cuántos compran, cuántos se llevan, qué dicen y cómo se cambia.
## Godot --headless --path game -s res://tests/price_test.gd
## Con ventana y una carpeta (-- <carpeta>) guarda además fotos.

const Pricing = preload("res://scripts/core/pricing.gd")

var failed := 0
var out := ""
var main
var gs


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


## De 4000 clientes: [cuántos compran, relojes por cliente que compra].
func _crowd(pct: int, market := 2900) -> Array:
	var p := market * pct / 100
	var buyers := 0
	var units := 0
	for i in 4000:
		if randf() < Pricing.buy_probability(p, market):
			buyers += 1
			units += Pricing.units_wanted(p, market, 8)
	return [buyers / 4000.0, float(units) / maxi(buyers, 1)]


## Un cliente que ya está mirando la primera vitrina, a punto de decidir.
func _browsing():
	var c = main.spawn_customer("buyer")
	c._wallet = 1.0
	c.target_case = main.cases()[0]
	c.visited.append(c.target_case)
	c.path = []
	c.position = c.target_case.front_point()
	c.state = c.State.BROWSE
	c._timer = 999.0
	return c


## Prepara el azar para que un cliente compre exactamente `n`.
func _seed_for(n: int, p: int) -> void:
	for s in 5000:
		seed(s)
		if randf() < Pricing.buy_probability(p, 2900) and Pricing.units_wanted(p, 2900, 4) == n:
			seed(s)
			return


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() else ""
	gs = root.get_node("GameState")
	seed(7)
	var last := [1.1, 9.0]
	for pct in [60, 80, 100, 110, 125, 150, 200]:
		var r := _crowd(pct)
		print("     al %d %% del mercado compran %.0f %% y se llevan %.2f" % [pct, r[0] * 100.0, r[1]])
		check(r[0] <= last[0] + 0.03 and r[1] <= last[1] + 0.05, "más caro, menos ventas (%d %%)" % pct)
		last = r
	check(_crowd(80)[1] > 1.6 and _crowd(100)[1] > 1.1, "barato o a precio de mercado se llevan varios")
	check(_crowd(150)[0] < 0.12 and _crowd(200)[0] == 0.0, "muy caro no compra casi nadie")
	check(_crowd(70, 199900)[1] < _crowd(70)[1], "de los de lujo se llevan menos")

	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	var vitrina = main.cases()[0]
	vitrina.set_stock("kronel_basic", 4)
	main._open_store()
	main._spawn_timer = 9999.0

	# Desde la vitrina.
	check(vitrina.get_prompt(main.player).begins_with("E: Precio"), "la vitrina ofrece cambiar el precio")
	vitrina.interact(main.player)
	var ui = main.price_ui
	check(ui.visible and main.player.frozen, "se abre la ventana del precio")
	ui.editor.slider.value = 150
	check(gs.get_price("kronel_basic") == 4350, "la barra pone el precio en % del mercado")
	await shot("precio_caro")
	ui.editor._step(-5)
	check(gs.get_price("kronel_basic") == 4210, "bajar un 5 %")
	ui.editor.spin.value = 20.3
	check(gs.get_price("kronel_basic") == 2030, "escribir el precio a mano")
	await shot("precio_ganga")
	ui.editor.set_cents(2900)
	ui.close_panel()
	check(not main.player.frozen, "se cierra la ventana del precio")

	# Carísimo: se va enfadado y queda apuntado.
	gs.set_price("kronel_basic", 5800)
	var c = _browsing()
	c._decide()
	check(c.state == c.State.LEAVE and c._bubble.text == "¡Es un robo!", "carísimo: se va")
	check(gs.day_stats["lost"] == 1 and gs.day_stats["lost_price"] == 1, "se apunta que fue por el precio")
	await shot("cliente_robo")
	c.queue_free()

	# Barato: se lleva tres, los paga y cuentan como tres ventas.
	gs.set_price("kronel_basic", 2030)
	c = _browsing()
	if out != "":
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.look_at_from_position(c.position + Vector3(1.1, 1.75, 0.75), c.position + Vector3(0, 1.25, -0.1), Vector3.UP)
		cam.fov = 50
		cam.make_current()
	_seed_for(3, 2030)
	c._decide()
	check(c.carrying_count == 3 and vitrina.count == 1 and c.price == 6090, "barato: se lleva tres (%s)" % c.carrying_name())
	await create_timer(1.45).timeout
	await shot("cliente_tres")
	main.player.camera.make_current()
	Engine.time_scale = 6.0
	var t0 := Time.get_ticks_msec()
	while main.register.front_ready() == null and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	Engine.time_scale = 1.0
	check(main.register.front_ready() == c, "llega a la caja")
	main._open_panel()
	var money: int = gs.money
	main.card.open_for(c)
	await create_timer(0.6).timeout
	await shot("cobro_tres")
	main.card.typed = main.card.total
	main.card.confirm()
	main.card.finish()
	check(gs.money == money + 6090 and gs.day_stats["sales"] == 3, "cobra los tres y cuenta tres ventas")

	# Si se cansa de esperar, los devuelve todos.
	vitrina.set_stock("kronel_basic", 4)
	c = _browsing()
	_seed_for(2, 2030)
	c._decide()
	check(vitrina.count == 2, "otro se lleva dos")
	c._give_up()
	check(vitrina.count == 4, "si se va sin pagar los devuelve")

	main._open_computer()
	main.computer_ui.orders.select("kronel_basic")
	await shot("precio_mayorista")
	print("RESULTADO: %d fallos" % failed)
	main.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)
