extends "res://scripts/world/usable.gd"
## Cajón del mostrador, por el lado del que cobra: guarda los relojes usados que compras.
## Se abre con la misma vista que la caja fuerte (safe_view.gd). Origen: centro del frente; mira a +Z.

const Geo = preload("res://scripts/world/geo.gd")
const W := 0.86
const H := 0.17
const D := 0.44  ## fondo de la bandeja
const COLS := 4

var slots: Array = []  ## centro de cada hueco (en este nodo, con el cajón abierto)
var watches: Array = []
var _tray: Node3D
var _inside: Node3D
var _tw: Tween


func _ready() -> void:
	prompt_fn = _prompt
	var wood := Color(0.36, 0.2, 0.13)
	var brass := Color(0.86, 0.68, 0.36)
	var f := ShapeKit.new()  # marco, fijo en el mostrador
	for y: float in [-1.0, 1.0]:
		f.rbox("madera", Vector3(W + 0.07, 0.03, 0.03), Vector3(0, y * (H / 2.0 + 0.018), 0), wood.darkened(0.25), 0.003)
	for x: float in [-1.0, 1.0]:
		f.rbox("madera", Vector3(0.03, H + 0.066, 0.03), Vector3(x * (W / 2.0 + 0.02), 0, 0), wood.darkened(0.25), 0.003)
	f.build(self)
	_tray = Node3D.new()
	add_child(_tray)
	var k := ShapeKit.new()
	k.rbox("madera", Vector3(W, H, 0.022), Vector3(0, 0, 0.008), wood.lightened(0.06), 0.004)
	k.rbox("madera", Vector3(W - 0.08, H - 0.06, 0.006), Vector3(0, 0, 0.021), wood.lightened(0.12), 0.002)
	for x: float in [-1.0, 1.0]:
		var at := Vector3(x * W * 0.27, 0.0, 0.024)
		k.rod("metal", [at + Vector3(-0.05, 0, 0), at + Vector3(-0.045, 0, 0.025), at + Vector3(0.045, 0, 0.025), at + Vector3(0.05, 0, 0)], 0.006, brass, 10)
	k.turn("metal", [[0.012, 0.0], [0.012, 0.004], [0.0, 0.004]], Vector3(0, 0.02, 0.024), Vector3.BACK, brass, 18)  # cerradura
	k.box("goma", Vector3(0.003, 0.011, 0.001), Vector3(0, 0.018, 0.0285), Color(0.08, 0.07, 0.06))
	var back := -D
	for x: float in [-1.0, 1.0]:
		k.rbox("madera", Vector3(0.014, H - 0.05, D), Vector3(x * (W / 2.0 - 0.012), -0.02, back / 2.0), wood.lightened(0.2), 0.002)
	k.rbox("madera", Vector3(W - 0.02, H - 0.05, 0.014), Vector3(0, -0.02, back), wood.lightened(0.2), 0.002)
	var velvet := Color(0.13, 0.26, 0.22)
	var floor_y := -H / 2.0 + 0.012
	k.rbox("goma", Vector3(W - 0.04, 0.012, D - 0.01), Vector3(0, floor_y, back / 2.0), velvet, 0.002)
	for i in range(1, COLS):
		k.rbox("goma", Vector3(0.008, 0.035, D - 0.02), Vector3((float(i) / COLS - 0.5) * (W - 0.03), floor_y + 0.02, back / 2.0), velvet.lightened(0.1), 0.002)
	k.rbox("goma", Vector3(W - 0.04, 0.035, 0.008), Vector3(0, floor_y + 0.02, back / 2.0), velvet.lightened(0.1), 0.002)
	k.build(_tray)
	_inside = Node3D.new()
	_tray.add_child(_inside)
	for i in GameState.DRAWER_SLOTS:
		slots.append(Vector3(((i % COLS + 0.5) / COLS - 0.5) * (W - 0.03), floor_y + 0.006, D * (0.27 + 0.48 * (i / COLS))))
	Geo.box_shape(self, Vector3(W + 0.07, H + 0.07, 0.06), Vector3(0, 0, 0.01))


func _prompt() -> String:
	return "E: Relojes comprados · %d de %d" % [GameState.drawer_watches().size(), GameState.DRAWER_SLOTS]


func get_prompt(player) -> String:
	if player.held_watch:
		return "E: Guardar"
	return "" if player.held_box else _prompt()


func list() -> Array:
	return GameState.drawer_watches()


func title() -> String:
	return "Cajón del mostrador · %d de %d" % [list().size(), GameState.DRAWER_SLOTS]


## Desde dónde se mira: [ojo, a dónde, campo de visión].
func view() -> Array:
	return [Vector3(0.26, 0.68, 0.74), Vector3(0.26, -0.04, D * 0.52), 54.0]


func click_xf(i: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, slots[i] + Vector3(0, 0.05, 0))


func fill(l: Array) -> void:
	for n in _inside.get_children():
		_inside.remove_child(n)
		n.queue_free()
	watches = l.slice(0, slots.size())
	for i in watches.size():
		var m := WatchDisplay.create(watches[i].model_key(), true)
		if m == null:
			m = Node3D.new()
			Geo.watch_model(m, watches[i].case_color(), watches[i].model_key(), true)
		else:
			m.add_child(WatchDisplay.cushion())
		m.position = slots[i] - Vector3(0, 0, D)
		m.scale = Vector3.ONE * 1.35
		_inside.add_child(m)


func swing(open: bool) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_tray, "position:z", D if open else 0.0, 0.45 if open else 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not open:
		_tw.tween_callback(fill.bind([]))


## Levanta un poco el reloj elegido.
func mark(i: int) -> void:
	for n in _inside.get_child_count():
		var m: Node3D = _inside.get_child(n)
		create_tween().tween_property(m, "position:y", slots[n].y + (0.045 if n == i else 0.0), 0.15)
