extends "res://scripts/world/usable.gd"
## La caja fuerte de la oficina: guarda los relojes usados que compraste. Crece con cada mejora
## (GameState.safe_def()). Al abrirla se ven dentro. Origen: suelo, contra la pared; frente a +Z.

const Geo = preload("res://scripts/world/geo.gd")
const WALL := 0.05
const GOLD := Color(0.86, 0.68, 0.34)
const STEEL := Color(0.76, 0.78, 0.81)

var slots: Array = []  ## centro de cada hueco (en la caja fuerte)
var watches: Array = []  ## lo que se ve dentro, por hueco
var _def: Dictionary = {}
var _body: Node3D
var _hinge: Node3D
var _wheel: Node3D
var _inside: Node3D
var _light: OmniLight3D
var _shape: CollisionShape3D
var _tw: Tween


func size() -> Vector3:
	var s: Array = GameState.safe_def()["size"]
	return Vector3(s[0], s[1], s[2])


## Vuelve a construirla si cambió de nivel.
func sync_level() -> void:
	if _def == GameState.safe_def():
		return
	_def = GameState.safe_def()
	if _body:
		_body.queue_free()
		_shape.queue_free()
	if _tw:
		_tw.kill()
	_body = Node3D.new()
	add_child(_body)
	var s := size()
	var legs: float = _def["stand"]
	_shape = Geo.box_shape(self, s + Vector3(0, legs, 0), Vector3(0, (s.y + legs) / 2.0, s.z / 2.0))
	var color: Color = _def["color"]
	var k := ShapeKit.new()
	if legs > 0.0:  # la pequeña va sobre un mueble bajo
		k.rbox("madera", Vector3(s.x + 0.08, legs, s.z), Vector3(0, legs / 2.0, s.z / 2.0), Color(0.45, 0.28, 0.18), 0.008)
	k.xf = Transform3D(Basis.IDENTITY, Vector3(0, legs, 0))
	for x: float in [-1.0, 1.0]:
		k.rbox("pintura", Vector3(WALL, s.y, s.z), Vector3(x * (s.x - WALL) / 2.0, s.y / 2.0, s.z / 2.0), color, 0.006)
	for y: float in [WALL / 2.0, s.y - WALL / 2.0]:
		k.rbox("pintura", Vector3(s.x, WALL, s.z), Vector3(0, y, s.z / 2.0), color, 0.006)
	k.rbox("pintura", Vector3(s.x, s.y, 0.03), Vector3(0, s.y / 2.0, 0.015), color, 0.004)
	# Dentro: terciopelo y estantes con su filo de luz.
	var velvet: Color = _def["velvet"]
	k.box("goma", Vector3(s.x - WALL * 2.0, s.y - WALL * 2.0, 0.004), Vector3(0, s.y / 2.0, 0.034), velvet)
	for x: float in [-1.0, 1.0]:
		k.box("goma", Vector3(0.004, s.y - WALL * 2.0, s.z - 0.1), Vector3(x * (s.x / 2.0 - WALL - 0.002), s.y / 2.0, s.z / 2.0 - 0.02), velvet)
	slots = []
	var cols: int = _def["cols"]
	var rows: int = int(_def["slots"]) / cols
	var gap := (s.y - WALL * 2.0) / rows
	var w := (s.x - WALL * 2.0) / cols
	for r in rows:  # de arriba abajo
		var y := s.y - WALL - gap * (r + 1)
		k.rbox("goma", Vector3(s.x - WALL * 2.0, 0.014, s.z - 0.17), Vector3(0, y + 0.007, (s.z - 0.17) / 2.0 + 0.03), velvet.lightened(0.08), 0.002)
		k.rbox("metal", Vector3(s.x - WALL * 2.0, 0.018, 0.008), Vector3(0, y + 0.007, s.z - 0.136), GOLD, 0.002)
		k.box("luz", Vector3(s.x - WALL * 2.0 - 0.04, 0.004, 0.012), Vector3(0, y + gap - 0.006, s.z - 0.16), Color(1.0, 0.95, 0.84))
		for c in cols:
			slots.append(Vector3((c - (cols - 1) / 2.0) * w, legs + y + 0.014, s.z - 0.25))
	k.xf = Transform3D.IDENTITY
	k.build(_body)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, legs + s.y * 0.6, s.z + 0.45)
	_light.omni_range = 1.7
	_light.light_energy = 0.0
	_body.add_child(_light)
	_inside = Node3D.new()
	_body.add_child(_inside)
	watches = []
	_door(s, legs, color)


