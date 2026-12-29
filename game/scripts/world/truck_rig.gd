class_name TruckRig
extends Node3D
## El camión realista con piezas que se mueven: las ruedas giran según la velocidad, la
## carrocería se hunde al frenar y se levanta al acelerar (suspensión con rebote), el motor
## vibra y las dos hojas de la puerta trasera se abren al descargar.
##
## Las piezas salen de partir la malla del modelo (tests/anim_studio.gd las fotografía).
## En el espacio del modelo la cabina queda en -X y la puerta trasera en +X.

const FIT := Vector3(6.6, 3.1, 2.3)
const DOOR_ANGLE := deg_to_rad(240.0)  ## abiertas, las hojas quedan junto a los costados

static var _data := {}

var radius := 0.35
var door_open := 0.0  ## 0 cerrada, 1 abierta (lo que se ve)
var door_target := 0.0
var rear_x := 0.0  ## x de la cara trasera, en el espacio del modelo
var _body: Node3D
var _wheels: Array[Node3D] = []
var _doors: Array[Node3D] = []
var _last_v := 0.0
var _pitch := 0.0
var _pitch_v := 0.0
var _road := 0.0
var _t := 0.0


## El camión con sus piezas, o null si el modelo no está (se usa el de cajas).
static func create() -> TruckRig:
	var d := _bake()
	if d.is_empty():
		return null
	var t := TruckRig.new()
	t._build(d)
	return t


## Prepara las piezas al cargar la partida (partir la malla tarda unas décimas).
static func warm() -> void:
	_bake()


func _build(d: Dictionary) -> void:
	name = "CamionAnimado"
	radius = d["radius"]
	rear_x = d["rear_x"]
	var meshes: Array = d["meshes"]
	var origins: Array = d["origins"]
	# Carrocería: pivota entre los dos ejes, a la altura de las ruedas.
	_body = Node3D.new()
	_body.name = "Suspension"
	_body.position = origins[0]
	add_child(_body)
	_body.add_child(_mesh(meshes[0], "Carroceria"))
	for i in [1, 2]:
		var w := Node3D.new()
		w.name = "Eje%d" % i
		w.position = origins[i]
		add_child(w)
		w.add_child(_mesh(meshes[i], "Ruedas"))
		_wheels.append(w)
	for i in [3, 4]:
		var hinge := Node3D.new()
		hinge.name = "Bisagra%d" % (i - 2)
		hinge.position = origins[i] - origins[0]
		_body.add_child(hinge)
		if meshes[i]:
			# Abierta se ve por detrás: la hoja es una sola cara.
			var leaf := _mesh(meshes[i], "Hoja")
			var m2 := (meshes[i] as Mesh).surface_get_material(0)
			if m2 is BaseMaterial3D:
				m2 = m2.duplicate()
				m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				leaf.material_override = m2
			hinge.add_child(leaf)
		_doors.append(hinge)
	# Interior oscuro de la caja de carga: se ve al abrir la puerta.
	var box: AABB = d["cargo"]
	var inside := MeshInstance3D.new()
	inside.name = "Interior"
	var bm := BoxMesh.new()
	bm.size = box.size
	bm.flip_faces = true
	inside.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.14, 0.12)
	mat.roughness = 1.0
	inside.material_override = mat
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside.position = box.get_center() - origins[0]
	_body.add_child(inside)


