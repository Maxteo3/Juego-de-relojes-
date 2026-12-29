extends SceneTree
## Fotos del aspecto (calidades, horas, lluvia).
##   Godot --path game -s res://tests/look_shots.gd -- <carpeta>

const Graphics = preload("res://scripts/core/graphics.gd")
## nombre: [calidad, hora, lluvia, posición, giro, inclinación]
const SHOTS := {
	"1_baja": [0, 10.0, 0.0, Vector3(3.2, 0.1, 3.4), 0.75, -0.2],
	"2_media": [1, 10.0, 0.0, Vector3(3.2, 0.1, 3.4), 0.75, -0.2],
	"3_alta": [2, 10.0, 0.0, Vector3(3.2, 0.1, 3.4), 0.75, -0.2],
	"4_haces": [1, 10.0, 0.0, Vector3(-1.0, 0.1, -3.6), 3.5, -0.1],
	"5_lluvia_media": [1, 12.0, 1.0, Vector3(-4.0, 0.1, 7.6), -2.0, -0.22],
	"6_lluvia_alta": [2, 12.0, 1.0, Vector3(-4.0, 0.1, 7.6), -2.0, -0.22],
	"7_atardecer": [1, 19.2, 0.0, Vector3(3.0, 0.1, 13.0), 0.35, 0.02],
	"8_noche_alta": [2, 20.9, 0.0, Vector3(4.0, 0.1, 13.0), 0.3, 0.02],
	"9_noche_lluvia_alta": [2, 20.9, 1.0, Vector3(3.0, 0.1, 13.5), 0.35, -0.15],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	root.get_node("GameState").expansion = 1  # las cámaras están puestas para ese salón
	root.get_node("GameState").design = {"floor": "damero"}
	main._rebuild_shell()
	for f in main.furniture_nodes():
		f.free()
	for i in 3:
		var c = main.spawn_furniture({"uid": 901 + i, "type": "case_medium", "x": -3.8 + i * 2.6, "z": -2.0, "rot": 0})
		c.set_stock("kronel_basic", 5)
	for i in 2:
		var p = main.spawn_customer()
		p.set_process(false)
		p.set_physics_process(false)
		p.position = Vector3(-3.0 + i * 2.2, 0, 0.2)
	main.player.set_physics_process(false)
	main.ui_layer.visible = false
	for id: String in SHOTS:
		var s: Array = SHOTS[id]
		Graphics.quality = s[0]
		main.clock = s[1] * 60.0
		main.visuals.weather.forced = s[2]
		main.visuals.apply()
		main.visuals.weather.settle(1, s[1])
		main.player.position = s[3]
		main.player.rotation.y = s[4]
		main.player.camera.rotation.x = s[5]
		await create_timer(0.35).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(id + ".png"))
	quit()
