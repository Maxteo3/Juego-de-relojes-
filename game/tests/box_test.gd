extends SceneTree
## Soltar cajas junto a paredes, muebles y otras cajas: ni atraviesan nada, ni flotan, y se pueden recoger.
## Godot --headless --path game -s res://tests/box_test.gd   (con ventana: -- <carpeta> para fotos)

var failed := 0
var out := ""
var main
var Box


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FALLO ") + what)
	if not cond:
		failed += 1


func shot(n: String) -> void:
	if out != "":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))


func loose() -> Array:
	return get_nodes_in_group("boxes").filter(func(b): return b.get_parent() == main and not b.is_queued_for_deletion())


## Cuerpos (que no sean cajas ni el jugador) que toca la caja.
func inside_something(b) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = Box.SIZE - Vector3(0.01, 0.06, 0.01)
	q.shape = s
	q.transform = Transform3D(Basis(Vector3.UP, b.rotation.y), b.resting())
	var skip: Array[RID] = [main.player.get_rid()]
	for o in get_nodes_in_group("boxes"):
		skip.append(o.get_rid())
	q.exclude = skip
	return not main.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Cada caja está en el suelo o justo encima de otra, sin pisar ninguna.
func well_placed() -> bool:
	for a in loose():
		var held_up: bool = absf(a.resting().y - 0.2) < 0.01
		for b in loose():
			if a != b and Box.overlap(a.resting(), a.rotation.y, b.resting(), b.rotation.y):
				var dy: float = a.resting().y - b.resting().y
				if absf(dy) < 0.39:
					return false
				held_up = held_up or absf(dy - 0.4) < 0.01
		if not held_up:
			return false
	return true


