class_name AiPart
extends RefCounted
## Piezas del reloj generadas en Triverse (assets/models/reloj_<nombre>.glb), listas para usarse como
## una malla más: así giran, se sacan, se ensucian y llevan encima el emblema igual que las hechas
## con código. Si falta el archivo, quien llama usa su versión de siempre.

static var _cache := {}
## En las vitrinas: las piezas de adentro que de lejos no se distinguen usan la versión liviana.
static var far := false


static func has(name: String) -> bool:
	return not (far and name in ["volante", "barrilete"]) and ModelLibrary.has("reloj_" + name)


## Medio disco calado para el rotor: radio `r`, grueso `th`, hacia abajo desde `y` y con el contrapeso
## hacia +Z. Da igual de qué lado haya salido el modelo: se prueba en los cuatro sentidos y se elige
## el que deja el borde curvo más completo del lado del contrapeso. Si salió el disco entero, se queda con la mitad.
static func rotor(name: String, r: float, y: float, th: float) -> ArrayMesh:
	if _cache.has(name):
		return _cache[name]
	var a := _upright(name)
	var box := _box(a[Mesh.ARRAY_VERTEX])
	var full := minf(box.size.x, box.size.z) / maxf(box.size.x, box.size.z) > 0.85
	var best := 0
	var most := -INF
	for turn in 4:
		var b := Basis(Vector3.UP, PI / 2 * turn)
		var size := (b * box.size).abs()
		if not full and size.x < size.z:
			continue
		var mid := b * box.get_center()
		var near := 0.0
		# El eje queda donde un círculo del ancho de la pieza toca el arco: el resto es contrapeso.
		var axis := mid.z + size.z / 2 - size.x / 2
		var rim := {}
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			var q := b * p
			var d := Vector2(q.x - mid.x, q.z - axis)
			if d.y > 0.0 and d.length() < size.x * 0.503:
				near += 1.0
				if d.length() > size.x * 0.47:
					rim[int(d.angle() / PI * 36.0)] = true
		near = rim.size() + near / a[Mesh.ARRAY_VERTEX].size()  # a igual borde, donde haya más pieza
		if near > most:
			most = near
			best = turn
	_turn(a, Basis(Vector3.UP, PI / 2 * best))
	box = _box(a[Mesh.ARRAY_VERTEX])
	var k := 2.0 * r / box.size.x
	_cache[name] = _fit(a, Vector3(k, th / box.size.y, k),
		Vector3(box.get_center().x, box.position.y, box.end.z - box.size.x / 2), Vector3(0, y - th, 0), full)
	return _cache[name]


## Pieza redonda (volante, tapa, bisel): radio `r`, desde `y` hasta `y + th`, centrada en el eje.
static func disc(name: String, r: float, y: float, th: float) -> ArrayMesh:
	if not _cache.has(name):
		var a := _upright(name)
		var box := _box(a[Mesh.ARRAY_VERTEX])
		_cache[name] = _fit(a, Vector3(2.0 * r / box.size.x, th / box.size.y, 2.0 * r / box.size.z),
			Vector3(box.get_center().x, box.position.y, box.get_center().z), Vector3(0, y, 0), false)
	return _cache[name]


## Aro (bisel): como `disc`, pero estira el ancho para que el agujero mida justo `r_in`.
static func ring(name: String, r_in: float, r: float, y: float, th: float) -> ArrayMesh:
	var key := name + "|aro"
	if not _cache.has(key):
		var m := disc(name, r, y, th)
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var hole := r
		for p in v:
			hole = minf(hole, Vector2(p.x, p.z).length())
		for i in v.size():
			var d := Vector2(v[i].x, v[i].z)
			var to := d.normalized() * remap(d.length(), hole, r, r_in, r)
			v[i] = Vector3(to.x, v[i].y, to.y)
		a[Mesh.ARRAY_VERTEX] = v
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_cache[key] = out
	return _cache[key]


## Las caras del modelo tumbado, con su eje fino en vertical.
static func _upright(name: String) -> Array:
	var scene := ModelLibrary.instance("reloj_" + name)
	var src := _first(scene)
	var a := src.mesh.surface_get_arrays(0)
	_turn(a, _to_root(src, scene).basis.orthonormalized())
	scene.free()
	var size := _box(a[Mesh.ARRAY_VERTEX]).size
	if size.z < size.y and size.z < size.x:
		_turn(a, Basis(Vector3.RIGHT, -PI / 2))
	elif size.x < size.y:
		_turn(a, Basis(Vector3.BACK, PI / 2))
	return a


static func _turn(a: Array, b: Basis) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = b * v[i]
		n[i] = b * n[i]
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n


static func _box(v: PackedVector3Array) -> AABB:
	var b := AABB(v[0], Vector3.ZERO)
	for p in v:
		b = b.expand(p)
	return b


static func _fit(a: Array, k: Vector3, from: Vector3, to: Vector3, half: bool) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = (v[i] - from) * k + to
		n[i] = (n[i] / k).normalized()
	var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, old.size(), 3):
		if not half or v[old[i]].z + v[old[i + 1]].z + v[old[i + 2]].z > 0.0:
			keep.append_array([old[i], old[i + 1], old[i + 2]])
	if half:  # el corte del medio, recto
		for i in keep:
			v[i].z = maxf(v[i].z, 0.0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
	out[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


## Su material: los colores con los que salió, más la suciedad de la pieza.
static func material(name: String, part: PartInstance, rough := 0.26) -> StandardMaterial3D:
	var m := PartBuilder.material_for(part.def, part.condition, Color.WHITE, 1.0, rough)
	var scene := ModelLibrary.instance("reloj_" + name)
	var src: StandardMaterial3D = _first(scene).get_active_material(0)
	m.albedo_texture = src.albedo_texture
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	scene.free()
	return m


static func _first(scene: Node) -> MeshInstance3D:
	return scene.find_children("*", "MeshInstance3D", true, false)[0]


static func _to_root(node: Node3D, top: Node) -> Transform3D:
	var t := node.transform
	var p := node.get_parent()
	while p != null and p != top:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t
