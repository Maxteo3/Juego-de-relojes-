extends RefCounted
## Luz de estudio para el banco: entorno propio de su cámara, con pantallas de luz que se reflejan en
## el metal y el cristal, y exposición baja para que las esferas claras no se quemen.
## El cielo se dibuja una sola vez, así que no cuesta nada por cuadro.

static var _env: Environment


static func environment() -> Environment:
	if _env == null:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/fx/studio_sky.gdshader")
		var s := Sky.new()
		s.sky_material = m
		s.radiance_size = Sky.RADIANCE_SIZE_128
		s.process_mode = Sky.PROCESS_MODE_QUALITY
		_env = Environment.new()
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.07, 0.06, 0.05)
		_env.sky = s
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(1.0, 0.94, 0.88)
		_env.ambient_light_energy = 0.55
		_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_env.tonemap_exposure = 0.5
		_env.tonemap_white = 3.0
	return _env


## `target`: el reloj, en coordenadas del banco. La lámpara se vuelve a apuntar porque look_at() pide
## coordenadas globales, y en la tienda el banco está a 200 m del origen: alumbraba para otro lado.
## La sonda sobra: en este renderizador no captura los objetos y tapa el reflejo del cielo.
static func apply(bench: Node3D, probe: ReflectionProbe, lamp: SpotLight3D, target: Vector3) -> void:
	probe.visible = false
	lamp.look_at(bench.to_global(target), Vector3.FORWARD)
	lamp.light_energy = 0.5
	bench.cam.camera.environment = environment()
