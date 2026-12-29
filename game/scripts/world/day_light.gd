extends Node3D
## La luz según la hora de la tienda: el sol sube y baja, el cielo se pone naranja al atardecer y de noche
## hay luna, estrellas, farolas, vidrieras y ventanas encendidas.

const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Shell = preload("res://scripts/world/store_shell.gd")
## [minuto, luz del sol o la luna, su color, cielo arriba, cielo en el horizonte, color del ambiente, luz del ambiente, noche (0..1)]
const HOURS := [
	[540.0, 0.75, Color(1.0, 0.94, 0.84), Color(0.385, 0.454, 0.55), Color(0.72, 0.67, 0.64), Color(0.9, 0.9, 1.0), 0.55, 0.0],
	[660.0, 0.8, Color(1.0, 1.0, 1.0), Color(0.385, 0.454, 0.55), Color(0.646, 0.656, 0.671), Color(0.9, 0.9, 1.0), 0.55, 0.0],
	[960.0, 0.8, Color(1.0, 0.98, 0.94), Color(0.385, 0.454, 0.55), Color(0.66, 0.655, 0.66), Color(0.9, 0.9, 1.0), 0.55, 0.0],
	[1050.0, 0.75, Color(1.0, 0.84, 0.62), Color(0.35, 0.41, 0.54), Color(0.86, 0.68, 0.5), Color(0.95, 0.88, 0.86), 0.5, 0.1],
	[1110.0, 0.5, Color(1.0, 0.6, 0.34), Color(0.22, 0.25, 0.41), Color(0.9, 0.47, 0.29), Color(0.76, 0.69, 0.76), 0.43, 0.45],
	[1150.0, 0.12, Color(0.9, 0.42, 0.36), Color(0.1, 0.12, 0.25), Color(0.45, 0.25, 0.3), Color(0.52, 0.52, 0.7), 0.38, 0.85],
	[1172.0, 0.0, Color(0.6, 0.6, 0.9), Color(0.05, 0.065, 0.15), Color(0.18, 0.15, 0.24), Color(0.44, 0.47, 0.66), 0.36, 0.95],
	[1205.0, 0.14, Color(0.58, 0.68, 1.0), Color(0.022, 0.032, 0.08), Color(0.065, 0.085, 0.16), Color(0.4, 0.44, 0.64), 0.35, 1.0],
]
const SUNSET := 1172.0  ## el sol ya no está: a partir de aquí, la luna
const WARM := Color(1.0, 0.78, 0.5)
const SHOPS_X := [-29.0, -15.0, 15.0, 29.0]
const LAMPS_X := [-28.0, -8.0, 8.0, 28.0]

var time_fn: Callable = func() -> float: return 540.0
var sun: DirectionalLight3D
var night := 0.0
var _env: Environment
var _sky: ProceduralSkyMaterial
var _night_lights: Array = []  ## [luz, energía de noche]
var _shown := -1.0


func _ready() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_cover = _stars()
	_sky.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = _sky
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	sun = DirectionalLight3D.new()
	add_child(sun)
	var outdoors := 0xFFFFF & ~(Shell.HALL_LAYER | Shell.ROOM_LAYER)
	for x: float in LAMPS_X:
		_lamp(Vector3(x, 3.25, 9.1), 9.5, 2.4, outdoors)
	_lamp(Vector3(0, 2.3, 6.3), 7.5, 1.1, Shell.STREET_LAYER | 1)  # lo que sale por la vidriera
	for x: float in SHOPS_X:
		_lamp(Vector3(x, 2.2, 5.9), 6.0, 1.3, outdoors & ~Shell.STREET_LAYER)
	refresh()


func _lamp(at: Vector3, reach: float, power: float, mask: int) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.light_color = WARM
	l.light_cull_mask = mask
	add_child(l)
	_night_lights.append([l, power])


## Un cielo negro con estrellas, para sumarlo de noche.
static func _stars() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var im := Image.create_empty(2048, 1024, false, Image.FORMAT_RGB8)
	for i in 1500:
		var b := pow(rng.randf(), 3.0) * 0.85 + 0.15
		var c := Color(b, b, b).lerp(Color(b * 0.8, b * 0.9, b), rng.randf())
		var x := rng.randi() % 2046
		var y := int(acos(rng.randf_range(0.02, 1.0)) / PI * 1024.0)
		im.set_pixel(x, y, c)
		if b > 0.7:  # las grandes ocupan más
			im.set_pixel(x + 1, y, c * 0.6)
			im.set_pixel(x, y + 1, c * 0.6)
	return ImageTexture.create_from_image(im)


func _process(_delta: float) -> void:
	refresh()


## `force`: aunque no haya cambiado la hora (visuals.gd le suma el clima y la luz de dentro).
func refresh(force := false) -> void:
	var m: float = time_fn.call()
	if absf(m - _shown) < 1.0 and not force:
		return
	_shown = m
	var a: Array = HOURS[0]
	var b: Array = HOURS[-1]
	for i in HOURS.size() - 1:
		if m >= HOURS[i][0] and m <= HOURS[i + 1][0]:
			a = HOURS[i]
			b = HOURS[i + 1]
			break
		elif m < HOURS[0][0]:
			b = HOURS[0]
	var t := clampf((m - a[0]) / maxf(b[0] - a[0], 1.0), 0.0, 1.0)
	if m > HOURS[-1][0]:
		a = b
	sun.light_energy = lerpf(a[1], b[1], t)
	sun.light_color = (a[2] as Color).lerp(b[2], t)
	_sky.sky_top_color = (a[3] as Color).lerp(b[3], t)
	_sky.sky_horizon_color = (a[4] as Color).lerp(b[4], t)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_env.ambient_light_color = (a[5] as Color).lerp(b[5], t)
	_env.ambient_light_energy = lerpf(a[6], b[6], t)
	night = lerpf(a[7], b[7], t)
	_sky.ground_bottom_color = Color(0.2, 0.169, 0.133).lerp(Color(0.02, 0.02, 0.03), night)
	_sky.sky_cover_modulate = Color(1, 1, 1, 1) * smoothstep(0.7, 1.0, night)
	if m < SUNSET:  # de la derecha de la calle a la izquierda, y se pone al fondo
		var d := (m - 540.0) / (SUNSET - 540.0)
		sun.rotation_degrees = Vector3(-lerpf(4.0, 58.0, sin(PI * lerpf(0.22, 1.0, d))), lerpf(-30.0, 72.0, d), 0)
	else:
		sun.rotation_degrees = Vector3(-32.0, -28.0, 0)
	for l in _night_lights:
		l[0].visible = night > 0.3
		l[0].light_energy = l[1] * smoothstep(0.3, 0.8, night)
	# Las ventanas de los vecinos se van encendiendo.
	MeshKit.material("ventana").emission_energy_multiplier = 0.95 * smoothstep(0.35, 0.45, night)
	MeshKit.material("ventana_tarde").emission_energy_multiplier = 0.8 * smoothstep(0.8, 0.9, night)
