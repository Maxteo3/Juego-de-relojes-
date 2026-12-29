extends SceneTree
## Posnet: teclas (ratón y teclado), importe equivocado, cancelar, pago y modelos del equipo.
## Godot --headless --path game -s res://tests/card_test.gd
## Con ventana y una carpeta (-- <carpeta>) guarda además fotos.

const Furn = preload("res://scripts/core/furniture_catalog.gd")

var failed := 0
var out := ""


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
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func _run() -> void:
	var EquipmentModels = load("res://scripts/world/equipment_models.gd")  # aquí y no arriba: usa GameState, que aún no existe al compilar la prueba
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() else ""
	var gs = root.get_node("GameState")
	for e in Furn.EQUIPMENT:
		var m: Node3D = EquipmentModels.build(e["id"])
		check(m != null, "%s tiene modelo" % e["name"])
		if m:
			m.free()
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
		if get_nodes_in_group("customers").is_empty():  # el anterior no se convenció
			main.spawn_customer("buyer")
	Engine.time_scale = 1.0
	var c = main.register.front_ready()
	check(c != null, "el cliente llega a la caja")
	if c == null:
		quit(1)
		return
	var card = main.card
	var money: int = gs.money
	if out != "":
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.look_at_from_position(Vector3(5.9, 1.75, 1.5), Vector3(4.6, 1.0, 1.2))
		cam.make_current()
		await shot("posnet_reposo")
	main._open_panel()
	card.open_for(c)
	check(card.active and main._any_panel_open(), "se abre el posnet")
	await create_timer(0.7).timeout
	await shot("posnet_importe")
	# Con el ratón, pulsando donde se ve cada tecla.
	for id: String in card.terminal.keys:
		var at: Vector2 = card._cam.unproject_position(card.terminal.keys[id].global_position)
		var hit = card._under(at)
		check(hit != null and hit["node"] == card.terminal.keys[id], "la tecla %s se puede pulsar" % id)
	card.press("5")
	card.press("00")
	check(card.typed == 500, "las cifras entran por la derecha")
	card.press("borrar")
	check(card.typed == 50, "BORRAR quita una cifra")
	card.press("ok")
	check(card.stage == "importe" and gs.money == money, "importe incorrecto no cobra")
	await create_timer(0.2).timeout
	await shot("posnet_mal")
	card.press("limpiar")
	card.press("cancelar")
	check(not card.active and not main.player.frozen and main.register.front_ready() == c, "cancelar deja al cliente en la cola")
	# Con el teclado, escrito como "29,00".
	main._open_panel()
	card.open_for(c)
	for ch in ("%d,%02d" % [card.total / 100, card.total % 100]):
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.unicode = ch.unicode_at(0)
		card._key_pressed(ev)
	check(card.typed == card.total, "se puede escribir con el teclado")
	await create_timer(0.6).timeout
	card.press("ok")
	check(card.stage == "cobrando" and gs.money == money, "no cobra hasta que se aprueba")
	card.close_panel()
	check(card.active, "no se cancela a mitad del pago")
	await create_timer(0.8).timeout
	await shot("posnet_tarjeta")
	await create_timer(1.9).timeout
	await shot("posnet_aprobado")
	await create_timer(1.4).timeout
	check(not card.active and gs.money == money + card.total, "cobra al aprobarse el pago")
	check(not main.player.frozen, "el jugador se puede mover")
	if out != "":
		main._open_computer()
		var pc = main.computer_ui
		pc.open_app("furniture")
		pc.furniture._chips.get_child(5).button_pressed = true
		pc.furniture._set_category("Equipo")
		for e in Furn.EQUIPMENT:
			pc.furniture.select(e["id"])
			await create_timer(0.3).timeout
			await shot("equipo_" + e["id"])
	print("RESULTADO: %d fallos" % failed)
	main.queue_free()
	await process_frame
	quit(1 if failed > 0 else 0)
