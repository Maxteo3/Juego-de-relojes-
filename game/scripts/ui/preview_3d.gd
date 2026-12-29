extends SubViewportContainer
## Vista 3D de un reloj, un mueble o un equipo para las tiendas. Con `spin`, gira despacio.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const FurnitureScript = preload("res://scripts/world/furniture.gd")
const AuthStation = preload("res://scripts/world/auth_station.gd")
const EquipmentModels = preload("res://scripts/world/equipment_models.gd")

var spin := false
var _swing := false  ## los relojes se balancean para no enseñar siempre la tapa
var _t := 0.0
var _view: SubViewport
var _pivot: Node3D
var _cam: Camera3D


func setup(min_size: Vector2) -> void:
	custom_minimum_size = min_size
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.sky = sky
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	_view.add_child(sun)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 30
	_cam.near = 0.01
	_view.add_child(_cam)


func show_watch(id: String) -> void:
	_swing = true
	var holder := Node3D.new()
	var w := WatchDisplay.create(id)
	if w:
		w.rotation_degrees.x = 62  # la esfera hacia la cámara
		holder.add_child(w)
	_show(holder, 0.75)


func show_furniture(id: String) -> void:
	_swing = false
	_show(furniture_node(id), 0.85 if id == "auth_station" else 0.92, true)


## El mueble `id`, solo para verlo (no cuenta como mueble de la tienda).
static func furniture_node(id: String) -> Node3D:
	var def := Furn.get_def(id)
	var node: Node3D = null
	if id == "register2":
		node = ModelLibrary.instance("mostrador_caja", Furn.size_of(def), true)
	elif id != "auth_station":
		node = ModelLibrary.instance("mueble_" + id, Furn.size_of(def), id != "plant")
	if node == null:
		var f = AuthStation.new() if id == "auth_station" else FurnitureScript.new()
		f.setup(def, 0)
		f.remove_from_group("furniture")
		f.remove_from_group("navmesh")
		node = f
	return node


func show_equipment(id: String) -> void:
	_swing = false
	_show(EquipmentModels.build(id), 0.8, true)


func _show(node: Node3D, zoom: float, stand := false) -> void:
	for c in _pivot.get_children():
		_pivot.remove_child(c)
		c.queue_free()
	_pivot.add_child(node)
	var box := ModelLibrary.bounds(node, Transform3D.IDENTITY)
	node.position -= box.get_center()
	if stand:
		_add_stand(box)
		if box.size.y > maxf(box.size.x, box.size.z) * 1.5:
			zoom *= 1.16  # los altos necesitan sitio para la tarima
	_pivot.rotation.y = 0.0 if _swing else deg_to_rad(25)
	_t = 0.0
	var radius := maxf(box.size.length() / 2.0, 0.01)
	var dist := radius / sin(deg_to_rad(_cam.fov / 2.0)) * zoom
	var aim := Vector3(0, -radius * 0.16 if stand else 0.0, 0)  # sitio para la tarima
	_cam.look_at_from_position(aim + Vector3(0, 0.25, 1).normalized() * dist, aim)


## Tarima redonda de madera para que el mueble no flote en el vacío.
func _add_stand(box: AABB) -> void:
	var k := MeshKit.new()
	var r := Vector2(box.size.x, box.size.z).length() / 2.0 * 1.08
	var h := minf(0.04, r * 0.07)
	k.lathe("tablas", [[r, -h], [r, 0.0], [0.0, 0.0]], Vector3(0, -box.size.y / 2.0, 0), Vector3.UP, Color(0.86, 0.68, 0.5), 48)
	k.lathe("metal", [[r + h * 0.3, -h], [r + h * 0.3, -h * 0.3], [r, -h * 0.3]], Vector3(0, -box.size.y / 2.0, 0), Vector3.UP, Color(0.85, 0.66, 0.3), 48)
	k.build(_pivot)


func _process(delta: float) -> void:
	if spin and is_visible_in_tree():
		_t += delta
		if _swing:
			_pivot.rotation.y = sin(_t * 1.2) * 0.6
		else:
			_pivot.rotate_y(delta * 0.7)


## Una persona. `bust`: solo de los hombros para arriba (foto de perfil); si no, de cuerpo entero.
func show_person(look: Dictionary, bust := false) -> PersonRig:
	_swing = false
	for c in _pivot.get_children():
		_pivot.remove_child(c)
		c.queue_free()
	var rig := StaffLook.create(look)
	if rig == null:
		return null
	_pivot.add_child(rig)
	var h: float = rig.height() * rig.scale.y
	_pivot.rotation.y = deg_to_rad(-12 if bust else 12)
	if bust:
		_cam.fov = 22
		_cam.look_at_from_position(Vector3(0, h * 0.895, 1.55), Vector3(0, h * 0.875, 0))
	else:
		_cam.fov = 24
		_cam.look_at_from_position(Vector3(0, h * 0.62, 4.4), Vector3(0, h * 0.5, 0))
	return rig
