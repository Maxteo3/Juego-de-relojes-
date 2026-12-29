extends SubViewportContainer
## La sala de subastas en 3D: la subastadora con su martillo, el reloj en el pedestal y tus rivales, que
## levantan la paleta al pujar. Solo dibuja; las reglas están en core/auction.gd.

const Auction = preload("res://scripts/core/auction.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const SPOTS := [Vector3(-1.55, 0, 0.35), Vector3(2.35, 0, 0.35), Vector3(-2.5, 0, 0.75), Vector3(3.3, 0, 0.75)]
const EYE := Vector3(0.4, 1.75, 5.4)
const AIM := Vector3(0.4, 1.2, 0.0)

var people: Array = []  ## PersonRig de cada rival
var _view: SubViewport
var _cam: Camera3D
var _stand: Node3D
var _host: PersonRig
var _gavel: Node3D
var _paddle: Node3D
var _spot: SpotLight3D
var _confetti: CPUParticles3D
var _look := AIM
var _look_goal := AIM
var _shake := 0.0
var _t := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.06, 0.04, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.93, 0.86)
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 18, 0)
	sun.light_energy = 0.65
	sun.light_color = Color(1.0, 0.92, 0.8)
	_view.add_child(sun)
	_spot = SpotLight3D.new()
	_spot.position = Vector3(0.4, 3.6, 2.2)
	_spot.spot_range = 7.0
	_spot.spot_angle = 17.0
	_spot.light_energy = 5.0
	_spot.light_color = Color(1.0, 0.95, 0.85)
	_view.add_child(_spot)
	_spot.look_at_from_position(_spot.position, Vector3(0.4, 1.0, 0.3))
	_cam = Camera3D.new()
	_cam.fov = 36
	_view.add_child(_cam)
	_cam.look_at_from_position(EYE, AIM)
	_hall()
	_paddle = _make_paddle("TÚ", Color(0.16, 0.5, 0.28))
	_cam.add_child(_paddle)
	_paddle.scale = Vector3.ONE * 1.1
	_paddle.position = Vector3(0.36, -0.95, -1.6)
	_confetti = CPUParticles3D.new()
	_confetti.emitting = false
	_confetti.one_shot = true
	_confetti.explosiveness = 0.75
	_confetti.amount = 140
	_confetti.lifetime = 2.6
	_confetti.position = Vector3(0.4, 3.2, 1.2)
	_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_confetti.emission_box_extents = Vector3(3, 0.2, 0.8)
	_confetti.direction = Vector3.UP
	_confetti.spread = 80
	_confetti.gravity = Vector3(0, -2.4, 0)
	_confetti.initial_velocity_max = 1.6
	_confetti.angular_velocity_max = 400
	_confetti.particle_flag_rotate_y = true
	var bit := QuadMesh.new()
	bit.size = Vector2(0.05, 0.08)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	bit.material = m
	_confetti.mesh = bit
	var colors := Gradient.new()
	colors.colors = PackedColorArray([Color(1, 0.8, 0.25), Color(0.95, 0.35, 0.3), Color(0.35, 0.75, 1.0), Color(0.5, 0.9, 0.5)])
	colors.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	_confetti.color_initial_ramp = colors
	_view.add_child(_confetti)


