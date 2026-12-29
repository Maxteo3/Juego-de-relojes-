extends SceneTree
## Tienda llena durante 5 minutos simulados: nadie debe quedarse dentro de otro.
## Godot --headless --fixed-fps 30 --path game -s res://tests/crowd_test.gd -- [semilla]

const Pricing = preload("res://scripts/core/pricing.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const SECONDS := 300.0
const LIMIT := 1.5  ## segundos-pareja de roce que se toleran

var main
var gs
var t := 0.0
var bad := 0.0
var where := {}
var wait := 0.0
var sales := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[0]) if a.size() else 7)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_start.call_deferred()


func _start() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.xp = gs.LEVEL_XP[gs.GATES[6] - 1] + 100  # nivel 20
	gs.expansion = 1
	main._on_expansion_bought()
	for f in main.furniture_nodes():
		f.free()
	for e in [["case_small", -3.5, -4.55, 0, "kronel_basic"], ["case_medium", -0.5, -4.45, 0, "atria_chrono"], ["case_island", -2.0, -1.2, 0, "mareva_tourbillon"]]:
		main.spawn_furniture({"type": e[0], "x": e[1], "z": e[2], "rot": e[3], "uid": gs.new_uid()}).set_stock(e[4], 99)
	main._rebuild_nav()
	main._open_store()


func _process(delta: float) -> bool:
	if gs == null or main.phase != main.Phase.OPEN:
		return false
	t += delta
	main.clock = main.OPEN_MINUTE
	for c in main.cases():
		if c.count < 2:
			c.set_stock(["kronel_basic", "atria_chrono", "mareva_tourbillon"].pick_random() if c.watch_id == "" else c.watch_id, 99)
	var cs := get_nodes_in_group("customers")
	for i in cs.size():
		for j in range(i + 1, cs.size()):
			if cs[i].position.distance_to(cs[j].position) < 0.45:
				bad += delta
				var k := "%s+%s" % [cs[i].State.keys()[cs[i].state], cs[j].State.keys()[cs[j].state]]
				where[k] = float(where.get(k, 0.0)) + delta
	var f = main.register.front_ready()
	wait = wait + delta if f else 0.0
	if wait > 3.0:
		wait = 0.0
		if f.is_seller():
			f.finish_seller(true, "Trato")
		else:
			sales += 1
			f.finish_checkout()
	if t < SECONDS:
		return false
	print("%d ventas; %.1f s de roces %s" % [sales, bad, where])
	print("RESULTADO: %d fallos" % (1 if bad > LIMIT or sales < 5 else 0))
	quit(1 if bad > LIMIT or sales < 5 else 0)
	return true
