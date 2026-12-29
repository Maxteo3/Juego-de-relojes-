extends SceneTree
## Las cajas: quien trae un reloj espera a un costado sin frenar la cola, la segunda caja se compra como
## un mueble y tiene su fila, y las ampliaciones ensanchan el salón.
## Godot --headless --path game -s res://tests/tills_test.gd   (con ventana: -- <carpeta> para fotos)
## Con -- <carpeta o ""> <parte> corre solo una parte: costado, ancho, cobrar o cajeros.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Shell = preload("res://scripts/world/store_shell.gd")
const PATH := "user://prueba_cajas.json"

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


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func until(f: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if f.call():
			return true
		await process_frame
		t += root.get_process_delta_time()
	return f.call()


func look(from: Vector3, at: Vector3) -> void:
	var p = main.player
	p.position = Vector3(from.x, 0.05, from.z)
	p.velocity = Vector3.ZERO
	var d: Vector3 = (at - (p.position + Vector3(0, 1.6, 0))).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = asin(d.y)
	p.camera.rotation.x = p._pitch


## Un cliente que ya está dentro y va a pagar.
func buyer(at := Vector3(0, 0, 1.0)):
	var c = main.spawn_customer("buyer")
	c.position = at
	c.path = []
	c.carrying_id = "kronel_basic"
	c.carrying_count = 1
	c.price = 2900
	c._go_pay()
	return c


func visitor(role: String):
	var c = main.spawn_customer(role)
	c.position = Vector3(0, 0, 3.0)
	c.path = []
	c._arrived()
	return c


func clear_people() -> void:
	for c in get_nodes_in_group("customers"):
		c.till().leave_queue(c)
		c.free()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	seed(5)
	root.size = Vector2i(1280, 720)
	Engine.time_scale = 2.0
	gs = root.get_node("GameState")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.robbery_chance = 0.0
	gs.reset()
	gs.xp = gs.LEVEL_XP[gs.GATES[11] - 1]
	gs.money = 20000000
	main._open_store()
	main._spawn_timer = 9999.0
	var part := a[1] if a.size() > 1 else ""
	if part in ["", "costado"]:
		await _aside()
	if part in ["", "ancho"]:
		await _widen()
		await _old_save()
		gs.reset()
		gs.xp = gs.LEVEL_XP[gs.GATES[11] - 1]
	if part in ["", "cobrar", "cajeros"]:
		gs.money = 20000000
		gs.expansion = 3
		main._on_expansion_bought()
		for f in main.furniture_nodes():
			f.free()
		var f = _place()
		if part != "cajeros":
			await _charge(f)
		if part != "cobrar":
			await _cashiers(f)
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)


# --- Quien trae un reloj, a un costado
func _aside() -> void:
	var reg = main.register
	var s = visitor("seller")
	check(reg.side == [s] and reg.queue.is_empty(), "el vendedor no se pone en la fila")
	check(await until(func(): return reg.side_ready() == s, 15), "llega a su sitio")
	check(absf(s.position.z - (reg.position.z + 1.65)) < 0.3, "al costado del mostrador (%s)" % s.position)
	var j = visitor("job")
	check(await until(func(): return j.is_waiting_to_pay(), 15) and j.position.distance_to(s.position) > 0.8, "otro con un encargo espera a su lado")
	var c = buyer()
	check(await until(func(): return reg.buyer_ready() == c, 15), "el que compra pasa directo a la caja")
	look(Vector3(1.2, 0, -1.6), Vector3(4.2, 0.9, 1.9))
	await shot("caja_costado")
	check(reg.get_prompt(main.player) == "E: Cobrar", "en el mostrador se cobra primero")
	look(s.position + Vector3(-0.9, 0, 0.6), s.position + Vector3(0, 1.3, 0))
	await create_timer(0.2).timeout
	check(main.player.looked_at and main.player.looked_at.get_prompt(main.player) == "E: Atender", "mirando al vendedor, se lo atiende a él")
	if main.player.looked_at:
		main.player.looked_at.interact(main.player)
	check(main.seller_ui.visible, "se abre su oferta")
	check(reg.buyer_ready() == c and not reg.drawer_open, "y la fila sigue ahí")
	main.seller_ui.close_panel()
	# Con cajero, la fila avanza aunque el vendedor siga esperando.
	check(gs.hire("octavio", "cajero"), "contrata cajero")
	var e = main.employees["octavio"]
	var others := [buyer(Vector3(-1, 0, 1)), buyer(Vector3(-2, 0, 1))]
	var before: int = gs.day_stats["sales"]
	check(await until(func(): return gs.day_stats["sales"] == before + 3, 90), "el cajero cobra a los tres con el vendedor esperando")
	check(is_instance_valid(s) and s.is_waiting_to_pay() and e._called == s, "y te avisa de que está")
	check(others.all(func(o): return not is_instance_valid(o) or o.state == o.State.LEAVE), "los que pagaron se van")
	main._open_checkout(s)
	s.finish_seller(false, "Otra vez será")
	main.seller_ui.close_panel()
	check(await until(func(): return j.is_waiting_to_pay() and j.position.distance_to(reg.global_transform * reg.side_points[0]) < 0.3, 15), "pasa el siguiente")
	clear_people()