func _hall() -> void:
	var k := MeshKit.new()
	var wood := Color(0.36, 0.21, 0.14)
	var gold := Color(0.85, 0.66, 0.32)
	k.quad("espiga", [Vector3(-9, 0, -3), Vector3(9, 0, -3), Vector3(9, 0, 6), Vector3(-9, 0, 6)], Vector3.UP, Color(0.6, 0.42, 0.3))
	k.quad("paneles", [Vector3(-9, 0, -2.4), Vector3(9, 0, -2.4), Vector3(9, 5, -2.4), Vector3(-9, 5, -2.4)], Vector3.BACK, Color(0.3, 0.2, 0.19))
	for i in 34:  # telón
		var x := (i - 16.5) * 0.17 + 0.4
		k.tube("alfombra", Vector3(x, 0.0, -2.2 + 0.05 * (i % 2)), Vector3(x, 3.6, -2.2 + 0.05 * (i % 2)), 0.1, 0.1, Color(0.5, 0.07, 0.1), 10, false)
	k.box("metal", Vector3(6.4, 0.07, 0.07), Vector3(0.4, 3.1, -2.1), gold)
	k.box("tablas", Vector3(6.4, 0.2, 2.2), Vector3(0.4, 0.1, -1.2), wood)  # tarima
	k.box("metal", Vector3(6.42, 0.03, 0.03), Vector3(0.4, 0.2, -0.1), gold)
	# Pedestal del reloj.
	k.lathe("marmol", [[0.3, 0.0], [0.3, 0.05], [0.22, 0.08], [0.2, 0.78], [0.27, 0.84], [0.27, 0.88], [0.0, 0.88]], Vector3(0.4, 0, 0.45), Vector3.UP, Color(0.93, 0.92, 0.9), 40)
	k.lathe("metal", [[0.275, 0.84], [0.285, 0.86], [0.275, 0.88]], Vector3(0.4, 0, 0.45), Vector3.UP, gold, 40)
	# Atril.
	k.box("tablas", Vector3(0.75, 0.95, 0.42), Vector3(-0.55, 0.67, -0.75), wood.lightened(0.05))
	k.box("tablas", Vector3(0.85, 0.05, 0.52), Vector3(-0.55, 1.17, -0.75), wood.lightened(0.15))
	k.box("metal", Vector3(0.5, 0.5, 0.01), Vector3(-0.55, 0.68, -0.535), gold)
	k.box("tablas", Vector3(0.46, 0.46, 0.012), Vector3(-0.55, 0.68, -0.533), wood)
	k.lathe("tablas", [[0.08, 0.0], [0.08, 0.025], [0.0, 0.025]], Vector3(-0.3, 1.195, -0.65), Vector3.UP, wood.darkened(0.3), 24)
	for s: float in [-1.0, 1.0]:  # apliques
		k.lathe("luz", [[0.0, 0.0], [0.07, 0.02], [0.11, 0.2], [0.0, 0.2]], Vector3(0.4 + s * 3.7, 2.1, -2.25), Vector3.UP, Color(1.0, 0.86, 0.6), 20)
	k.build(_view)
	var sign_l := Label3D.new()
	sign_l.text = "CASA DE SUBASTAS"
	sign_l.font = load("res://scripts/core/brand_sites.gd").font("clasica", true)
	sign_l.font_size = 80
	sign_l.pixel_size = 0.0022
	sign_l.modulate = Color(0.95, 0.78, 0.42)
	sign_l.outline_size = 0
	sign_l.position = Vector3(0.4, 2.62, -2.0)
	_view.add_child(sign_l)
	_host = PersonLook.create("persona_mujer_03")
	if _host:
		_host.position = Vector3(-0.55, 0.2, -1.2)
		_view.add_child(_host)
	_gavel = Node3D.new()
	_gavel.position = Vector3(-0.12, 1.24, -0.65)
	_view.add_child(_gavel)
	var g := MeshKit.new()
	g.tube("tablas", Vector3.ZERO, Vector3(-0.26, 0.0, 0), 0.011, 0.014, wood.lightened(0.2), 10)
	g.tube("tablas", Vector3(-0.26, -0.055, 0), Vector3(-0.26, 0.055, 0), 0.035, 0.035, wood.lightened(0.1), 18)
	g.build(_gavel)
	_gavel.rotation.z = -0.5
	_stand = Node3D.new()
	_stand.position = Vector3(0.4, 0.88, 0.45)
	_view.add_child(_stand)


static func _make_paddle(text: String, color: Color) -> Node3D:
	var n := Node3D.new()
	var k := MeshKit.new()
	k.tube("tablas", Vector3(0, -0.12, 0), Vector3(0, 0.12, 0), 0.012, 0.012, Color(0.6, 0.42, 0.26), 10)
	k.lathe("liso", [[0.0, -0.008], [0.13, -0.008], [0.13, 0.008], [0.0, 0.008]], Vector3(0, 0.23, 0), Vector3.BACK, color, 32)
	k.lathe("liso", [[0.0, 0.0085], [0.11, 0.0085], [0.11, 0.0]], Vector3(0, 0.23, 0), Vector3.BACK, Color(0.97, 0.95, 0.9), 32)
	k.build(n)
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0017
	l.outline_size = 0
	l.modulate = color.darkened(0.2)
	l.position = Vector3(0, 0.23, 0.0095)
	n.add_child(l)
	return n


