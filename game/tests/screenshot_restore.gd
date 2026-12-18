extends SceneTree
## Capturas del banco con las máquinas de restauración. Ejecutar con ventana.

var bench
var frame := 0


func _initialize() -> void:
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
		10:
			for s in ["strap", "caseback", "crown", "bezel", "crystal"]:
				var tool: String = {"caseback": "caseback_wrench", "bezel": "bezel_knife", "crystal": "crystal_press"}.get(s, "hand")
				bench.select_tool(tool)
				bench.try_remove(StringName(s))
			bench.cam.set_view(Vector3(0.02, 0.78, 0.03), 0.0, -0.9, 0.6)
			bench.select_tool("cleaner")
		70:
			_shot("restaurar_1_mesa.png")
			bench.cam.set_view(Vector3(0.2, 0.775, 0.0), 0.0, -1.0, 0.3)
			bench.watch.part(&"bezel").condition.dirt = 70.0
			bench._set_hovered(bench.nodes[&"bezel"])
		120:
			_shot("restaurar_2_panel.png")
			bench.restore(&"bezel", "clean")
		135:
			_shot("restaurar_3_animacion.png")
		200:
			bench.select_tool("polisher")
			bench.restore(&"bezel", "polish")
			bench.select_tool("oiler")
			bench._set_hovered(bench.nodes[&"crown"])
		260:
			_shot("restaurar_4_aceitera.png")
			quit()
			return true
	return false


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/" + name)
	print("guardada " + name)
