extends Node3D
## Vida en la calle: de vez en cuando pasa un auto por el carril de enfrente (el del camión queda
## libre) y las copas de los árboles se mecen. Los autos frenan si el jugador está delante.

const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const LANE_Z := 13.6
const FAR := 70.0
const MAX_CARS := 2
const COLORS := [Color(0.62, 0.12, 0.12), Color(0.16, 0.28, 0.5), Color(0.82, 0.83, 0.85),
	Color(0.13, 0.14, 0.16), Color(0.72, 0.6, 0.25), Color(0.2, 0.4, 0.32)]
const WHEEL_R := 0.32

var player: Node3D
var cars: Array = []  # [nodo, velocidad, velocidad de crucero, ruedas]
static var _meshes := {}
var _wait := 4.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	for leaves: Node3D in get_tree().get_nodes_in_group("sway"):
		var a := _t * 0.8 + leaves.position.x
		leaves.rotation = Vector3(sin(a) * 0.035, 0, sin(a * 0.73 + 1.0) * 0.045)
		leaves.scale = Vector3.ONE * (1.0 + 0.012 * sin(a * 1.9))
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(7.0, 18.0)
		if cars.size() < MAX_CARS:
			spawn_car()
	for c in cars.duplicate():
		_drive(c, delta)


func spawn_car() -> Node3D:
	var car := _build_car(COLORS.pick_random())
	add_child(car[0])
	car[0].position = Vector3(FAR, 0, LANE_Z)
	car[0].rotation.y = PI  # el morro mira a +X; van hacia -X
	cars.append([car[0], 9.0, randf_range(7.5, 11.0), car[1]])
	return car[0]


func _drive(c: Array, delta: float) -> void:
	var car: Node3D = c[0]
	var target: float = c[2]
	if player:
		var p := player.global_position
		var ahead := car.position.x - p.x
		if absf(p.z - LANE_Z) < 1.6 and ahead > 0.0 and ahead < 14.0:
			target = maxf(0.0, (ahead - 4.0) * 1.2)
	for o in cars:
		var gap: float = car.position.x - o[0].position.x
		if o != c and gap > 0.0 and gap < 10.0:
			target = minf(target, maxf(0.0, (gap - 5.5) * 1.5))
	var v := move_toward(float(c[1]), target, delta * (12.0 if target < c[1] else 3.0))
	var acc := (v - float(c[1])) / maxf(delta, 0.001)
	c[1] = v
	car.position.x -= v * delta
	for w: Node3D in c[3]:
		w.rotate_z(-v * delta / WHEEL_R)
	# La carrocería cabecea al frenar y vibra un poco con la calle.
	var body: Node3D = car.get_child(0)
	body.rotation.z = lerpf(body.rotation.z, clampf(acc * 0.004, -0.04, 0.02), minf(1.0, delta * 6.0))
	body.position.y = sin(car.position.x * 2.1) * 0.008
	if car.position.x < -FAR:
		cars.erase(c)
		car.queue_free()


## Carrocería y ruedas. Los modelos se construyen una vez por color y tipo, y se reutilizan.
func _build_car(color: Color) -> Array:
	var kind := randi() % 2
	var key := "%s%d" % [color, kind]
	if not _meshes.has(key):
		_meshes[key] = _body_mesh(color, kind)
	if not _meshes.has("rueda"):
		_meshes["rueda"] = _wheel_mesh()
	var car := Node3D.new()
	var body := Node3D.new()
	car.add_child(body)
	_part(body, _meshes[key])
	var wheels := []
	for x in [-1.3, 1.3]:
		var axle := Node3D.new()
		axle.position = Vector3(x, WHEEL_R, 0)
		car.add_child(axle)
		wheels.append(axle)
		_part(axle, _meshes["rueda"])
	return [car, wheels]


func _part(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)


