extends SceneTree
## Hoja de andar: cada persona camina de verdad (avanzando) y se fotografía de cerca en 8 momentos
## del paso, de lado, de frente y por detrás. También mide si los pies patinan o se hunden.
## Godot --path game -s res://tests/walk_sheet.gd -- [prefijo]

const FIT := Vector3(0.6, 1.8, 0.5)
const CELL := Vector2i(300, 520)
var vp: SubViewport
var cam: Camera3D
var prefix := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	prefix = args[0] if args.size() > 0 else "andar"
	vp = SubViewport.new()
	vp.size = CELL * 2
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.64, 0.68)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.5, 0.5, 0.5)
	fl.material_override = fm
	vp.add_child(fl)
	cam = Camera3D.new()
	cam.fov = 28
	vp.add_child(cam)
	var dir := ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/andar").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	for id in ["persona_mujer_01", "persona_hombre_01"]:
		var r := PersonLook.create(id)
		vp.add_child(r)
		r.set_process(false)
		r._seed = 1.0
		var sheet := Image.create(CELL.x * 8, CELL.y * 4, false, Image.FORMAT_RGB8)
		var speed := 1.4
		var dt := 1.0 / 60.0
		for i in 120:
			r.position.z += speed * dt
			r._process(dt)
		_measure(r, id, speed, dt)
		# Un ciclo entero en 8 fotos.
		for col in 8:
			var goal := col * TAU / 8.0
			for i in 200:
				r.position.z += speed * dt * 0.25
				r._process(dt * 0.25)
				if absf(angle_difference(r._phase, goal)) < 0.03:
					break
			var views := [PI / 2, 0.0, PI, PI / 4]
			for row in 4:
				sheet.blit_rect(await _view(r.position, views[row]), Rect2i(Vector2i.ZERO, CELL), Vector2i(col, row) * CELL)
		sheet.save_png(dir.path_join("%s_%s.png" % [prefix, id]))
		# Quieta: normal, mirando, con reloj, pagando (de frente y de lado).
		var st := Image.create(CELL.x * 8, CELL.y, false, Image.FORMAT_RGB8)
		for p in 4:
			r.pose = p
			for i in 120:
				r._process(dt)
			for q in 2:
				st.blit_rect(await _view(r.position, [0.5, PI / 2][q]), Rect2i(Vector2i.ZERO, CELL), Vector2i(p * 2 + q, 0) * CELL)
		st.save_png(dir.path_join("%s_%s_quieto.png" % [prefix, id]))
		# Gestos: pensar, alargar la mano, saludar y negar.
		st = Image.create(CELL.x * 8, CELL.y, false, Image.FORMAT_RGB8)
		for p in 4:
			r.pose = [PersonRig.Pose.THINK, PersonRig.Pose.REACH, PersonRig.Pose.NORMAL, PersonRig.Pose.NORMAL][p]
			for i in 120:
				r._process(dt)
			if p >= 2:
				r.gesture([PersonRig.Gesture.WAVE, PersonRig.Gesture.NO][p - 2], 1.7)
				for i in int(0.65 / dt):
					r._process(dt)
			for q in 2:
				st.blit_rect(await _view(r.position, [0.5, PI / 2][q]), Rect2i(Vector2i.ZERO, CELL), Vector2i(p * 2 + q, 0) * CELL)
		st.save_png(dir.path_join("%s_%s_gestos.png" % [prefix, id]))
		r.queue_free()
		await process_frame
	print("HOJAS en " + dir)
	quit()


func _view(at: Vector3, yaw: float) -> Image:
	var c := at + Vector3(0, 0.92, 0)
	cam.position = c + Vector3(sin(yaw), 0.08, cos(yaw)) * 4.2
	cam.look_at(c)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return im


## Suela de cada pie deformada por el esqueleto: cuánto se mueve en el suelo mientras apoya.
func _measure(r: PersonRig, id: String, speed: float, dt: float) -> void:
	var mi: MeshInstance3D = r.skel.get_node("Malla")
	var a: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var soles := [[], []]
	for i in v.size():
		if v[i].y < 0.02:
			soles[0 if v[i].x > 0 else 1].append(i)
	var slip := 0.0
	var contact := 0
	var low := 0.0
	var gap := 0.0
	var prev := {}
	var chest := Vector2(INF, -INF)
	for f in 116:
		r.position.z += speed * dt
		r._process(dt)
		var xf := []
		for b in r.skel.get_bone_count():
			xf.append(r.transform * r.skel.get_bone_global_pose(b) * r.skel.get_bone_global_rest(b).affine_inverse())
		var ey: float = xf[r.skel.find_bone("pecho")].basis.get_euler().y
		chest = Vector2(minf(chest.x, ey), maxf(chest.y, ey))
		var best := INF
		var now := {}
		for k in 2:
			for i in soles[k]:
				var p := Vector3.ZERO
				for s in 4:
					if ws[i * 4 + s] > 0.0:
						p += (xf[ids[i * 4 + s]] * v[i]) * ws[i * 4 + s]
				now[i] = p
				best = minf(best, p.y)
		low = minf(low, best)
		gap = maxf(gap, best)
		# Punto de apoyo: los vértices más bajos.
		var sum := 0.0
		var n := 0
		for i in now:
			if now[i].y < best + 0.006 and prev.has(i):
				sum += Vector2(now[i].x - prev[i].x, now[i].z - prev[i].z).length() / dt
				n += 1
		if n:
			slip += sum / n
			contact += 1
		prev = now
	print("MEDIDA %s: patina %.2f m/s (avanza a %.1f), se hunde %.1f cm, flota %.1f cm, giro del pecho %.1f grados" % [id,
		slip / maxi(contact, 1), speed, -low * 100, gap * 100, rad_to_deg(chest.y - chest.x)])
