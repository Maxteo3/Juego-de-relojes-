extends SceneTree
## Fotos de lo nuevo: relojes, decoración, minijuego y pantallas.
## Godot --path game -s res://tests/levels_shots.gd -- <carpeta>
var out := ""
func _initialize() -> void:
	_run.call_deferred()
func shot(n: String) -> void:
	await create_timer(0.45).timeout
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var gs = root.get_node("GameState")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	gs.xp = gs.LEVEL_XP[gs.GATES[8] - 1] + 600
	gs.money = 640000
	gs.equipment = ["timegrapher"]
	for f in main.furniture_nodes():
		f.free()
	for e in [["floor_clock", -5.2, -4.6], ["floor_lamp", -4.3, -4.5], ["sofa", -3.0, -4.4], ["plant", -1.7, -4.5], ["workbench", 0.6, -4.4]]:
		main.spawn_furniture({"uid": gs.new_uid(), "type": e[0], "x": e[1], "z": e[2], "rot": 0})
	main._sync_furniture()
	main.player.set_process(false)
	main.player.set_physics_process(false)
	main.hud.toast("")
	main.player.camera.global_position = Vector3(-2.9, 1.6, -0.9)
	main.player.camera.look_at(Vector3(-3.4, 0.9, -4.5))
	await shot("deco")
	var row := Node3D.new()
	main.add_child(row)
	row.position = Vector3(300, 0, 0)
	var ids := ["brisal_mini", "corvane_aero", "ondara_deep", "haldric_regent", "astrelle_noir", "obrion_grand"]
	for i in ids.size():
		var w := WatchDisplay.create(ids[i], true)
		w.add_child(WatchDisplay.cushion())
		w.position = Vector3((i % 3) * 0.12, 0, (i / 3) * 0.16)
		row.add_child(w)
	var l := OmniLight3D.new()
	l.position = Vector3(0.0, 0.6, 0.5)
	l.light_energy = 0.8
	row.add_child(l)
	main.player.camera.fov = 30
	main.player.camera.near = 0.02
	main.player.camera.global_position = Vector3(300.12, 0.55, 0.62)
	main.player.camera.look_at(Vector3(300.12, 0.05, 0.09))
	main.hud.visible = false
	await shot("relojes")
	main.hud.visible = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 2:
		gs.accept_job(gs.new_job(rng))
	main._open_computer()
	for t in main.computer_ui.tabs.get_tab_count():
		main.computer_ui.tabs.current_tab = t
		await shot("pc_%d" % t)
	main.computer_ui.close_panel()
	var c = main.spawn_customer("job")
	main._open_checkout(c)
	await shot("encargo")
	main.job_ui.reject()
	main._enter_bench()
	await shot("banco")
	var w: WatchInstance = bench_ready(main.bench)
	main.bench.open_timegrapher()
	var tg = main.bench.timegrapher
	for i in 130:
		tg.advance(0.045)
	await shot("marcha_mal")
	tg.lever = -tg._rate0 / 180.0
	tg.beat_lever = -tg._beat0 / 6.5
	tg._sliders[0].value = tg.lever
	tg._sliders[1].value = tg.beat_lever
	for i in 190:
		tg.advance(0.045)
	await shot("marcha_bien")
	tg.fix()
	await shot("ajustado")
	main._exit_bench()
	main._on_level_up(10)
	await shot("nivel")
	quit()
func bench_ready(b) -> WatchInstance:
	for p in b.watch.parts.values():
		p.condition.integrity = 90.0
		p.condition.lubrication = 100.0
	return b.watch
