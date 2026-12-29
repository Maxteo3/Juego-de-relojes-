extends StaticBody3D
## Caja con relojes de un solo modelo, impresa como la web de su marca (dibujos: tools/crear_cajas.gd).

const Geo = preload("res://scripts/world/geo.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const SIZE := Vector3(0.5, 0.4, 0.4)
const ART := "res://assets/textures/cajas/%s.png"
## Trozos del dibujo de cada caja, en píxeles.
const ART_SIZE := Vector2(1152, 1024)
const ART_FRONT := Rect2(0, 0, 640, 512)
const ART_SIDE := Rect2(640, 0, 512, 512)
const ART_TOP := Rect2(0, 512, 640, 512)
const ART_BOTTOM := Rect2(640, 512, 512, 512)
const BEVEL := 0.006

static var _mesh: ArrayMesh
static var _mats := {}

var watch_id := ""
var count := 0
var spot := Vector3.INF  ## dónde va a caer (INF: ya está quieta)
var shelf := -1  ## hueco de las estanterías del almacén (-1: en el suelo o en brazos)
var _fall: Tween
var _vis: Node3D  # lo que se ve: rebota al caer sin mover la colisión


func setup(id: String, qty: int) -> void:
	watch_id = id
	count = qty
	add_to_group("boxes")
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	var mi := MeshInstance3D.new()
	mi.mesh = printed_mesh()
	mi.material_override = _material(id)
	_vis.add_child(mi)
	Geo.box_shape(self, SIZE)


## Trae relojes para vender (si no, es un mueble guardado: furniture_box.gd).
func is_stock() -> bool:
	return true


func to_save() -> Dictionary:
	return {"id": watch_id, "count": count}


static func _material(id: String) -> StandardMaterial3D:
	if not _mats.has(id):
		var m := StandardMaterial3D.new()
		m.roughness = 0.62
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if ResourceLoader.exists(ART % id):
			m.albedo_texture = load(ART % id)
		else:
			m.albedo_color = Color(0.72, 0.55, 0.33)
		_mats[id] = m
	return _mats[id]


## Caja con los cantos matados; cada cara lleva su trozo del dibujo. Es la misma para todas.
static func printed_mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := SIZE / 2.0
	# Cara: normal, hacia la derecha del dibujo, hacia abajo del dibujo, trozo.
	var faces := [
		[Vector3.BACK, Vector3.RIGHT, Vector3.DOWN, ART_FRONT], [Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN, ART_FRONT],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.DOWN, ART_SIDE], [Vector3.LEFT, Vector3.BACK, Vector3.DOWN, ART_SIDE],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK, ART_TOP], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, ART_BOTTOM]]
	for f in faces:
		var n: Vector3 = f[0]
		var art: Rect2 = f[3].grow(-3.0)
		# Rejilla de 4x4: el centro plano y el borde doblado hacia las caras vecinas.
		var grid := []
		for j in 4:
			for i in 4:
				var x: float = [-1.0, -1.0, 1.0, 1.0][i]
				var y: float = [-1.0, -1.0, 1.0, 1.0][j]
				var flat: Vector3 = n + f[1] * x + f[2] * y
				var p: Vector3 = flat * h - (f[1] * x + f[2] * y) * BEVEL
				var bend := Vector3.ZERO
				if i in [0, 3]:
					bend += f[1] * x
				if j in [0, 3]:
					bend += f[2] * y
				var normal: Vector3 = (n + bend).normalized()
				if bend != Vector3.ZERO:  # medio canto: la otra mitad la pone la cara vecina
					p += -n * BEVEL + normal * BEVEL
				var uv := art.position + art.size * Vector2((x + 1.0) / 2.0, (y + 1.0) / 2.0)
				grid.append([p, normal, uv / ART_SIZE])
		for j in 3:
			for i in 3:
				var q: int = j * 4 + i
				for k: int in [q, q + 1, q + 5, q, q + 5, q + 4]:
					st.set_normal(grid[k][1])
					st.set_uv(grid[k][2])
					st.add_vertex(grid[k][0])
	_mesh = st.commit()
	return _mesh


## Esquinas en el suelo de una caja puesta en `p` con el giro `turn`.
static func _corners(p: Vector3, turn: float) -> Array:
	var x := Vector3(SIZE.x / 2.0, 0, 0).rotated(Vector3.UP, turn)
	var z := Vector3(0, 0, SIZE.z / 2.0).rotated(Vector3.UP, turn)
	return [p - x - z, p + x - z, p + x + z, p - x + z]


