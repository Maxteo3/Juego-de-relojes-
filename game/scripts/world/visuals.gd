extends Node3D
## Aspecto general: luz según la hora, clima, color, bloom, oclusión, haces de luz, reflejos y
## desenfoque. Cada cosa se enciende según core/graphics.gd.
## Son aproximaciones baratas los haces de luz (mallas) y las sombras de contacto (manchas).

const Graphics = preload("res://scripts/core/graphics.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Shell = preload("res://scripts/world/store_shell.gd")
const Hood = preload("res://scripts/world/neighborhood.gd")
const Weather = preload("res://scripts/world/weather.gd")
const GROUND := preload("res://scripts/fx/ground.gdshader")
const MAX_SPOTS := 96
const TUFTS := 1100
const INDOOR := 0.5  ## luz ambiente dentro del local
const MIRROR_SCALE := 0.4  ## tamaño del reflejo respecto a la ventana
## hora: [sol, color del sol, luz ambiente, color ambiente, cielo arriba, horizonte]
const DAY := [
	[9.0, 0.8, Color(1, 1, 1), 0.55, Color(0.9, 0.9, 1.0), Color(0.385, 0.454, 0.55), Color(0.646, 0.656, 0.671)],
	[16.5, 0.8, Color(1, 0.98, 0.94), 0.55, Color(0.9, 0.9, 1.0), Color(0.36, 0.44, 0.56), Color(0.68, 0.67, 0.66)],
	[19.0, 0.6, Color(1, 0.74, 0.47), 0.48, Color(0.95, 0.87, 0.9), Color(0.3, 0.35, 0.52), Color(0.9, 0.62, 0.44)],
	[21.0, 0.1, Color(0.7, 0.75, 1), 0.36, Color(0.75, 0.8, 1.0), Color(0.05, 0.07, 0.16), Color(0.24, 0.22, 0.34)],
]

var main: Node3D
var env: Environment
var sun: DirectionalLight3D
var sky: ProceduralSkyMaterial
var weather: Weather
var _noise: ImageTexture
var _spots: MultiMeshInstance3D
var _grass: MultiMeshInstance3D
var _shafts: MeshInstance3D
var _cones: MeshInstance3D
var _street_mats: Array = []
var _floor_mat: ShaderMaterial
var _street: MeshInstance3D
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _blur: ColorRect
var _last_basis := Basis.IDENTITY
var _light_key := -1
var _wet_on := false
var _day := -1
var _inside := false
var hide_neighbours := true  ## (se apaga solo para medir cuánto ahorra)


func setup(p_main: Node3D, p_env: Environment, p_sun: DirectionalLight3D, p_sky: ProceduralSkyMaterial) -> void:
	main = p_main
	env = p_env
	sun = p_sun
	sky = p_sky
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.02
	n.fractal_octaves = 3
	var im := n.get_seamless_image(128, 128)
	im.generate_mipmaps()
	_noise = ImageTexture.create_from_image(im)
	weather = Weather.new()
	add_child(weather)
	_street = main.get_node("Neighborhood/Suelo")
	_build_env()
	_build_spots()
	_build_grass()
	_build_shafts()
	_build_mirror()
	_build_blur()
	shell_changed()
	apply()
	_day = GameState.day
	weather.settle(_day, hour())
	_light(true)


func hour() -> float:
	return main.clock / 60.0


## Tras cambiar los ajustes.
func apply() -> void:
	get_viewport().msaa_3d = Graphics.msaa()
	env.adjustment_enabled = Graphics.on("color")
	env.glow_enabled = Graphics.on("glow")
	env.ssao_enabled = Graphics.on("ssao")
	_spots.visible = Graphics.on("contact")
	_grass.visible = Graphics.on("grass")
	MeshKit.set_pbr(Graphics.on("pbr"))
	weather.apply_quality()
	_materials()
	_light(true)


## El local se volvió a montar: cambian el piso y el fondo.
func shell_changed() -> void:
	var back := Shell.back_z(GameState.expansion) - Shell.ROOM_DEPTH
	weather.set_roof(back - 0.2)
	if is_inside_tree():
		_materials()


# ---------- Construcción ----------

func _build_env() -> void:
	env.tonemap_white = 3.0  # con 1 todo lo claro se quemaba
	env.tonemap_exposure = 1.3
	# El sol no hace sombras (en la GT 730 costaban un tercio de los cuadros), así que atravesaba el
	# techo y dejaba el interior quemado y plano: no ilumina las paredes de dentro.
	sun.light_cull_mask = 0xFFFFF & ~(Shell.ROOM_LAYER | Shell.HALL_LAYER)
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.1
	# Curva por canal: sombras algo frías y luces algo cálidas.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.0, 0.004, 0.016), Color(0.238, 0.25, 0.262), Color(0.765, 0.752, 0.732), Color(1.0, 0.995, 0.975)])
	var t := GradientTexture1D.new()
	t.gradient = g
	env.adjustment_color_correction = t
	env.glow_intensity = 0.5
	env.glow_strength = 0.9
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_radius = 0.5
	env.ssao_intensity = 1.6
	env.fog_light_color = Color(0.62, 0.67, 0.74)
	env.fog_sky_affect = 0.4


func _multi(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fx/%s.gdshader" % path)
	return m


func _build_spots() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	q.material = _shader_mat("contact")
	_spots = _multi(q, MAX_SPOTS)
	_spots.custom_aabb = AABB(Vector3(-80, 0, -30), Vector3(160, 1, 60))


func _build_grass() -> void:
	# Una mata: siete hojas de un triángulo.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := i * 2.4
		var at := Vector3(cos(a), 0, sin(a)) * 0.05
		var w := Vector3(cos(a + 1.2), 0, sin(a + 1.2)) * 0.012
		for v in [[at - w, 0.0], [at + w, 0.0], [at * 2.3 + Vector3(0, 0.13 + 0.05 * (i % 3), 0), 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	st.set_material(_shader_mat("grass"))
	_grass = _multi(st.commit(), TUFTS)
	_grass.name = "Pasto"
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for i in TUFTS:
		var p := Vector3.ZERO
		while true:
			p = Vector3(r.randf_range(-46.0, 46.0), 0, r.randf_range(18.5, 21.0))
			var off := absf(fposmod(p.x + 6.0, 12.0) - 6.0)  # las casas están cada 12 m
			if off > 0.85:  # deja libre el camino de cada puerta
				break
		var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.25))
		_grass.multimesh.set_instance_transform(i, Transform3D(b, p))
		_grass.multimesh.set_instance_custom_data(i, Color(r.randf(), 0, 0))


## Haces del sol por los escaparates y conos de las farolas al anochecer.
func _build_shafts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := -Basis.from_euler(Vector3(deg_to_rad(-50), deg_to_rad(30), 0)).z
	dir = Vector3(dir.x, dir.y * 0.62, dir.z).normalized()  # algo más tendido: pasa bajo el toldo
	for s in [-1.0, 1.0]:
		var hx := Shell._hole_x(s)
		for i in 7:
			var x := lerpf(hx.x + 0.15, hx.y - 0.15, i / 6.0)
			var lo := Vector3(x, Shell.HOLE_Y.x, 4.88)
			var hi := Vector3(x, Shell.HOLE_Y.y, 4.88)
			var l := (Shell.HOLE_Y.y - 0.02) / -dir.y
			_sheet(st, lo, hi, lo + dir * minf(l, (Shell.HOLE_Y.x - 0.02) / -dir.y), hi + dir * l, 0.5)
		for y in [1.1, 1.6, 2.1]:
			var a := Vector3(hx.x, y, 4.88)
			var b := Vector3(hx.y, y, 4.88)
			var l2: float = (y - 0.02) / -dir.y
			_sheet(st, a, b, a + dir * l2, b + dir * l2, 0.7)
	_shafts = _light_mesh(st, "Haces")
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-28.0, -8.0, 8.0, 28.0]:
		var top := Vector3(x, 3.42, 9.1)
		for i in 5:
			var a := PI * i / 5.0
			var d := Vector3(cos(a), 0, sin(a))
			_sheet(st, top - d * 0.16, top + d * 0.16, top - d * 1.7 + Vector3(0, -3.4, 0), top + d * 1.7 + Vector3(0, -3.4, 0), 0.8)
	_cones = _light_mesh(st, "Conos")


## Lámina de a-b (arriba) a c-d (abajo).
func _sheet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: float) -> void:
	for v in [[a, 0, 0], [b, 1, 0], [d, 1, 1], [a, 0, 0], [d, 1, 1], [c, 0, 1]]:
		st.set_color(Color(1, 1, 1, k))
		st.set_uv(Vector2(v[1], v[2]))
		st.add_vertex(v[0])


