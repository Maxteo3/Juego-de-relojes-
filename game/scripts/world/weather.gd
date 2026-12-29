extends Node3D
## Lluvia: gotas instanciadas, suelo mojado que tarda en secarse y si hoy toca o no.

const Graphics = preload("res://scripts/core/graphics.gd")
const DROPS := [500, 1100, 1800]

var wet := 0.0        ## 0 seco, 1 empapado
var strength := 0.0   ## lluvia cayendo ahora
var forced := -1.0    ## para pruebas: fija la fuerza de la lluvia
var _drops: MultiMeshInstance3D
var _mat: ShaderMaterial


## [hora a la que empieza, hora a la que para], o vacío. Siempre igual para el mismo día.
static func plan(day: int) -> Array:
	if day < 2:
		return []
	var r := RandomNumberGenerator.new()
	r.seed = hash("clima%d" % day)
	if r.randf() > 0.3:
		return []
	var from := r.randf_range(8.0, 16.0)
	return [from, from + r.randf_range(2.5, 6.0)]


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://scripts/fx/rain.gdshader")
	var q := QuadMesh.new()
	q.material = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = DROPS[2]
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = mm
	_drops.custom_aabb = AABB(Vector3(-100, -1, -100), Vector3(200, 14, 200))
	_drops.visible = false
	add_child(_drops)


func set_roof(half: float, back: float) -> void:
	_mat.set_shader_parameter("roof", Vector4(-half, back, half, 6.3))


func apply_quality() -> void:
	_drops.multimesh.visible_instance_count = DROPS[Graphics.quality]


func update(delta: float, day: int, hour: float) -> void:
	var p := plan(day)
	var target := 1.0 if not p.is_empty() and hour >= p[0] and hour < p[1] else 0.0
	if forced >= 0.0:
		target = forced
	if not Graphics.rain:
		target = 0.0
	strength = move_toward(strength, target, delta / 6.0)
	wet = move_toward(wet, 1.0 if strength > 0.3 else 0.0, delta / (8.0 if strength > 0.3 else 30.0))
	_drops.visible = strength > 0.01
	if _drops.visible:
		_mat.set_shader_parameter("amount", strength)


## Salta directo al estado final (al cargar, al cambiar de día y en las fotos).
func settle(day: int, hour: float) -> void:
	update(1000.0, day, hour)
	update(1000.0, day, hour)
