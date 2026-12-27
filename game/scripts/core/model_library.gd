class_name ModelLibrary
extends RefCounted
## Modelos 3D externos (por ejemplo, generados con IA) que sustituyen a los hechos con código.
## Cada objeto busca game/assets/models/<id>.glb; si no existe, usa su modelo de siempre.
## Los .glb se preparan con tools/preparar_modelos.ps1 (ver LEEME, "Modelos 3D realistas").

const DIR := "res://assets/models/"

static var _cache := {}


static func has(id: String) -> bool:
	return _scene(id) != null


static func _scene(id: String) -> PackedScene:
	if _cache.has(id):
		return _cache[id]
	var p := DIR + id + ".glb"
	var s: PackedScene = load(p) if ResourceLoader.exists(p) else null
	_cache[id] = s
	return s


## Crea el modelo apoyado en y = 0 y centrado en X/Z, escalado para caber en `fit` (metros).
## Un eje de `fit` a 0 no limita. Si el lado largo del modelo no coincide con el de `fit`,
## se gira 90° para que encaje. Con `stretch`, cada eje se ajusta por separado para llenar
## `fit` justo (para muebles); si no, se escala igual en los tres ejes.
## Devuelve null si no hay modelo para ese id.
static func instance(id: String, fit := Vector3.ZERO, stretch := false) -> Node3D:
	var s := _scene(id)
	if s == null:
		return null
	var model: Node3D = s.instantiate()
	var turn := Node3D.new()
	turn.add_child(model)
	var box := bounds(turn, Transform3D.IDENTITY)
	if box.size == Vector3.ZERO:
		turn.free()
		return null
	# Gira si el lado largo horizontal no coincide.
	if fit.x > 0.0 and fit.z > 0.0 and (fit.x > fit.z) != (box.size.x > box.size.z):
		turn.rotation.y = PI / 2
		box = bounds(turn, Transform3D.IDENTITY)
	var k := INF
	for i in 3:
		if fit[i] > 0.0 and box.size[i] > 0.0:
			k = minf(k, fit[i] / box.size[i])
	if k == INF:
		k = 1.0
	var k3 := Vector3.ONE * k
	if stretch:
		for i in 3:
			if fit[i] > 0.0 and box.size[i] > 0.0:
				k3[i] = fit[i] / box.size[i]
	var pivot := Node3D.new()
	pivot.add_child(turn)
	pivot.scale = k3
	var c := box.get_center()
	pivot.position = -Vector3(c.x, box.position.y, c.z) * k3
	var root := Node3D.new()
	root.name = "Modelo_" + id
	root.add_child(pivot)
	return root


## Caja que ocupan las mallas de un nodo (funciona aunque no esté en la escena).
static func bounds(node: Node3D, xf: Transform3D) -> AABB:
	var t := xf * node.transform
	var box := AABB()
	var first := true
	if node is MeshInstance3D and node.mesh:
		box = t * node.get_aabb()
		first = false
	for c in node.get_children():
		if c is Node3D:
			var b := bounds(c, t)
			if b.size != Vector3.ZERO:
				box = b if first else box.merge(b)
				first = false
	return box
