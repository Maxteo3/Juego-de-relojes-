extends SceneTree
## Fotos del cobro en efectivo: el dinero en la mano del cliente, el cajón y la bandeja.
## Godot --path game -s res://tests/cash_shots.gd -- <carpeta>
var out := ""


func _initialize() -> void:
	_run.call_deferred()


func shot(n: String, wait := 0.9) -> void:
	await create_timer(wait).timeout
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	main.cases()[0].set_stock("kronel_basic", 4)
	main._open_store()
	main._spawn_timer = 9999.0
	main.spawn_customer("buyer")
	Engine.time_scale = 6.0
	var t0 := Time.get_ticks_msec()
	while main.register.front_ready() == null and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	Engine.time_scale = 1.0
	var c = main.register.front_ready()
	if c == null:
		printerr("El cliente no llegó a la caja")
		quit(1)
		return
	main.player.frozen = true
	main.cash.open_for(c)
	for paid: int in [5000, 88500]:  # uno solo y uno de cada
		main.cash._money.queue_free()
		main.cash._drop_clicks("recibir")
		main.cash.paid = paid
		main.cash._show_money()
		await shot("cobro_mano_%d" % (paid / 100))
	main.cash.receive()
	await shot("cobro_cajon", 1.6)
	for v in [2000, 2000, 1000, 500, 5000, 200, 50]:
		main.cash._add(v)
	await shot("cobro_bandeja")
	quit()
