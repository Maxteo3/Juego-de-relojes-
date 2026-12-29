extends SceneTree
## Tablet (Tab) con su escritorio y sus apps, y el ordenador de la oficina.
## Godot --headless --path game -s res://tests/tablet_test.gd   (con ventana: -- <carpeta> para fotos)

var failed := 0
var out := ""
var main
var gs


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FALLO ") + what)
	if not cond:
		failed += 1


func shot(n: String, wait := 0.6) -> void:
	if out != "":
		await create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func press(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	root.size = Vector2i(1280, 720)
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	main.robbery_chance = 0.0
	gs.reset()
	main.hud.refresh()
	var tab = main.computer_ui
	await shot("tablet_juego")

	# --- Tab la saca y la guarda, y siempre empieza en el escritorio
	await press(KEY_TAB)
	check(tab.visible and tab._home.visible and not tab.tabs.visible and main.player.frozen, "Tab saca la tablet, en el escritorio")
	check(tab.icons.size() == 9, "las nueve pantallas son apps")
	check(tab.icons["staff"].note == "Nivel 3" and tab.icons["auction"].note == "Nivel 18", "las que piden nivel lo dicen")
	await shot("tablet_nivel1")
	tab.icons["furniture"].pressed.emit()
	check(tab.app == "furniture" and tab.furniture.is_visible_in_tree() and not tab._home.visible, "un icono abre su app")
	await press(KEY_ESCAPE)
	check(tab.visible and tab.app == "" and tab._home.visible, "Esc vuelve al escritorio")
	await press(KEY_ESCAPE)
	check(not tab.visible and not main.player.frozen, "y otra vez la guarda")
	await press(KEY_TAB)
	tab.open_app("orders")
	await press(KEY_TAB)
	check(not tab.visible and not main.player.frozen, "Tab la guarda desde una app")
	await press(KEY_TAB)
	check(tab.app == "", "al volver a sacarla, el escritorio")
	await press(KEY_TAB)

	# --- No interrumpe otra cosa
	main._on_buy_furniture("case_small")
	await press(KEY_TAB)
	check(main.placement.active and not tab.visible, "no sale colocando un mueble")
	main.placement.cancel() if main.placement.has_method("cancel") else await press(KEY_ESCAPE)
	main._enter_bench()
	await press(KEY_TAB)
	check(not tab.visible, "ni en el banco")
	main._exit_bench()
	main.room_ui.open_for("office")
	await press(KEY_TAB)
	check(not tab.visible, "ni con otra ventana abierta")
	main.room_ui.close_panel()

	# --- Todas las apps, con la partida avanzada
	gs.xp = gs.LEVEL_XP[gs.GATES[11] - 1]
	gs.money = 6000000
	gs.expansion = 2
	gs.rooms = ["storage", "office"]
	main._on_expansion_bought()
	for d in main.back_rooms.doors.values():
		d.unlock()
	main._rebuild_nav()
	await press(KEY_TAB)
	check(tab.icons["auction"].badge == "Hoy" and tab.icons["staff"].badge == "Plaza libre", "avisa de lo pendiente")
	await shot("tablet_nivel12")
	for id in tab.APPS:
		tab.open_app(id)
		check(tab.app == id and tab.get(id).is_visible_in_tree(), "abre " + tab.APPS[id][1])
		await shot("app_" + id, 1.3 if id != "staff" else 3.0)
	tab.open_app("orders")
	tab.orders.open_license.emit("kronel_basic")
	check(tab.app == "licenses", "del mayorista a la licencia")
	tab.licenses.go_to_orders.emit("kronel_basic")
	check(tab.app == "orders", "y de vuelta")
	await press(KEY_TAB)

	# --- El ordenador de la oficina
	var pc = main.office_ui
	main.player.position = Vector3(3.0, 0.05, -13.1)
	main.player.rotation.y = 0.0
	main.player.camera.rotation.x = -0.45
	main.player._pitch = -0.45
	await create_timer(0.2).timeout
	await shot("oficina_pc")
	check(main.player.looked_at != null, "el ordenador está en la oficina")
	main.player.looked_at.interact(main.player)
	check(pc.visible and pc._home.visible and main.player.frozen, "se enciende en su escritorio")
	check(pc.icons.keys() == ["auction", "licenses", "staff"] and pc.orders == null, "solo subastas, licencias y empleados")
	await shot("oficina_escritorio")
	pc.open_app("licenses")
	pc.licenses.go_to_orders.emit("kronel_basic")
	check(pc.app == "licenses" and pc._banner.visible, "los pedidos, en la tablet")
	pc.open_app("staff")
	await shot("oficina_empleados", 3.0)
	check(gs.hire("nico", "cajero") and gs.hire("tobias", "repositor") and gs.hire("abel", "reparador"), "tres empleados en el nivel 12")
	pc.open_app("auction")
	await shot("oficina_subastas", 1.0)
	await press(KEY_TAB)
	check(pc.visible and not tab.visible, "Tab no saca la tablet delante del ordenador")
	await press(KEY_ESCAPE)
	await press(KEY_ESCAPE)
	check(not pc.visible and not main.player.frozen, "Esc lo apaga")
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)