## Contorno de la carrocería a lo ancho en x: bajos, costado abombado y hombro redondeado.
static func _section(x: float, top: float, low: float, half: float) -> Array:
	var h := top - low
	var side := [Vector2(0.8, 0.0), Vector2(0.95, 0.06), Vector2(1.0, 0.4), Vector2(0.985, 0.72), Vector2(0.94, 0.9), Vector2(0.84, 0.985), Vector2(0.5, 1.02)]
	var out := []
	for p: Vector2 in side:
		out.append(Vector3(x, low + p.y * h, p.x * half))
	for i in range(side.size() - 1, -1, -1):
		out.append(Vector3(x, low + side[i].y * h, -side[i].x * half))
	return out


## Anillo horizontal de la cabina: rectángulo con las esquinas redondeadas.
static func _cabin_ring(x0: float, x1: float, y: float, half: float) -> Array:
	var r := 0.16
	var out := []
	for c in [[x1 - r, half - r, 0.0], [x0 + r, half - r, 90.0], [x0 + r, r - half, 180.0], [x1 - r, r - half, 270.0]]:
		for a in [0.0, 30.0, 60.0, 90.0]:
			var g := deg_to_rad(c[2] + a)
			out.append(Vector3(c[0] + cos(g) * r, y, c[1] + sin(g) * r))
	return out


## Auto original, con el morro a +X. kind 0: sedán; 1: rural de cinco puertas.
static func _body_mesh(color: Color, kind: int) -> Mesh:
	var k := MeshKit.new()
	var back := 0.0 if kind == 0 else 0.06
	var st := [[-2.12, 0.66, 0.42, 0.66], [-2.08, 0.84 + back, 0.33, 0.76], [-1.9, 0.92 + back, 0.27, 0.83], [-1.3, 0.95 + back * 0.5, 0.24, 0.87],
		[-0.4, 0.94, 0.22, 0.885], [0.6, 0.93, 0.22, 0.88], [1.1, 0.9, 0.23, 0.87], [1.65, 0.83, 0.25, 0.84], [1.95, 0.75, 0.29, 0.77], [2.1, 0.64, 0.38, 0.66]]
	k.loft("pintura", st.map(func(s: Array) -> Array: return _section(s[0], s[1], s[2], s[3])), color)
	# Cabina: cristal, y encima el techo pintado
	var r := [[-1.72, 1.02, 0.9, 0.8], [-1.42, 0.66, 1.16, 0.74], [-1.02, 0.22, 1.42, 0.64]]
	if kind == 1:
		r = [[-2.0, 1.02, 0.92, 0.8], [-1.9, 0.66, 1.18, 0.75], [-1.72, 0.22, 1.46, 0.66]]
	k.loft("vidrio", r.map(func(s: Array) -> Array: return _cabin_ring(s[0], s[1], s[2], s[3])), Color(0.09, 0.12, 0.15), false)
	var t: Array = r[2]
	k.loft("pintura", [_cabin_ring(t[0] - 0.03, t[1] + 0.05, t[2] - 0.03, t[3] + 0.015), _cabin_ring(t[0], t[1], t[2] + 0.02, t[3]),
		_cabin_ring(t[0] + 0.12, t[1] - 0.12, t[2] + 0.055, t[3] - 0.14)], color)
	for s in [-1.0, 1.0]:
		# Parantes
		var pil := [[r[0][1] - 0.1, r[1][1] - 0.1, t[1] - 0.06], [r[0][0] + 0.1, r[1][0] + 0.1, t[0] + 0.06]]
		for p in pil:
			for i in 2:
				k.tube("pintura", Vector3(p[i], r[i][2], s * (r[i][3] - 0.035)), Vector3(p[i + 1], r[i + 1][2], s * (r[i + 1][3] - 0.035)), 0.035, 0.035, color, 6, false)
		for x in [-0.38, -1.12] if kind == 1 else [-0.38]:
			for i in 2:
				k.tube("goma", Vector3(x, r[i][2], s * (r[i][3] - 0.012)), Vector3(x, r[i + 1][2], s * (r[i + 1][3] - 0.012)), 0.03, 0.03, Color(0.06, 0.06, 0.07), 6, false)
		# Pasarruedas, zócalo, juntas de puertas, manijas y espejos
		for x in [-1.3, 1.3]:
			k.lathe("goma", [[0.4, 0.0], [0.385, 0.045], [0.35, 0.045], [0.35, 0.03], [0.0, 0.03]], Vector3(x, WHEEL_R + 0.02, s * 0.84), Vector3(0, 0, s), Color(0.05, 0.05, 0.055), 24)
		k.box("goma", Vector3(1.75, 0.1, 0.05), Vector3(0, 0.29, s * 0.865), Color(0.08, 0.08, 0.09))
		for x in [-0.95, -0.38, 0.62]:
			k.box("goma", Vector3(0.012, 0.5, 0.012), Vector3(x, 0.62, s * 0.878), Color(0.05, 0.05, 0.05))
		for x in [-0.78, 0.0 - 0.2]:
			k.box("metal", Vector3(0.16, 0.025, 0.03), Vector3(x, 0.8, s * 0.88), Color(0.8, 0.81, 0.83))
		k.box("pintura", Vector3(0.1, 0.12, 0.18), Vector3(0.62, 0.99, s * 0.9), color)
		# Faros, luces traseras y paragolpes
		k.lathe("luz", [[0.1, 0.0], [0.085, 0.03], [0.0, 0.045]], Vector3(2.0, 0.63, s * 0.54), Vector3(0.96, 0.1, s * 0.25).normalized(), Color(1.0, 0.98, 0.9), 14)
		k.lathe("metal", [[0.13, -0.03], [0.125, 0.015], [0.1, 0.015]], Vector3(2.0, 0.63, s * 0.54), Vector3(0.96, 0.1, s * 0.25).normalized(), Color(0.8, 0.81, 0.83), 14)
		k.box("pintura", Vector3(0.05, 0.13, 0.3), Vector3(-2.09, 0.74, s * 0.54), Color(0.72, 0.06, 0.05))
		k.box("luz", Vector3(0.052, 0.045, 0.24), Vector3(-2.092, 0.74, s * 0.54), Color(0.95, 0.22, 0.16))
	k.box("goma", Vector3(0.06, 0.13, 0.72), Vector3(2.08, 0.55, 0), Color(0.07, 0.07, 0.08))
	for i in 3:
		k.box("metal", Vector3(0.07, 0.014, 0.7), Vector3(2.085, 0.51 + i * 0.04, 0), Color(0.75, 0.76, 0.78))
	k.box("metal", Vector3(0.1, 0.09, 1.36), Vector3(2.09, 0.42, 0), Color(0.62, 0.63, 0.65))
	k.box("metal", Vector3(0.1, 0.09, 1.36), Vector3(-2.12, 0.46, 0), Color(0.62, 0.63, 0.65))
	k.box("liso", Vector3(0.02, 0.11, 0.42), Vector3(-2.13, 0.62, 0), Color(0.92, 0.92, 0.88))
	return k.mesh()


