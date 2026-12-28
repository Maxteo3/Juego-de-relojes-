extends SceneTree
## Partida de unos 5 minutos jugada por un bot, para revisar las animaciones en movimiento:
## el camión descarga, entra un cliente, mira, coge un reloj, paga y se va; llega un vendedor;
## luego la tienda funciona sola (el bot cobra en la caja) y al final suelta una caja.
## Cada "ráfaga" es una tira de fotogramas seguidos de lo que se está moviendo.
## Además mide giros bruscos y desajustes entre andar y la animación de andar.
## Ejecutar con ventana: Godot --path game -s res://tests/playtest.gd
## Las tiras quedan en "fotos_modelos/partida". La partida guardada se deja como estaba.

const Pricing = preload("res://scripts/core/pricing.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Hood = preload("res://scripts/world/neighborhood.gd")

var main
var gs
var cam: Camera3D
var out_dir := ""
var count := 0
var _aim: Callable = Callable()
var _tgt: Node3D = null  ## a quién sigue la cámara (variable, no captura: puede desaparecer)
var _t := 0.0
var _serve := false
var _serving := false
var _stats := {}  # id de cliente -> estadísticas
var _overlap := 0.0  ## segundos-pareja con dos personas metidas una en otra (< 0.45 m)
var _overlap_pairs := {}
var _prev := {}  # id -> [yaw, posición]
var _save_backup: PackedByteArray = PackedByteArray()
var _had_save := false


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(delta: float) -> bool:
	_t += delta
	if _aim.is_valid():
		_aim.call()
	_measure(delta)
	if _serve:
		_auto_serve()
	return false


# ---------- Guion de la partida ----------

func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("GameState")
	var save_path := ProjectSettings.globalize_path(gs.SAVE_PATH)
	_had_save = FileAccess.file_exists(save_path)
	if _had_save:
		_save_backup = FileAccess.get_file_as_bytes(save_path)
	out_dir = ProjectSettings.globalize_path("res://").path_join("../fotos_modelos/partida" + ("_tienda" if OS.get_cmdline_user_args().has("tienda") else "")).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	for f in DirAccess.get_files_at(out_dir):
		DirAccess.remove_absolute(out_dir.path_join(f))
	gs.money = 50000000
	gs.xp = 3800  # nivel 7
	_furnish()
	for id in ["kronel_basic", "atria_chrono", "solenne_classic", "mareva_tourbillon"]:
		gs.set_price(id, int(int(Catalog.get_watch(id)["market"]) * 0.6))
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	await _shop_part()
	if OS.get_cmdline_user_args().has("tienda"):  # solo lo que hace el jugador
		quit()
		return
	await _truck_part()
	await _buyer_part()
	await _seller_part()
	await _free_play(150.0)
	await _box_drop_part()
	_report()
	if _had_save:
		var f := FileAccess.open(save_path, FileAccess.WRITE)
		f.store_buffer(_save_backup)
		f.close()
	else:
		DirAccess.remove_absolute(save_path)
	print("FIN: %d tiras en %s (%.0f s de partida)" % [count, out_dir, _t])
	quit()


## Lo que hace el jugador antes de abrir: colocar un reloj, mover un mueble y girar el cartel.
func _shop_part() -> void:
	var case_node = main.cases()[0]
	case_node.set_stock("kronel_basic", 2)
	var box = main._make_box("kronel_basic", 2)
	main.player.position = Vector3(-3.5, 0.1, -3.2)
	main.player.rotation.y = 0.0
	main.player.pick_up(box)
	await create_timer(0.6).timeout
	_follow_point(Vector3(-4.75, 1.65, -3.75), Vector3(-3.5, 1.05, -4.5), 1.3)
	await create_timer(0.2).timeout
	case_node.place_from_box(box, main.player)
	await _burst("coloca_reloj", 8, 0.07, 4, 270)
	await create_timer(0.8).timeout
	case_node.place_from_box(box, main.player)
	_follow_point(Vector3(1.2, 1.6, 0.6), Vector3(2.6, 0.4, -2.6), 2.4)
	for f in main.furniture_nodes():
		if f.type_id == "customer_bench":
			f.settle()
	await _burst("mueble_se_asienta", 8, 0.05, 4, 270)
	_follow_point(Vector3(0.9, 1.6, 2.6), Vector3(1.7, 1.3, 4.5), 1.4)
	main.open_sign.set_open(true)
	await _burst("cartel_gira", 8, 0.09, 4, 270)
	# Un cliente coge un reloj de la vitrina de pared (cristal corredero) y otro de la isla.
	var hand := Node3D.new()
	main.add_child(hand)
	for t in [["case_wall", Vector3(-3.9, 1.7, -1.2), 1.8], ["case_island", Vector3(-0.6, 1.8, 0.2), 1.6]]:
		for f in main.cases():
			if f.type_id == t[0]:
				hand.global_position = f.to_global(Vector3(0.1, 1.15, f.size.z / 2.0 + 0.45))
				_follow_point(t[1], f.to_global(Vector3(0, 1.1, 0)), t[2])
				await create_timer(0.2).timeout
				f.take_one(hand)
				await _burst("sale_reloj_" + t[0], 8, 0.09, 4, 270)
	# El taller: desmontar la correa y dar la vuelta al reloj.
	gs.add_used_watch(WatchFactory.create(load("res://data/watches/diver_1968.tres"), 5, 0.3))
	main._enter_bench()
	var b = main.bench
	_aim = Callable()
	b.cam.camera.make_current()
	await create_timer(0.6).timeout
	b.click_part(&"strap")
	await _burst("taller_quita_correa", 8, 0.03, 4, 270)
	b.flip()
	await _burst("taller_da_la_vuelta", 8, 0.05, 4, 270)
	main._exit_bench()
	cam.make_current()
	main.open_sign.set_open(false)
	main.player.position = Vector3(5.4, 0.1, 1.2)


func _truck_part() -> void:
	gs.order("kronel_basic", 2)
	var truck = main.truck
	if truck == null:
		print("sin camión")
		return
	_follow(truck, Vector3(-1.5, 1.7, 7.4), 1.4, 6.5)
	await _wait_until(func(): return truck.position.x > truck.stop_x - 40.0, 20.0)
	await _burst("camion_llegando", 8, 0.12, 4, 270)
	await _wait_until(func(): return truck.stop_x - truck.position.x < 6.0, 20.0)
	await _burst("camion_frenando", 8, 0.15, 4, 270)
	await _wait_until(func(): return truck.state != truck.State.ARRIVING, 20.0)
	_follow_point(Vector3(-0.8, 2.2, 6.3), Vector3(-5.2, 1.3, 10.4), 5.0)
	await _burst("camion_abre_puerta", 8, 0.15, 4, 270)
	_follow_point(Vector3(-0.8, 1.9, 6.0), Vector3(-4.6, 0.7, 8.4), 5.5)
	await _wait_until(func(): return not get_nodes_in_group("boxes").is_empty(), 10.0)
	await _burst("cajas_saliendo", 8, 0.09, 4, 270)
	await _wait_until(func(): return truck.state == truck.State.CLOSING or truck.state == truck.State.LEAVING, 15.0)
	_follow_point(Vector3(-0.8, 2.2, 6.3), Vector3(-5.2, 1.3, 10.4), 5.0)
	await _burst("camion_cierra", 8, 0.15, 4, 270)
	await _wait_until(func(): return truck.state == truck.State.LEAVING, 10.0)
	_follow(truck, Vector3(-1.5, 1.7, 7.4), 1.4, 6.5)
	await _burst("camion_arranca", 8, 0.15, 4, 270)


func _buyer_part() -> void:
	main._open_store()
	main._spawn_timer = 9999.0
	var c = main.spawn_customer("buyer")
	# Por la calle y entrando por la puerta.
	_follow(c, Vector3(2.2, 1.7, 8.2), 1.0, 2.6)
	await _burst("cliente_por_la_acera", 8, 0.12, 8, 360, true)
	await _wait_until(func(): return not is_instance_valid(c) or c.position.z < 6.2, 20.0)
	_follow(c, Vector3(1.8, 1.8, 2.2), 1.0, 2.6)
	await _burst("cliente_entra_puerta", 8, 0.12, 8, 360, true)
	await _wait_until(func(): return not is_instance_valid(c) or c.state == c.State.TO_CASE, 20.0)
	_follow_vantage(c)
	await _burst("cliente_va_a_vitrina", 8, 0.12, 8, 360, true)
	# El giro al llegar a la vitrina.
	await _wait_until(func(): return not is_instance_valid(c) or c.state != c.State.TO_CASE \
		or (c.path.size() == 1 and c.position.distance_to(c.path[0]) < 0.7), 30.0)
	await _burst("cliente_llega_y_gira", 8, 0.07, 8, 360, true)
	await _wait_until(func(): return not is_instance_valid(c) or c.state == c.State.BROWSE, 10.0)
	await _burst("cliente_mira_vitrina", 6, 0.3, 6, 360, true)
	await _wait_until(func(): return not is_instance_valid(c) or c.state != c.State.BROWSE, 20.0)
	await create_timer(0.4).timeout
	await _burst("cliente_coge_reloj_y_anda", 8, 0.12, 8, 360, true)
	# En la cola y pagando: lo que ve el jugador desde detrás del mostrador.
	await _wait_until(func(): return not is_instance_valid(c) or c.state == c.State.IN_QUEUE, 40.0)
	await create_timer(1.0).timeout
	_follow_point(Vector3(5.6, 1.65, 1.25), Vector3(3.6, 1.15, 1.2), 0.0, 75.0)
	await _burst("cajero_ve_cliente_esperando", 6, 0.25, 6, 360)
	if is_instance_valid(c) and main.register.front_ready() == c:
		main._open_checkout(c)
		main.checkout_ui.visible = false  # la ventana tapa la vista; la venta sigue abierta
		if main.cash.active:
			main.cash.receive()
		await _burst("cajero_ve_cliente_pagando", 8, 0.12, 4, 270)
		_follow_point(Vector3(2.4, 1.9, 3.4), Vector3(4.2, 1.0, 1.3), 4.0)
		await _burst("cliente_pagando_de_lado", 8, 0.12, 4, 270)
		main.checkout_ui.visible = not main.cash.active
		_pay(main.cash if main.cash.active else main.checkout_ui)
	await create_timer(0.3).timeout
	if is_instance_valid(c):
		_follow_vantage(c)
		await _burst("cliente_se_va", 8, 0.15, 8, 360, true)
		_follow(c, Vector3(1.8, 1.8, 2.2), 1.0, 2.6)
		await _wait_until(func(): return not is_instance_valid(c) or c.position.z > 3.0, 25.0)
		await _burst("cliente_sale_puerta", 8, 0.12, 8, 360, true)


func _seller_part() -> void:
	var s = main.spawn_customer("seller")
	await _wait_until(func(): return not is_instance_valid(s) or s.position.z < 4.5, 20.0)
	_follow_vantage(s)
	await _burst("vendedor_anda_con_reloj", 8, 0.12, 8, 360, true)
	await _wait_until(func(): return not is_instance_valid(s) or s.state == s.State.IN_QUEUE, 40.0)
	await create_timer(0.8).timeout
	_follow_point(Vector3(5.6, 1.65, 1.25), Vector3(3.6, 1.15, 1.2), 0.0, 75.0)
	await _burst("cajero_ve_vendedor", 6, 0.25, 6, 360)
	if is_instance_valid(s) and main.register.front_ready() == s:
		main._open_checkout(s)
		main.seller_ui.visible = false
		await _burst("vendedor_ofrece_reloj", 8, 0.12, 4, 270)
		main.seller_ui.visible = true
		main.seller_ui.check()
		main.seller_ui.buy()
	await create_timer(0.3).timeout
	if is_instance_valid(s):
		_follow_vantage(s)
		await _burst("vendedor_se_va", 8, 0.15, 8, 360, true)


## La tienda funciona sola: llegan clientes y el bot cobra. Tiras de vistas generales y de
## clientes caminando.
func _free_play(seconds: float) -> void:
	_serve = true
	main._spawn_timer = 0.5
	var end := _t + seconds
	var views := [[Vector3(5.4, 2.7, 4.5), Vector3(-1.5, 0.8, -1.5)], [Vector3(-5.4, 2.7, 4.5), Vector3(1.5, 0.8, -1.5)],
		[Vector3(5.4, 2.7, -4.5), Vector3(-1.0, 0.8, 2.0)], [Vector3(0.0, 1.65, 4.3), Vector3(0.0, 1.0, -2.0)]]
	var i := 0
	while _t < end:
		await create_timer(6.0).timeout
		var v: Array = views[i % views.size()]
		_follow_point(v[0], v[1], 0.0, 70.0)
		await _burst("tienda_vista_%d" % (i % views.size()), 8, 0.2, 4, 270)
		var walkers: Array = get_nodes_in_group("customers").filter(func(c): return not c.path.is_empty())
		if not walkers.is_empty():
			var c = walkers.pick_random()
			_follow_vantage(c)
			await _burst("cliente_andando_%s" % ["normal", "", "", "", "", "con_reloj"][5 if c._held else 0], 8, 0.12, 8, 360, true)
		i += 1
	_serve = false
	await _wait_until(func(): return not _serving, 10.0)


func _box_drop_part() -> void:
	var boxes: Array = get_nodes_in_group("boxes")
	if boxes.is_empty():
		return
	var p = main.player
	p.position = Vector3(-3.5, 0.1, 6.0)
	p.rotation.y = 0.0
	p.pick_up(boxes[0])
	await create_timer(0.3).timeout
	_follow_point(Vector3(-1.2, 1.5, 7.6), Vector3(-3.5, 0.3, 5.6), 3.0)
	p.drop_box()
	await _burst("caja_cae_y_rebota", 8, 0.06, 4, 270)


# ---------- El bot cobra ----------

func _auto_serve() -> void:
	if _serving or main.checkout_ui.visible or main.cash.active or main.seller_ui.visible:
		return
	var c = main.register.front_ready()
	if c == null:
		return
	_serving = true
	_serve_one(c)


func _serve_one(c) -> void:
	await create_timer(1.5).timeout
	if is_instance_valid(c) and main.register.front_ready() == c:
		main._open_checkout(c)
		await create_timer(2.0).timeout
		if is_instance_valid(c):
			if c.is_seller():
				main.seller_ui.check()
				main.seller_ui.buy()
			else:
				_pay(main.cash if main.cash.active else main.checkout_ui)
	_serving = false


func _pay(ui) -> void:
	if ui == main.checkout_ui:
		if not ui.visible:
			return
		ui._card_input.text = Pricing.format_money(ui.total)
		ui._confirm_card()
	elif ui.active:
		ui.receive()
		ui._add(Pricing.change_due(ui.paid, ui.total))
		ui._confirm_cash()


# ---------- Cámara y ráfagas ----------

## La cámara mira a `n` desde el punto fijo `eye`, con el zoom justo para que quepan `span` m.
func _follow(n: Node3D, eye: Vector3, height := 1.0, span := 2.4) -> void:
	_tgt = n
	_aim = func() -> void:
		if not is_instance_valid(_tgt):
			return
		_look(eye, _tgt.global_position + Vector3(0, height, 0), span, 0.0)


## Igual, desde la esquina del local que esté a mejor distancia.
func _follow_vantage(n: Node3D) -> void:
	var corners := [Vector3(5.4, 2.6, 4.5), Vector3(-5.4, 2.6, 4.5), Vector3(5.4, 2.6, -4.4), Vector3(-5.4, 2.6, -4.4)]
	_tgt = n
	_aim = func() -> void:
		if not is_instance_valid(_tgt):
			return
		var best: Vector3 = corners[0]
		for e in corners:
			if absf(e.distance_to(_tgt.global_position) - 5.0) < absf(best.distance_to(_tgt.global_position) - 5.0):
				best = e
		_look(best, _tgt.global_position + Vector3(0, 1.0, 0), 2.6, 0.0)


func _follow_point(eye: Vector3, target: Vector3, span := 3.0, fov := 0.0) -> void:
	_aim = func() -> void:
		_look(eye, target, span, fov)


func _look(eye: Vector3, target: Vector3, span: float, fov: float) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	if fov > 0.0:
		cam.fov = fov
	else:
		cam.fov = clampf(rad_to_deg(2.0 * atan(span / 2.0 / eye.distance_to(target))), 6.0, 75.0)


## `n` fotogramas cada `every` segundos, en una sola imagen de `cols` columnas.
## narrow: recorta la franja central (para una persona de pie).
func _burst(name: String, n := 8, every := 0.12, cols := 8, cell_h := 360, narrow := false) -> void:
	var frames: Array[Image] = []
	for i in n:
		await process_frame
		var img := root.get_texture().get_image()
		if narrow:
			var w := int(img.get_width() * 0.32)
			img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
		var k := float(cell_h) / img.get_height()
		img.resize(int(img.get_width() * k), cell_h, Image.INTERPOLATE_BILINEAR)
		frames.append(img)
		if i < n - 1:
			await create_timer(every).timeout
	var cw := frames[0].get_width()
	var rows := ceili(float(n) / cols)
	var sheet := Image.create(cw * cols, cell_h * rows, false, frames[0].get_format())
	for i in n:
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frames[i].get_size()), Vector2i((i % cols) * cw, (i / cols) * cell_h))
	count += 1
	var file := out_dir.path_join("%02d_%s.png" % [count, name])
	sheet.save_png(file)
	print("[%5.1f s] %s" % [_t, file.get_file()])


