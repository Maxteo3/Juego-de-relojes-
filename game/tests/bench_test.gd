extends SceneTree
## Prueba del banco de trabajo 3D. Con ventana también guarda capturas en user://
## Ejecutar: Godot --path game -s res://tests/bench_test.gd   (o con --headless)

const ORDER := [
	["strap", "hand"], ["caseback", "caseback_wrench"], ["crown", "hand"],
	["bezel", "bezel_knife"], ["crystal", "crystal_press"], ["hands", "hand_levers"],
	["dial", "hand"], ["movement", "hand"],
]

var bench  # Workbench (sin tipo: se carga cuando ya existe GameState)
var frame := 0
var failed := 0
var shots := DisplayServer.get_name() != "headless"
var mounted_at := -1


func _initialize() -> void:
	_load.call_deferred()


func _load() -> void:
	await process_frame
	bench = load("res://workshop/workbench.tscn").instantiate()
	root.add_child(bench)


func check(cond: bool, what: String) -> void:
	if cond:
		print("OK   " + what)
	else:
		failed += 1
		printerr("FALLO " + what)


func shot(name: String) -> void:
	if shots:
		var path := OS.get_user_data_dir() + "/" + name
		root.get_texture().get_image().save_png(path)
		print("captura " + path)


func use(slot: String, tool: String, remove: bool) -> bool:
	bench.select_tool(tool)
	return bench.try_remove(StringName(slot)) if remove else bench.try_install(StringName(slot))


func _process(_d: float) -> bool:
	if bench == null:
		return false
	frame += 1
	match frame:
		5:
			check(bench.standalone and bench.active, "banco activo en modo independiente")
			check(bench.rig.get_child_count() == 9, "9 piezas montadas en 3D")
			bench._set_hovered(bench.nodes[&"bezel"])
			check(bench.hud._part_panel.visible, "panel de pieza al pasar el ratón")
		20:
			shot("banco_1_inicio.png")
			check(not use("caseback", "caseback_wrench", true), "fondo bloqueado por la correa")
			check(use("strap", "hand", true), "quita correa")
			check(not use("caseback", "hand", true), "fondo sin llave falla")
			check(use("caseback", "caseback_wrench", true), "quita fondo con llave")
			check(use("crown", "hand", true), "quita corona")
			bench.flip()
		60:
			shot("banco_2_boca_abajo.png")
			bench.flip()
			check(use("bezel", "bezel_knife", true), "quita bisel")
			check(use("crystal", "crystal_press", true), "quita cristal")
			bench.toggle_exploded()
		100:
			shot("banco_3_explosionada.png")
			bench.toggle_exploded()
			check(use("hands", "hand_levers", true), "quita agujas")
			check(use("dial", "hand", true), "quita esfera")
			check(use("movement", "hand", true), "quita movimiento")
			check(bench.tray.get_child_count() == 8, "8 piezas en la bandeja")
			check(bench.rig.get_child_count() == 1, "solo queda la caja")
			# Restauración con máquinas y recambios
			check(bench.tool_props.has("cleaner") and bench.tool_props.has("polisher") and bench.tool_props.has("oiler"), "máquinas en la mesa")
			var gs = root.get_node("GameState")
			var m0: int = gs.money
			bench.watch.part(&"dial").condition.dirt = 60.0
			bench.select_tool("cleaner")
			check(bench.tool_props["cleaner"].visible, "la máquina se queda en la mesa")
			var old_node = bench.nodes[&"dial"]
			check(bench.restore(&"dial", "clean"), "limpia la esfera")
			check(bench.watch.part(&"dial").condition.dirt == 0.0 and gs.money == m0 - 200, "esfera limpia y cobrada")
			check(bench.nodes[&"dial"] != old_node and bench.nodes[&"dial"].get_parent() == bench.tray, "la pieza vuelve de la máquina")
			bench.click_part(&"dial")
			check(gs.money == m0 - 200, "no cobra si ya está limpia")
			var m1: int = gs.money
			check(bench.buy_replacement(&"hands", false), "compra un recambio genérico")
			check(not bench.watch.part(&"hands").condition.is_original and gs.money < m1, "recambio puesto y cobrado")
			check(not bench.buy_replacement(&"case", true), "la caja no tiene recambio")
			bench.select_tool("hand")
			bench.select_tool("loupe")
			bench.click_part(&"movement")
			check(bench.watch.part(&"movement").condition.revealed, "la lupa inspecciona")
			bench._set_hovered(bench.nodes[&"movement"])
		140:
			shot("banco_4_desmontado.png")
			check(not use("dial", "hand", false), "esfera sin movimiento falla")
			var rev := ORDER.duplicate()
			rev.reverse()
			for step in rev:
				check(use(step[0], step[1], false), "monta " + step[0])
			check(bench.watch.is_complete(), "reloj completo de nuevo")
			check(bench.rig.get_child_count() == 9, "9 piezas otra vez en el reloj")
			mounted_at = Time.get_ticks_msec()
	# Espera tiempo real (no fotogramas) a que terminen las animaciones.
	if mounted_at > 0 and Time.get_ticks_msec() - mounted_at > 800:
		var mv: PartNode = bench.nodes[&"movement"]
		check(mv.position.distance_to(bench.watch.slot_def(&"movement").local_position) < 0.0005, "movimiento vuelve a su sitio")
		shot("banco_5_montado.png")
		print("RESULTADO: %d fallos" % failed)
		quit(1 if failed > 0 else 0)
		return true
	return false
