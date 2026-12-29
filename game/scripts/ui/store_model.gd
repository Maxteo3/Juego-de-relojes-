extends SubViewportContainer
## Maqueta de la tienda sin techo, con tus muebles, para la pantalla "Ampliación". Muestra la tienda con
## la ampliación que elijas: lo que aún no compraste se ve como un plano azul. Se gira arrastrando y
## cada parte se elige con un clic.

signal picked(id: String)  ## "e0".."e3", "storage" u "office"

const Shell = preload("res://scripts/world/store_shell.gd")
const Furn = preload("res://scripts/core/furniture_catalog.gd")
const Decor = preload("res://scripts/core/decor.gd")
const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const Preview = preload("res://scripts/ui/preview_3d.gd")
const WALL_H := 1.5

var shown := 0       ## ampliación que se ve
var selected := ""
var _view: SubViewport
var _cam: Camera3D
var _parts: Array = []     ## piso que añade cada ampliación
var _walls: Array = []     ## paredes y fachada del salón con cada ampliación (se ve una)
var _rooms: Node3D         ## almacén y oficina
var _room_nodes := {}
var _things: Node3D        ## muebles del salón
var _things_back: Node3D   ## los de la oficina y el almacén
var _labels := {}
var _ghost: StandardMaterial3D
var _closed: StandardMaterial3D
var _glow: MeshInstance3D  ## marco de lo elegido
var _yaw := 0.6
var _pitch := 0.85
var _dist := 26.0
var _aim := Vector3.ZERO
var _drag := false
var _moved := 0.0
var _t := 0.0
var _seen := []
var _look := []
var _dust: CPUParticles3D


func _init() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.075, 0.1, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.86, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.6
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 40, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	_view.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 32
	_cam.near = 2.0
	_cam.far = 120.0
	_view.add_child(_cam)
	_ghost = _see_through(Color(0.25, 0.65, 1.0, 0.4))
	_closed = _see_through(Color(0.85, 0.3, 0.25, 0.45))
	_table()
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.explosiveness = 0.9
	_dust.amount = 70
	_dust.lifetime = 1.1
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.direction = Vector3.UP
	_dust.spread = 60
	_dust.initial_velocity_min = 1.5
	_dust.initial_velocity_max = 4.0
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.4
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.16
	bit.material = _see_through(Color(1.0, 0.86, 0.55, 0.9))
	_dust.mesh = bit
	_view.add_child(_dust)