## Sienta a los rivales de este lote y pone el reloj en el pedestal.
func set_lot(w: WatchInstance, rivals: Array) -> void:
	for p in people:
		if p:
			p.queue_free()
	people = []
	for i in rivals.size():
		var rig := PersonLook.create(Auction.RIVALS[rivals[i]["who"]]["person"])
		people.append(rig)
		if rig == null:
			continue
		rig.position = SPOTS[i]
		rig.rotation.y = 0.55 if SPOTS[i].x < 0.4 else -0.55
		_view.add_child(rig)
		rig.look_target = _stand.position + Vector3(0, 0.2, 0)
		var pad := _make_paddle(str(rivals[i]["who"] * 11 + 12), [Color(0.7, 0.16, 0.16), Color(0.16, 0.32, 0.65), Color(0.75, 0.5, 0.1), Color(0.45, 0.2, 0.55)][i])
		pad.name = "Paleta"
		rig.hand.add_child(pad)
		pad.visible = false
	for c in _stand.get_children():
		c.queue_free()
	if w:
		var m := WatchDisplay.create(w.model_key(), true)
		if m:
			m.add_child(WatchDisplay.cushion())
			m.scale = Vector3.ONE * 5.5
			_stand.add_child(m)
			m.position.y = 1.0
			create_tween().tween_property(m, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_look_goal = AIM


func bid(who: int) -> void:
	for i in people.size():
		_raise(i, i == who)
	if who == Auction.PLAYER:
		var tw := create_tween()
		tw.tween_property(_paddle, "position:y", -0.36, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.7)
		tw.tween_property(_paddle, "position:y", -0.95, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_look_goal = AIM
	else:
		_look_goal = AIM + Vector3((SPOTS[who].x - 0.4) * 0.16, 0, 0)
	if _host:
		_host.look_target = _cam.position if who == Auction.PLAYER else SPOTS[who] + Vector3(0, 1.6, 0)


func _raise(i: int, up: bool) -> void:
	var rig = people[i]
	if rig == null:
		return
	rig.pose = PersonRig.Pose.BID if up else PersonRig.Pose.NORMAL
	rig.hand.get_node("Paleta").visible = up


func out(who: int) -> void:
	_raise(who, false)
	if people[who]:
		people[who].gesture(PersonRig.Gesture.NO, 1.4)


## Golpe de martillo; el último es más fuerte.
func hammer(final := false) -> void:
	var tw := create_tween()
	tw.tween_property(_gavel, "rotation:z", -1.0 if final else -0.75, 0.12)
	tw.tween_property(_gavel, "rotation:z", 0.0, 0.07)
	tw.tween_callback(func() -> void: _shake = 1.0 if final else 0.35)
	tw.tween_property(_gavel, "rotation:z", -0.5, 0.35).set_delay(0.15)
	if _host:
		_host.gesture(PersonRig.Gesture.NOD, 0.9)


func finish(who: int) -> void:
	hammer(true)
	_look_goal = AIM
	for i in people.size():
		_raise(i, false)
		if people[i]:
			people[i].gesture(PersonRig.Gesture.WAVE if i == who else PersonRig.Gesture.NO, 1.8)
	if who == Auction.PLAYER:
		_confetti.restart()


## Dónde queda en pantalla la cabeza del rival `i`.
func head_pos(i: int) -> Vector2:
	var h: float = people[i].height() * people[i].scale.y if people[i] else 1.7
	return _cam.unproject_position(SPOTS[i] + Vector3(0, h + 0.12, 0))


func host_pos() -> Vector2:
	return _cam.unproject_position(Vector3(-0.55, 2.0, -1.2))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_stand.rotation.y = sin(_t * 0.7) * 0.7
	_look = _look.lerp(_look_goal, 1.0 - exp(-delta * 3.0))
	_shake = maxf(0.0, _shake - delta * 2.6)
	var jolt := Vector3(sin(_t * 71.0), sin(_t * 83.0), 0) * 0.03 * _shake
	_cam.look_at_from_position(EYE + Vector3(sin(_t * 0.23) * 0.12, 0, 0) + jolt, _look + jolt)