func _light_mesh(st: SurfaceTool, id: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = st.commit()
	var m := _shader_mat("shaft")
	m.set_shader_parameter("noise_tex", _noise)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.positional_shadow_atlas_size = 0
	add_child(_mirror)
	_mirror_cam = Camera3D.new()
	_mirror.add_child(_mirror_cam)
	# Sin efectos ni curva de tono: eso ya se aplica en la imagen final.
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = env.sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_mirror_cam.environment = e


func _build_blur() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0  # debajo de la interfaz
	add_child(layer)
	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur.material = _shader_mat("motion_blur")
	_blur.visible = false
	layer.add_child(_blur)


# ---------- Suelos ----------

## Cambia los materiales del piso y de la calle por los que reflejan, solo si hace falta.
func _materials() -> void:
	var planar := Graphics.on("planar")
	_floor_mat = null
	if main.shell and not main.shell.is_queued_for_deletion():
		var mi: MeshInstance3D = main.shell.get_node("Interior")
		# El piso es lo primero que dibuja store_shell.
		mi.set_surface_override_material(0, null)
		var src: StandardMaterial3D = mi.mesh.surface_get_material(0)
		if planar and src.roughness < 0.6:
			_floor_mat = _ground_mat(src)
			_floor_mat.set_shader_parameter("mirror", remap(src.roughness, 0.15, 0.55, 0.9, 0.45))
			mi.set_surface_override_material(0, _floor_mat)
	_wet_on = weather.wet > 0.0
	_street_mats.clear()
	for i in _street.mesh.get_surface_count():
		var src := _street.mesh.surface_get_material(i) as StandardMaterial3D
		var use := _wet_on and src in [MeshKit.material("baldosas"), MeshKit.material("asfalto")]
		var m: ShaderMaterial = _ground_mat(src) if use else null
		_street.set_surface_override_material(i, m)
		if m:
			m.set_shader_parameter("mirror", 1.0 if planar else 0.0)
			_street_mats.append(m)
	_wet_params()


func _ground_mat(src: StandardMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.set_shader_parameter("normal_tex", src.normal_texture)
	m.set_shader_parameter("noise_tex", _noise)
	m.set_shader_parameter("rough", src.roughness)
	m.set_shader_parameter("ripples", Graphics.on("ripples"))
	m.set_shader_parameter("mirror_tex", _mirror.get_texture())
	return m


func _wet_params() -> void:
	for m: ShaderMaterial in _street_mats:
		m.set_shader_parameter("wet", weather.wet)
		m.set_shader_parameter("rain", weather.strength)


# ---------- Cada cuadro ----------

func _process(delta: float) -> void:
	if main == null:
		return
	if GameState.day != _day:
		_day = GameState.day
		weather.settle(_day, hour())
	else:
		weather.update(delta, _day, hour())
	if (weather.wet > 0.0) != _wet_on:
		_materials()
	elif _wet_on:
		_wet_params()
	_light()
	var bench: bool = main.bench != null and main.bench.active
	sun.visible = not bench  # el banco tiene su lámpara: se ve igual a cualquier hora
	if _spots.visible and not bench:
		_place_spots()
	_hide_neighbours()
	_update_mirror(bench)
	_update_blur(delta, bench)


## Desde dentro solo se ve la calle: los locales de al lado quedan detrás de las paredes.
func _hide_neighbours() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var inside := hide_neighbours and (p.z < 4.85 and absf(p.x) < 5.9 or p.x > 100.0)  # o en el banco, que está aparte
	if inside != _inside:
		_inside = inside
		_light(true)
		for n: Node3D in get_tree().get_nodes_in_group("beside_store"):
			n.visible = not inside


## Luz de la hora. El cielo se redibuja solo cada tanto: cambiarlo cuesta.
func _light(force := false) -> void:
	var h := hour()
	var key := int(h * 6.0) * 100 + int(weather.strength * 8.0)
	if key == _light_key and not force:
		return
	_light_key = key
	var i := 0
	while i < DAY.size() - 2 and h > DAY[i + 1][0]:
		i += 1
	var a: Array = DAY[i]
	var b: Array = DAY[i + 1]
	var t := smoothstep(a[0], b[0], h)
	var rain := weather.strength
	var dusk := smoothstep(18.7, 20.3, h)
	sun.light_energy = lerpf(a[1], b[1], t) * (1.0 - 0.7 * rain)
	sun.light_color = a[2].lerp(b[2], t)
	env.ambient_light_energy = lerpf(a[3], b[3], t) * (1.0 - 0.12 * rain)
	env.ambient_light_color = a[4].lerp(b[4], t)
	if _inside:  # luz que rebota en las paredes, no la del cielo; a los muebles y la gente casi no les da el sol
		sun.light_energy *= 0.6
		env.ambient_light_energy = INDOOR
		env.ambient_light_color = Color(1.0, 0.95, 0.89)
	var grey := lerpf(1.0, 0.3, dusk)
	sky.sky_top_color = (a[5].lerp(b[5], t) as Color).lerp(Color(0.4, 0.43, 0.47) * grey, rain * 0.85)
	sky.sky_horizon_color = (a[6].lerp(b[6], t) as Color).lerp(Color(0.58, 0.61, 0.65) * grey, rain * 0.85)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.fog_enabled = rain > 0.05
	env.fog_density = 0.012 * rain
	env.fog_light_energy = grey
	var on := Graphics.on("shafts")
	_shafts.visible = on and lerpf(a[1], b[1], t) * (1.0 - 0.7 * rain) > 0.3
	_shafts.material_override.set_shader_parameter("tint", sun.light_color.lerp(Color(1, 0.86, 0.62), 0.5))
	_shafts.material_override.set_shader_parameter("power", 0.17 * smoothstep(0.3, 0.8, lerpf(a[1], b[1], t) * (1.0 - 0.7 * rain)))
	_cones.visible = on and maxf(dusk, rain * 0.5) > 0.05
	_cones.material_override.set_shader_parameter("tint", Color(1, 0.85, 0.6))
	_cones.material_override.set_shader_parameter("power", 0.55 * maxf(dusk, rain * 0.5))
	var e := _mirror_cam.environment
	e.ambient_light_color = env.ambient_light_color
	e.ambient_light_energy = env.ambient_light_energy


func _place_spots() -> void:
	var mm := _spots.multimesh
	var n := 0
	for f in main.furniture_root.get_children():
		n = _spot(mm, n, f, Vector2(f.size.x, f.size.z) / 2.0, 0.65)
	n = _spot(mm, n, main.register, Vector2(0.4, 1.1), 0.5)
	for g in ["customers", "staff"]:
		for p: Node3D in get_tree().get_nodes_in_group(g):
			n = _spot(mm, n, p, Vector2(0.13, 0.1), 0.75)
	for b: Node3D in get_tree().get_nodes_in_group("boxes"):
		if b.position.y < 0.02:
			n = _spot(mm, n, b, Vector2(0.2, 0.16), 0.45)
	for c: Array in main.get_node("Calle").cars:
		n = _spot(mm, n, c[0], Vector2(2.0, 0.8), 0.7)
	mm.visible_instance_count = n


func _spot(mm: MultiMesh, n: int, node: Node3D, half: Vector2, dark: float) -> int:
	if n >= MAX_SPOTS or not node.is_visible_in_tree():
		return n
	var p := node.global_position
	# Lo que está en el aire (un mueble cayendo) hace menos sombra.
	mm.set_instance_transform(n, Transform3D(Basis(Vector3.UP, node.global_rotation.y), Vector3(p.x, 0.02, p.z)))
	mm.set_instance_custom_data(n, Color(half.x, half.y, dark * clampf(1.0 - p.y * 2.0, 0.0, 1.0), 0))
	return n + 1


func _update_mirror(bench: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var use := cam != null and not bench and Graphics.on("planar") and (_floor_mat != null or _wet_on)
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if use else SubViewport.UPDATE_DISABLED
	if not use:
		return
	var want := Vector2i(Vector2(get_window().size) * MIRROR_SCALE).max(Vector2i(16, 16))
	if _mirror.size != want:
		_mirror.size = want
	# Cámara espejada en el suelo; la X se invierte para que siga siendo un giro, y el
	# sombreador vuelve a dar vuelta la imagen.
	var t := cam.get_camera_transform()
	var m := Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.ZERO) * t
	m.basis.x = -m.basis.x
	_mirror_cam.global_transform = m
	_mirror_cam.fov = cam.fov
	_mirror_cam.near = cam.near
	_mirror_cam.far = cam.far


func _update_blur(delta: float, bench: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var mine: bool = cam != null and cam == main.player.camera
	var v := Vector2.ZERO
	if mine and not bench and Graphics.motion_blur and not main.player.frozen:
		var f := _last_basis.inverse() * -cam.global_basis.z  # hacia dónde se movió la mirada
		var tall := deg_to_rad(cam.fov)
		var size := get_viewport().get_visible_rect().size
		v = Vector2(atan2(f.x, -f.z) / (tall * size.x / size.y), -asin(clampf(f.y, -1.0, 1.0)) / tall)
		# Obturador de medio cuadro a 60 fps, sin depender de la fluidez.
		v = (v * 0.5 * minf(1.0, 1.0 / 60.0 / maxf(delta, 0.001)) * 2.0).limit_length(0.05)
	_blur.visible = v.length() > 0.003
	if _blur.visible:
		_blur.material.set_shader_parameter("velocity", v)
	if mine:
		_last_basis = cam.global_basis
