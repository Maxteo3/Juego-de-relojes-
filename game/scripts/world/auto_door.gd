class_name AutoDoor
extends Node3D
## Puerta automática de cristal de la entrada: dos hojas que se abren hacia los lados cuando
## el jugador o un cliente se acerca, y se cierran un momento después de que se alejan.
## Las hojas son sólidas, pero se abren antes de que nadie llegue a ellas.

const Geo = preload("res://scripts/world/geo.gd")
const RANGE := 2.3  ## a esta distancia (m) se abre
const ALU := Color(0.66, 0.68, 0.71)
const RUBBER := Color(0.07, 0.07, 0.08)
const LEAF := Vector2(1.02, 2.38)  ## ancho y alto de cada hoja

var player: Node3D
var amount := 0.0  ## 0 cerrada, 1 abierta
var _leaves: Array[Node3D] = []
var _hold := 0.0


## La puerta del hueco de la fachada (x de -1 a 1, z = 5).
func setup(p_player: Node3D) -> void:
	name = "PuertaAutomatica"
	player = p_player
	position = Vector3(0, 0, 5.16)
	for side: float in [-1.0, 1.0]:
		var leaf := AnimatableBody3D.new()
		leaf.sync_to_physics = false
		Geo.box_shape(leaf, Vector3(LEAF.x, LEAF.y, 0.05), Vector3(0, LEAF.y / 2.0, 0))
		leaf.name = "Hoja"
		add_child(leaf)
		_build_leaf(leaf, side)
		leaf.set_meta("side", side)
		_leaves.append(leaf)
	_build_header()
	_place()


## Hoja: perfil de aluminio con burletes, vidrio con banda esmerilada, zócalo y tirador de tubo.
func _build_leaf(leaf: Node3D, side: float) -> void:
	var w := LEAF.x
	var h := LEAF.y
	var k := ShapeKit.new()
	for e: float in [-1.0, 1.0]:
		k.rbox("metal", Vector3(0.042, h, 0.040), Vector3(e * (w / 2.0 - 0.021), h / 2.0, 0), ALU, 0.005)
		k.box("goma", Vector3(0.006, h - 0.16, 0.022), Vector3(e * (w / 2.0 - 0.045), h / 2.0 + 0.03, 0), RUBBER)
	k.rbox("metal", Vector3(w - 0.084, 0.055, 0.038), Vector3(0, h - 0.0275, 0), ALU, 0.005)
	k.rbox("metal", Vector3(w - 0.084, 0.120, 0.038), Vector3(0, 0.066, 0), ALU, 0.005)
	k.box("goma", Vector3(w - 0.084, 0.006, 0.022), Vector3(0, 0.129, 0), RUBBER)
	k.box("goma", Vector3(w - 0.084, 0.006, 0.022), Vector3(0, h - 0.058, 0), RUBBER)
	k.box("goma", Vector3(w - 0.02, 0.012, 0.012), Vector3(0, 0.007, 0), RUBBER)
	# Cepillo en el canto donde se juntan las dos hojas.
	k.box("goma", Vector3(0.008, h - 0.02, 0.018), Vector3(-side * (w / 2.0 + 0.003), h / 2.0, 0), RUBBER)
	var hx := -side * (w / 2.0 - 0.105)
	for f: float in [-1.0, 1.0]:
		var z := 0.052 * f
		k.rod("metal", [Vector3(hx, 0.74, z), Vector3(hx, 1.38, z)], 0.0125, Color(0.86, 0.87, 0.89), 14)
		for y: float in [0.82, 1.30]:
			k.turn("metal", [[0.017, 0.0], [0.017, 0.005], [0.0085, 0.008], [0.0085, 0.046]], Vector3(hx, y, 0.006 * f), Vector3(0, 0, f), Color(0.86, 0.87, 0.89), 14)
	k.build(leaf)
	var g := ShapeKit.new()
	g.box("transparente", Vector3(w - 0.09, h - 0.19, 0.010), Vector3(0, h / 2.0 + 0.035, 0), Color(0.75, 0.88, 0.96, 0.16), Vector3.ZERO, "x-x+y-y+")
	# Banda esmerilada a la altura de los ojos, para que se vea que hay vidrio.
	for i in 3:
		g.box("transparente", Vector3(w - 0.09, [0.012, 0.052, 0.012][i], 0.0115), Vector3(0, 1.545 + (i - 1) * 0.046, 0), Color(0.95, 0.97, 1.0, 0.55), Vector3.ZERO, "x-x+y-y+")
	var gm := g.build(leaf)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Cajón del mecanismo con su sensor, guías y umbral.
func _build_header() -> void:
	var k := ShapeKit.new()
	k.rbox("metal", Vector3(4.2, 0.17, 0.15), Vector3(0, 2.475, 0.02), ALU.darkened(0.25), 0.010)
	k.box("goma", Vector3(4.16, 0.010, 0.030), Vector3(0, 2.387, 0), RUBBER)
	k.box("liso", Vector3(4.10, 0.004, 0.002), Vector3(0, 2.440, 0.0955), Color(0.25, 0.27, 0.30))
	for x: float in [-1.95, -0.75, 0.75, 1.95]:
		k.screw(0.010, Vector3(x, 2.505, 0.095), Vector3.BACK)
	k.rbox("pintura", Vector3(0.21, 0.056, 0.040), Vector3(0, 2.468, 0.112), Color(0.07, 0.08, 0.09), 0.012)
	k.turn("vidrio", [[0.017, 0.0], [0.014, 0.006], [0.0, 0.009]], Vector3(0, 2.466, 0.131), Vector3.BACK, Color(0.20, 0.05, 0.07), 18)
	k.turn("luz", [[0.005, 0.0], [0.0, 0.003]], Vector3(0.065, 2.466, 0.132), Vector3.BACK, Color(0.3, 0.95, 0.4), 10)
	k.box("metal", Vector3(2.0, 0.012, 0.070), Vector3(0, 0.006, 0), ALU.darkened(0.2))
	for z: float in [-0.018, 0.018]:
		k.box("goma", Vector3(2.0, 0.0125, 0.006), Vector3(0, 0.0066, z), RUBBER)
	k.build(self)


func _physics_process(delta: float) -> void:
	var near := false
	var who: Array = get_tree().get_nodes_in_group("customers") + get_tree().get_nodes_in_group("staff")
	if player:
		who.append(player)
	for n in who:
		var p: Vector3 = (n as Node3D).global_position
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() < RANGE:
			near = true
			break
	if near:
		_hold = 0.7
	else:
		_hold = maxf(0.0, _hold - delta)
	var target := 1.0 if near or _hold > 0.0 else 0.0
	amount = move_toward(amount, target, delta * (2.2 if target > amount else 1.3))
	_place()


func _place() -> void:
	var t := smoothstep(0.0, 1.0, amount)
	for leaf in _leaves:
		var side: float = leaf.get_meta("side")
		leaf.position.x = side * (LEAF.x / 2.0 - 0.01 + t * (LEAF.x - 0.06))
