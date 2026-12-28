class_name PlantRig
extends Node3D
## Planta realista con esqueleto automático (AutoRig): el tallo y la copa se mecen despacio,
## como con la corriente de aire del local. La maceta no se mueve.

var skel: Skeleton3D
var _t := 0.0
var _seed := 0.0
var _gust := 0.0  ## aire que levanta quien pasa cerca
var _was := {}


func setup(data: Dictionary) -> void:
	name = "Planta"
	skel = AutoRig.build_skeleton(data)
	add_child(skel)
	_seed = randf() * 100.0


func _process(delta: float) -> void:
	_t += delta
	_gust = maxf(_near_speed(delta), _gust - delta * 0.6)
	var a := _t * 0.9 + _seed
	var shake := _gust * _gust * sin(_t * 6.5)
	var stem := Vector3(sin(a) * 1.2 + shake * 2.5, 0, sin(a * 0.7 + 1.3) * 1.0 + shake * 1.5)
	var top := Vector3(sin(a * 1.3 + 0.5) * 2.2 + _gust * _gust * sin(_t * 8.0 + 0.8) * 4.0, sin(a * 0.4) * 2.0, sin(a * 1.1 + 2.0) * 1.8)
	skel.set_bone_pose_rotation(1, Quaternion.from_euler(stem * (PI / 180.0)))
	skel.set_bone_pose_rotation(2, Quaternion.from_euler(top * (PI / 180.0)))


## 0..1 según lo rápido que pase alguien a menos de 1,2 m.
func _near_speed(delta: float) -> float:
	var best := 0.0
	var who: Array = get_tree().get_nodes_in_group("customers") + get_tree().get_nodes_in_group("staff")
	var cam := get_viewport().get_camera_3d()
	if cam:
		who.append(cam)
	for n in who:
		var p: Vector3 = (n as Node3D).global_position
		var id: int = n.get_instance_id()
		var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
		if d < 1.2:
			if _was.has(id):
				best = maxf(best, clampf(p.distance_to(_was[id]) / maxf(delta, 0.001) / 2.5, 0.0, 1.0) * (1.0 - d / 1.4))
			_was[id] = p
		else:
			_was.erase(id)
	return best