## ¿Puede el jugador mirarla y cogerla? Sin nada sólido entre los ojos y la caja.
func reachable(b) -> bool:
	var eye: Vector3 = main.player.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(eye, eye + (b.resting() - eye).limit_length(main.player.REACH))
	q.exclude = [main.player.get_rid()]
	var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
	return hit and hit["collider"] in get_nodes_in_group("boxes")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	Box = load("res://scripts/world/box.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	root.get_node("GameState").expansion = 1
	main._on_expansion_bought()
	var p = main.player
	p.set_physics_process(false)  # se le coloca a mano
	seed(7)

	# --- Muchos sitios y giros, pegado a las paredes y a los muebles
	var bad := {"atraviesa": 0, "fuera de alcance": 0, "flota o pisa": 0}
	var dropped := 0
	var tries := 0
	for n in 260:
		var b = main._make_box("kronel_basic", 6)
		var at := Vector3(randf_range(-6.55, 6.55), 0.02, randf_range(-4.5, 4.55))
		if n % 2:  # pegado a una pared
			at.x = 6.55 * signf(at.x)
		p.position = at
		p.rotation.y = randf_range(-PI, PI)
		await physics_frame
		var cap := PhysicsShapeQueryParameters3D.new()
		cap.shape = p.get_child(0).shape
		cap.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.95, 0))
		cap.exclude = [p.get_rid()]
		if not main.get_world_3d().direct_space_state.intersect_shape(cap, 1).is_empty():
			b.free()  # ahí no cabe ni el jugador
			continue
		tries += 1
		p.pick_up(b)
		p.drop_box()
		if p.held_box:
			p.held_box = null
			b.free()
			continue
		dropped += 1
		await create_timer(0.23).timeout
		await physics_frame
		if inside_something(b) or absf(b.position.x) > 6.8 or b.position.z > 4.8:
			bad["atraviesa"] += 1
		if not reachable(b):
			bad["fuera de alcance"] += 1
		if not well_placed() or absf(b.position.y - b.resting().y) > 0.01:
			bad["flota o pisa"] += 1
		if loose().size() > 25:
			for o in loose():
				o.free()
	check(tries > 100 and dropped > tries * 0.9, "casi siempre encuentra sitio (%d de %d)" % [dropped, tries])
	for k in bad:
		check(bad[k] == 0, "ninguna %s (%d)" % [k, bad[k]])
	for o in loose():
		o.free()

	# --- De frente a la pared
	p.position = Vector3(-6.5, 0.02, 1.5)
	p.rotation.y = PI / 2.0
	await physics_frame
	var w = main._make_box("vantor_sport", 6)
	p.pick_up(w)
	p.drop_box()
	check(w.resting().x > -6.7, "pegado a la pared, la caja queda dentro (x=%.2f)" % w.resting().x)
	await create_timer(0.7).timeout
	p.pick_up(w)
	check(p.held_box == w, "y se vuelve a coger")
	p.held_box = null
	w.free()

	# --- Torre: al quitar la de abajo, las demás bajan
	p.position = Vector3(0, 0.02, 2.5)
	p.rotation.y = 0.0
	await physics_frame
	var tower := []
	for i in 3:
		var t = main._make_box("solenne_classic", 2)
		p.pick_up(t)
		p.drop_box()
		tower.append(t)
		await create_timer(0.25).timeout
	check(absf(tower[2].position.y - 1.0) < 0.01, "se apilan tres, sin huecos (y=%.2f)" % tower[2].position.y)
	p.pick_up(tower[0])
	await create_timer(0.4).timeout
	check(absf(tower[1].position.y - 0.2) < 0.01 and absf(tower[2].position.y - 0.6) < 0.01, "al quitar la de abajo no quedan flotando")
	var held = p.held_box
	p.held_box = null
	held.free()
	check(not main.can_place(load("res://scripts/core/furniture_catalog.gd").get_def("plant"), tower[1].position * Vector3(1, 0, 1), 0), "no se puede tapar una caja con un mueble")
	for o in loose():
		o.free()

	# --- Sin sitio
	for x in range(-2, 3):
		for z in range(-2, 3):
			for y in 3:
				var o = main._make_box("kronel_basic", 1)
				o.position = Vector3(x * 0.51, 0.2 + y * 0.4, 2.5 + z * 0.41)
	var last = main._make_box("kronel_basic", 1)
	p.pick_up(last)
	p.drop_box()
	check(p.held_box == last, "sin sitio, no la suelta")
	p.held_box = null
	last.free()
	for o in loose():
		o.free()

	# --- Reparto: muchas cajas, en montones ordenados
	for i in 40:
		main._make_box("kronel_basic", 6)
	check(well_placed(), "40 cajas entregadas, bien apiladas")
	for o in loose():
		o.free()
	var Cat = load("res://scripts/core/catalog.gd")
	for e in Cat.WATCHES:
		check(ResourceLoader.exists(Box.ART % e["id"]), "caja de %s" % e["name"])

	if out != "":
		main.hud.visible = false
		p.position = Vector3(2.6, 0.02, 2.2)
		p.rotation.y = 0.6
		for i in Cat.WATCHES.size():
			var b = main._make_box(Cat.WATCHES[i]["id"], 6)
			b.position = Vector3(-1.9 + (i % 4) * 0.75, 0.2 + (i / 8) * 0.4, -1.4 + (i / 4 % 2) * 1.1)
			b.rotation.y = [0.5, -0.4, 0.3, -0.6][i % 4]
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.fov = 48
		cam.look_at_from_position(Vector3(-0.6, 1.7, 2.3), Vector3(-0.8, 0.35, -0.7))
		cam.make_current()
		await shot("cajas_grupo")
		cam.look_at_from_position(Vector3(-0.9, 1.0, 0.9), Vector3(-1.5, 0.2, -0.3))
		await shot("cajas_cerca")
		for o in loose():
			o.free()
		p.camera.make_current()
		p.set_physics_process(true)
		p.position = Vector3(-5.55, 0.02, 1.5)
		p.rotation.y = PI / 2.0
		p.camera.rotation.x = -0.5
		var b = main._make_box("ondara_deep", 2)
		p.pick_up(b)
		await shot("caja_en_brazos_pared")
		p.drop_box()
		p.rotation.y = PI / 2.0 + atan2(b.resting().x - p.position.x, b.resting().z - p.position.z) + PI / 2.0
		p.camera.rotation.x = -1.1
		await shot("caja_soltada_pared")
		p.rotation.y = PI
		p.position = Vector3(0, 0.02, 2.0)
		p.camera.rotation.x = 0.0
		p.pick_up(b)
		await shot("caja_en_brazos")
	print("RESULTADO: %d fallos" % failed)
	quit(1 if failed else 0)
