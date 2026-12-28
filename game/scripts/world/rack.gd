extends StaticBody3D
## Estantería metálica del almacén: guarda cajas cerradas, con sus relojes dentro. El origen está en
## el suelo y el frente mira a +Z. Cada caja apunta su hueco en `box.shelf` (ver main.gd).

const BoxScript = preload("res://scripts/world/box.gd")
const COLS := 3
const LEVELS := [0.12, 0.72, 1.32]  ## alto de cada estante
const SLOTS := 9
const SIZE := Vector3(1.9, 1.95, 0.52)

var store  # main.gd
var first := 0  ## número de su primer hueco en el almacén


func setup(p_store, p_first: int) -> void:
	store = p_store
	first = p_first
	var steel := Color(0.24, 0.31, 0.4)
	var k := ShapeKit.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.rbox("pintura", Vector3(0.045, SIZE.y, 0.045), Vector3(x * (SIZE.x / 2.0 - 0.023), SIZE.y / 2.0, z * (SIZE.z / 2.0 - 0.023)), steel, 0.004)
		k.rod("metal", [Vector3(x * (SIZE.x / 2.0 - 0.02), 0.2, -SIZE.z / 2.0 + 0.03), Vector3(x * (SIZE.x / 2.0 - 0.02), 1.8, SIZE.z / 2.0 - 0.03)], 0.007, Color(0.6, 0.62, 0.65), 8)
		_solid(Vector3(0.045, SIZE.y, SIZE.z), Vector3(x * (SIZE.x / 2.0 - 0.023), SIZE.y / 2.0, 0))
	for y: float in LEVELS:
		k.rbox("madera", Vector3(SIZE.x - 0.05, 0.022, SIZE.z - 0.03), Vector3(0, y - 0.011, 0), Color(0.72, 0.56, 0.38), 0.003)
		for z: float in [-1.0, 1.0]:
			k.rbox("pintura", Vector3(SIZE.x - 0.05, 0.06, 0.02), Vector3(0, y - 0.03, z * (SIZE.z / 2.0 - 0.012)), Color(0.85, 0.5, 0.16), 0.003)
		_solid(Vector3(SIZE.x, 0.06, SIZE.z), Vector3(0, y - 0.03, 0))
	k.build(self)
	_solid(Vector3(SIZE.x, SIZE.y, 0.02), Vector3(0, SIZE.y / 2.0, -SIZE.z / 2.0 + 0.01))


func _solid(s: Vector3, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = s
	cs.shape = b
	cs.position = at
	add_child(cs)


## Centro (en el mundo) de una caja puesta en el hueco `i` (0..SLOTS-1).
func slot_at(i: int) -> Vector3:
	return to_global(Vector3((i % COLS - 1) * 0.6, LEVELS[i / COLS] + BoxScript.SIZE.y / 2.0, 0.02))


## Hueco libre más cercano a `p` (-1 si está lleno), con la numeración del almacén.
func free_slot(p: Vector3) -> int:
	var best := -1
	for i in SLOTS:
		if store.box_on_shelf(first + i) == null and (best < 0 or slot_at(i).distance_to(p) < slot_at(best - first).distance_to(p)):
			best = first + i
	return best


func get_prompt(player) -> String:
	if player.held_box:
		return "E: Guardar aquí" if free_slot(player.global_position) >= 0 else "Estante lleno"
	return ""


## Deja la caja donde mira el jugador.
func interact(player) -> void:
	var i := free_slot(player.ray.get_collision_point()) if player.held_box else -1
	if i >= 0:
		store.shelve(player.give_box(), i)


func place_from_box(_box, player) -> void:
	interact(player)