func _door(s: Vector3, legs: float, color: Color) -> void:
	_hinge = Node3D.new()
	_hinge.position = Vector3(-s.x / 2.0, legs, s.z)
	_body.add_child(_hinge)
	var k := ShapeKit.new()
	var c := Vector3(s.x / 2.0, s.y / 2.0, 0.035)
	var trim: Color = GOLD if _def["gold"] else STEEL
	k.rbox("pintura", Vector3(s.x - 0.006, s.y - 0.006, 0.07), c, color.lightened(0.04), 0.01)
	k.rbox("pintura", Vector3(s.x - 0.14, s.y - 0.14, 0.012), c + Vector3(0, 0, 0.036), color.lightened(0.1), 0.005)
	k.rbox("goma", Vector3(s.x - 0.12, s.y - 0.12, 0.05), c - Vector3(0, 0, 0.055), Color(0.2, 0.2, 0.22), 0.005)
	for y: float in [-0.32, 0.0, 0.32]:  # pasadores
		k.turn("metal", [[0.014, 0.0], [0.014, 0.05], [0.011, 0.054], [0.0, 0.054]], c + Vector3(s.x / 2.0 - 0.075, y * s.y, -0.055), Vector3.RIGHT, STEEL, 14)
	for y: float in [0.16, 0.84]:  # bisagras
		k.turn("metal", [[0.0, 0.0], [0.016, 0.0], [0.016, 0.1], [0.0, 0.1]], Vector3(0.0, y * s.y - 0.05, 0.075), Vector3.UP, trim, 14)
	# Dial numerado.
	var dial := c + Vector3(0, minf(0.17, s.y * 0.2), 0.042)
	k.turn("metal", [[0.055, 0.0], [0.055, 0.006], [0.044, 0.01], [0.04, 0.028], [0.0, 0.03]], dial, Vector3.BACK, trim, 32)
	k.knurl("metal", 0.024, 0.016, dial + Vector3(0, 0, 0.03), Vector3.BACK, Color(0.15, 0.15, 0.17), 24)
	for i in 20:
		var a := TAU * i / 20.0
		k.box("liso", Vector3(0.002, 0.007 if i % 5 else 0.011, 0.002), dial + Vector3(sin(a) * 0.049, cos(a) * 0.049, 0.0085), Color(0.1, 0.1, 0.12), Vector3(0, 0, -a))
	if _def["gold"]:
		for e in [[Vector3(s.x - 0.1, 0.008, 0.006), s.y / 2.0 - 0.055], [Vector3(s.x - 0.1, 0.008, 0.006), -s.y / 2.0 + 0.055]]:
			k.rbox("metal", e[0], c + Vector3(0, e[1], 0.038), GOLD, 0.002)
		for x: float in [-1.0, 1.0]:
			k.rbox("metal", Vector3(0.008, s.y - 0.1, 0.006), c + Vector3(x * (s.x / 2.0 - 0.055), 0, 0.038), GOLD, 0.002)
	k.build(_hinge)
	# Volante de radios.
	_wheel = Node3D.new()
	_wheel.position = c + Vector3(0, -minf(0.1, s.y * 0.13), 0.042)
	_hinge.add_child(_wheel)
	var v := ShapeKit.new()
	var r: float = 0.07 + 0.03 * s.y
	v.turn("metal", [[0.022, 0.0], [0.022, 0.04], [0.016, 0.05], [0.0, 0.052]], Vector3.ZERO, Vector3.BACK, trim, 24)
	for i in 5:
		var d := Vector3(sin(TAU * i / 5.0), cos(TAU * i / 5.0), 0)
		v.rod("metal", [d * 0.015 + Vector3(0, 0, 0.032), d * r + Vector3(0, 0, 0.04)], 0.007, trim, 10)
		v.turn("metal", [[0.0, -0.013], [0.009, -0.009], [0.013, 0.0], [0.009, 0.009], [0.0, 0.013]], d * r + Vector3(0, 0, 0.04), d, trim, 14)
	v.build(_wheel)


func get_prompt(player) -> String:
	if player.held_watch:
		return "E: Guardar"
	return "" if player.held_box else "E: Abrir la caja fuerte · %d de %d" % [list().size(), GameState.safe_def()["slots"]]


func list() -> Array:
	return GameState.safe_watches()


func title() -> String:
	return "%s · %d de %d" % [_def["name"], list().size(), _def["slots"]]


## Desde dónde se mira: [ojo, a dónde, campo de visión].
func view() -> Array:
	var s := size()
	var mid: float = _def["stand"] + s.y / 2.0
	var far := maxf(s.y * 1.25, s.x * 1.35) + 0.35
	var side := far * 0.3  # sitio para el panel
	return [Vector3(side, mid + 0.18, s.z + far), Vector3(side, mid, s.z), 48.0]


## Zona que se pulsa del hueco `i`.
func click_xf(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI / 2.0), slots[i] + Vector3(0, 0.05, 0.03))


## Pone en los estantes los relojes `list` (los que no quepan no se ven, pero están en la lista).
func fill(list: Array) -> void:
	for n in _inside.get_children():
		_inside.remove_child(n)
		n.queue_free()
	watches = list.slice(0, slots.size())
	for i in watches.size():
		var m := WatchDisplay.create(watches[i].model_key(), true)
		if m == null:
			m = Node3D.new()
			Geo.watch_model(m, watches[i].case_color(), watches[i].model_key(), true)
		else:
			m.add_child(WatchDisplay.cushion())
		m.position = slots[i] + Vector3(0, 0.02, 0)
		m.rotation.x = deg_to_rad(32.0)  # la esfera, hacia quien mira
		m.scale = Vector3.ONE * 1.35
		_inside.add_child(m)


func swing(open: bool) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	if open:
		_tw.tween_property(_wheel, "rotation:z", -TAU * 0.6, 0.35).set_trans(Tween.TRANS_SINE)
		_tw.tween_property(_light, "light_energy", 0.9, 0.2)
		_tw.parallel().tween_property(_hinge, "rotation:y", deg_to_rad(-98.0), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_tw.tween_property(_hinge, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tw.tween_property(_light, "light_energy", 0.0, 0.05)
		_tw.tween_property(_wheel, "rotation:z", 0.0, 0.25)
		_tw.tween_callback(fill.bind([]))
