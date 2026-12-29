extends SceneTree
## Oficina, almacén (clausurados al empezar), caja fuerte, cajón, robos y vista previa del reloj del vendedor.
## Godot --headless --fixed-fps 60 --path game -s res://tests/rooms_test.gd   (con ventana: -- <carpeta> para fotos)

const PATH := "user://prueba_habitaciones.json"
var failed := 0
var out := ""
var main
var gs
var Shell
var Furn


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FALLO ") + what)
	if not cond:
		failed += 1


func shot(n: String, wait := 0.5) -> void:
	if out != "":
		await create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func until(f: Callable, secs: float) -> bool:
	while secs > 0.0 and not f.call():
		await process_frame
		secs -= root.get_process_delta_time()
	return f.call()


func look(at: Vector3, to: Vector3) -> void:
	var p = main.player
	p.position = at
	p.velocity = Vector3.ZERO
	var d := to - (at + Vector3(0, 1.6, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.camera.rotation.x = p._pitch


func boxes() -> Array:
	return get_nodes_in_group("boxes").filter(func(b): return not b.is_queued_for_deletion())


func used(n: int, model := "diver_1968") -> WatchInstance:
	return WatchFactory.create(load("res://data/watches/%s.tres" % model), n, 0.2)


## Partida nueva con las dos instalaciones ya compradas.
func fresh() -> void:
	gs.reset()
	gs.expansion = 2
	gs.rooms = ["storage", "office"]


func start_game() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.2).timeout


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	seed(5)
	root.size = Vector2i(1280, 720)  # sin ventana es de 64 × 64
	gs = root.get_node("GameState")
	Shell = load("res://scripts/world/store_shell.gd")
	Furn = load("res://scripts/core/furniture_catalog.gd")
	await start_game()
	main.robbery_chance = 0.0
	gs.reset()
	await _start_small()
	await _closed()
	fresh()
	await _walk()
	await _doors()
	await _shelves()
	await _drawer()
	await _safe()
	await _seller()
	await _grow()
	await _robbery()
	await _old_saves()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


# --- Se empieza con un salón chico y sin puertas; aparecen con la segunda ampliación
func _start_small() -> void:
	var tab = main.computer_ui.expansion
	check(gs.expansion == 0 and Shell.interior(0).size.y < Shell.interior(1).size.y, "el salón empieza más chico")
	for n in 2:
		look(Vector3(Shell.OFFICE_DOOR_X, 0.05, Shell.back_z(n) + 1.0), Vector3(Shell.OFFICE_DOOR_X, 1.3, -20.0))
		await shot("ampliacion_%d" % n, 0.8)
		Input.action_press("move_forward")
		await create_timer(0.7).timeout
		Input.action_release("move_forward")
		check(main.player.position.z > Shell.back_z(n) and not main.back_rooms.visible and main.player.looked_at == null, "ampliación %d: pared entera, sin puertas" % n)
		check(main.can_place(Furn.get_def("case_small"), Vector3(-3.0, 0, Shell.back_z(n) + 0.5), 0) or n == 0, "se puede amueblar hasta el fondo")
		check(gs.room_error("storage").begins_with("Primero compra"), "el almacén todavía no se vende")
		gs.xp = gs.LEVEL_XP[int(Furn.EXPANSIONS[n]["level"]) - 1]
		gs.money = 1000000
		main._open_computer()
		main.computer_ui.open_app("expansion")
		tab.pick("e%d" % (n + 1))
		tab.buy()
		check(gs.expansion == n + 1 and tab.model.shown == n + 1, "se compra desde la maqueta")
		await create_timer(0.8).timeout
		main.computer_ui.close_panel()
	check(main.back_rooms.visible and is_equal_approx(main.back_rooms.position.z, -10.0), "con la segunda aparecen las dos puertas")
	gs.xp = 0
	gs.money = 60000


# --- Clausuradas hasta que se pagan
func _closed() -> void:
	look(Vector3(0.0, 0.05, -0.5), Vector3(0.0, 1.3, -10.00))
	await shot("clausuradas", 1.0)
	for id in ["storage", "office"]:
		var r: Dictionary = Furn.get_room(id)
		var x: float = Shell.STORE_DOOR_X if id == "storage" else Shell.OFFICE_DOOR_X
		look(Vector3(x, 0.05, -8.40), Vector3(x, 1.3, -10.00))
		await create_timer(0.1).timeout
		Input.action_press("move_forward")
		await create_timer(0.9).timeout
		Input.action_release("move_forward")
		check(main.player.position.z > -9.9, "%s: clausurada, no se pasa" % r["name"])
		check(main.nav_path(main.door_inside, Vector3(x, 0, -12.50)).slice(0, -1).all(func(p): return p.z > -10.0), "los empleados tampoco")
		var door = main.back_rooms.doors[id]
		check(main.player.looked_at == door._guard, "se mira la puerta")
		main.player.looked_at.interact(main.player)
		check(main.room_ui.visible and main.room_ui._buy.disabled, "ofrece abrirla, pero pide nivel")
		await shot("oferta_" + id)
		main.room_ui.buy()
		check(not gs.has_room(id), "y sin nivel no se compra")
		main.room_ui.close_panel()
		gs.xp = gs.LEVEL_XP[int(r["level"]) - 2]
		gs.money = 10000000
		check(gs.room_error(id) == "Requiere nivel %d" % r["level"], "un nivel antes, tampoco")
		gs.xp = gs.LEVEL_XP[int(r["level"]) - 1]
		gs.money = int(r["cost"]) - 1
		check(gs.room_error(id) == "Dinero insuficiente", "ni sin dinero")
		gs.money = int(r["cost"])
		main.player.looked_at.interact(main.player)
		main.room_ui.buy()
		check(gs.has_room(id) and gs.money == 0 and not door.locked and not main.player.frozen, "con nivel y dinero se abre")
		await shot("abriendo_" + id, 0.3)
		Input.action_press("move_forward")
		await create_timer(1.0).timeout
		Input.action_release("move_forward")
		check(main.player.position.z < -10.6, "y se entra")
		await create_timer(1.0).timeout
	gs.save_game(PATH)
	gs.reset()
	gs.load_game(PATH)
	check(gs.rooms == ["storage", "office"], "se guarda")


# --- Se entra andando a las dos habitaciones, y no a través de las paredes
func _walk() -> void:
	look(Vector3(1.0, 0.05, 3.0), Vector3(-1.5, 1.2, -10.00))
	await shot("salon", 1.0)
	for d in [[Shell.STORE_DOOR_X, true], [Shell.OFFICE_DOOR_X, true], [0.6, false]]:
		look(Vector3(d[0], 0.05, -8.40), Vector3(d[0], 1.6, -14.00))
		await process_frame
		Input.action_press("move_forward")
		await create_timer(0.9).timeout
		Input.action_release("move_forward")
		check((main.player.position.z < -10.6) == d[1], "x=%.1f: %s (z=%.1f)" % [d[0], "se pasa por la puerta" if d[1] else "la pared no se atraviesa", main.player.position.z])
	look(Vector3(-4.6, 0.05, -10.60), Vector3(-2.6, 0.7, -14.60))
	await shot("almacen_vacio", 1.0)
	look(Vector3(4.5, 0.05, -10.50), Vector3(2.5, 0.8, -14.80))
	await shot("oficina", 1.0)
	look(Vector3(3.0, 0.05, -13.1), Vector3(3.0, 1.0, -14.5))
	await shot("pc_oficina")
	await create_timer(0.1).timeout
	check(main.player.looked_at and main.player.looked_at.get_prompt(main.player) == "E: Usar", "la PC está en la oficina")
	main.player.looked_at.interact(main.player)
	check(main.office_ui.visible, "y se usa ahí")
	main.office_ui.close_panel()
	for goal in [Vector3(3.0, 0, -13.30), Vector3(-3.0, 0, -13.50), Vector3(1.2, 0, -13.50)]:
		var path: Array = main.nav_path(main.door_inside, goal)
		var walls: Array = Shell.inner_walls(2) + main.back_rooms.obstacles()
		check(not path.is_empty() and path[-1].distance_to(goal) < 0.3, "hay camino hasta %s" % goal)
		var ok := true
		var prev: Vector3 = main.door_inside
		for p in path:
			for i in 20:
				var q := prev.lerp(p, i / 20.0)
				ok = ok and not walls.any(func(r): return r.has_point(Vector2(q.x, q.z)))
			prev = p
		check(ok, "que no cruza paredes ni muebles")
	check(main.can_place(Furn.get_def("workbench"), Vector3(1.4, 0, -11.40), 2) or main.can_place(Furn.get_def("workbench"), Vector3(1.25, 0, -11.50), 0), "el banco cabe en la oficina")
	check(not main.can_place(Furn.get_def("case_small"), Vector3(1.4, 0, -11.40), 0), "las vitrinas, solo en el salón")
	check(not main.can_place(Furn.get_def("plant"), Vector3(Shell.OFFICE_DOOR_X, 0, -9.50), 0), "no se tapa una puerta")


# --- Las puertas se abren hacia donde uno va, y son sólidas
func _doors() -> void:
	var door = main.back_rooms.doors["office"]
	var x: float = Shell.OFFICE_DOOR_X
	for d in [[-7.0, -20.0, -1.0], [-13.5, 0.0, 1.0]]:
		look(Vector3(x, 0.05, d[0]), Vector3(x, 1.6, d[1]))
		check(await until(func(): return door.amount == 0.0, 3), "empieza cerrada")
		Input.action_press("move_forward")
		check(await until(func(): return door.amount > 0.5, 3), "se abre")
		await shot("puerta_%s" % ("entra" if d[2] < 0 else "sale"), 0.05)
		check(door.toward == d[2] and signf(door._hinge.basis.x.z * -door._side) == d[2], "hacia donde va el jugador")
		var stuck := 0
		var last: float = main.player.position.z
		var end: float = -10.0 + d[2] * 2.3
		var t := 0.0
		while (main.player.position.z - end) * d[2] < 0.0 and t < 3.0:
			await physics_frame
			t += 1.0 / 60.0
			stuck += 1 if absf(main.player.position.z - last) < 0.005 else 0
			last = main.player.position.z
		Input.action_release("move_forward")
		check(t < 3.0 and stuck < 6, "se cruza sin trabarse (%d cuadros)" % stuck)
	# Contra la hoja abierta, de costado: no se atraviesa.
	look(Vector3(x, 0.05, -9.3), Vector3(x, 1.6, -20.0))
	await until(func(): return door.amount == 0.0, 0.1)
	door.amount = 0.0
	door.toward = -1.0
	await until(func(): return door.amount == 1.0, 3)
	look(Vector3(x - 0.2, 0.05, -10.6), Vector3(x + 5.0, 1.6, -10.6))
	Input.action_press("move_forward")
	await create_timer(0.8).timeout
	Input.action_release("move_forward")
	check(main.player.position.x < x + 0.35, "la hoja abierta no se atraviesa (x=%.2f)" % (main.player.position.x - x))
	check(not main.back_rooms.in_doorway(Vector3(0, 0, -9.0)) and main.back_rooms.in_doorway(Vector3(x, 0, -9.2)), "no se dejan cajas donde gira la hoja")


# --- Estanterías
func _shelves() -> void:
	var p = main.player
	check(main.shelf_count() == 27, "27 huecos")
	var b = main._make_box("vantor_sport", 6)
	b.take_one()
	p.pick_up(b)
	look(Vector3(-3.0, 0.05, -13.40), main.shelf_at(13))
	await create_timer(0.1).timeout
	check(p.looked_at and p.looked_at.get_prompt(p) == "E: Guardar aquí", "se ofrece guardar la caja")
	p.looked_at.interact(p)
	await create_timer(0.7).timeout
	check(b.shelf == 13 and p.held_box == null and b.position.distance_to(main.shelf_at(13)) < 0.01, "queda en el hueco que miras (%d)" % b.shelf)
	main.settle_boxes()
	await create_timer(0.3).timeout
	check(b.position.distance_to(main.shelf_at(13)) < 0.01 and b.count == 5, "no se cae y conserva sus relojes")
	await create_timer(0.1).timeout
	check(p.looked_at == b, "se puede mirar")
	b.interact(p)
	check(p.held_box == b and b.shelf == -1, "y volver a coger")
	b.queue_free()
	p.held_box = null
	var ids: Array = load("res://scripts/core/catalog.gd").WATCHES.map(func(w): return w["id"])
	for i in 24:
		main.shelve(main._make_box(ids[i % 12], 4), i)
	var floor_box = main._make_box("lumea_rose", 3)
	floor_box.position = Vector3(-1.6, 0.2, -11.40)
	floor_box.rotation.y = 0.4
	var on_top = main._make_box("ondara_deep", 2)
	on_top.position = Vector3(-1.6, 0.6, -11.40)
	await create_timer(0.8).timeout
	look(Vector3(-4.7, 0.05, -10.70), Vector3(-2.4, 0.75, -14.60))
	await shot("almacen_lleno", 1.0)

	# --- Guardar la partida con las cajas en su sitio
	main._collect_state()
	check(gs.boxes.size() == 26, "se guardan todas")
	gs.save_game(PATH)
	gs.load_game(PATH)
	main.free()
	await process_frame
	var saved: Array = gs.boxes.duplicate(true)
	await start_game()  # (carga la partida normal, que no existe)
	gs.expansion = 2
	gs.rooms = ["storage", "office"]
	main._on_expansion_bought()
	for x in boxes():
		x.free()
	saved.sort_custom(func(m, n): return float(m.get("y", 0.0)) < float(n.get("y", 0.0)))
	for x in saved:
		main._restore_box(x)
	var bs := boxes()
	check(bs.filter(func(x): return x.shelf >= 0).size() == 24, "al cargar, las 24 siguen en los estantes")
	check(bs.any(func(x): return x.watch_id == "lumea_rose" and x.position.distance_to(Vector3(-1.6, 0.2, -11.40)) < 0.01 and x.count == 3), "la del suelo, donde estaba")
	check(bs.any(func(x): return x.watch_id == "ondara_deep" and absf(x.position.y - 0.6) < 0.01), "y la de encima, encima")
	main._restore_box({"id": "kronel_basic", "count": 1, "shelf": 3})
	main._restore_box({"id": "kronel_basic", "count": 1, "x": -8.0, "y": 0.2, "z": 0.0, "rot": 0.0})
	check(boxes().filter(func(x): return x.count == 1 and x.position.z > 5.0).size() == 2, "una posición imposible acaba en la zona de entrega")
	for x in boxes():
		x.free()

	# --- El repositor guarda lo que no cabe en las vitrinas
	fresh()
	gs.money = 1000000
	gs.xp = maxi(gs.xp, gs.LEVEL_XP[2])
	gs.hire("tobias", "repositor")
	var e = main.employees["tobias"]
	e.position = Vector3(-1.9, 0, 3.9)
	e.path = []
	for c in main.cases():
		c.set_stock("kronel_basic", c.capacity)
	var extra = main._make_box("kronel_basic", 6)
	check(await until(func(): return extra.shelf >= 0, 60), "el repositor lleva al almacén lo que sobra")
	for c in main.cases():
		c.set_stock("kronel_basic", 1)
	check(await until(func(): return main.cases()[0].count == 4, 90), "y lo trae cuando hace falta")
	check(await until(func(): return e.box == null, 60), "sin quedarse con la caja")
	gs.fire("tobias")
	for x in boxes():
		x.free()


# --- Caja fuerte
func _safe() -> void:
	fresh()
	var safe = main.back_rooms.safe
	var view = main.safe_view
	var p = main.player
	look(Vector3(1.15, 0.05, -13.00), Vector3(1.15, 0.9, -14.60))
	await create_timer(0.1).timeout
	check(p.looked_at == safe, "se mira la caja fuerte")
	safe.interact(p)
	check(view.active and p.frozen and view.current() == null, "se abre vacía")
	await shot("caja_vacia", 1.4)
	view.close_panel()
	check(not p.frozen, "y se cierra")
	var models := ["diver_1968", "dress_1975", "field_1962"]
	for i in 14:
		gs.add_used_watch(used(i, models[i % 3]))
	check(gs.drawer_watches().size() == 8 and gs.safe_watches().size() == 6, "8 al cajón y 6 a la caja fuerte")
	check(gs.used_free() == 0 and gs.lot_error() != "", "llena")
	gs.xp = gs.LEVEL_XP[gs.GATES[1] - 1]
	main.spawn_furniture({"uid": gs.new_uid(), "type": "workbench", "x": -4.5, "z": 1.0, "rot": 0})
	main.spawn_furniture({"uid": gs.new_uid(), "type": "case_used", "x": 0.0, "z": -1.0, "rot": 0})
	main._sync_furniture()
	gs.money = 5000000
	check(gs.lot_error() == gs.NO_ROOM and gs.buy_lot(3) == null, "llena, no deja comprar lotes")
	safe.interact(p)
	check(safe.watches.size() == 6, "se ven los 6")
	await create_timer(1.2).timeout
	var at: Vector2 = view._cam.unproject_position(view._clicks[4]["node"].global_position)
	check(view._under(at) == view._clicks[4], "cada uno se puede pulsar")
	view._clicks[4]["call"].call()
	check(view.current() == gs.safe_watches()[4], "y elegir")
	await shot("caja_6", 0.8)
	gs.xp = gs.LEVEL_XP[21]
	check(gs.safe_error() == "Requiere nivel 26", "la mejora pide nivel")
	view.move_watch()
	check(gs.safe_watches().size() == 6, "con el cajón lleno no se pasa")
	var w = view.current()
	view.put_in_case()
	check(w.location.begins_with("case:") and view._list.size() == 5 and gs.safe_free() == 1, "de la caja fuerte a la vitrina")
	gs.xp = gs.LEVEL_XP[gs.GATES[19] - 1]
	for lv in range(1, Furn.SAFES.size()):
		var m: int = gs.money
		view.upgrade()
		check(gs.safe_level == lv and m - gs.money == Furn.SAFES[lv]["cost"] and safe.slots.size() == Furn.SAFES[lv]["slots"], "mejora: %s" % Furn.SAFES[lv]["name"])
		while gs.safe_free() > lv:
			gs.add_used_watch(used(gs.used_inventory.size(), models[gs.used_inventory.size() % 3]))
		view._reload()
		await shot("caja_nivel_%d" % (lv + 1), 1.3)
	check(gs.safe_error() == "Ya tienes la más grande" and not gs.upgrade_safe(), "no hay más")
	check(main.nav_path(main.door_inside, Vector3(1.2, 0, -13.30)).size() > 0, "la grande no corta el paso")
	view.close_panel()
	await create_timer(1.2).timeout
	check(safe._inside.get_child_count() == 0, "cerrada, no dibuja los relojes")
	look(Vector3(3.6, 0.05, -11.00), Vector3(1.6, 0.9, -14.60))
	await shot("oficina_rica", 1.0)
	gs.save_game(PATH)
	fresh()
	gs.load_game(PATH)
	check(gs.safe_level == 4, "se guarda la mejora")


# --- El cajón de detrás del mostrador
func _drawer() -> void:
	gs.reset()
	var view = main.safe_view
	var p = main.player
	var d = main.watch_drawer
	for i in 7:
		gs.add_used_watch(used(200 + i, ["diver_1968", "dress_1975", "field_1962"][i % 3]))
	check(gs.drawer_watches().size() == 7 and gs.used_free() == 1, "sin oficina, todo va al cajón")
	look(main.register.position + Vector3(0.9, 0.05, -0.3), d.global_position)
	await create_timer(0.1).timeout
	check(p.looked_at == d, "se mira el cajón desde detrás de la caja")
	await shot("cajon_cerrado")
	d.interact(p)
	check(view.active and d.watches.size() == 7 and not view._upgrade.visible and not view._move.visible, "se abre con los relojes")
	await create_timer(1.0).timeout
	for i in 7:
		var at: Vector2 = view._cam.unproject_position(view._clicks[i]["node"].global_position)
		check(at.x > 0 and at.x < 1280 - 476 and at.y > 0 and at.y < 720 and view._under(at) == view._clicks[i], "se ve y se pulsa el %d (%s)" % [i + 1, at])
	view._clicks[5]["call"].call()
	await shot("cajon_abierto")
	gs.rooms = ["storage", "office"]
	view._refresh()
	var w = view.current()
	view.move_watch()
	check(gs.safe_watches() == [w] and view._list.size() == 6, "con oficina, se pasa a la caja fuerte")
	gs.save_game(PATH)
	gs.reset()
	gs.load_game(PATH)
	check(gs.safe_watches().size() == 1 and gs.safe_watches()[0].uid == w.uid and gs.drawer_watches().size() == 6, "y se guarda dónde está cada uno")
	view.close_panel()
	check(not p.frozen, "se cierra")
	await create_timer(0.6).timeout
	check(d._inside.get_child_count() == 0 and is_zero_approx(d._tray.position.z), "y el cajón también")


# --- El vendedor enseña su reloj
func _seller() -> void:
	fresh()
	gs.money = 500000
	var ui = main.seller_ui
	for i in 3:
		var c = main.spawn_customer("seller")
		c.offer["watch"] = used(30 + i, ["diver_1968", "dress_1975", "field_1962"][i])
		c.offer["asking"] = 20000
		main._open_checkout(c)
		check(ui.visible and ui.preview._pivot.get_child_count() == 1 and ui.preview._pivot.find_children("*", "MeshInstance3D", true, false).size() > 0, "se ve el reloj que vende")
		await shot("vendedor_%d" % i, 0.7)
		if i == 0:
			for n in 14:
				gs.add_used_watch(used(60 + n))
			ui._refresh()
			check(ui._buy_btn.disabled and not ui.buy() and not ui.counter(20000), "con la caja fuerte llena no se compra")
			gs.used_inventory.clear()
		if i == 2:
			check(ui.buy() and gs.used_inventory.size() == 1, "con sitio, sí")
		else:
			ui.reject_offer()


# --- Ampliar corre las habitaciones con todo dentro
func _grow() -> void:
	fresh()
	for x in boxes():
		x.free()
	gs.xp = gs.LEVEL_XP[gs.GATES[10] - 1]
	gs.money = 9000000
	var b = main._make_box("kronel_basic", 6)
	main.shelve(b, 5)
	var s = main._make_box("brisal_mini", 6)
	s.position = Vector3(-1.6, 0.2, -11.4)
	var hall = main._make_box("lumea_rose", 6)
	hall.position = Vector3(0.0, 0.2, 0.0)
	var plant = main.spawn_furniture({"uid": 77, "type": "plant", "x": 5.5, "z": -10.75, "rot": 0})
	look(Vector3(3.0, 0.05, -13.2), Vector3(3.0, 1.0, -14.5))
	main.computer_ui.expansion._buy()
	await create_timer(0.4).timeout
	check(gs.expansion == 3 and is_equal_approx(main.back_rooms.position.z, -15.0), "la tercera corre las habitaciones")
	check(b.position.distance_to(main.shelf_at(5)) < 0.01 and is_equal_approx(s.position.z, -16.4) and is_equal_approx(hall.position.z, 0.0), "las cajas siguen en su habitación")
	check(is_equal_approx(plant.position.z, -15.75) and absf(main.player.position.z + 18.2) < 0.1, "los muebles y el jugador también")
	check(main.nav_path(main.door_inside, Vector3(-3.0, 0, -18.4))[-1].distance_to(Vector3(-3.0, 0, -18.4)) < 0.3, "y se puede llegar")
	look(Vector3(1.0, 0.05, 3.0), Vector3(-1.0, 1.0, -15.0))
	await shot("salon_grande", 1.0)
	gs.save_game(PATH)
	check(gs.furniture.any(func(f): return f["uid"] == 77 and f["z"] < -15.0), "posición guardada")


# --- Robos de noche
func _robbery() -> void:
	var Rob = load("res://scripts/world/robbery.gd")
	fresh()
	for x in boxes():
		x.free()
	check(not Rob.possible(), "antes del nivel 3 no roban")
	main.robbery_chance = 1.0
	main._start_next_day()
	check(not main.robbery_ui.visible, "ni con mala suerte")
	gs.xp = gs.LEVEL_XP[2]
	var kinds := {}
	for n in 40:
		gs.money = 100000
		gs.last_robbery = -99
		gs.used_inventory.clear()
		gs.vault.clear()
		gs.add_used_watch(used(300))
		gs.add_used_watch(used(301))
		gs.move_watch(gs.used_inventory[1], true)
		for c in main.cases():
			c.set_stock("kronel_basic", 4)
		for x in boxes():
			x.free()
		var kept = main._make_box("kronel_basic", 6)
		main.shelve(kept, 2)
		main._make_box("vantor_sport", 6)
		main._start_next_day()
		if n == 0:
			check(main.robbery_ui.visible and main.player.frozen, "roban y se avisa")
		var lost := {"cash": gs.money < 100000, "case": main.cases().any(func(c): return c.count < 4), "drawer": gs.drawer_watches().is_empty(), "street": boxes().size() < 2}
		var some: int = lost.values().count(true)
		if some < 1 or some > 2 or gs.safe_watches().size() != 1 or not is_instance_valid(kept) or gs.money < 80000:
			check(false, "robo %d imposible: %s" % [n, lost])
		for k in lost:
			if lost[k]:
				kinds[k] = true
		if n == 0:
			await shot("robo")
		main.robbery_ui.close_panel()
	check(kinds.size() == 4, "roban dinero, vitrinas, cajón y cajas de la calle, nunca la caja fuerte ni el almacén")
	check(not main.player.frozen, "al cerrar el aviso se sigue jugando")
	main._start_next_day()
	check(not main.robbery_ui.visible, "la noche siguiente a un robo descansan")
	gs.last_robbery = -99
	gs.money = 0
	for x in boxes():
		x.free()
	for c in main.cases():
		c.set_stock("", 0)
	gs.used_inventory.clear()
	main._start_next_day()
	check(not main.robbery_ui.visible and gs.last_robbery == -99, "sin nada que llevarse, no hay robo")
	main.robbery_chance = 0.0


# --- Una partida anterior con muebles donde ahora hay puertas
func _old_saves() -> void:
	main.free()
	await process_frame
	var f := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "money": 5, "boxes": [{"id": "kronel_basic", "count": 2, "shelf": 4}], "furniture": [
		{"uid": 1, "type": "case_small", "x": -4.75, "z": -4.5, "rot": 0, "stock_id": "kronel_basic", "stock_count": 3},
		{"uid": 2, "type": "case_small", "x": 4.25, "z": -4.5, "rot": 0}, {"uid": 3, "type": "case_small", "x": 0.75, "z": -4.5, "rot": 0},
		{"uid": 4, "type": "workbench", "x": 1.5, "z": -6.5, "rot": 0}]}))
	f.close()
	await start_game()
	main.robbery_chance = 0.0
	check(gs.expansion == 1 and main.cases().size() == 3 and main.cases()[0].count == 3, "conserva el tamaño de su salón y sus vitrinas")
	check(main.furniture_nodes()[2].position.is_equal_approx(Vector3(0.75, 0, -4.5)), "y no toca las demás")
	check(main.furniture_nodes()[3].position.z > -5.0, "saca el banco de donde ya no hay oficina")
	check(boxes().size() == 1 and boxes()[0].position.z > 5.0, "las cajas del almacén clausurado, en la zona de entrega")
	main.free()
	await process_frame
	f = FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "xp": 1400, "rooms": ["storage"], "boxes": [{"id": "kronel_basic", "count": 2, "shelf": 4}], "furniture": [
		{"uid": 1, "type": "case_small", "x": 0.75, "z": -4.5, "rot": 0}, {"uid": 2, "type": "plant", "x": -1.5, "z": -5.75, "rot": 0}]}))
	f.close()
	await start_game()
	check(gs.expansion == 2 and gs.has_room("storage") and boxes()[0].shelf == 4, "quien ya tenía el almacén lo conserva, con sus cajas")
	check(is_equal_approx(main.furniture_nodes()[1].position.z, -10.75) and is_equal_approx(main.furniture_nodes()[0].position.z, -4.5), "y sus muebles, en su habitación")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))
