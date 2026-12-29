class_name LooseParts
extends RefCounted
## Las piezas sueltas sobre la mesa. Se agarran, se llevan y, al soltarlas, caen: rebotan más las
## livianas, no se atraviesan (la pesada empuja a la liviana) y terminan apoyadas. Son piezas de
## milímetros y de centésimas de gramo, donde la física de Godot tiembla: por eso va una cuenta propia.

const GRAVITY := 2.4  ## más suave que la de verdad, para poder seguirlas con la vista
const HOLD := 0.030  ## a qué altura se llevan
const AREA := Rect2(-0.42, -0.24, 0.86, 0.40)  ## hasta dónde pueden quedar en la mesa

var held: PartNode = null
var yaw := 0.0
var _falling := {}  # PartNode -> [velocidad, giro final, altura de apoyo]


## Radio que ocupa una pieza apoyada.
static func radius(n: PartNode) -> float:
	if not n.has_meta("radio"):
		var box := AABB()
		for c in n.get_children():
			if c is MeshInstance3D:
				var b: AABB = c.transform * (c as MeshInstance3D).mesh.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
		n.set_meta("radio", clampf(maxf(box.size.x, box.size.z) / 2.0, 0.001, 0.03))
	return n.get_meta("radio")


func grab(n: PartNode) -> void:
	held = n
	yaw = 0.0
	n.stop()
	_falling.erase(n)


## Lleva la pieza agarrada hacia `to` (en coordenadas de la bandeja).
func carry(to: Vector3, rest: Vector3, delta: float) -> void:
	var k := 1.0 - exp(-delta * 22.0)
	held.position = held.position.lerp(to, k)
	held.quaternion = held.quaternion.slerp(Quaternion.from_euler(Vector3(0, yaw, 0)) * Quaternion.from_euler(rest), k)


func drop(speed: Vector3, rest: Vector3, floor_y: float) -> void:
	_falling[held] = [speed.limit_length(0.5), Quaternion.from_euler(Vector3(0, yaw, 0)) * Quaternion.from_euler(rest), floor_y]
	held = null


func forget(n: PartNode) -> void:
	_falling.erase(n)
	if held == n:
		held = null


func busy() -> bool:
	return held != null or not _falling.is_empty()


## `others`: las demás piezas sueltas. `origin`: dónde está la bandeja, para no salirse de la mesa.
func update(delta: float, others: Array, origin: Vector3) -> void:
	for n: PartNode in _falling.keys():
		if not is_instance_valid(n):
			_falling.erase(n)
			continue
		var f: Array = _falling[n]
		var v: Vector3 = f[0]
		v.y -= GRAVITY * delta
		var p := n.position + v * delta
		n.quaternion = n.quaternion.slerp(f[1], 1.0 - exp(-delta * 14.0))
		if p.y <= f[2]:
			p.y = f[2]
			var bounce := lerpf(0.42, 0.12, clampf(n.weight / 10.0, 0.0, 1.0))
			v = Vector3(v.x * 0.55, -v.y * bounce, v.z * 0.55)
			if v.y < 0.03:
				v.y = 0.0
		p.x = clampf(p.x, AREA.position.x - origin.x, AREA.end.x - origin.x)
		p.z = clampf(p.z, AREA.position.y - origin.z, AREA.end.y - origin.z)
		# Contra las otras: se apartan según lo que pesa cada una.
		for o: PartNode in others:
			if o == n or o == held:
				continue
			var gap := Vector2(p.x - o.position.x, p.z - o.position.z)
			var want := radius(n) + radius(o)
			if gap.length() < want and p.y < f[2] + 0.004:
				var way := gap.normalized() if gap.length() > 0.0001 else Vector2(1, 0)
				var push := (want - gap.length()) * minf(1.0, delta * 18.0)
				var share := o.weight / (o.weight + n.weight)
				p += Vector3(way.x, 0, way.y) * push * share
				o.position -= Vector3(way.x, 0, way.y) * push * (1.0 - share)
		n.position = p
		f[0] = v
		if v.length() < 0.004 and p.y <= f[2] and n.quaternion.angle_to(f[1]) < 0.02 and not _overlaps(n, others):
			n.quaternion = f[1]
			_falling.erase(n)


func _overlaps(n: PartNode, others: Array) -> bool:
	for o: PartNode in others:
		if o != n and o != held and Vector2(n.position.x - o.position.x, n.position.z - o.position.z).length() < (radius(n) + radius(o)) * 0.9:
			return true
	return false
