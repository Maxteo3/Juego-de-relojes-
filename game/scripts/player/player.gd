extends CharacterBody3D
## Jugador en primera persona: moverse, mirar, interactuar y llevar cajas.

signal prompt_changed(text: String)

const Geo = preload("res://scripts/world/geo.gd")
const SPEED := 4.0
const MOUSE_SENS := 0.0025
const REACH := 3.0

var camera: Camera3D
var ray: RayCast3D
var hold_point: Node3D
var held_box: Node = null
var carry = null  ## WatchCarry: coger y dejar relojes
var held_watch: WatchInstance:  ## el reloj que lleva en la mano (null si ninguno)
	get: return carry.watch if carry else null
var frozen := false
var looked_at: Node = null
var _last_prompt := ""
var _pitch := 0.0
var _bob := 0.0     ## metros andados (fase del vaivén)
var _bob_amt := 0.0
var _lag := Vector2.ZERO  ## lo que se retrasa la caja al girar la vista
var _pick_tw: Tween
var _hold_z := HOLD.z  ## la caja en brazos se acerca al cuerpo si hay una pared delante
const EYE := Vector3(0, 1.6, 0)
const HOLD := Vector3(0.35, -0.4, -0.75)
## El reloj, cerca de la cara y con la esfera hacia ti.
const WATCH_HOLD := Vector3(0.17, -0.15, -0.36)
const WATCH_TURN := Vector3(0.95, -0.25, 0.12)
var watch_point: Node3D
var _watch_node: Node3D
var _watch_tw: Tween


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	add_child(cs)
	camera = Camera3D.new()
	camera.position = EYE
	camera.fov = 75
	add_child(camera)
	camera.make_current()
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 3  # la 2: los que esperan a un costado del mostrador
	ray.add_exception(self)
	camera.add_child(ray)
	hold_point = Node3D.new()
	hold_point.position = HOLD
	camera.add_child(hold_point)
	watch_point = Node3D.new()
	watch_point.position = WATCH_HOLD
	camera.add_child(watch_point)


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		_pitch = clamp(_pitch - event.relative.y * MOUSE_SENS, -1.4, 1.4)
		camera.rotation.x = _pitch
		_lag = (_lag + event.relative * 0.0009).limit_length(0.12)
	elif event.is_action_pressed("interact"):
		if held_watch and looked_at and looked_at.is_in_group("boxes"):
			pass  # con el reloj en la mano no se cargan cajas
		elif looked_at and looked_at.has_method("interact"):
			looked_at.interact(self)
	elif event.is_action_pressed("place"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			click()
	elif event.is_action_pressed("drop"):
		if held_watch:
			carry.put_back()
		else:
			drop_box()


## Clic: colocar lo que llevas (un reloj de la caja o el de la mano) o coger el reloj que miras.
func click() -> void:
	if held_box and not held_box.is_stock():  # un mueble en su caja
		get_parent().open_box(held_box)
		return
	if looked_at == null:
		return
	if held_box:
		if looked_at.has_method("place_from_box"):
			looked_at.place_from_box(held_box, self)
	elif held_watch:
		if looked_at.has_method("place_watch"):
			looked_at.place_watch(self)
	elif carry and looked_at.has_method("take_watch"):
		looked_at.take_watch(self)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	var dir := Vector3.ZERO
	if not frozen:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()
	_keep_box_off_walls(delta)
	_update_look()


func _keep_box_off_walls(delta: float) -> void:
	var z := HOLD.z
	if held_box:
		var q := PhysicsRayQueryParameters3D.create(camera.global_position, camera.to_global(Vector3(HOLD.x, HOLD.y, HOLD.z - 0.35)))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			z = clampf(camera.to_local(hit["position"]).z + 0.3, HOLD.z, -0.42)
	_hold_z = lerpf(_hold_z, z, 1.0 - exp(-delta * 14.0))


## Vaivén suave al andar, y la caja que se lleva en brazos lo sigue con un poco de retraso.
func _process(delta: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	_bob += v * delta
	_bob_amt = lerpf(_bob_amt, clampf(v / SPEED, 0.0, 1.0), 1.0 - exp(-delta * 8.0))
	_lag = _lag.lerp(Vector2.ZERO, 1.0 - exp(-delta * 7.0))
	var ph := _bob * TAU / 1.7  # un ciclo (dos pasos) cada 1,7 m
	camera.position = EYE + Vector3(0.010 * sin(ph), 0.016 * cos(2.0 * ph) * 1.0, 0) * _bob_amt
	hold_point.position = Vector3(HOLD.x, HOLD.y, _hold_z) + Vector3(0.018 * sin(ph - 0.5), 0.022 * cos(2.0 * ph - 0.7), 0) * _bob_amt \
		+ Vector3(-_lag.x, _lag.y, 0)
	watch_point.visible = not frozen
	watch_point.position = WATCH_HOLD + Vector3(0.007 * sin(ph - 0.5), 0.009 * cos(2.0 * ph - 0.7), 0) * _bob_amt + Vector3(-_lag.x, _lag.y, 0) * 0.35
	watch_point.rotation = Vector3(-_lag.y * 0.8, -_lag.x * 1.5, 0.04 * sin(ph - 0.5) * _bob_amt)
	hold_point.rotation = Vector3(-_lag.y * 0.8, -_lag.x * 1.5, 0.03 * sin(ph - 0.5) * _bob_amt)


func _update_look() -> void:
	looked_at = null
	if ray.is_colliding():
		var n: Node = ray.get_collider()
		while n and not n.has_method("interact") and not n.has_method("place_from_box"):
			n = n.get_parent()
		looked_at = n
	var text := ""
	if not frozen:
		if looked_at and looked_at.has_method("get_prompt"):
			text = looked_at.get_prompt(self)
		if held_box and not held_box.is_stock():
			text += (" · " if text != "" else "") + "Clic: Colocar · X: Devolver · G: Soltar · %s" % held_box.def()["name"]
		elif held_box:
			text += (" · " if text != "" else "") + "G: Soltar"
		elif held_watch:
			text += (" · " if text != "" else "") + "G: Guardar"
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)


func pick_up(box: Node) -> void:
	if held_box or held_watch:
		return
	held_box = box
	box.set_held(true)
	# Sube del suelo a las manos.
	box.reparent(hold_point, true)
	_pick_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pick_tw.tween_property(box, "position", Vector3.ZERO, 0.32)
	_pick_tw.tween_property(box, "rotation", Vector3.ZERO, 0.32)


## El reloj vuela desde `from` hasta la mano.
func hold_watch(w: WatchInstance, from: Transform3D) -> void:
	_watch_node = Geo.watch_model(watch_point, w.case_color(), w.model_key())
	_watch_node.global_position = from.origin
	_watch_node.rotation = Vector3(0.45, 0, 0)
	var n := _watch_node
	var start := n.position
	var go := func(t: float) -> void:
		n.position = start.lerp(Vector3.ZERO, t) + Vector3(0, 0.10 * sin(PI * t), 0)
		n.rotation = Vector3(0.45, 0, 0).lerp(WATCH_TURN, t)
	_watch_tw = n.create_tween()
	_watch_tw.tween_method(go, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func hand_position() -> Vector3:
	return watch_point.global_position


## Quita el reloj de la mano. `shrink`: baja como al guardarlo; si no, quien lo recibe ya lo anima.
func release_watch(shrink := false) -> void:
	var n := _watch_node
	_watch_node = null
	if n == null:
		return
	_watch_tw.kill()
	if not shrink:
		n.queue_free()
		return
	var tw := n.create_tween()
	tw.tween_property(n, "position", n.position + Vector3(0, -0.28, 0.08), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


func drop_box() -> void:
	if held_box == null:
		return
	var box := held_box
	var at: Dictionary = get_parent().drop_spot(rotation.y, box)
	if at.is_empty():
		get_parent().hud.toast("Aquí no hay sitio para soltar la caja.")
		return
	held_box = null
	if _pick_tw:
		_pick_tw.kill()
	box.reparent(get_parent(), false)
	box.rotation = Vector3(0, at["turn"], 0)
	box.set_held(false)
	box.fall_to(at["pos"] + Vector3(0, 0.45, 0), at["pos"], 0.0, 0.2)


## Suelta la caja en manos de quien llama (para guardarla en un estante).
func give_box() -> Node:
	var box := held_box
	held_box = null
	if _pick_tw:
		_pick_tw.kill()
	return box


## La caja vacía se destruye sola; el jugador deja de llevarla.
func release_box(box: Node) -> void:
	if held_box == box:
		held_box = null
