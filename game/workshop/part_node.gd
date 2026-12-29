class_name PartNode
extends StaticBody3D
## Pieza 3D seleccionable en el banco.

var slot: StringName
var materials: Array[StandardMaterial3D] = []
## En las agujas, la zona que se puede agarrar: gira con ellas.
var grip: CollisionShape3D
var grip_reach := 0.0
var grip_kind := 0
var weight := 1.0  ## gramos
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


## Pone la zona de agarre donde apunta la aguja (0 = las 12).
func aim_grip(angle: float) -> void:
	grip.rotation.y = -angle
	grip.position = Vector3(sin(angle) * grip_reach * 0.38, 0.0003 + grip_kind * 0.0002, -cos(angle) * grip_reach * 0.38)


## Anillo de colisión hecho con cajas (deja libre el centro).
func add_ring_collider(r_in: float, r_out: float, height: float, pos := Vector3.ZERO, segments := 16) -> void:
	var r := (r_in + r_out) / 2.0
	var w := r_out - r_in
	var seg_len := TAU * r / segments * 1.1
	for i in segments:
		var a := TAU * i / segments
		add_box_collider(Vector3(w, height, seg_len), pos + Vector3(cos(a) * r, 0, sin(a) * r), Vector3(0, -a, 0))


## A qué distancia toca el rayo a la pieza (INF si no la toca). La física del motor falla con formas de
## uno o dos milímetros, así que cajas y cilindros se calculan aquí, a mil veces su tamaño. Los
## contornos (puentes, rotor) sí los resuelve bien el motor. `pad`: margen a lo ancho, en metros.
func ray_distance(from: Vector3, dir: Vector3, pad := 0.0) -> float:
	const K := 1000.0
	var best := INF
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape is ConvexPolygonShape3D:
			continue
		var inv := cs.global_transform.affine_inverse()
		var a := inv * from
		var way := inv.basis * dir
		var near := maxf(0.0, -a.dot(way) - 0.1)  # empezar cerca: con números chicos no se pierde precisión
		a += way * near
		var a2 := a * K
		var b2 := (a + way * 0.2) * K
		var at := Vector3.INF
		if cs.shape is BoxShape3D:
			var size: Vector3 = ((cs.shape as BoxShape3D).size + Vector3(pad, 0, pad) * 2.0) * K
			var hit = AABB(-size / 2.0, size).intersects_segment(a2, b2)
			if hit != null:
				at = hit
		elif cs.shape is CylinderShape3D:
			var cyl := cs.shape as CylinderShape3D
			at = _hit_cylinder(a2, b2, (cyl.radius + pad) * K, cyl.height * K / 2.0)
		if at != Vector3.INF:
			best = minf(best, near + a2.distance_to(at) / K)
	return best


## Primer punto del segmento dentro del cilindro (eje Y, centrado), o INF.
static func _hit_cylinder(a: Vector3, b: Vector3, r: float, half: float) -> Vector3:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	if absf(d.y) > 0.0001:
		var u := (-half - a.y) / d.y
		var v := (half - a.y) / d.y
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	elif absf(a.y) > half:
		return Vector3.INF
	var qa := d.x * d.x + d.z * d.z
	var qb := a.x * d.x + a.z * d.z
	var qc := a.x * a.x + a.z * a.z - r * r
	if qa > 0.0001:
		var root := qb * qb - qa * qc
		if root < 0.0:
			return Vector3.INF
		root = sqrt(root)
		t0 = maxf(t0, (-qb - root) / qa)
		t1 = minf(t1, (-qb + root) / qa)
	elif qc > 0.0:
		return Vector3.INF
	return a + d * t0 if t0 <= t1 else Vector3.INF


## Centro de lo que se ve de la pieza, en coordenadas globales.
func middle() -> Vector3:
	if not has_meta("centro"):
		var box := AABB()
		for c in get_children():
			if c is MeshInstance3D:
				var b: AABB = c.transform * (c as MeshInstance3D).mesh.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
		set_meta("centro", box.get_center())
	return to_global(get_meta("centro"))


## Suelta, la aguja descansa apuntando hacia arriba de su casilla.
func rest_hands() -> void:
	if grip:
		for h in get_meta("agujas"):
			(h[0] as Node3D).rotation.y = h[2]
		aim_grip(0.0)


func set_highlight(on: bool, color := Color(1.0, 0.75, 0.2)) -> void:
	if on == _highlight:
		return
	_highlight = on
	for m in materials:
		m.emission_enabled = on
		m.emission = color
		m.emission_energy_multiplier = 0.45


## Deja de ir a donde iba (la agarraste en el camino).
func stop() -> void:
	if _tween:
		_tween.kill()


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
