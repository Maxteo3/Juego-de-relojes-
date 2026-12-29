extends SceneTree
## Que cada pieza, por chica que sea, se pueda señalar, limpiar, pulir y lubricar con el ratón, y
## desmontar cuando le toca. Con id de relojes al final, solo esos.
##   Godot --headless --path game -s res://tests/pick_test.gd [-- id id]

var bad := 0
var bench


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALLO: ", what)


func _initialize() -> void:
	_run.call_deferred()


## Puntos de la pieza vistos en pantalla.
func spots(n) -> Array:
	var out := []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var f: PackedVector3Array = mi.mesh.get_faces()
		for i in range(0, f.size() - 2, 3 * maxi(1, f.size() / 120)):
			out.append(bench.cam.camera.unproject_position(mi.global_transform * ((f[i] + f[i + 1] + f[i + 2]) / 3.0)))
	return out


## Lo que señala el cursor en ese punto, igual que en _physics_process.
func under(at: Vector2):
	var cam: Camera3D = bench.cam.camera
	var from := cam.project_ray_origin(at)
	var way := cam.project_ray_normal(at)
	var hit: Dictionary = bench.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 3.0))
	var part = hit["collider"] if hit and hit["collider"] is PartNode else null
	var mine = bench._part_under(at, from, way, from.distance_to(hit["position"]) if hit else INF, part)
	return mine


func look_at_part(at: Vector3, dist: float) -> void:
	bench.cam.set_view(bench.to_local(at), 0.0, -1.3, dist)
	bench.cam._process(10.0)


func click(slot: StringName, slip: float) -> void:
	var at: Vector2 = bench.cam.camera.unproject_position(bench.nodes[slot].middle())
	bench._set_hovered(bench.nodes[slot])
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at if down else at + Vector2(slip, 0)
		bench._unhandled_input(e)
		if down:
			var m := InputEventMouseMotion.new()
			m.position = at + Vector2(slip, 0)
			bench._unhandled_input(m)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var gs = root.get_node("GameState")
	gs.reset()
	gs.money = 100000000
	bench = load("res://workshop/workbench.tscn").instantiate()
	root.add_child(bench)
	await process_frame
	bench.set_process(false)
	bench.set_physics_process(false)
	bench.cam.set_process(false)
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = ["kronel_basic", "argentel_plata", "volcaris_lava", "aeternyx_infinito", "diver_1968"]
	for id in ids:
		await _watch(id)
	print("RESULTADO: %d fallos" % bad)
	quit(1 if bad else 0)


func _watch(id: String) -> void:
	var w = load("res://workshop/modes.gd").sample(id)
	w.uid = id  # con dinero de verdad, no de práctica
	bench.flipped = false
	bench.set_watch(w)
	# Desarmar: antes de sacar cada pieza, hay algún punto de ella que el cursor señala.
	var left := true
	while left:
		left = false
		for s in w.model.slots:
			if not s.removable or not w.is_installed(s.slot) or not w.removal_blockers(s.slot).is_empty():
				continue
			var n = bench.nodes[s.slot]
			var seen := false
			for back in [false, true]:
				bench.rig.rotation.z = PI if back else 0.0
				look_at_part(n.middle(), 0.10)
				await physics_frame
				seen = seen or spots(n).any(func(p): return under(p) == n)
			check(seen, "%s: %s montada no se puede señalar" % [id, s.slot])
			w.remove(s.slot)
			n.reparent(bench.tray)
			n.position = bench._tray_pos(s.slot)
			n.rotation = bench._tray_rot(s.slot)
			n.rest_hands()
			left = true
	# Sueltas: toda la pieza se señala, de lejos y de cerca, y cada máquina la trabaja.
	for s in w.model.slots:
		if not w.loose.has(s.slot):
			continue
		for dist in [0.24, 0.07]:
			look_at_part(bench.nodes[s.slot].global_position, dist)
			await physics_frame
			var p := spots(bench.nodes[s.slot])
			var hits := p.filter(func(q): return under(q) == bench.nodes[s.slot]).size()
			check(hits >= p.size() * 0.85, "%s: %s suelta se señala en el %d %%" % [id, s.slot, 100 * hits / p.size()])
		for t in [["cleaner", "clean", "dirt"], ["polisher", "polish", "polish"], ["oiler", "lubricate", "lubrication"]]:
			if not w.part(s.slot).def.allowed_actions.has(StringName(t[1])):
				continue
			for slip in [0.0, 14.0]:
				var c = w.part(s.slot).condition
				c.dirt = 60.0 if t[2] == "dirt" else 0.0
				c.polish = 20.0
				c.lubrication = 5.0
				bench.tool = t[0]
				bench.hud._toast.text = ""
				click(s.slot, slip)
				var done: bool = c.dirt < 1.0 if t[2] == "dirt" else float(c.get(t[2])) > 99.0
				check(done, "%s: %s no se pudo %s (ratón corrido %d px)" % [id, s.slot, t[1], slip])
				check(bench.hud._toast.text != "", "%s: %s al %s no avisa" % [id, s.slot, t[1]])
		bench.tool = "hand"
		# La que vuelve de la máquina aterriza ya, para no tapar a la siguiente.
		bench.nodes[s.slot].stop()
		bench.nodes[s.slot].position = bench._tray_pos(s.slot)
		# Trabajada del todo, no le queda nada bajo: siempre hay cómo arreglarla.
		var left_c = w.part(s.slot).condition
		left_c.polish = 40.0
		left_c.dirt = 50.0
		for a in ["clean", "polish"]:
			if load("res://workshop/restoration.gd").check_action(w, s.slot, a) == "":
				load("res://workshop/restoration.gd").apply(w, s.slot, a)
		check(left_c.quality() > 0.99, "%s: %s no se puede dejar como nueva" % [id, s.slot])
	await process_frame
