extends Node3D
## Modo colocar: un "fantasma" del mueble sigue la mirada del jugador sobre el suelo.
## Clic izquierdo = colocar · R = girar · B = guardar en su caja · Esc o clic derecho = cancelar.

signal finished

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const SNAP := 0.25
const MAX_DIST := 8.0

var main  # main.gd: player, can_place(), finish_placement()
var active := false
var def: Dictionary = {}
var moving = null  ## mueble existente que se está moviendo (o null si es nuevo)
var box = null     ## o la caja de la que sale
var rot_steps := 0
var valid := false
var pos := Vector3.ZERO
var _ghost: Node3D
var _mat: StandardMaterial3D


## Coloca el mueble de la caja `b`; si se cancela, sigue en ella.
func start_box(b) -> void:
	_begin(b.def(), null, 0)
	box = b
	b.visible = false


func start_move(node) -> void:
	node.visible = false
	node.collision_layer = 0
	_begin(node.def, node, node.rot_steps)


func _begin(d: Dictionary, node, rot: int) -> void:
	if active:
		cancel()
	def = d
	moving = node
	rot_steps = rot
	active = true
	var size := Furn.size_of(def)
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost = Node3D.new()
	add_child(_ghost)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	body.mesh = bm
	body.position = Vector3(0, size.y / 2, 0)
	body.material_override = _mat
	_ghost.add_child(body)
	var arrow := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.15, 0.02, 0.5)
	arrow.mesh = am
	arrow.position = Vector3(0, 0.02, size.z / 2 + 0.35)
	arrow.material_override = _mat
	_ghost.add_child(arrow)


func update() -> void:
	if not active:
		return
	var cam: Camera3D = main.player.camera
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	if dir.y > -0.05:
		dir.y = -0.05
	var t := minf(-origin.y / dir.y, MAX_DIST)
	var p := origin + dir * t
	set_target(Vector3(snappedf(p.x, SNAP), 0, snappedf(p.z, SNAP)))


func set_target(p: Vector3) -> void:
	if not active:
		return
	pos = p
	_ghost.position = pos
	_ghost.rotation = Vector3(0, rot_steps * PI / 2.0, 0)
	valid = main.can_place(def, pos, rot_steps, moving.uid if moving else -1)
	_mat.albedo_color = Color(0.2, 1.0, 0.3, 0.35) if valid else Color(1.0, 0.2, 0.2, 0.35)


func rotate_step() -> void:
	if not active:
		return
	rot_steps = (rot_steps + 1) % 4
	set_target(pos)


func confirm() -> bool:
	if not active or not valid:
		return false
	var ok: bool = main.finish_placement(def, pos, rot_steps, moving, box)
	if ok:
		moving = null
		box = null
		_end()
	return ok


func cancel() -> void:
	if moving:
		moving.visible = true
		moving.collision_layer = 1
		moving = null
	if box and is_instance_valid(box):
		box.visible = true
	box = null
	_end()


func _end() -> void:
	active = false
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	finished.emit()


## Devuelve true si ha usado el evento.
func handle_input(event: InputEvent) -> bool:
	if not active:
		return false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not confirm():
				main.hud.toast("No cabe ahí: busca un sitio libre dentro de la tienda")
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			rotate_step()
			return true
		if event.keycode == KEY_B:  # a su caja
			var f = moving
			cancel()
			if f:
				main.pack(f)
			return true
		if event.keycode == KEY_ESCAPE:
			cancel()
			return true
	return false
