class_name PartNode
extends StaticBody3D
## Pieza 3D seleccionable en el banco.

var slot: StringName
var materials: Array[StandardMaterial3D] = []
var _tween: Tween
var _highlight := false


func add_mesh(mesh: Mesh, mat: StandardMaterial3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	if not materials.has(mat):
		materials.append(mat)
	return mi


func add_box_collider(size: Vector3, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	add_child(cs)


func add_cylinder_collider(radius: float, height: float, pos := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position = pos
	cs.rotation = rot
	add_child(cs)


func add_convex_collider(points: PackedVector3Array) -> void:
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	cs.shape = shape
	add_child(cs)


## Anillo de colisión hecho con cajas (deja libre el centro).
func add_ring_collider(r_in: float, r_out: float, height: float, pos := Vector3.ZERO, segments := 16) -> void:
	var r := (r_in + r_out) / 2.0
	var w := r_out - r_in
	var seg_len := TAU * r / segments * 1.1
	for i in segments:
		var a := TAU * i / segments
		add_box_collider(Vector3(w, height, seg_len), pos + Vector3(cos(a) * r, 0, sin(a) * r), Vector3(0, -a, 0))


func set_highlight(on: bool, color := Color(1.0, 0.75, 0.2)) -> void:
	if on == _highlight:
		return
	_highlight = on
	for m in materials:
		m.emission_enabled = on
		m.emission = color
		m.emission_energy_multiplier = 0.45


func move_to(local_pos: Vector3, local_rot := Vector3.ZERO, time := 0.35) -> void:
	if _tween:
		_tween.kill()
	# Se levanta, viaja en arco (más alto cuanto más lejos) y se posa.
	var from := position
	var up := Vector3.UP
	if is_inside_tree() and get_parent() is Node3D:
		up = (get_parent() as Node3D).global_basis.inverse() * Vector3.UP
	var way := local_pos - from
	var lift := clampf((way - up * way.dot(up)).length() * 0.3, 0.0, 0.06)
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(func(t: float) -> void:
		position = from.lerp(local_pos, t) + up * lift * sin(PI * t), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "rotation", local_rot, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Pequeña sacudida cuando no se puede hacer algo.
func shake() -> void:
	if _tween and _tween.is_running():
		return
	var base := position
	_tween = create_tween()
	for i in 4:
		var off := Vector3(0.0012 if i % 2 == 0 else -0.0012, 0, 0)
		_tween.tween_property(self, "position", base + off, 0.04)
	_tween.tween_property(self, "position", base, 0.04)
