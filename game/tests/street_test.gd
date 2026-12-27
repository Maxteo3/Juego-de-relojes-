extends SceneTree
## Los autos frenan si el jugador está delante, siguen cuando se corre y desaparecen al final.
## Ejecutar: Godot --headless --path game -s res://tests/street_test.gd

const StreetLife = preload("res://scripts/world/street_life.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fails := 0
	var p := Node3D.new()
	root.add_child(p)
	p.position = Vector3(0, 0, StreetLife.LANE_Z)
	var st := StreetLife.new()
	st.player = p
	root.add_child(st)
	st.set_process(false)
	st._wait = 1e9
	var car: Node3D = st.spawn_car()
	for i in 60 * 20:
		st._process(1.0 / 60.0)
	print("auto parado a ", snappedf(car.position.x, 0.01), " m del jugador, vel ", snappedf(st.cars[0][1], 0.01))
	if car.position.x < 2.6 or car.position.x > 6.0 or st.cars[0][1] > 0.1:
		fails += 1
		print("FALLO: no frena delante del jugador")
	p.position.z = 0
	for i in 60 * 20:
		st._process(1.0 / 60.0)
	if not st.cars.is_empty():
		fails += 1
		print("FALLO: no sigue o no desaparece")
	print("RESULTADO: %d fallos" % fails)
	quit(fails)
