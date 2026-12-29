extends SceneTree
## Oficina, almacén, caja fuerte y vista previa del reloj del vendedor.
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


func start_game() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.2).timeout


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	seed(5)
	gs = root.get_node("GameState")
	Shell = load("res://scripts/world/store_shell.gd")
	Furn = load("res://scripts/core/furniture_catalog.gd")
	await start_game()
	gs.reset()
	await _walk()
	await _shelves()
	await _safe()
	await _seller()
	await _grow()
	await _old_saves()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


# --- Se entra andando a las dos habitaciones, y no a través de las paredes
func _walk() -> void:
	look(Vector3(1.0, 0.05, 3.0), Vector3(-1.5, 1.2, -5.0))
	await shot("salon", 1.0)
	for d in [[Shell.STORE_DOOR_X, true], [Shell.OFFICE_DOOR_X, true], [0.6, false]]:
		look(Vector3(d[0], 0.05, -3.4), Vector3(d[0], 1.6, -9.0))
		await process_frame
		Input.action_press("move_forward")
		await create_timer(0.9).timeout
		Input.action_release("move_forward")
		check((main.player.position.z < -5.6) == d[1], "x=%.1f: %s (z=%.1f)" % [d[0], "se pasa por la puerta" if d[1] else "la pared no se atraviesa", main.player.position.z])
	look(Vector3(-4.6, 0.05, -5.6), Vector3(-2.6, 0.7, -9.6))
	await shot("almacen_vacio", 1.0)
	look(Vector3(4.5, 0.05, -5.5), Vector3(2.5, 0.8, -9.8))
	await shot("oficina", 1.0)
	look(Vector3(3.0, 0.05, -8.3), Vector3(3.0, 1.0, -9.5))
	await create_timer(0.1).timeout
	check(main.player.looked_at and main.player.looked_at.get_prompt(main.player) == "E: Usar", "la PC está en la oficina")
	main.player.looked_at.interact(main.player)
	check(main.computer_ui.visible, "y se usa ahí")
	main.computer_ui.close_panel()
	for goal in [Vector3(3.0, 0, -8.3), Vector3(-3.0, 0, -8.5), Vector3(1.2, 0, -8.5)]:
		var path: Array = main.nav_path(main.door_inside, goal)
		var walls: Array = Shell.inner_walls(0) + main.back_rooms.obstacles()
		check(not path.is_empty() and path[-1].distance_to(goal) < 0.3, "hay camino hasta %s" % goal)
		var ok := true
		var prev: Vector3 = main.door_inside
		for p in path:
			for i in 20:
				var q := prev.lerp(p, i / 20.0)
				ok = ok and not walls.any(func(r): return r.has_point(Vector2(q.x, q.z)))
			prev = p
		check(ok, "que no cruza paredes ni muebles")
	check(main.can_place(Furn.get_def("workbench"), Vector3(1.4, 0, -6.4), 2) or main.can_place(Furn.get_def("workbench"), Vector3(1.25, 0, -6.5), 0), "el banco cabe en la oficina")
	check(not main.can_place(Furn.get_def("case_small"), Vector3(1.4, 0, -6.4), 0), "las vitrinas, solo en el salón")
	check(not main.can_place(Furn.get_def("plant"), Vector3(Shell.OFFICE_DOOR_X, 0, -4.5), 0), "no se tapa una puerta")