# --- Las ampliaciones también ensanchan
func _widen() -> void:
	for f in main.furniture_nodes():
		f.free()
	var left = main.spawn_furniture({"uid": 501, "type": "case_wall", "x": -5.65, "z": 0.5, "rot": 1})
	var mid = main.spawn_furniture({"uid": 502, "type": "case_small", "x": -1.5, "z": -1.0, "rot": 0})
	for n in 3:
		var wide: float = Shell.interior(n).size.x
		var gap: float = left.footprint().position.x - Shell.interior(n).position.x
		var behind: Vector3 = main.register.behind() - main.register.position
		main.player.position = main.register.behind()
		gs.expansion = n + 1
		main._on_expansion_bought()
		var room := Shell.interior(n + 1)
		check(is_equal_approx(room.size.x, wide + 2.0), "ampliación %d: 2 m más de ancho" % (n + 1))
		check(roundi((Shell.half(n + 1) * 2.0) * (5.0 - Shell.back_z(n + 1))) == int(Furn.EXPANSIONS[n]["m2"]), "los m² son los de verdad")
		check(absf(left.footprint().position.x - room.position.x - gap) < 0.01 and is_equal_approx(mid.position.x, -1.5), "lo de la pared sigue en la pared y lo demás no se mueve")
		check(is_equal_approx(room.end.x - main.register.position.x, 1.3) and main.player.position.distance_to(main.register.position + behind) < 0.1, "la caja va con su pared, y quien esté detrás")
		for goal in [Vector3(room.position.x + 0.6, 0, room.position.y + 0.7), Vector3(room.end.x - 0.6, 0, room.position.y + 0.7), Vector3(room.end.x - 0.6, 0, 4.2), main.register.behind()]:
			var path: Array = main.nav_path(main.door_inside, goal)
			check(not path.is_empty() and path[-1].distance_to(goal) < 0.3, "se llega a %s" % goal)
		# Nadie atraviesa las paredes nuevas.
		await physics_frame
		await physics_frame
		var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
		for q in [[Vector3(0, 1, 2.9), Vector3(-20, 1, 2.9)], [Vector3(0, 1, 3.4), Vector3(20, 1, 3.4)], [Vector3(room.position.x + 0.3, 1, 0), Vector3(room.position.x + 0.3, 1, -30)], [Vector3(room.end.x - 0.3, 1, -1.4), Vector3(room.end.x - 0.3, 1, -30)]]:
			var ray := PhysicsRayQueryParameters3D.create(q[0], q[1])
			var hit := space.intersect_ray(ray)
			check(not hit.is_empty() and room.grow(0.3).has_point(Vector2(hit["position"].x, hit["position"].z)), "hay pared hacia %s" % q[1])
		look(Vector3(0.5, 0, 4.0), Vector3(-1.0, 0.9, Shell.back_z(n + 1)))
		await shot("ancho_%d" % (n + 1))
		look(Vector3(2.5, 0, 13.0), Vector3(0, 2.0, 5))
		await shot("frente_%d" % (n + 1))
	look(Vector3(8.0, 0, 13.0), Vector3(10.0, 1.5, 4))
	await shot("frente_costado")