static func _see_through(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## La mesa con la cuadrícula del plano y la vereda.
func _table() -> void:
	var k := MeshKit.new()
	k.box("liso", Vector3(90, 0.1, 90), Vector3(0, -0.2, -6), Color(0.09, 0.13, 0.2))
	for i in range(-40, 41, 2):
		k.box("luz", Vector3(0.04, 0.004, 90), Vector3(i, -0.14, -6), Color(0.2, 0.32, 0.46))
	for i in range(-46, 35, 2):
		k.box("luz", Vector3(90, 0.004, 0.04), Vector3(0, -0.14, i), Color(0.2, 0.32, 0.46))
	k.box("baldosas", Vector3(22, 0.06, 2.6), Vector3(0, -0.03, 6.4), Color(0.8, 0.79, 0.76))
	k.build(_view)


## Vuelve a armar lo que cambió: estilo, muebles o partes compradas.
func sync() -> void:
	var look := [Decor.chosen(GameState.design, "wall")["id"], Decor.chosen(GameState.design, "floor")["id"], Decor.chosen(GameState.design, "front")["id"]]
	if look != _look:
		_look = look
		_build()
		_seen = []
	var now := [GameState.expansion, GameState.furniture.map(func(f): return [f["type"], f["x"], f["z"], f["rot"]])]
	if now != _seen:
		_seen = now
		_furnish()
	_paint()


func _build() -> void:
	for n in _parts + _walls + [_rooms, _things, _things_back, _glow]:
		if n:
			n.queue_free()
	_parts = []
	_walls = []
	_labels = {}
	var wall := Decor.chosen(GameState.design, "wall")
	var floor_s := Decor.chosen(GameState.design, "floor")
	var front := Decor.chosen(GameState.design, "front")
	var cap := Color(0.3, 0.33, 0.4)
	for i in Shell.BACK_Z.size():
		var bz := Shell.back_z(i)
		var h := Shell.half(i)
		var d := 5.0 - bz
		# El piso nuevo: una franja al fondo y una a cada lado.
		var n := Node3D.new()
		n.position.z = 5.0
		_view.add_child(n)
		var k := MeshKit.new()
		var from: float = 5.0 if i == 0 else Shell.back_z(i - 1)
		k.box(floor_s["mat"], Vector3(h * 2.0, 0.08, from - bz), Vector3(0, -0.03, (from + bz) / 2.0 - 5.0), floor_s["color"])
		if i > 0:
			var add := h - Shell.half(i - 1)
			for s: float in [-1.0, 1.0]:
				k.box(floor_s["mat"], Vector3(add, 0.08, 5.0 - from), Vector3(s * (h - add / 2.0), -0.03, (from - 5.0) / 2.0), floor_s["color"])
		k.build(n)
		_parts.append(n)
		_label("e%d" % i, n, Vector3(0, 0.5, (from + bz) / 2.0 - 5.0), "Salón inicial" if i == 0 else Furn.EXPANSIONS[i - 1]["name"])
		# Las paredes que quedan con esa ampliación.
		var wn := Node3D.new()
		_view.add_child(wn)
		_walls.append(wn)
		var w := MeshKit.new()
		var around: Array = [Rect2(-h - 0.1, bz, 0.2, d), Rect2(h - 0.1, bz, 0.2, d)]
		if Shell.has_rooms(i):  # la del fondo, con sus dos puertas, y la que separa las habitaciones
			around += Shell.inner_walls(i)
		else:
			around.append(Rect2(-h - 0.1, bz - 0.1, h * 2.0 + 0.2, 0.2))
		for r: Rect2 in around:
			var c := r.get_center()
			w.box(wall["mat"], Vector3(r.size.x, WALL_H, r.size.y), Vector3(c.x, WALL_H / 2.0, c.y), wall["color"])
			w.box("liso", Vector3(r.size.x + 0.04, 0.05, r.size.y + 0.04), Vector3(c.x, WALL_H + 0.02, c.y), cap)
		for s: float in [-1.0, 1.0]:  # fachada baja, con el hueco de la puerta
			w.box("revoque", Vector3(h - 0.9, 0.75, 0.2), Vector3(s * (h + 1.1) / 2.0, 0.375, 5.0), front["color"])
			w.box("metal", Vector3(h - 0.9, 0.05, 0.24), Vector3(s * (h + 1.1) / 2.0, 0.77, 5.0), Color(0.85, 0.68, 0.36))
		w.box("cuero", Vector3(1.8, 0.02, 0.9), Vector3(0, 0.02, 5.7), Color(0.3, 0.12, 0.12))
		w.build(wn)
	_rooms = Node3D.new()
	_view.add_child(_rooms)
	_room_nodes = {}
	for id in ["storage", "office"]:
		var side := -1.0 if id == "storage" else 1.0
		var n := Node3D.new()
		_rooms.add_child(n)
		var k := MeshKit.new()
		var dz := Shell.ROOM_DEPTH
		k.box("cemento" if id == "storage" else floor_s["mat"], Vector3(6, 0.08, dz), Vector3(side * 3, -0.03, -dz / 2.0), Color(0.62, 0.62, 0.61) if id == "storage" else floor_s["color"])
		var paint := Color(0.75, 0.79, 0.83) if id == "storage" else Color(0.86, 0.78, 0.68)
		k.box("liso", Vector3(0.2, WALL_H, dz), Vector3(side * 6.0, WALL_H / 2.0, -dz / 2.0), paint)
		k.box("liso", Vector3(6.1, WALL_H, 0.2), Vector3(side * 3.05, WALL_H / 2.0, -dz), paint)
		k.box("liso", Vector3(6.1, 0.05, 0.24), Vector3(side * 3.05, WALL_H + 0.02, -dz), cap)
		k.box("liso", Vector3(0.24, 0.05, dz), Vector3(side * 6.0, WALL_H + 0.02, -dz / 2.0), cap)
		if id == "storage":
			for x: float in [-4.93, -3.0, -1.07]:
				for y in 3:
					k.box("liso", Vector3(1.85, 0.05, 0.5), Vector3(x, 0.15 + 0.55 * y, -dz + 0.4), Color(0.88, 0.55, 0.2))
					for c in 3:
						if (c + y + int(x)) % 4 != 0:
							k.box("liso", Vector3(0.45, 0.34, 0.38), Vector3(x + (c - 1) * 0.6, 0.35 + 0.55 * y, -dz + 0.4), [Color(0.75, 0.57, 0.38), Color(0.2, 0.3, 0.5), Color(0.86, 0.62, 0.68)][(c + y) % 3])
		else:
			k.box("alfombra", Vector3(2.6, 0.02, 1.6), Vector3(2.9, 0.025, -2.75), Color(0.45, 0.14, 0.17))
			k.box("liso", Vector3(1.2, 0.8, 0.75), Vector3(3.0, 0.4, -dz + 0.5), Color(0.62, 0.42, 0.26))
			k.box("liso", Vector3(0.7, 0.45, 0.06), Vector3(3.0, 1.1, -dz + 0.4), Color(0.12, 0.2, 0.34))
			k.box("metal", Vector3(0.75, 1.1, 0.55), Vector3(1.15, 0.55, -dz + 0.4), Color(0.4, 0.44, 0.48))
			k.box("liso", Vector3(0.5, 1.2, 0.55), Vector3(5.5, 0.6, -dz + 0.4), Color(0.27, 0.36, 0.33))
		k.build(n)
		_room_nodes[id] = n
		_label(id, n, Vector3(side * 3, 0.9, -dz / 2.0), Furn.get_room(id)["name"])
	_things = Node3D.new()
	_view.add_child(_things)
	_things_back = Node3D.new()
	_rooms.add_child(_things_back)
	_glow = MeshInstance3D.new()
	_view.add_child(_glow)
	_place(shown, false)


func _label(id: String, parent: Node3D, at: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 26
	l.outline_size = 10
	l.render_priority = 5
	l.outline_render_priority = 4
	parent.add_child(l)
	_labels[id] = l


## Tus muebles, donde están, más el mostrador.
func _furnish() -> void:
	for n in _things.get_children() + _things_back.get_children():
		n.queue_free()
	for f in [["mostrador_caja", Vector3(2.2, 1.3, 0.8), Vector3(Shell.half(GameState.expansion) - 1.4, 0, 1.2)]]:
		var m := ModelLibrary.instance(f[0], f[1], true)
		if m:
			m.rotation.y = -PI / 2.0
			m.position += f[2]
			_things.add_child(m)
	var bz := Shell.back_z(GameState.expansion)
	for e in GameState.furniture:
		var m := Preview.furniture_node(e["type"])
		var holder := Node3D.new()
		holder.add_child(m)
		holder.rotation.y = int(e["rot"]) * PI / 2.0
		holder.position = Vector3(e["x"], 0, e["z"])
		if holder.position.z < bz:
			holder.position.z -= bz
			_things_back.add_child(holder)
		else:
			_things.add_child(holder)


## Colores: lo tuyo, de verdad; lo que falta, como plano; lo clausurado, en rojo.
func _paint() -> void:
	for i in _parts.size():
		_override(_parts[i], _ghost if i > GameState.expansion else null)
		_labels["e%d" % i].modulate = Color(0.65, 0.85, 1.0) if i > GameState.expansion else Color.WHITE
	_override(_walls[shown], _ghost if shown > GameState.expansion else null)
	var there := GameState.expansion >= Furn.ROOMS_FROM
	for id in _room_nodes:
		var open := GameState.has_room(id)
		_override(_room_nodes[id], null if open else (_closed if there else _ghost))
		_labels[id].text = "%s%s" % [Furn.get_room(id)["name"], "" if open else "\nNivel %d" % Furn.get_room(id)["level"]]


static func _override(n: Node3D, m: Material) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.material_override = m
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if m else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Enseña la tienda con la ampliación `n`: los tramos crecen y las habitaciones se corren.
func show_expansion(n: int) -> void:
	if n != shown:
		_place(n, true)


func _place(n: int, smooth: bool) -> void:
	shown = n
	var secs := 0.6 if smooth and is_inside_tree() else 0.0
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) if secs > 0.0 else null
	var bz := Shell.back_z(n)
	var goals: Array = [[_rooms, "position:z", bz]]
	for i in _walls.size():
		_walls[i].visible = i == n
	if tw:  # las paredes suben desde el suelo
		_walls[n].scale.y = 0.05
		goals.append([_walls[n], "scale:y", 1.0])
	for i in _parts.size():
		goals.append([_parts[i], "scale", Vector3.ONE if i <= n else Vector3(0.6, 1.0, 0.6)])
		if i <= n:
			_parts[i].visible = true
		elif tw:
			tw.tween_callback(func() -> void: _parts[i].visible = shown >= i).set_delay(secs)
		else:
			_parts[i].visible = false
	_rooms.visible = Shell.has_rooms(n)
	for g in goals:
		if tw:
			tw.tween_property(g[0], g[1], g[2], secs)
		else:
			g[0].set_indexed(g[1], g[2])
	_paint()


func select(id: String) -> void:
	selected = id
	var r := _area(id)
	var k := MeshKit.new()
	var gold := Color(1.0, 0.8, 0.3)
	for s: float in [-1.0, 1.0]:
		k.box("luz", Vector3(r.size.x + 0.1, 0.07, 0.1), Vector3(0, WALL_H + 0.12, s * r.size.y / 2.0), gold)
		k.box("luz", Vector3(0.1, 0.07, r.size.y + 0.1), Vector3(s * r.size.x / 2.0, WALL_H + 0.12, 0), gold)
	var tmp := Node3D.new()
	_glow.mesh = k.build(tmp).mesh
	tmp.free()
	_glow.position = Vector3(r.get_center().x, 0, r.get_center().y)


## Lo que ocupa cada parte, vista desde arriba: una ampliación, el salón entero que queda con ella.
func _area(id: String) -> Rect2:
	var bz := Shell.back_z(shown)
	if id == "storage" or id == "office":
		return Rect2(-6.0 if id == "storage" else 0.0, bz - Shell.ROOM_DEPTH, 6.0, Shell.ROOM_DEPTH)
	var i := int(id.substr(1))
	var h := Shell.half(i)
	return Rect2(-h, Shell.back_z(i), h * 2.0, 5.0 - Shell.back_z(i))


## Qué parte hay bajo el punto `at` del recuadro ("" si ninguna).
func part_at(at: Vector2) -> String:
	var o := _cam.project_ray_origin(at)
	var d := _cam.project_ray_normal(at)
	if d.y > -0.01:
		return ""
	var p := o + d * ((0.6 - o.y) / d.y)
	var ids: Array = range(shown + 1).map(func(i): return "e%d" % i)
	if Shell.has_rooms(shown):
		ids += ["storage", "office"]
	for id in ids:
		if _area(id).has_point(Vector2(p.x, p.z)):
			return id
	return ""


## Polvo de obra sobre lo recién comprado.
func celebrate(id: String) -> void:
	if _parts.is_empty() or not is_visible_in_tree():
		return
	var r := _area(id)
	_dust.position = Vector3(r.get_center().x, 0.3, r.get_center().y)
	_dust.emission_box_extents = Vector3(r.size.x / 2.0, 0.2, r.size.y / 2.0)
	_dust.restart()
	var n: Node3D = _room_nodes[id] if _room_nodes.has(id) else _parts[int(id.substr(1))]
	n.scale.y = 0.05
	create_tween().tween_property(n, "scale:y", 1.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag = true
			_moved = 0.0
		elif _drag:
			_drag = false
			var id := part_at(event.position)
			if _moved < 6.0 and id != "":
				picked.emit(id)
	elif event is InputEventMouseMotion and _drag:
		_moved += event.relative.length()
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.006, 0.45, 1.35)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _glow == null:
		return
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 3.2)
	_ghost.albedo_color.a = lerpf(0.28, 0.5, pulse)
	_closed.albedo_color.a = lerpf(0.4, 0.55, pulse)
	_glow.scale = Vector3.ONE * (1.0 + 0.008 * pulse)
	var far := Shell.far_z(shown)
	var ease_in := 1.0 - exp(-delta * 4.0)
	_dist = lerpf(_dist, 9.0 + Shell.half(shown) + (5.0 - far) * 0.95, ease_in)
	_aim = _aim.lerp(Vector3(0, 0, (5.0 + far) / 2.0 + 0.4), ease_in)
	var yaw := _yaw + (0.0 if _drag else 0.05 * sin(_t * 0.5))
	_cam.look_at_from_position(_aim + Vector3(sin(yaw) * cos(_pitch), sin(_pitch), cos(yaw) * cos(_pitch)) * _dist, _aim)
