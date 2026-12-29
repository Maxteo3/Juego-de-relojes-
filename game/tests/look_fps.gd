extends SceneTree
## Cuánto cuesta cada efecto. Alterna las configuraciones en rondas dentro de la misma partida, para
## que lo que haga el resto de la PC las afecte por igual, y da la mejor ronda (mediana de sus cuadros). Tarda menos de un minuto.
##   Godot --path game -s res://tests/look_fps.gd

const Graphics = preload("res://scripts/core/graphics.gd")
const ROUNDS := 5
const FRAMES_MS := 330
const OFF := {"color": false, "contact": false, "shafts": false, "grass": false, "pbr": false, "ripples": false}
## nombre: [calidad, efectos forzados, lluvia]
const CONFIGS := {
	"antes": [1, OFF, 0.0],
	"antes, sin dibujar lo tapado": [1, OFF, 0.0],
	"Baja": [0, {}, 0.0],
	"Media": [1, {}, 0.0],
	"Media + color": [1, {"color": true}, 0.0],
	"Media sin PBR": [1, {"pbr": false}, 0.0],
	"Media + bloom": [1, {"glow": true}, 0.0],
	"Media + SSAO": [1, {"ssao": true}, 0.0],
	"Media + planar": [1, {"planar": true}, 0.0],
	"Alta": [2, {}, 0.0],
	"Media con lluvia": [1, {}, 1.0],
	"Alta con lluvia": [2, {}, 1.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	root.get_node("GameState").design = {"floor": "damero"}
	main._rebuild_shell()
	for f in main.furniture_nodes():
		f.free()
	for i in 3:
		var c = main.spawn_furniture({"uid": 901 + i, "type": "case_medium", "x": -3.5 + i * 3.0, "z": -2.5, "rot": 0})
		c.set_stock("kronel_basic", 5)
	var people := []
	for i in 4:
		people.append(main.spawn_customer())
	process_frame.connect(func() -> void:
		for i in people.size():
			if is_instance_valid(people[i]):
				people[i].position = Vector3(-3.0 + i * 1.8, 0, 0.6))
	main.player.set_physics_process(false)
	var views := {"tienda": [Vector3(0, 0.1, 3.5), 0.0], "vereda": [Vector3(-3.0, 0.1, 8.0), -PI / 2.0]}
	var got := {}
	for r in ROUNDS:
		for v: String in views:
			main.player.position = views[v][0]
			main.player.rotation.y = views[v][1]
			for id: String in CONFIGS:
				var c: Array = CONFIGS[id]
				Graphics.quality = c[0]
				Graphics.forced = c[1]
				main.visuals.weather.forced = c[2]
				main.visuals.hide_neighbours = id != "antes"
				main.visuals.weather.settle(1, 10.0)
				main.visuals.apply()
				for i in 5:
					await process_frame
				var key := id + "|" + v
				var ms := []
				var last := Time.get_ticks_usec()
				var end := last + FRAMES_MS * 1000
				while last < end:
					await process_frame
					var now := Time.get_ticks_usec()
					ms.append((now - last) / 1000.0)
					last = now
				ms.sort()
				got[key] = minf(got.get(key, INF), ms[ms.size() / 2])
	for id: String in CONFIGS:
		var line := "FPS %-30s" % id
		for v: String in views:
			var t: float = got[id + "|" + v]
			line += "  %s %3.0f (%.1f ms)" % [v, 1000.0 / t, t]
		print(line)
	quit()
