extends SubViewportContainer
## Maqueta del local para la pantalla "Remodelar": se ve cómo queda antes de pagar.

const Shell = preload("res://scripts/world/store_shell.gd")
const Geo = preload("res://scripts/world/geo.gd")

var outside := false
var _view: SubViewport
var _cam: Camera3D
var _shell: Node3D
var _shown := []


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.sky = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	_view.add_child(sun)
	_cam = Camera3D.new()
	_view.add_child(_cam)
	Geo.box_mesh(_view, Vector3(40, 0.1, 14), Vector3(0, -0.05, 12), Color(0.72, 0.71, 0.68))
	# Un par de muebles para hacerse una idea del tamaño.
	for f in [["mueble_case_medium", Vector3(2.0, 0.7, 0.8), Vector3(-1.2, 0, -3.9)], ["mueble_plant", Vector3(0.5, 1.3, 0.5), Vector3(-5.2, 0, -4.3)], ["mueble_sofa", Vector3(1.7, 0.85, 0.8), Vector3(-5.2, 0, -0.6)]]:
		var m := ModelLibrary.instance(f[0], f[1], f[0] != "mueble_plant")
		if m:
			_view.add_child(m)
			m.position += f[2]
			if f[0] == "mueble_sofa":
				m.rotation.y = PI / 2


func show_design(design: Dictionary, store_name: String, from_outside: bool) -> void:
	outside = from_outside
	if outside:
		_cam.fov = 38
		_cam.look_at_from_position(Vector3(2.6, 1.9, 14.6), Vector3(0, 2.15, 5))
	else:
		_cam.fov = 62
		_cam.look_at_from_position(Vector3(4.3, 1.9, 3.9), Vector3(-1.7, 0.95, -3.2))
	var now := [design.duplicate(), store_name]
	if now == _shown:
		return
	_shown = now
	if _shell:
		_shell.free()
	_shell = Shell.build(_view, 0, design, store_name)
	for n in _shell.get_children():  # es una maqueta: no cuenta como pared de la tienda
		n.remove_from_group("navmesh")