## Las dos ruedas de un eje: goma con flanco redondeado y llanta de cinco rayos.
static func _wheel_mesh() -> Mesh:
	var k := MeshKit.new()
	var steel := Color(0.72, 0.73, 0.76)
	for s in [-1.0, 1.0]:
		var c := Vector3(0, 0, s * 0.72)
		var ax := Vector3(0, 0, s)
		k.lathe("goma", [[0.21, 0.0], [0.3, 0.0], [WHEEL_R, 0.03], [WHEEL_R, 0.16], [0.3, 0.195], [0.215, 0.19], [0.205, 0.14]], c, ax, Color(0.07, 0.07, 0.08), 26)
		k.lathe("metal", [[0.205, 0.13], [0.0, 0.13]], c, ax, Color(0.16, 0.16, 0.17), 20)
		k.lathe("metal", [[0.215, 0.18], [0.19, 0.18], [0.185, 0.13]], c, ax, steel, 26)
		k.lathe("metal", [[0.055, 0.13], [0.05, 0.19], [0.0, 0.195]], c, ax, steel, 14)
		for i in 5:
			var a := TAU * i / 5.0
			k.box("metal", Vector3(0.15, 0.045, 0.03), c + Vector3(cos(a) * 0.115, sin(a) * 0.115, s * 0.165), steel, Vector3(0, 0, a))
	return k.mesh()
