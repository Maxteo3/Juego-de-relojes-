extends Node3D
## Lo que hay en la oficina (ordenador, caja fuerte, archivador) y en el almacén (estanterías), y sus
## puertas, clausuradas hasta que se compran (GameState.rooms).
## El origen está en la pared del fondo del salón: al ampliar la tienda se corre todo junto.

const Shell = preload("res://scripts/world/store_shell.gd")
const Door = preload("res://scripts/world/swing_door.gd")
const RackScript = preload("res://scripts/world/rack.gd")
const SafeScript = preload("res://scripts/world/safe.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Sites = preload("res://scripts/core/brand_sites.gd")
const WALL := -4.9  ## la pared del fondo de las habitaciones
const DESK_SIZE := Vector2(1.2, 0.8)
const DESK := Vector3(3.0, 0, WALL + 0.45)
const SAFE_X := 1.15
const RACK_X := [-4.93, -3.0, -1.07]
const CABINET := Vector3(5.55, 0, WALL + 0.33)

var racks: Array = []
var doors := {}  ## id de la instalación -> su puerta
var safe
var _name: Label3D  ## en la licencia enmarcada


func setup(store, player: Node3D) -> void:
	var a := Door.new()
	a.position = Vector3(Shell.STORE_DOOR_X, 0, 0)
	add_child(a)
	doors["storage"] = a
	a.setup(player, Shell.DOOR, -1.0, "ALMACÉN", Color(0.4, 0.47, 0.53))
	var o := Door.new()
	o.position = Vector3(Shell.OFFICE_DOOR_X, 0, 0)
	add_child(o)
	doors["office"] = o
	o.setup(player, Shell.DOOR, 1.0, "OFICINA", Color(0.42, 0.26, 0.17))
	for i in RACK_X.size():
		var r := RackScript.new()
		r.position = Vector3(RACK_X[i], 0, WALL + RackScript.SIZE.z / 2.0 + 0.02)
		add_child(r)
		r.setup(store, i * RackScript.SLOTS)
		racks.append(r)
	safe = SafeScript.new()
	add_child(safe)
	safe.sync_level()
	safe.position = Vector3(SAFE_X, 0, WALL + 0.05)
	_decor()
	for id: String in doors:
		if not GameState.has_room(id):
			var room := Furn.get_room(id)
			doors[id].lock(int(room["level"]), _locked_prompt.bind(room), func() -> void: store.open_room_offer(id))


func _locked_prompt(room: Dictionary) -> String:
	if GameState.level() < int(room["level"]):
		return "E: %s · En clausura hasta el nivel %d" % [room["name"], room["level"]]
	return "E: Desbloquear · %s" % room["name"]


func _decor() -> void:
	var k := ShapeKit.new()
	# Alfombra con ribete.
	k.rbox("alfombra", Vector3(2.5, 0.012, 1.5), Vector3(2.9, 0.012, -2.75), Color(0.42, 0.13, 0.16), 0.003)
	k.rbox("liso", Vector3(2.62, 0.008, 1.62), Vector3(2.9, 0.01, -2.75), Color(0.8, 0.66, 0.4), 0.002)
	# Archivador.
	var c := CABINET
	var green := Color(0.27, 0.36, 0.33)
	k.rbox("pintura", Vector3(0.5, 1.3, 0.56), c + Vector3(0, 0.65, 0), green, 0.01)
	for i in 4:
		var y := 0.18 + 0.31 * i
		k.rbox("pintura", Vector3(0.45, 0.285, 0.015), c + Vector3(0, y, 0.283), green.lightened(0.08), 0.004)
		k.rod("metal", [c + Vector3(-0.07, y, 0.29), c + Vector3(-0.065, y, 0.315), c + Vector3(0.065, y, 0.315), c + Vector3(0.07, y, 0.29)], 0.006, Color(0.85, 0.7, 0.4), 8)
		k.rbox("liso", Vector3(0.12, 0.045, 0.004), c + Vector3(0, y + 0.08, 0.292), Color(0.95, 0.93, 0.86), 0.001)
	# Silla para las visitas, a un lado.
	var s := Vector3(5.35, 0, -3.1)
	k.rbox("cuero", Vector3(0.46, 0.08, 0.46), s + Vector3(0, 0.45, 0), Color(0.45, 0.4, 0.38), 0.02)
	k.rbox("cuero", Vector3(0.07, 0.46, 0.44), s + Vector3(0.22, 0.78, 0), Color(0.45, 0.4, 0.38), 0.02)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.rod("madera", [s + Vector3(x * 0.19, 0.42, z * 0.19), s + Vector3(x * 0.21, 0.0, z * 0.21)], 0.02, Color(0.4, 0.25, 0.16), 8, 0.013)
	# Cuadros: la licencia del local y una esfera.
	for f in [[Vector3(3.0, 2.05, WALL), Vector2(0.62, 0.46)], [Vector3(4.2, 1.95, WALL), Vector2(0.5, 0.62)]]:
		k.rbox("madera", Vector3(f[1].x + 0.08, f[1].y + 0.08, 0.025), f[0] + Vector3(0, 0, 0.013), Color(0.42, 0.26, 0.16), 0.006)
		k.rbox("liso", Vector3(f[1].x, f[1].y, 0.006), f[0] + Vector3(0, 0, 0.027), Color(0.96, 0.94, 0.87), 0.001)
	var d := Vector3(4.2, 1.98, WALL + 0.032)
	k.turn("metal", [[0.17, 0.0], [0.175, 0.006], [0.16, 0.008], [0.158, 0.003], [0.0, 0.003]], d, Vector3.BACK, Color(0.82, 0.66, 0.36), 40)
	for i in 12:
		var v := Vector3(sin(TAU * i / 12.0), cos(TAU * i / 12.0), 0)
		k.rbox("liso", Vector3(0.008, 0.028, 0.004), d + v * 0.128 + Vector3(0, 0, 0.006), Color(0.12, 0.12, 0.14), 0.0, Vector3(0, 0, -TAU * i / 12.0))
	# Zona marcada en el suelo del almacén, para dejar cajas sueltas.
	for e in [[Vector3(2.6, 0.004, 0.06), Vector3(-1.6, 0.009, -0.5)], [Vector3(2.6, 0.004, 0.06), Vector3(-1.6, 0.009, -2.3)],
			[Vector3(0.06, 0.004, 1.86), Vector3(-2.9, 0.009, -1.4)], [Vector3(0.06, 0.004, 1.86), Vector3(-0.3, 0.009, -1.4)]]:
		k.box("liso", e[0], e[1], Color(0.95, 0.75, 0.12))
	k.build(self)
	_text("LICENCIA COMERCIAL", Vector3(3.0, 2.19, WALL + 0.032), 0.036)
	_name = _text("", Vector3(3.0, 2.06, WALL + 0.032), 0.05)
	_show_name()
	GameState.design_changed.connect(_show_name)
	_text("Relojería autorizada", Vector3(3.0, 1.93, WALL + 0.032), 0.03)


func _show_name() -> void:
	_name.text = GameState.store_name


func _text(text: String, at: Vector3, h: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Sites.font("clasica", true)
	l.font_size = 64
	l.pixel_size = h / 64.0
	l.outline_size = 0
	l.modulate = Color(0.2, 0.17, 0.14)
	l.double_sided = false
	l.position = at
	add_child(l)
	return l


## Lo pone detrás del salón; hasta que se compra la ampliación que lo trae, no existe.
func sync_expansion() -> void:
	position.z = Shell.back_z(GameState.expansion)
	visible = Shell.has_rooms(GameState.expansion)
	process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED  # (así tampoco se choca)


## ¿Está `p` donde giran las hojas de las puertas?
func in_doorway(p: Vector3) -> bool:
	return visible and _doorways().any(func(r): return r.grow(0.2).has_point(Vector2(p.x, p.z)))


## Lo que estorba el paso, en el plano XZ de la tienda.
func obstacles() -> Array:
	if not visible:
		return []
	var s: Vector3 = safe.size()
	var out: Array = [_rect(DESK, DESK_SIZE), _rect(CABINET, Vector2(0.5, 0.56)),
		Rect2(SAFE_X - s.x / 2.0, position.z + WALL, s.x, s.z + 0.05)]
	for r in racks:
		out.append(_rect(r.position, Vector2(RackScript.SIZE.x, RackScript.SIZE.z)))
	for d in doors.values():
		if d.locked:
			out.append(_rect(d.position, Vector2(Shell.DOOR.x, 0.2)))
	return out


## Donde no se pueden poner muebles: lo anterior con sitio delante, y las puertas por los dos lados.
func reserved() -> Array:
	if not visible:
		return []
	return _doorways() + [Rect2(0.1, position.z + WALL, 5.8, 1.6), Rect2(-5.9, position.z + WALL, 5.8, 1.5)]


func _doorways() -> Array:
	return [Shell.STORE_DOOR_X, Shell.OFFICE_DOOR_X].map(func(x): return Rect2(x - 0.6, position.z - 1.3, 1.2, 2.6))


func _rect(at: Vector3, s: Vector2) -> Rect2:
	return Rect2(at.x - s.x / 2.0, position.z + at.z - s.y / 2.0, s.x, s.y)
