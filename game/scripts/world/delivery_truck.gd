extends Node3D
## Camión de reparto: llega por la calle, para junto a la zona de entrega,
## deja las cajas pendientes una a una y se va.

const Geo = preload("res://scripts/world/geo.gd")
const Hood = preload("res://scripts/world/neighborhood.gd")

enum State { ARRIVING, UNLOADING, CLOSING, LEAVING }

const START_X := -75.0
const END_X := 80.0
const SPEED := 10.0

var main  # main.gd: pending_deliveries, spawn_delivered_box(), truck_finished()
var state := State.ARRIVING
var stop_x := -3.6
var _timer := 0.0
var _wheels: Array = []
var _rig: TruckRig  # el camión realista con ruedas, suspensión y puerta trasera
var _box_from := Vector3(-1.1, 1.2, -1.3)  # de dónde salen las cajas
var _box_via := Vector3.INF  # por dónde salen (detrás de la puerta trasera)


func setup(p_main) -> void:
	main = p_main
	stop_x = Hood.DELIVERY_RECT.get_center().x
	position = Vector3(START_X, 0, Hood.LANE_Z)
	_rig = TruckRig.create()
	if _rig:
		# En el modelo la cabina está en -X; el camión avanza hacia +X.
		_rig.rotation.y = PI
		_rig.position.x = -0.3
		add_child(_rig)
		# Para con la puerta trasera junto a la zona de entrega; las cajas salen por ella.
		var door_x := -_rig.rear_x - 0.3
		stop_x = Hood.DELIVERY_RECT.position.x + 0.3 - door_x
		_box_from = Vector3(door_x + 0.3, 1.0, 0)
		_box_via = Vector3(door_x - 0.55, 1.05, 0)
		return
	var real := ModelLibrary.instance("camion", Vector3(6.6, 3.1, 2.3))
	if real:
		# En el modelo la cabina está en -X; el camión avanza hacia +X.
		real.rotation.y = PI
		real.position.x = -0.3
		add_child(real)
		return
	Geo.box_mesh(self, Vector3(4.6, 2.6, 2.3), Vector3(-1.1, 1.75, 0), Color(0.95, 0.95, 0.95))
	Geo.box_mesh(self, Vector3(4.62, 0.5, 2.32), Vector3(-1.1, 2.2, 0), Color(0.85, 0.55, 0.1))
	Geo.box_mesh(self, Vector3(1.8, 2.0, 2.2), Vector3(2.2, 1.45, 0), Color(0.85, 0.55, 0.1))
	Geo.box_mesh(self, Vector3(0.05, 0.8, 1.9), Vector3(3.11, 1.9, 0), Color(0.2, 0.3, 0.4))
	Geo.box_mesh(self, Vector3(6.6, 0.3, 2.0), Vector3(-0.3, 0.45, 0), Color(0.15, 0.15, 0.15))
	for x in [-2.6, -1.4, 2.2]:
		for z in [-1.05, 1.05]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.42
			cm.bottom_radius = 0.42
			cm.height = 0.3
			w.mesh = cm
			w.position = Vector3(x, 0.42, z)
			w.rotation = Vector3(PI / 2, 0, 0)
			w.material_override = Geo.mat(Color(0.08, 0.08, 0.08))
			add_child(w)
			_wheels.append(w)


func _process(delta: float) -> void:
	var v := 0.0
	match state:
		State.ARRIVING:
			var dist := stop_x - position.x
			v = minf(SPEED, dist * 1.2 + 0.4)
			position.x = minf(position.x + v * delta, stop_x)
			if stop_x - position.x < 0.02:
				state = State.UNLOADING
				_timer = 0.8
				if _rig:
					_rig.door_target = 1.0
					_timer = 1.2
		State.UNLOADING:
			_timer -= delta
			if _timer <= 0.0:
				if main.pending_deliveries.is_empty():
					state = State.CLOSING
					_timer = 0.0
					if _rig:
						_rig.door_target = 0.0
						_timer = 1.0
				else:
					var d: Dictionary = main.pending_deliveries.pop_front()
					main.spawn_delivered_box(d["id"], d["qty"], global_position + _box_from, global_position + _box_via)
					_timer = 0.45
		State.CLOSING:
			_timer -= delta
			if _timer <= 0.0:
				state = State.LEAVING
		State.LEAVING:
			v = minf(SPEED, 1.0 + (position.x - stop_x) * 1.5)
			position.x += v * delta
			if position.x > END_X:
				main.truck_finished()
				queue_free()
	if _rig:
		_rig.drive(v, delta)
	for w in _wheels:
		w.rotate_object_local(Vector3.UP, v * delta / 0.42)