func _wait_until(cond: Callable, timeout := 30.0) -> bool:
	var end := _t + timeout
	while not cond.call():
		if _t > end:
			print("[%5.1f s] tiempo agotado esperando" % _t)
			return false
		await process_frame
	return true


# ---------- Medidas ----------

## Giros de más de 20° en un fotograma, ratos andando con la animación parada y al revés.
func _measure(delta: float) -> void:
	if delta <= 0.0:
		return
	for c in get_nodes_in_group("customers"):
		var id: int = c.get_instance_id()
		if not _stats.has(id):
			_stats[id] = {"who": c.role, "snaps": 0, "max_turn": 0.0, "slide": 0.0, "moonwalk": 0.0, "walking": 0.0}
		var st: Dictionary = _stats[id]
		var yaw: float = c.global_rotation.y
		var pos: Vector3 = c.global_position
		if _prev.has(id):
			var turn := rad_to_deg(absf(angle_difference(_prev[id][0], yaw)))
			st["max_turn"] = maxf(st["max_turn"], turn)
			if turn > 20.0:
				st["snaps"] += 1
			var speed := Vector2(pos.x - _prev[id][1].x, pos.z - _prev[id][1].z).length() / delta
			if speed > 0.3:
				st["walking"] += delta
			if c._rig:
				if speed > 0.5 and c._rig._walk < 0.3:
					st["slide"] += delta
				if speed < 0.05 and c._rig._walk > 0.7:
					st["moonwalk"] += delta
		_prev[id] = [yaw, pos]
	var people: Array = get_nodes_in_group("customers")
	for i in people.size():
		for k in range(i + 1, people.size()):
			var a: Vector3 = people[i].position
			var b: Vector3 = people[k].position
			if Vector2(a.x - b.x, a.z - b.z).length() < 0.45:
				_overlap += delta
				_overlap_pairs[str(people[i].get_instance_id()) + "-" + str(people[k].get_instance_id())] = true