# --- La segunda caja
func _place():
	var def := Furn.get_def("register2")
	check(gs.role_seats("cajero") == 1, "con una caja, un cajero")
	check(not main.can_place(def, Vector3(0, 0, 3.0), 0), "no se pone en la puerta")
	check(not main.can_place(def, Vector3(-3, 0, Shell.back_z(3) + 0.6), 0), "necesita sitio detrás para quien cobra")
	var money: int = gs.money
	main._on_buy_furniture("register2")
	check(main.placement.active and main.placement.def["id"] == "register2", "se compra en Muebles")
	main.placement.rot_steps = 1
	main.placement.set_target(Vector3(-6.0, 0, -3.0))
	check(main.placement.confirm() and gs.money == money - int(def["cost"]), "se coloca y se paga")
	check(gs.furniture_error("register2") == "Ya tienes el máximo", "solo una más")
	check(main.registers().size() == 2 and gs.role_seats("cajero") == 2, "dos cajas, dos cajeros")
	var f = main.furniture_nodes()[-1]
	check(not main.can_place(Furn.get_def("plant"), f.position + Vector3(1.6, 0, 0), 0), "delante no se puede poner nada")
	check(not main.can_place(Furn.get_def("plant"), f.position + Vector3(-1.0, 0, 0), 0), "ni detrás")
	return f


# --- Cobrar en ella, en las cuatro orientaciones, en efectivo y con tarjeta
func _charge(f) -> void:
	var two = f.reg
	for rot in 4:
		f.position = Vector3(-3.0, 0, -4.0)
		f.set_rot_steps(rot)
		main._rebuild_nav()
		for card in [false, true]:
			look(two.behind(), two.global_position + Vector3(0, 1.0, 0))
			var c = buyer(two.global_transform * Vector3(-2.5, 0, 0.3))
			check(c.till() == two, "va a la caja donde estás tú")
			check(await until(func(): return two.buyer_ready() == c, 15), "llega (giro %d)" % rot)
			await create_timer(0.8).timeout
			var ui = main.card if card else main.cash
			main._open_panel()
			two.set_drawer(true)
			ui.open_for(c)
			await create_timer(1.6).timeout
			var before: int = gs.day_stats["sales"]
			if card:
				check(ui.terminal.get_parent() == two and _visible(ui, ui.terminal.global_position), "el posnet de esa caja, a la vista")
				if rot < 2:
					await shot("caja2_tarjeta_%d" % rot)
				for d in ["2", "9", "0", "0"]:
					ui.press(d)
				ui.confirm()
				check(await until(func(): return not ui.active, 12), "cobra con tarjeta")
			else:
				check(_visible(ui, ui._money.global_position), "se ve el dinero que tiende")
				ui.receive()
				await create_timer(2.2).timeout
				check(two.is_ancestor_of(ui._mat) and _visible(ui, ui._mat.global_position), "se abre el cajón de esa caja")
				if rot < 2:
					await shot("caja2_cajon_%d" % rot)
				var due: int = ui.Pricing.change_due(ui.paid, ui.total)
				for v in [5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 2, 1]:
					while due >= v:
						ui._add(v)
						due -= v
				ui._confirm_cash()
			check(gs.day_stats["sales"] == before + 1 and not main.player.frozen, "venta hecha")
			await create_timer(0.3).timeout
			clear_people()
	# La principal sigue funcionando con su cajón.
	look(main.register.behind(), main.register.position)
	var m = buyer(main.register.position + Vector3(-2, 0, 0.3))
	check(m.till() == main.register, "la principal, si estás en ella")
	await until(func(): return main.register.buyer_ready() == m, 15)
	main.cash.open_for(m)
	main.cash.receive()
	await create_timer(0.8).timeout
	check(main.register.is_ancestor_of(main.cash._mat) and main.cash._mat.visible, "y usa su propio cajón")
	main.cash.close_panel()
	clear_people()


