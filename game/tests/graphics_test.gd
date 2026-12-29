extends SceneTree
## Ajustes de video: que cada calidad encienda lo suyo, que se guarden y que el desenfoque se pueda apagar.
## Usa una carpeta de usuario aparte (APPDATA) para no tocar los ajustes del jugador.
##   Godot --headless --path game -s res://tests/graphics_test.gd
const Graphics = preload("res://scripts/core/graphics.gd")
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		printerr("FALLO: " + what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var before := FileAccess.get_file_as_string(Graphics.PATH)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var v = main.visuals
	var ui = main.graphics_ui
	ui.open_panel()
	check(ui.visible, "el panel se abre")
	for q in 3:
		ui.set_quality(q)
		await process_frame
		check(ui._buttons[q].button_pressed, "botón %s marcado" % Graphics.NAMES[q])
		check(root.msaa_3d == Graphics.msaa(), "suavizado de " + Graphics.NAMES[q])
		check(v.env.glow_enabled == (q == 2) and v.env.ssao_enabled == (q == 2), "bloom y oclusión solo en Alta")
		check(v._spots.visible == (q >= 1) and v._grass.visible == (q >= 1), "contacto y pasto desde Media")
		check((v._floor_mat != null) == (q == 2 and main.shell.get_node("Interior").mesh.surface_get_material(0).roughness < 0.6), "piso con reflejo solo en Alta")
	ui.set_quality(0)
	ui._blur.button_pressed = true
	ui._rain.button_pressed = false
	Graphics.quality = 1
	Graphics.motion_blur = false
	Graphics.rain = true
	Graphics.load_settings()
	check(Graphics.quality == 0 and Graphics.motion_blur and not Graphics.rain, "los ajustes se guardan y se recuperan")
	ui.close_panel()
	# Girando la cámara: con el ajuste, desenfoca; sin él, nunca.
	for on in [true, false]:
		Graphics.motion_blur = on
		var seen := false
		for i in 12:
			main.player.rotation.y += 0.25
			await process_frame
			seen = seen or v._blur.visible
		check(seen == on, "desenfoque %s" % ("encendido" if on else "apagado"))
	Graphics.rain = true
	# Rehacer el local y mojar la calle no rompe nada en ninguna calidad.
	for q in 3:
		Graphics.quality = q
		v.weather.forced = 1.0
		v.apply()
		main._rebuild_shell()
		for i in 4:
			await process_frame
		v.weather.settle(3, 12.0)
		await process_frame
		check(v.weather.wet > 0.0 and not v._street_mats.is_empty(), "calle mojada en " + Graphics.NAMES[q])
	if before == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Graphics.PATH))
	else:
		FileAccess.open(Graphics.PATH, FileAccess.WRITE).store_string(before)
	print("RESULTADO: %d fallos" % bad)
	quit(bad)
