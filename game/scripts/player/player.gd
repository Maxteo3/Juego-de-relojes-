extends CharacterBody3D
## Jugador en primera persona: moverse, mirar, interactuar y llevar cajas.

signal prompt_changed(text: String)

const SPEED := 4.0
const MOUSE_SENS := 0.0025
const REACH := 3.0

var camera: Camera3D
var ray: RayCast3D
var hold_point: Node3D
var held_box: Node = null
var frozen := false
var looked_at: Node = null
var _last_prompt := ""
var _pitch := 0.0


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	add_child(cs)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.6, 0)
	camera.fov = 75
	add_child(camera)
	camera.make_current()
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	camera.add_child(ray)
	hold_point = Node3D.new()
	hold_point.position = Vector3(0.35, -0.4, -0.75)
	camera.add_child(hold_point)


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		_pitch = clamp(_pitch - event.relative.y * MOUSE_SENS, -1.4, 1.4)
		camera.rotation.x = _pitch
	elif event.is_action_pressed("interact"):
		if looked_at and looked_at.has_method("interact"):
			looked_at.interact(self)
	elif event.is_action_pressed("place"):
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif held_box and looked_at and looked_at.has_method("place_from_box"):
			looked_at.place_from_box(held_box, self)
	elif event.is_action_pressed("drop"):
		drop_box()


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
	_update_look()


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
		if held_box:
			text += ("\n" if text != "" else "") + "G: soltar caja"
	if text != _last_prompt:
		_last_prompt = text
		prompt_changed.emit(text)


func pick_up(box: Node) -> void:
	if held_box:
		return
	held_box = box
	box.set_held(true)
	box.reparent(hold_point, false)
	box.position = Vector3.ZERO
	box.rotation = Vector3.ZERO


func drop_box() -> void:
	if held_box == null:
		return
	var box := held_box
	held_box = null
	box.reparent(get_parent(), false)
	var forward := -global_transform.basis.z
	box.global_position = Vector3(global_position.x + forward.x * 0.9, 0.2, global_position.z + forward.z * 0.9)
	box.rotation = Vector3(0, rotation.y, 0)
	box.set_held(false)


## La caja vacía se destruye sola; el jugador deja de llevarla.
func release_box(box: Node) -> void:
	if held_box == box:
		held_box = null