# --- Estanterías
func _shelves() -> void:
	var p = main.player
	check(main.shelf_count() == 27, "27 huecos")
	var b = main._make_box("vantor_sport", 6)
	b.take_one()
	p.pick_up(b)
	look(Vector3(-3.0, 0.05, -8.4), main.shelf_at(13))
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
	floor_box.position = Vector3(-1.6, 0.2, -6.4)
	floor_box.rotation.y = 0.4
	var on_top = main._make_box("ondara_deep", 2)
	on_top.position = Vector3(-1.6, 0.6, -6.4)
	await create_timer(0.8).timeout
	look(Vector3(-4.7, 0.05, -5.7), Vector3(-2.4, 0.75, -9.6))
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
	for x in boxes():
		x.free()
	saved.sort_custom(func(m, n): return float(m.get("y", 0.0)) < float(n.get("y", 0.0)))
	for x in saved:
		main._restore_box(x)
	var bs := boxes()
	check(bs.filter(func(x): return x.shelf >= 0).size() == 24, "al cargar, las 24 siguen en los estantes")
	check(bs.any(func(x): return x.watch_id == "lumea_rose" and x.position.distance_to(Vector3(-1.6, 0.2, -6.4)) < 0.01 and x.count == 3), "la del suelo, donde estaba")
	check(bs.any(func(x): return x.watch_id == "ondara_deep" and absf(x.position.y - 0.6) < 0.01), "y la de encima, encima")
	main._restore_box({"id": "kronel_basic", "count": 1, "shelf": 3})
	main._restore_box({"id": "kronel_basic", "count": 1, "x": -6.0, "y": 0.2, "z": 0.0, "rot": 0.0})
	check(boxes().filter(func(x): return x.count == 1 and x.position.z > 5.0).size() == 2, "una posición imposible acaba en la zona de entrega")
	for x in boxes():
		x.free()

	# --- El repositor guarda lo que no cabe en las vitrinas
	gs.reset()
	gs.money = 1000000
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
	gs.reset()
	var safe = main.back_rooms.safe
	var view = main.safe_view
	var p = main.player
	look(Vector3(1.15, 0.05, -8.0), Vector3(1.15, 0.9, -9.6))
	await create_timer(0.1).timeout
	check(p.looked_at == safe, "se mira la caja fuerte")
	safe.interact(p)
	check(view.active and p.frozen and view.current() == null, "se abre vacía")
	await shot("caja_vacia", 1.4)
	view.close_panel()
	check(not p.frozen, "y se cierra")
	var models := ["diver_1968", "dress_1975", "field_1962"]
	for i in 6:
		gs.add_used_watch(used(i, models[i % 3]))
	check(gs.safe_free() == 0 and gs.lot_error() != "", "llena con 6")
	gs.xp = gs.LEVEL_XP[gs.GATES[1] - 1]
	main.spawn_furniture({"uid": gs.new_uid(), "type": "workbench", "x": -4.5, "z": 1.0, "rot": 0})
	main.spawn_furniture({"uid": gs.new_uid(), "type": "case_used", "x": 0.0, "z": -1.0, "rot": 0})
	main._sync_furniture()
	gs.money = 5000000
	check(gs.lot_error() == gs.SAFE_FULL and gs.buy_lot(3) == null, "llena, no deja comprar lotes")
	safe.interact(p)
	check(safe.watches.size() == 6, "se ven los 6")
	await create_timer(1.2).timeout
	var at: Vector2 = view._cam.unproject_position(view._clicks[4]["node"].global_position)
	check(view._under(at) == view._clicks[4], "cada uno se puede pulsar")
	view._clicks[4]["call"].call()
	check(view.current() == gs.used_inventory[4], "y elegir")
	await shot("caja_6", 0.8)
	check(gs.safe_error() == "Requiere nivel 5", "la mejora pide nivel")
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
	check(main.nav_path(main.door_inside, Vector3(1.2, 0, -8.3)).size() > 0, "la grande no corta el paso")
	view.close_panel()
	await create_timer(1.2).timeout
	check(safe._inside.get_child_count() == 0, "cerrada, no dibuja los relojes")
	look(Vector3(3.6, 0.05, -6.0), Vector3(1.6, 0.9, -9.6))
	await shot("oficina_rica", 1.0)
	gs.save_game(PATH)
	gs.reset()
	gs.load_game(PATH)
	check(gs.safe_level == 4, "se guarda la mejora")


# --- El vendedor enseña su reloj
func _seller() -> void:
	gs.reset()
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
			for n in 6:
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
	gs.reset()
	for x in boxes():
		x.free()
	gs.xp = gs.LEVEL_XP[gs.GATES[10] - 1]
	gs.money = 9000000
	var b = main._make_box("kronel_basic", 6)
	main.shelve(b, 5)
	var s = main._make_box("brisal_mini", 6)
	s.position = Vector3(-1.6, 0.2, -6.4)
	var hall = main._make_box("lumea_rose", 6)
	hall.position = Vector3(0.0, 0.2, 0.0)
	var plant = main.spawn_furniture({"uid": 77, "type": "plant", "x": 5.5, "z": -5.75, "rot": 0})
	look(Vector3(3.0, 0.05, -8.2), Vector3(3.0, 1.0, -9.5))
	for n in 2:
		main.computer_ui.expansion._buy()
	await create_timer(0.4).timeout
	check(gs.expansion == 2 and is_equal_approx(main.back_rooms.position.z, -15.0), "dos ampliaciones")
	check(b.position.distance_to(main.shelf_at(5)) < 0.01 and is_equal_approx(s.position.z, -16.4) and is_equal_approx(hall.position.z, 0.0), "las cajas siguen en su habitación")
	check(is_equal_approx(plant.position.z, -15.75) and absf(main.player.position.z + 18.2) < 0.1, "los muebles y el jugador también")
	check(main.nav_path(main.door_inside, Vector3(-3.0, 0, -18.4))[-1].distance_to(Vector3(-3.0, 0, -18.4)) < 0.3, "y se puede llegar")
	look(Vector3(1.0, 0.05, 3.0), Vector3(-1.0, 1.0, -15.0))
	await shot("salon_grande", 1.0)
	gs.save_game(PATH)
	check(gs.furniture.any(func(f): return f["uid"] == 77 and f["z"] < -15.0), "posición guardada")


# --- Una partida anterior con muebles donde ahora hay puertas
func _old_saves() -> void:
	main.free()
	await process_frame
	var f := FileAccess.open(gs.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "money": 5, "boxes": [{"id": "kronel_basic", "count": 2}], "furniture": [
		{"uid": 1, "type": "case_small", "x": -4.75, "z": -4.5, "rot": 0, "stock_id": "kronel_basic", "stock_count": 3},
		{"uid": 2, "type": "case_small", "x": 4.25, "z": -4.5, "rot": 0}, {"uid": 3, "type": "case_small", "x": 0.75, "z": -4.5, "rot": 0}]}))
	f.close()
	await start_game()
	var clear := true
	for c in main.furniture_nodes():
		clear = clear and not main.back_rooms.reserved().any(func(r): return r.intersects(c.footprint()))
	check(clear and main.cases().size() == 3 and main.cases()[0].count == 3, "aparta las vitrinas que tapaban las puertas, con sus relojes")
	check(main.furniture_nodes()[2].position.is_equal_approx(Vector3(0.75, 0, -4.5)), "y no toca las demás")
	check(boxes().size() == 1 and boxes()[0].position.z > 5.0, "las cajas sin posición, en la zona de entrega")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gs.SAVE_PATH))