func _mesh(m: Mesh, n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	return mi


## Lo llama el camión cada fotograma con su velocidad (m/s hacia delante).
func drive(v: float, delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	# Ruedas: avanzar hacia delante (-X del modelo) es girar en +Z.
	for w in _wheels:
		w.rotate_z(v * delta / radius)
	# Suspensión: un muelle con amortiguación persigue la inclinación que pide la aceleración
	# (frenar hunde el morro, acelerar lo levanta) y al parar se mece un poco.
	var acc := (v - _last_v) / delta
	_last_v = v
	var target := clampf(-acc * 0.0022, -0.035, 0.035)
	_pitch_v += ((target - _pitch) * 70.0 - _pitch_v * 6.0) * delta
	_pitch += _pitch_v * delta
	_road += v * delta
	var bump := sin(_road * 2.3) * 0.5 + sin(_road * 5.7) * 0.5
	var heave := bump * 0.008 * clampf(v / 4.0, 0.0, 1.0) + sin(_t * 46.0) * 0.0015
	_body.rotation.z = _pitch
	_body.rotation.x = bump * 0.004 * clampf(v / 4.0, 0.0, 1.0)
	_body.position.y = _rest_y() + heave
	# Puerta trasera: cada hoja gira hacia fuera sobre su bisagra.
	door_open = move_toward(door_open, door_target, delta * 1.0)
	var a := smoothstep(0.0, 1.0, door_open) * DOOR_ANGLE
	_doors[0].rotation.y = -a
	_doors[1].rotation.y = a


func _rest_y() -> float:
	return _data["origins"][0].y


static func _bake() -> Dictionary:
	if _data.has("ok"):
		return _data if _data["ok"] else {}
	_data = Prebaked.fetch("truck")
	if not _data.is_empty():
		return _data
	_data = {"ok": false}
	var src := AutoRig.mesh_in_root("camion", FIT)
	if src.is_empty():
		return {}
	var arrays: Array = src["arrays"]
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var box: AABB = src["aabb"]
	var h := box.size.y
	var r := 0.125 * h  # radio de las ruedas (en el modelo: 0,35 m de 2,81 m de alto)
	# Ejes: los vértices que tocan el suelo forman dos grupos en x (ruedas delanteras y traseras).
	var low: Array = []
	for p in v:
		if p.y < 0.02 * h:
			low.append(p.x)
	low.sort()
	var axles: Array = []  # x medio de cada eje
	var acc := 0.0
	var n := 0
	for i in low.size():
		if i > 0 and low[i] - low[i - 1] > r:
			axles.append(acc / n)
			acc = 0.0
			n = 0
		acc += low[i]
		n += 1
	if n > 0:
		axles.append(acc / n)
	if axles.size() != 2:
		push_warning("TruckRig: no encuentro los dos ejes del camión (%d)" % axles.size())
		return {}
	# Lado interior de cada rueda: lo de dentro (ejes, chasis) no gira.
	var inner := [INF, INF]
	for p in v:
		if p.y < 0.02 * h:
			for k in 2:
				if absf(p.x - axles[k]) < r:
					inner[k] = minf(inner[k], absf(p.z))
	# Puerta trasera: la cara de atrás de la caja de carga, sin el marco. La chapa de la puerta
	# está 13 cm por dentro de lo que más sobresale (cierres y bisagras).
	var rear := box.end.x
	var plate := rear - 0.13
	var half := 0.0  # medio ancho de la caja de carga (lo más alto del camión)
	for p in v:
		if p.y > 0.85 * h:
			half = maxf(half, absf(p.z))
	var door_half := half - 0.06
	var door_lo := 0.29 * h
	var door_hi := 0.93 * h
	var part := PackedByteArray()
	part.resize(idx.size() / 3)
	for t in part.size():
		var a := v[idx[t * 3]]
		var b := v[idx[t * 3 + 1]]
		var c := v[idx[t * 3 + 2]]
		var m := (a + b + c) / 3.0
		part[t] = 0
		for k in 2:
			var cen := Vector2(axles[k], r)
			if absf(m.z) > inner[k] - 0.02 and Vector2(a.x, a.y).distance_to(cen) < r * 1.04 \
					and Vector2(b.x, b.y).distance_to(cen) < r * 1.04 \
					and Vector2(c.x, c.y).distance_to(cen) < r * 1.04:
				part[t] = 1 + k
		# (con sus cierres y bisagras: todo lo que sobresale de la chapa)
		if part[t] == 0 and m.x > plate - 0.02 and m.y > door_lo and m.y < door_hi \
				and absf(m.z) < door_half:
			part[t] = 3 if m.z > 0.0 else 4
	var pivot := Vector3((axles[0] + axles[1]) / 2.0, r, 0.0)
	var origins := [pivot, Vector3(axles[0], r, 0), Vector3(axles[1], r, 0),
		Vector3(plate, 0, door_half), Vector3(plate, 0, -door_half)]
	var meshes := AutoRig.split_mesh(arrays, src["material"], part, origins, [0])
	# Caja de carga por dentro: desde la cabina (donde la caja deja de tener techo alto) hasta atrás.
	var front := rear
	for p in v:
		if p.y > 0.9 * h:
			front = minf(front, p.x)
	var cargo := AABB(Vector3(front + 0.12, door_lo - 0.02, -half + 0.05),
		Vector3(plate - 0.02 - (front + 0.12), door_hi - door_lo + 0.06, 2.0 * half - 0.1))
	_data = {"ok": true, "meshes": meshes, "origins": origins, "radius": r, "rear_x": rear,
		"cargo": cargo}
	return _data
