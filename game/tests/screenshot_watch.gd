extends SceneTree
## Capturas de cerca del reloj en el banco. Ejecutar con ventana.
## Godot --path game -s res://tests/screenshot_watch.gd [-- diver|dress|field]

var bench
var frame := 0
var model := "diver_1968"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		model = {"diver": "diver_1968", "dress": "dress_1975", "field": "field_1962"}.get(a, model)
	_load.call_deferred()


func _load() -> void:
	await process_frame
	bench = load("res://workshop/workbench.tscn").instantiate()
	root.add_child(bench)


func _process(_d: float) -> bool:
	if bench == null:
		return false
	frame += 1
	match frame:
		5:
			var w := WatchFactory.create(load("res://data/watches/%s.tres" % model), 7, 0.0)
			for p in w.parts.values():
				p.condition.dirt = 0.0
				p.condition.polish = 100.0
			bench.set_watch(w)
			if OS.get_cmdline_user_args().has("dirty"):
				for p in w.parts.values():
					p.condition.dirt = 65.0
					p.condition.polish = 40.0
				bench.set_watch(w)
				bench.toggle_exploded()
			if OS.get_cmdline_user_args().has("nocrystal"):
				bench.nodes[&"crystal"].visible = false
			bench.cam.set_view(Vector3(0, 0.78, 0.0), 0.0, -1.25, 0.11)
		60:
			_shot("reloj_1_frente.png")
			bench.cam.set_view(Vector3(0, 0.775, 0.0), 0.7, -0.45, 0.12)
		110:
			_shot("reloj_2_lado.png")
			bench.cam.set_view(Vector3(0, 0.775, 0.0), 0.0, -1.5, 0.06)
		160:
			_shot("reloj_3_esfera.png")
			bench.flip()
		200:
			bench.cam.set_view(Vector3(0, 0.775, 0.0), 0.3, -1.0, 0.11)
		260:
			_shot("reloj_4_fondo.png")
			quit()
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/" + name)
	print("guardada " + name)
