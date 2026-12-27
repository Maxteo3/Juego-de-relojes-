extends SceneTree
## Fotos de cerca de los relojes expuestos (los del catálogo y los de segunda mano).
## Godot --path game -s res://tests/watch_studio.gd

const IDS := ["kronel_basic", "vantor_sport", "lumea_rose", "atria_chrono", "solenne_classic",
	"mareva_tourbillon", "diver_1968", "dress_1975", "field_1962"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.2, 0.22)
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3.0
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 25
	cam.near = 0.01
	root.add_child(cam)
	cam.position = Vector3(0, 0.33, 0.36)
	cam.look_at(Vector3(0, 0.06, 0.0))
	var sheet := Image.create(1920, 1620, false, Image.FORMAT_RGB8)
	for i in IDS.size():
		var t0 := Time.get_ticks_msec()
		var w := WatchDisplay.create(IDS[i], true)
		var ms := Time.get_ticks_msec() - t0
		root.add_child(w)
		w.add_child(WatchDisplay.cushion())
		w.rotation.y = 0.25
		var tris := 0
		for m in w.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(s)
				tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		print("%s: %d ms, %d triángulos, %d mallas" % [IDS[i], ms, tris, w.find_children("*", "GeometryInstance3D", true, false).size()])
		for f in 4:
			await process_frame
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var side := mini(im.get_width(), int(im.get_height() * 640.0 / 540.0))
		im = im.get_region(Rect2i((im.get_width() - side) / 2, 0, side, im.get_height()))
		im.resize(640, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 640, 540), Vector2i(i % 3 * 640, i / 3 * 540))
		w.queue_free()
		await process_frame
	var out := ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/relojes_expuestos.png").simplify_path()
	sheet.save_png(out)
	print("guardada " + out)
	quit()