## ¿Se pisan dos cajas vistas desde arriba? (Las que solo se rozan, no.)
static func overlap(a: Vector3, turn_a: float, b: Vector3, turn_b: float) -> bool:
	var ca := _corners(a, turn_a)
	var cb := _corners(b, turn_b)
	for axis: Vector3 in [Vector3.RIGHT.rotated(Vector3.UP, turn_a), Vector3.BACK.rotated(Vector3.UP, turn_a),
			Vector3.RIGHT.rotated(Vector3.UP, turn_b), Vector3.BACK.rotated(Vector3.UP, turn_b)]:
		var da := ca.map(func(c): return axis.dot(c))
		var db := cb.map(func(c): return axis.dot(c))
		if da.max() < db.min() + 0.01 or db.max() < da.min() + 0.01:
			return false
	return true


## Distancia en el suelo entre el punto `from` y una caja puesta en `p`.
static func gap(p: Vector3, turn: float, from: Vector3) -> float:
	var d := (from - p).rotated(Vector3.UP, -turn)
	return Vector2(maxf(absf(d.x) - SIZE.x / 2.0, 0.0), maxf(absf(d.z) - SIZE.z / 2.0, 0.0)).length()


## Cae desde from hasta to (en arco si arc > 0) y rebota al tocar el suelo. Con via, antes
## sale en línea recta hasta ese punto (por ejemplo, por la puerta trasera del camión).
func fall_to(from: Vector3, to: Vector3, arc := 0.0, time := 0.25, via := Vector3.INF) -> void:
	if _fall:
		_fall.kill()
	position = from
	spot = to
	_fall = create_tween()
	var tw := _fall
	if via.is_finite():
		tw.tween_property(self, "position", via, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		from = via
	if arc > 0.0:
		# Parábola: lo horizontal a velocidad constante, la altura sube y cae.
		tw.tween_method(func(t: float) -> void:
			position = from.lerp(to, t) + Vector3(0, arc * 4.0 * t * (1.0 - t), 0), 0.0, 1.0, time)
	else:
		tw.tween_property(self, "position", to, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(land)


## Rebote al caer: se aplasta, salta un poco y se asienta.
func land() -> void:
	spot = Vector3.INF
	if _vis == null:
		return
	var low := SIZE.y * 0.1  # aplastada, el fondo sigue en el suelo
	var tw := create_tween()
	tw.tween_property(_vis, "scale", Vector3(1.1, 0.8, 1.1), 0.06)
	tw.parallel().tween_property(_vis, "position:y", -low, 0.06)
	tw.tween_property(_vis, "scale", Vector3(0.96, 1.06, 0.96), 0.12).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_vis, "position:y", 0.07, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_vis, "scale", Vector3.ONE, 0.3)
	tw.parallel().tween_property(_vis, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## El sitio que ocupa en el suelo: donde está o donde va a caer.
func resting() -> Vector3:
	return spot if spot.is_finite() else position


## Termina de caer de golpe.
func stay() -> void:
	if _fall:
		_fall.kill()
	if spot.is_finite():
		position = spot
	spot = Vector3.INF


func set_held(held: bool) -> void:
	if held:
		shelf = -1
	collision_layer = 0 if held else 1
	if held and _fall:
		_fall.kill()
		spot = Vector3.INF
	if held and get_parent() and get_parent().has_method("settle_boxes"):
		get_parent().settle_boxes.call_deferred()  # cuando ya esté en los brazos


func take_one() -> String:
	if count <= 0:
		return ""
	count -= 1
	_bump()
	return watch_id


## Tironcito al sacar un reloj.
func _bump() -> void:
	if _vis == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_vis, "rotation:x", 0.10, 0.07)
	tw.parallel().tween_property(_vis, "scale", Vector3(1.03, 0.94, 1.03), 0.07)
	tw.tween_property(_vis, "rotation:x", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_vis, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Caja vacía: se pliega y desaparece.
func vanish() -> void:
	remove_from_group("boxes")
	collision_layer = 0
	if not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(self, "scale", Vector3(1.05, 0.05, 1.05), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "position:y", position.y - 0.25, 0.16)
	tw.tween_callback(queue_free)


func get_prompt(player) -> String:
	if player.held_box:
		return _rack().get_prompt(player) if shelf >= 0 else ""
	if player.held_watch:
		return ""
	return "E: Coger · %s x%d" % [Catalog.watch_name(watch_id), count]


func interact(player) -> void:
	if player.held_box and shelf >= 0:
		_rack().interact(player)
	else:
		player.pick_up(self)


## La estantería en la que está.
func _rack():
	var racks: Array = get_parent().back_rooms.racks
	return racks[shelf / racks[0].SLOTS]
