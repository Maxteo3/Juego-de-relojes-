extends SceneTree
## Coger relojes con la mano y llevarlos al banco: de las vitrinas, la caja fuerte y vuelta.
## Godot --headless --fixed-fps 60 --path game -s res://tests/carry_test.gd   (con ventana: -- <carpeta> para fotos)

const PATH := "user://prueba_mano.json"
var fails := 0
var out := ""
var main
var gs


func check(ok: bool, what: String) -> void:
	print(("  ok     " if ok else "  FALLO  ") + what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	main.player._unhandled_input(e)


## Se planta delante de `f` y mira a `at` (punto del mundo).
func look(f: Node3D, at: Vector3) -> void:
	var p = main.player
	p.global_position = f.global_position + f.global_basis.z * (f.size.z / 2.0 + 0.75)
	p.velocity = Vector3.ZERO
	var d: Vector3 = at - (p.global_position + Vector3(0, 1.6, 0))
	p.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.camera.rotation.x = p._pitch
	await physics_frame
	await physics_frame
	await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	gs.reset()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var p = main.player
	var c = main.cases()[0]
	c.set_stock("kronel_basic", 3)
	gs.set_price("kronel_basic", 3100)

	print("== Cualquier reloj de la tienda se puede abrir")
	for id in WatchDisplay.all_ids():
		if id in ["diver_1968", "dress_1975", "field_1962"]:
			continue
		var w := WatchFactory.brand_new(id)
		var back := WatchSerializer.from_dict(JSON.parse_string(JSON.stringify(WatchSerializer.to_dict(w))))
		if not (w.is_new() and back and back.is_new() and w.model.mint_value > 0):
			check(false, "%s sale nuevo y se guarda" % id)
	check(true, "%d modelos" % (WatchDisplay.all_ids().size() - 3))

	print("== De la vitrina a la mano")
	await look(c, c.to_global(Vector3(0, c.size.y - 0.1, 0)))
	check(p.looked_at == c and "Clic: Agarrar" in p._last_prompt, "se ofrece cogerlo (%s)" % p._last_prompt)
	p.click()
	var w: WatchInstance = p.held_watch
	check(w != null and w.model_key() == "kronel_basic" and w.is_new() and w.location == "hand", "lo lleva en la mano")
	if w == null:
		quit(1)
		return
	check(c.count == 2 and gs.used_inventory == [w] and w.list_price == 3100, "sale de la vitrina, no se duplica y guarda su precio")
	check(gs.storage_watches().is_empty() and not gs.bench_watches().has(w), "nadie más lo puede usar")
	await frames(40)
	check(p._watch_node.position.length() < 0.01, "llega a la mano")
	await shot("1_mano")
	p.click()
	check(p.held_watch == null and c.count == 3 and gs.used_inventory.is_empty(), "clic otra vez: vuelve a la vitrina")
	p.click()
	press("drop")
	check(p.held_watch == null and c.count == 3 and gs.used_inventory.is_empty(), "y con G también")

	print("== Al banco")
	gs.money = 10000000
	gs.xp = 1000000
	var bench = main.spawn_furniture({"type": "workbench", "uid": 900, "x": 3.0, "z": -1.0, "rot": 0})
	main._sync_furniture()
	await frames(3)
	await look(c, c.to_global(Vector3(0, c.size.y - 0.1, 0)))
	p.click()
	w = p.held_watch
	check(w != null, "coge otro")
	await look(bench, bench.global_position + Vector3(0, 0.9, 0))
	check(p.looked_at == bench and "E: Abrir el reloj" in p._last_prompt and "Mover" not in p._last_prompt, "el banco lo pide (%s)" % p._last_prompt)
	await shot("2_ante_el_banco")
	press("interact")
	check(p.held_watch == null and p.frozen and not main.bench.active, "primero lo apoya")
	await frames(40)
	check(main.bench.active and main.bench.watch == w and w.location == "bench", "y se abre con ese reloj")
	check(main.bench.nodes.size() == w.model.slots.size(), "se ven todas sus piezas")
	await shot("3_abierto")
	main.bench.select_tool(WorkTools.HAND)
	check(main.bench.try_remove(&"strap"), "se desmonta")
	main._exit_bench()
	check(is_instance_valid(main.carry._on_bench) and main.carry._on_bench.get_parent() == bench, "al salir se ve sobre el banco")

	print("== Del banco a la vitrina")
	await look(bench, bench.global_position + Vector3(0, 0.9, 0))
	await shot("4_sobre_el_banco")
	check("Clic: Agarrar" in p._last_prompt, "se ofrece cogerlo (%s)" % p._last_prompt)
	p.click()
	check(p.held_watch == w and main.bench.watch == null, "sin la correa también se puede llevar")
	await frames(2)
	check(not is_instance_valid(main.carry._on_bench), "ya no está sobre el banco")
	await look(c, c.to_global(Vector3(0, c.size.y - 0.1, 0)))
	check("Solo relojes nuevos" in p._last_prompt, "desarmado no vuelve con los nuevos (%s)" % p._last_prompt)
	p.click()
	check(p.held_watch == w and c.count == 2, "ni con clic")
	press("drop")
	check(p.held_watch == null and w.location == "storage" and gs.storage_watches().has(w), "G: al cajón")
	w.install(&"strap")

	print("== Cajón y vitrina de ocasión")
	main._open_drawer()
	check(main.safe_view.active and main.safe_view.current() == w and main.safe_view._to_hand.visible, "está en el cajón")
	await shot("5_cajon")
	main.safe_view.take_in_hand()
	check(p.held_watch == w and not main.safe_view.active and not p.frozen, "se coge y el cajón se cierra")
	var u = main.spawn_furniture({"type": "case_used", "uid": 901, "x": -3.0, "z": -1.0, "rot": 0})
	check(u != null, "vitrina de ocasión")
	await frames(3)
	await look(u, u.to_global(u._holders[2].position + Vector3(0, 0.07, 0)))
	check("Clic: Colocar" in p._last_prompt, "se puede poner (%s)" % p._last_prompt)
	p.click()
	check(u.slots[2] == w and w.location == "case:901:2" and p.held_watch == null, "en el hueco al que apuntas")
	var other := WatchFactory.create(load("res://data/watches/diver_1968.tres"), 5, 0.0)
	gs.add_used_watch(other)
	u.place(other, 0)
	await look(u, u.to_global(u._holders[0].position + Vector3(0, 0.07, 0)))
	check(other.model.model_name in p._last_prompt, "nombra el que miras")
	p.click()
	await shot("6_ocasion")
	check(p.held_watch == other and u.slots[0] == null and u.slots[2] == w, "coge el que miras, no otro")

	print("== Con el reloj en la mano")
	var box = main._make_box("kronel_basic", 6)
	p.pick_up(box)
	check(p.held_box == null, "no se cargan cajas a la vez")
	await look(c, c.to_global(Vector3(0, c.size.y - 0.1, 0)))
	press("interact")
	check(not main.price_ui.visible, "ni se cambian precios")
	main.carry.put_on_bench()
	check(other.location == "bench" and p.held_watch == null and not p.frozen, "se puede dejar en el banco sin abrirlo")
	await look(u, u.to_global(u._holders[2].position + Vector3(0, 0.07, 0)))
	p.click()
	main.carry.put_on_bench()
	check(w.location == "bench" and other.location == "storage" and gs.used_inventory.size() == 2, "un reloj por banco: el otro va a la caja fuerte")

	print("== Con la oficina: caja fuerte y cajón")
	gs.expansion = 2
	gs.rooms = ["office"]
	main._on_expansion_bought()
	main.carry.take_from_bench()
	main._open_safe()
	check(main.safe_view.active and main.safe_view.current() == w and gs.vault.has(w.uid) and p.held_watch == null, "E en la caja fuerte: lo guarda ahí")
	main.safe_view.take_in_hand()
	main._open_drawer()
	check(main.safe_view.current() == w and not gs.vault.has(w.uid), "y en el cajón, en el cajón")
	main.safe_view.take_in_hand()
	var plant = main._box_up("plant", false)
	check(p.held_box == null and plant.get_parent() == main and p.held_watch == w, "un mueble comprado con el reloj en la mano queda en el suelo")
	plant.free()
	main.carry.put_on_bench()
	var table = main.workbench()
	check(main.pack(table) and main.workbench() == null and gs.storage_watches().has(w) and p.held_box != null, "guardar el banco no pierde el reloj que tiene encima")
	main.open_box(p.held_box)
	main.placement.set_target(Vector3(3.0, 0, -1.0))
	check(main.placement.confirm() and is_instance_valid(main.carry._on_bench) and main.carry._on_bench.get_parent() == main.workbench(), "y vuelve a verse al colocarlo")
	print("== Guardar la partida con el reloj en la mano")
	main.carry.take_from_bench()
	check(p.held_watch == w and w.location == "hand", "lo lleva")
	main._collect_state()
	check(gs.save_game(PATH), "se guarda")
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)  # (carga la partida normal: se cambia por la de la prueba)
	await frames(3)
	for f in main.furniture_nodes():
		f.free()
	gs.load_game(PATH)
	main._restore_world()
	check(gs.used_inventory.size() == 2 and gs.storage_watches().size() == 2, "al volver está guardado")
	check(gs.used_inventory.any(func(x): return x.is_new()), "y sigue siendo nuevo")
	check(main.cases()[0].count == 2, "sin duplicarse en la vitrina")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("RESULTADO: %s (%d fallos)" % ["OK" if fails == 0 else "MAL", fails])
	quit(0 if fails == 0 else 1)