# --- Dos cajeros, dos filas
func _cashiers(f) -> void:
	var two = f.reg
	f.position = Vector3(-5.0, 0, -4.0)
	f.set_rot_steps(1)
	main._rebuild_nav()
	main.player.position = Vector3(0, 0.05, -12)
	check(gs.hire("octavio", "cajero"), "un cajero")
	var o = main.employees["octavio"]
	check(await until(func(): return o.till == main.register and o.path.is_empty() and o.position.distance_to(main.register.behind()) < 0.2, 40), "solo, está en la principal")
	var x = buyer(Vector3(-3, 0, -3.5))
	main.register.leave_queue(x)
	two.join_queue(x)
	var n: int = gs.day_stats["sales"]
	check(await until(func(): return gs.day_stats["sales"] == n + 1, 60), "si solo hay gente en la otra, va él")
	check(gs.hire("ramon", "cajero"), "con dos cajas se contrata otro")
	check(gs.hire_error("nico", "cajero") != "", "pero no un tercero")
	var r = main.employees["ramon"]
	check(await until(func(): return r.till == two and r.position.distance_to(two.behind()) < 0.2 and o.position.distance_to(main.register.behind()) < 0.2, 60), "cada uno en la suya")
	n = gs.day_stats["sales"]
	var group := []
	for i in 6:
		group.append(buyer(Vector3(-2.0 + i * 0.8, 0, -1.0)))
	check(main.register.queue.size() == 3 and two.queue.size() == 3, "la gente se reparte (%d y %d)" % [main.register.queue.size(), two.queue.size()])
	await create_timer(3.0).timeout
	look(Vector3(1.5, 0, -8.5), Vector3(-1.0, 0.7, -1.0))
	await shot("dos_cajas")
	var held: bool = main.start_move(f) == null and main.placement.active
	check(not held, "con gente en la fila no se mueve")
	var all_paid: bool = await until(func(): return gs.day_stats["sales"] == n + 6, 60)
	check(all_paid, "y se cobra a todos (%d de 6)" % (gs.day_stats["sales"] - n))
	if not all_paid:
		for c in get_nodes_in_group("customers"):
			print("  ", c.State.keys()[c.state], " ", c.position, " camino ", c.path, " paciencia ", c._patience, " fila ", c.till().queue.find(c))
		for e in main.employees.values():
			print("  ", e.id, " ", e.position, " ", e.status, " ", e.client, " ", e.path)
	clear_people()
	check(gs.assign("ramon", "repositor") and gs.all_in("cajero") == ["octavio"], "cambiar de puesto deja libre la segunda")
	check(gs.assign("ramon", "cajero") and gs.all_in("cajero").size() == 2, "y puede volver sin sacar a nadie")
	main._sync_furniture()
	gs.save_game(PATH)
	var team: Array = gs.staff.duplicate(true)
	gs.load_game(PATH)
	check(gs.staff == team and gs.furniture_count("register2") == 1, "se guarda con la partida")
	# Las pantallas.
	if out != "":
		Engine.time_scale = 1.0
		main._open_computer()
		for q in [["staff", 3.0], ["expansion", 1.5], ["furniture", 1.0]]:
			main.computer_ui.open_app(q[0])
			if q[0] == "furniture":
				main.computer_ui.furniture.select("register2")
			await create_timer(q[1]).timeout
			await shot("cajas_app_" + q[0])
		gs.expansion = 1
		main.computer_ui.open_app("expansion")
		main.computer_ui.expansion.pick("e2")
		await create_timer(1.5).timeout
		await shot("cajas_app_ampliar")
		main.computer_ui.open_app("remodel")
		await shot("cajas_app_remodelar")
		main.computer_ui.close_panel()


func _visible(ui, at: Vector3) -> bool:
	if ui._cam.is_position_behind(at):
		return false
	var p: Vector2 = ui._cam.unproject_position(at)
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(p)


# --- Una partida de antes de ensanchar
func _old_save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 4, "expansion": 1, "furniture": [{"uid": 1, "type": "plant", "x": -5.5, "z": 4.5, "rot": 0},
		{"uid": 2, "type": "case_used", "x": -5.5, "z": 0.25, "rot": 1}, {"uid": 3, "type": "case_small", "x": 0.75, "z": -4.5, "rot": 0}]}))
	f.close()
	gs.load_game(PATH)
	check(gs.furniture.map(func(e): return e["x"]) == [-6.5, -6.5, 0.75], "las partidas anteriores ganan el ancho, con lo de la pared en la pared")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
