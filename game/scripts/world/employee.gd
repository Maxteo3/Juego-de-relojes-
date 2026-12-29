extends Node3D
## Un empleado en la tienda. Lo que hace depende de su puesto (cajero, repositor o reparador) y lo
## bien que lo hace, de sus estrellas (core/staff.gd).

const Geo = preload("res://scripts/world/geo.gd")
const Staff = preload("res://scripts/core/staff.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const Pricing = preload("res://scripts/core/pricing.gd")

const SPEED := 1.4
const TURN_SPEED := 5.5
const THINK := 0.6  ## cada cuánto busca qué hacer (s)
const CARRY_AT := Vector3(0, 1.17, -0.44)
## Dónde espera cada uno si no tiene nada que hacer.
const IDLE := {"repositor": Vector3(-1.9, 0, 3.9), "reparador": Vector3(3.4, 0, 4.0)}

var store  # main.gd
var id := ""
var role := ""
var level := 1  ## estrellas en su puesto
var leaving := false
var path: Array = []  ## los clientes la miran para esquivarlo
var status := ""      ## qué está haciendo (se ve en el ordenador)
var client = null     ## cajero: a quien está cobrando
var till = null       ## cajero: la caja en la que está
var box = null        ## repositor: caja que lleva
var watch: WatchInstance = null  ## reparador: reloj en el que trabaja

var _rig: PersonRig
var _bubble: Label3D
var _tag: Label3D
var _say_time := 0.0
var _face := NAN
var _go := 0.0
var _think := 0.0
var _timer := 0.0
var _goal := Vector3.INF
var _goal_nav := -1
var _target = null      ## repositor: caja que va a buscar
var _case = null        ## repositor: vitrina a la que va
var _task := {}         ## reparador
var _called = null      ## cajero: cliente por el que ya ha avisado


func setup(p_store, p_id: String, p_role: String) -> void:
	store = p_store
	id = p_id
	add_to_group("staff")
	_bubble = Geo.label(self, "", Vector3(0, 2.28, 0), 34)
	_tag = Geo.label(self, "", Vector3(0, 2.08, 0), 24)
	_tag.modulate = Color(0.75, 0.9, 1.0)
	set_role(p_role)


## Cambia de puesto (y de uniforme).
func set_role(p_role: String) -> void:
	if role == p_role:
		return
	_stop_work()
	role = p_role
	level = Staff.stars(id, role)
	_tag.text = "%s · %s" % [first_name(), Staff.ROLES[role]["name"]]
	if _rig:
		_rig.queue_free()
	_rig = StaffLook.create(Staff.look(id, role))
	if _rig:
		_rig.rotation.y = PI  # el modelo mira a +Z y aquí se camina hacia -Z
		add_child(_rig)
	_goal = Vector3.INF
	path = []


func first_name() -> String:
	return String(Staff.person(id)["name"]).get_slice(" ", 0)


func say(text: String, seconds := 2.5) -> void:
	_bubble.text = text
	_say_time = seconds


## Despedido: suelta lo que tenga entre manos y se va por la puerta.
func leave() -> void:
	if leaving:
		return
	_stop_work()
	leaving = true
	remove_from_group("staff")
	status = ""
	say("¡Suerte con la tienda!", 4.0)
	if _rig:
		_rig.gesture(PersonRig.Gesture.WAVE, 1.5)
	path = _route(store.door_inside) + store.exit_path()


func _stop_work() -> void:
	if client and is_instance_valid(client):
		client.cancel_checkout()
		till.set_drawer(false)
	client = null
	till = null
	if box and is_instance_valid(box):
		store.put_down_box(box)
	box = null
	_target = null
	_case = null
	watch = null
	_task = {}


func _process(delta: float) -> void:
	if _say_time > 0.0:
		_say_time -= delta
		if _say_time <= 0.0:
			_bubble.text = ""
	_walk(delta)
	if leaving:
		if path.is_empty():
			queue_free()
		return
	match role:
		"cajero": _cashier(delta)
		"repositor": _stocker(delta)
		"reparador": _repairer(delta)
	if _rig:
		_rig.pose = _pose()
		_rig.look_target = client.global_position + Vector3(0, 1.6, 0) if client and is_instance_valid(client) else Vector3.INF


func _pose() -> int:
	if box:
		return PersonRig.Pose.CARRY
	if client:
		return PersonRig.Pose.PAY if fmod(_timer, 3.0) < 1.6 else PersonRig.Pose.BROWSE
	if watch and path.is_empty():
		return PersonRig.Pose.BROWSE
	return PersonRig.Pose.NORMAL


# ---------- Moverse ----------

## Camino hasta `to`, pasando por la puerta si uno está dentro y el otro fuera.
func _route(to: Vector3) -> Array:
	var inside := position.z < 5.0
	var to_inside := to.z < 5.0
	if inside and to_inside:
		return store.nav_path(position, to)
	if inside:
		return store.nav_path(position, store.door_inside) + [store.door_inside, store.door_outside, to]
	if to_inside:
		return [store.door_outside, store.door_inside] + store.nav_path(store.door_inside, to)
	return [to]


## Va hacia `to`. Devuelve true cuando ya ha llegado.
func _go_to(to: Vector3) -> bool:
	if _goal.distance_to(to) > 0.05 or _goal_nav != store.nav_version:
		_goal = to
		_goal_nav = store.nav_version
		path = _route(to)
	return path.is_empty()


func _walk(delta: float) -> void:
	if path.is_empty():
		_go = 0.0
		if not is_nan(_face):
			rotation.y = rotate_toward(rotation.y, _face, TURN_SPEED * delta)
		return
	var to := Vector3(path[0].x - position.x, 0, path[0].z - position.z)
	if to.length() < 0.02:
		path.pop_front()
		return
	_face = NAN
	var dir := to.normalized()
	# Cede el paso a quien tenga justo delante.
	var slow := 1.0
	for c in get_tree().get_nodes_in_group("customers"):
		var o: Vector3 = c.position - position
		o.y = 0.0
		if o.length() < 0.95 and o.normalized().dot(dir) > 0.55:
			if not c.path.is_empty():
				slow = 0.15
			else:  # está quieto: lo rodea
				dir = (dir + Vector3(-dir.z, 0, dir.x) * (0.9 if o.dot(Vector3(-dir.z, 0, dir.x)) < 0.0 else -0.9)).normalized()
	var want := atan2(-dir.x, -dir.z)
	rotation.y = rotate_toward(rotation.y, want, TURN_SPEED * delta)
	_go = move_toward(_go, 1.0, delta * 2.8)
	var pace: float = Staff.WALK[level - 1] if role == "repositor" else 1.0
	var step := SPEED * pace * delta * lerpf(0.3, 1.0, _go) * slow * clampf(cos(angle_difference(rotation.y, want)), 0.15, 1.0)
	if to.length() <= step:
		position = Vector3(path[0].x, 0, path[0].z)
		path.pop_front()
	else:
		position += dir * step


func _face_to(p: Vector3) -> void:
	_face = atan2(-(p.x - position.x), -(p.z - position.z))


func _every(delta: float) -> bool:
	_think -= delta
	if _think > 0.0:
		return false
	_think = THINK
	return true


# ---------- Cajero ----------

func _cashier(delta: float) -> void:
	if client:
		if not is_instance_valid(client) or client.state != client.State.PAYING:
			client = null
			return
		_timer -= delta
		if _timer <= 0.0:
			_charge()
		return
	till = store.till_for(self)
	status = "En la caja"
	if not _go_to(till.behind()):
		return
	_face_to(till.global_transform * Vector3(-2, 0, 0))
	# Quien trae un reloj espera a un costado: decide el jugador, y mientras tanto se sigue cobrando.
	var s = till.side_ready()
	if s and _called != s:
		_called = s
		say("¡Te buscan en la caja!", 5.0)
		store.hud.toast("%s: «Te buscan en la caja, trae un reloj»." % first_name(), 5.0)
	var c = till.buyer_ready()
	if c == null:
		return
	client = c
	c.start_checkout()
	_timer = Staff.CHECKOUT_TIME[level - 1] * randf_range(0.85, 1.15)
	status = "Cobrando"
	till.set_drawer(true)


func _charge() -> void:
	var c = client
	client = null
	var total: int = c.price
	store.complete_sale(c)
	till.set_drawer(false)
	if randf() < Staff.MISTAKE[level - 1]:
		var lost := maxi(int(total * randf_range(0.05, 0.12) / 50.0) * 50, 50)
		GameState.lose_money(lost)
		say("Uy… el vuelto", 3.0)
		store.hud.toast("%s se equivocó con el vuelto: %s menos." % [first_name(), Pricing.format_money(lost)], 5.0)
	else:
		say("¡Gracias!", 1.5)


# ---------- Repositor ----------

func _stocker(delta: float) -> void:
	if box:
		_place_stock(delta)
		return
	if _target:
		if not _box_free(_target) or (_case_for(_target.watch_id) == null and not _to_store(_target)):
			_target = null
			return
		var at: Vector3 = _target.resting()
		# Se para al lado de la caja, no encima.
		var from := Vector3(clampf(at.x + 0.6, -5.0, -0.6), 0, at.z)
		if at.z < 5.0:  # dentro: delante de la caja o del estante
			from = Vector3(at.x, 0, at.z + 0.75)
		if _go_to(from):
			_face_to(at)
			_timer -= delta
			if _timer <= 0.0:
				_pick_up()
		return
	if not _every(delta):
		return
	var best := -INF
	for b in get_tree().get_nodes_in_group("boxes"):
		if not _box_free(b):
			continue
		# Primero reponer, con lo que hay en la calle antes que con lo guardado; después, guardar.
		var score := -INF
		if _case_for(b.watch_id) != null:
			score = 100.0 if b.shelf < 0 else 50.0
		elif _to_store(b):
			score = 0.0
		score += b.global_position.y if b.shelf < 0 else 0.0  # las de arriba del montón
		if score > best:
			best = score
			_target = b
	if _target:
		_timer = 0.5
		status = "Buscando una caja"
		return
	status = "Todo repuesto"
	if _go_to(IDLE["repositor"]):
		_face_to(Vector3(-2, 0, -3))


## ¿Hay que llevarla al almacén? Las que esperan en la zona de entrega, si queda un estante libre.
func _to_store(b) -> bool:
	return b.shelf < 0 and b.resting().z > 5.0 and store.free_shelf() >= 0


func _box_free(b) -> bool:
	return is_instance_valid(b) and not b.is_queued_for_deletion() and b.get_parent() == store and b.count > 0 and b.is_stock() and not b.spot.is_finite()


## La mejor vitrina para ese modelo: una que ya lo tenga; si no, una vacía.
func _case_for(watch_id: String):
	var best = null
	var score := -1.0
	for c in store.cases():
		if not c.visible or not c.can_accept(watch_id):
			continue
		var s: float = (100.0 if c.watch_id == watch_id else 0.0) + float(c.capacity - c.count)
		if s > score:
			score = s
			best = c
	return best


func _pick_up() -> void:
	box = _target
	_target = null
	box.set_held(true)
	box.reparent(self, true)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(box, "position", CARRY_AT, 0.45)
	tw.tween_property(box, "rotation", Vector3.ZERO, 0.45)
	_case = null
	_timer = 0.5


func _place_stock(delta: float) -> void:
	if not is_instance_valid(box):
		box = null
		return
	if not is_instance_valid(_case) or not _case.can_accept(box.watch_id) or not _case.visible:
		_case = _case_for(box.watch_id)
		if _case == null:  # no cabe nada más: al almacén o, si está lleno, a la calle
			var free: int = store.free_shelf()
			status = "Guardando en el almacén" if free >= 0 else "Guardando lo que sobra"
			if free >= 0:
				var at: Vector3 = store.shelf_at(free)
				if _go_to(Vector3(at.x, 0, at.z + 0.75)):
					store.shelve(box, free)
					box = null
				return
			if _go_to(store.door_outside + Vector3(-1.2, 0, 0.3)):
				store.put_down_box(box)
				box = null
			return
	status = "Reponiendo %s" % Catalog.watch_name(box.watch_id)
	if not _go_to(_case.front_point()):
		return
	_face_to(_case.global_position)
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = Staff.PLACE_TIME[level - 1]
	_case.add_one(box.take_one(), box.global_position + Vector3(0, 0.2, 0))
	if box.count <= 0:
		box.vanish()
		box = null


# ---------- Reparador ----------

func _repairer(delta: float) -> void:
	var bench = store.workbench()
	if bench == null:
		status = "Necesita un banco de relojero"
		watch = null
		if _go_to(IDLE["reparador"]):
			_face_to(Vector3(0, 0, 0))
		return
	if store.bench.active:  # el jugador está usando el banco
		status = "Espera a que dejes el banco"
		watch = null
		return
	if watch:
		if not GameState.bench_watches().has(watch):
			watch = null
			return
		if not _go_to(bench.front_point()):
			return
		_face_to(bench.global_position)
		_timer -= delta
		if _timer <= 0.0:
			_do_task()
		return
	if not _every(delta):
		return
	if _find_work():
		return
	status = "Sin relojes que pueda arreglar"
	if _go_to(bench.front_point()):
		_face_to(bench.global_position)


func _needs(w: WatchInstance) -> Array:
	return GameState.job_of(w).get("needs", [])


## Primero los encargos, por plazo; después, tus relojes usados.
func _find_work() -> bool:
	var list: Array = GameState.jobs.duplicate()
	list.sort_custom(func(a, b): return a["due"] < b["due"])
	for w: WatchInstance in list.map(func(j): return j["watch"]) + GameState.storage_watches():
		if _next(w):
			watch = w
			return true
	return false


func _next(w: WatchInstance) -> bool:
	_task = Staff.next_task(w, _needs(w), level, GameState.has_equipment("timegrapher"))
	if _task.is_empty() or Staff.task_cost(w, _task) > GameState.money:
		return false
	_timer = Staff.REPAIR_TIME[level - 1] * randf_range(0.85, 1.15)
	status = "%s · %s" % [Staff.TASK_NAMES[_task["task"]], w.display_name()]
	return true


func _do_task() -> void:
	# Puede haber cambiado mientras trabajaba (dinero, piezas): se vuelve a mirar.
	var now := Staff.next_task(watch, _needs(watch), level, GameState.has_equipment("timegrapher"))
	if now != _task or not GameState.spend(Staff.task_cost(watch, now) if not now.is_empty() else 0):
		if not _next(watch):
			watch = null
		return
	Staff.do_task(watch, _task, level)
	store.bench_changed = true
	GameState.inventory_changed.emit()
	if _next(watch):
		return
	var job := GameState.job_of(watch)
	if job.is_empty():
		store.hud.toast("%s terminó con el %s. Ya puedes ponerle precio." % [first_name(), watch.display_name()], 5.0)
	elif GameState.Jobs.missing(job).is_empty():
		store.hud.toast("%s terminó el encargo de %s: entrégalo en la tablet." % [first_name(), job["client"]], 6.0)
	else:
		store.hud.toast("%s hizo lo que pudo con el encargo de %s. Falta: %s." % [first_name(), job["client"], ", ".join(GameState.Jobs.missing(job))], 6.0)
	say("¡Listo!", 2.5)
	watch = null
