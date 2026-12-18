class_name OrbitCamera
extends Node3D
## Cámara orbital del banco.
## Clic derecho + arrastrar = girar · rueda = zoom · clic central + arrastrar = desplazar
## WASD = moverse por la mesa · set_view() = ir a una vista predefinida · focus() = centrar en un punto.
## home_target y el objetivo van en coordenadas locales del padre de este nodo.

const MIN_DIST := 0.03
const MAX_DIST := 0.6
const MIN_PITCH := -1.52
const MAX_PITCH := -0.05
const SLIDE_SPEED := 0.35  ## m/s al moverse con WASD
## Límites del objetivo respecto a home_target (para no salirse de la mesa).
const BOUNDS_MIN := Vector3(-0.55, -0.05, -0.2)
const BOUNDS_MAX := Vector3(0.55, 0.35, 0.32)

var camera: Camera3D
var enabled := true
var home_target := Vector3.ZERO
var yaw := 0.3
var pitch := -0.85
var distance := 0.16
var _goal_target := Vector3.ZERO
var _target := Vector3.ZERO
var _goal_distance := 0.16
var _goal_yaw := 0.3
var _goal_pitch := -0.85


func _ready() -> void:
	camera = Camera3D.new()
	camera.near = 0.002
	camera.far = 50.0
	camera.fov = 40.0
	add_child(camera)
	reset()
	_target = _goal_target
	distance = _goal_distance
	yaw = _goal_yaw
	pitch = _goal_pitch
	_apply()


func reset() -> void:
	set_view(home_target, 0.3, -0.85, 0.16)


## Vista predefinida (objetivo en coordenadas locales). La transición es suave.
func set_view(target: Vector3, p_yaw: float, p_pitch: float, dist: float) -> void:
	_goal_target = _clamp_target(target)
	_goal_distance = clampf(dist, MIN_DIST, MAX_DIST)
	# Gira por el camino más corto
	_goal_yaw = yaw + wrapf(p_yaw - yaw, -PI, PI)
	_goal_pitch = clampf(p_pitch, MIN_PITCH, MAX_PITCH)


## point en coordenadas globales.
func focus(point: Vector3, dist := 0.07) -> void:
	_goal_target = _clamp_target(to_local(point))
	_goal_distance = clampf(dist, MIN_DIST, MAX_DIST)


## Mueve el objetivo por la mesa. move.x = derecha, move.y = adelante (relativo a la cámara).
func slide(move: Vector2, delta: float) -> void:
	if move == Vector2.ZERO:
		return
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var k := SLIDE_SPEED * delta * clampf(_goal_distance / 0.16, 0.5, 2.0)
	_goal_target = _clamp_target(_goal_target + (right * move.x + forward * move.y) * k)


func goal_target() -> Vector3:
	return _goal_target


func _clamp_target(t: Vector3) -> Vector3:
	return t.clamp(home_target + BOUNDS_MIN, home_target + BOUNDS_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_goal_distance = maxf(MIN_DIST, _goal_distance * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_goal_distance = minf(MAX_DIST, _goal_distance / 0.88)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_goal_yaw -= event.relative.x * 0.008
			_goal_pitch = clampf(_goal_pitch - event.relative.y * 0.008, MIN_PITCH, MAX_PITCH)
		elif event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var basis := camera.global_transform.basis
			var k := distance * 0.0018
			_goal_target = _clamp_target(_goal_target + (-basis.x * event.relative.x + basis.y * event.relative.y) * k)


func _process(delta: float) -> void:
	var t := 1.0 - exp(-12.0 * delta)
	var tr := 1.0 - exp(-16.0 * delta)
	_target = _target.lerp(_goal_target, t)
	distance = lerpf(distance, _goal_distance, t)
	yaw = lerpf(yaw, _goal_yaw, tr)
	pitch = lerpf(pitch, _goal_pitch, tr)
	_apply()


func _apply() -> void:
	var rot := Basis.from_euler(Vector3(pitch, yaw, 0))
	camera.position = _target + rot * Vector3(0, 0, distance)
	if absf(pitch) > 1.5:
		camera.look_at(to_global(_target), Vector3(-sin(yaw), 0, -cos(yaw)))
	else:
		camera.look_at(to_global(_target), Vector3.UP)
