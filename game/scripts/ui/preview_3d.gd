extends SubViewportContainer
## Vista 3D de un reloj o un mueble para las tiendas. Con `spin`, gira despacio.

const Furn = preload("res://scripts/core/furniture_catalog.gd")
const FurnitureScript = preload("res://scripts/world/furniture.gd")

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
	var def := Furn.get_def(id)
	var node: Node3D = ModelLibrary.instance("mueble_" + id, Furn.size_of(def), id != "plant")
	if node == null:
		var f := FurnitureScript.new()
		f.setup(def, 0)
		f.remove_from_group("furniture")  # es solo un dibujo, no está en la tienda
		f.remove_from_group("navmesh")
		node = f
	_show(node, 1.0)


func _show(node: Node3D, zoom: float) -> void:
	for c in _pivot.get_children():
		_pivot.remove_child(c)
		c.queue_free()
	_pivot.add_child(node)
	var box := ModelLibrary.bounds(node, Transform3D.IDENTITY)
	node.position -= box.get_center()
	_pivot.rotation.y = 0.0 if _swing else deg_to_rad(25)
	_t = 0.0
	var radius := maxf(box.size.length() / 2.0, 0.01)
	var dist := radius / sin(deg_to_rad(_cam.fov / 2.0)) * zoom
	_cam.position = Vector3(0, 0.25, 1).normalized() * dist
	_cam.look_at_from_position(_cam.position, Vector3.ZERO)


func _process(delta: float) -> void:
	if spin and is_visible_in_tree():
		_t += delta
		if _swing:
			_pivot.rotation.y = sin(_t * 1.2) * 0.6
		else:
			_pivot.rotate_y(delta * 0.7)