func _report() -> void:
	print("SOLAPES: %.1f s con dos personas una dentro de otra (%d parejas distintas)" % [_overlap, _overlap_pairs.size()])
	print("--- MEDIDAS POR PERSONA ---")
	for id in _stats:
		var s: Dictionary = _stats[id]
		print("%s: giros bruscos %d (máx %.0f° en un fotograma), andando %.1f s, desliza sin pasos %.2f s, pasos sin moverse %.2f s"
			% [s["who"], s["snaps"], s["max_turn"], s["walking"], s["slide"], s["moonwalk"]])


func _furnish() -> void:
	for f in main.furniture_nodes():
		f.free()
	var items := [
		{"type": "case_small", "x": -3.5, "z": -4.55, "rot": 0, "stock": "kronel_basic", "n": 4},
		{"type": "case_medium", "x": -0.5, "z": -4.45, "rot": 0, "stock": "atria_chrono", "n": 7},
		{"type": "case_wall", "x": -5.6, "z": -2.2, "rot": 1, "stock": "solenne_classic", "n": 10},
		{"type": "case_island", "x": -2.0, "z": -1.2, "rot": 0, "stock": "mareva_tourbillon", "n": 5},
		{"type": "case_used", "x": 2.8, "z": -4.5, "rot": 0},
		{"type": "workbench", "x": -4.6, "z": 2.2, "rot": 0},
		{"type": "plant", "x": 5.5, "z": 4.4, "rot": 0},
		{"type": "customer_bench", "x": 2.6, "z": -2.6, "rot": 2},
	]
	for e in items:
		e["uid"] = gs.new_uid()
		var f = main.spawn_furniture(e)
		if e.has("stock"):
			f.set_stock(e["stock"], e["n"])
	for i in 3:
		gs.buy_lot(100 + i)
	var uc = main.used_cases()[0]
	var w: Array = gs.storage_watches()
	if w.size() >= 2:
		uc.place(w[0], 0)
		uc.place(w[1], 2)
	main._sync_furniture()
	main._rebuild_nav()
