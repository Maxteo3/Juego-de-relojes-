extends SceneTree
## El jugador sale a la calle y vuelve a entrar caminando por la puerta.
## Ejecutar: Godot --headless --path game -s res://tests/door_test.gd

var main
var start := 0
var phase := 0
var failed := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	start = -1  # se cuenta desde el primer fotograma (al cargar se preparan los esqueletos)


func check(cond: bool, what: String) -> void:
	print(("OK   " if cond else "FALLO ") + what)
	if not cond:
		failed += 1


func _process(_d: float) -> bool:
	if start < 0:
		start = Time.get_ticks_msec()
	var t := Time.get_ticks_msec() - start
	var p = main.player
	if phase == 0 and t > 300:
		p.position = Vector3(0, 0.05, 2.0)
		p.rotation.y = PI  # mirando a la calle
		Input.action_press("move_forward")
		phase = 1
	elif phase == 1 and t > 3300:
		check(p.position.z > 6.0, "sale a la calle (z=%.2f)" % p.position.z)
		p.rotation.y = 0.0  # mirando a la tienda
		phase = 2
	elif phase == 2 and t > 6300:
		Input.action_release("move_forward")
		check(p.position.z < 3.0, "vuelve a entrar (z=%.2f)" % p.position.z)
		check(absf(p.position.y) < 0.05, "camina a ras de suelo (y=%.3f)" % p.position.y)
		print("RESULTADO: %d fallos" % failed)
		quit(1 if failed > 0 else 0)
		return true
	return false
