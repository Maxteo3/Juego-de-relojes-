class_name CalibreBuilder
extends RefCounted
## El movimiento por dentro, pieza por pieza, de los relojes que se desarman del todo: platina,
## barrilete, tren de ruedas, puentes, escape, volante, rotor y el módulo de la función.
## Cada pieza se dibuja alrededor de su propio centro, con la cara buena hacia abajo (el fondo),
## que es la que se ve al dar la vuelta al reloj. El módulo mira a la esfera, hacia arriba.

const B := preload("res://workshop/part_builder.gd")
const GEAR := Color(0.88, 0.71, 0.38)
const RUBY := Color(0.78, 0.04, 0.14)
const BLUED := Color(0.08, 0.17, 0.62)
## Centro de cada pieza sobre la platina, visto desde la esfera (x, z). La distancia entre dos ruedas
## que engranan es la suma de sus radios de paso (ver GearTrain).
const BARREL := Vector2(-0.00566, 0.00445)
const THIRD := Vector2(0.00588, 0.00226)
const FOURTH := Vector2(0.0072, -0.0039)
const ESCAPE := Vector2(0.0036, -0.0068)
const BALANCE := Vector2(-0.0068, -0.0078)
const FORK := Vector2(0.00095, -0.00705)  ## eje del áncora
const MINUTES := Vector2(0.00343, 0.001095)  ## rueda de minutos, del lado de la esfera
## Radios de paso de cada rueda y del piñón al que mueve.
const R_BARREL := 0.0064
const R_CENTER := 0.0056
const R_THIRD := 0.00556
const R_FOURTH := 0.00418
const R_ESCAPE := 0.0023  ## a la punta de los dientes
## Tornillos de los puentes: ángulo y radio. Los relojes más sencillos llevan menos.
const SCREWS: Array[Vector2] = [Vector2(178, 0.0140), Vector2(82, 0.0142), Vector2(104, 0.0142), Vector2(-41, 0.0142), Vector2(140, 0.0147), Vector2(20, 0.0143)]
const FACE := -0.0021  ## cara de la platina que mira al fondo


static func build(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	if look.get("quartz", false) and part.def.category in [PartDef.Category.BARREL, PartDef.Category.ESCAPEMENT, PartDef.Category.BALANCE]:
		QuartzBuilder.build(n, part, look)
		return
	match part.def.category:
		PartDef.Category.MOVEMENT: _plate(n, part, look, family)
		PartDef.Category.BARREL: _barrel(n, part, look, family)
		PartDef.Category.GEARS:
			for k in 3:
				_train_wheel(n, part, k, look.get("quartz", false), true)
		PartDef.Category.CENTER_WHEEL: _train_wheel(n, part, 0, look.get("quartz", false))
		PartDef.Category.THIRD_WHEEL: _train_wheel(n, part, 1, look.get("quartz", false))
		PartDef.Category.FOURTH_WHEEL: _train_wheel(n, part, 2, look.get("quartz", false))
		PartDef.Category.MOTION: _motion(n, part)
		PartDef.Category.STEM: _stem(n, part)
		PartDef.Category.MAINSPRING: _mainspring(n, part)
		PartDef.Category.SCREW: _one_screw(n, part)
		PartDef.Category.FORK: _fork(n, part, Vector2.ZERO)
		PartDef.Category.HAIRSPRING: _hairspring(n, part, -0.00108)
		PartDef.Category.REGULATOR: _regulator(n, part)
		PartDef.Category.REMONTOIR: _remontoir(n, part)
		PartDef.Category.RING: _ring(n, part)
		PartDef.Category.BRIDGE: _bridges(n, part, look)
		PartDef.Category.ESCAPEMENT: _escapement(n, part)
		PartDef.Category.BALANCE: _balance(n, part)
		PartDef.Category.ROTOR: _rotor(n, part, look, family)
		PartDef.Category.MODULE: _module(n, part, look)


## Color de la platina según el de los puentes: si son dorados o rosados va en acero, para que las
## ruedas de latón se distingan sobre ella.
static func plate_tone(bridge: Color) -> Color:
	return Color(0.56, 0.58, 0.62) if bridge.s > 0.25 else bridge.darkened(0.12)


## Metal para lo que va encima del latón: el de la marca, o azulado si la marca también es dorada.
static func _over_brass(look: Dictionary) -> Color:
	var trim: Color = look.get("trim", B.STEEL)
	return BLUED if trim.s > 0.45 else trim


## El movimiento entero en una sola pieza (los relojes antiguos): el mismo mecanismo, ya montado.
static func whole(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	var tone: Color = part.def.proto_color
	var steel := Color(0.8, 0.81, 0.84)
	var list := [[PartDef.Category.MOVEMENT, plate_tone(tone), Vector3.ZERO], [PartDef.Category.BARREL, GEAR, _spot(BARREL)],
		[PartDef.Category.GEARS, GEAR, _spot(Vector2.ZERO)], [PartDef.Category.MOTION, GEAR, Vector3(0, 0.0012, 0)], [PartDef.Category.BRIDGE, tone, _spot(Vector2.ZERO, -0.0014)],
		[PartDef.Category.ESCAPEMENT, steel, _spot(ESCAPE)], [PartDef.Category.BALANCE, GEAR, _spot(BALANCE)]]
	for k in 4:
		var p := Vector2.from_angle(deg_to_rad(SCREWS[k].x)) * SCREWS[k].y
		list.append([PartDef.Category.SCREW, BLUED, _spot(p, -0.0021)])
	if look.get("winder", false):
		list.append([PartDef.Category.ROTOR, look.get("trim", B.GOLD), _spot(Vector2.ZERO, -0.0026)])
	var moving: Array = []
	for e in list:
		var d: PartDef = part.def.duplicate()
		d.category = e[0]
		d.proto_color = e[1]
		var piece := PartNode.new()
		build(piece, PartInstance.new(d, part.condition), look, family)
		moving.append_array(piece.get_meta("agujas", []))
		for m in piece.materials:
			if not n.materials.has(m):
				n.materials.append(m)
		for c in piece.get_children():
			piece.remove_child(c)
			if not c is CollisionShape3D:
				n.add_child(c)
				c.position += e[2]
			else:
				c.free()
		piece.free()
	n.set_meta("agujas", moving)
	n.add_cylinder_collider(0.0163, 0.0042)


static func _spot(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, FACE + y, p.y)


# --- Ayudas -------------------------------------------------------------------

## Dibuja hacia abajo desde `y` (la cara buena mira al fondo).
static func _down(y: float, at := Vector2.ZERO, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)) * Basis(Vector3.UP, turn), Vector3(at.x, y, at.y))


## Igual, pero sin espejo: para emblemas.
static func _down_logo(y: float, at := Vector2.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)), Vector3(at.x, y, at.y))


## Rueda con aro dentado, radios y eje. `y`: cara de arriba.
static func _wheel(st: SurfaceTool, at: Vector2, y: float, r: float, teeth: int, th := 0.00022, spokes := 4) -> void:
	var c := B._xf(Vector3(at.x, y - th, at.y))
	B._lathe(st, B._v2([r * 0.76, 0, r * 0.94, 0, r * 0.94, th, r * 0.76, th, r * 0.76, 0]), 48, c)
	for i in teeth:
		var a := TAU * i / teeth
		var w := PI * r / teeth * 0.5
		B._extrude(st, B._v2([-w, -r * 0.93, w, -r * 0.93, w * 0.5, -r * 1.04, -w * 0.5, -r * 1.04]), th, c * Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO))
	for i in spokes:
		var w := r * 0.07
		B._extrude(st, B._v2([-w, 0, w, 0, w * 0.7, -r * 0.8, -w * 0.7, -r * 0.8]), th, c * Transform3D(Basis(Vector3.UP, -TAU * i / spokes), Vector3.ZERO))
	B._cyl(st, r * 0.17, th * 1.6, B._xf(Vector3(at.x, y - th / 2, at.y)), 20)


## Fase de la rueda B para que sus dientes entren en los huecos de A. `phase`: ángulo de un diente de
## A; `way`: dirección de A hacia B (los dos con el cero en +x y creciendo hacia +z).
static func _mesh_phase(phase: float, teeth_a: int, way: float, teeth_b: int) -> float:
	return way + PI - TAU / teeth_b * (0.5 - (way - phase) * teeth_a / TAU)


## Rueda dentada de verdad: `r` es el radio de paso, el que rueda contra la otra. Los dientes suben un
## módulo y bajan uno y cuarto. `y`: cara de arriba; `inner`: hasta dónde llega el aro (0 = maciza).
static func _gear(st: SurfaceTool, at: Vector2, y: float, r: float, teeth: int, th: float, phase := 0.0, inner := 0.0, spokes := 5) -> void:
	var m := 2.0 * r / teeth
	var root := r - 1.25 * m
	var tip := r + 0.95 * m
	var step := TAU / teeth
	var c := Vector3(at.x, 0, at.y)
	var pt := func(rad: float, a: float, h: float) -> Vector3: return c + Vector3(cos(a) * rad, h, sin(a) * rad)
	var low := y - th
	for i in teeth:
		var a := phase + i * step
		# Ancho del diente: medio paso en el radio de paso, más fino en la punta.
		var w := [step * 0.31, step * 0.235, step * 0.11]
		var rad := [root, r, tip]
		for h: float in [y, low]:
			var up := Vector3.UP if h == y else Vector3.DOWN
			for k in 2:
				B._quad(st, pt.call(rad[k], a - w[k], h), pt.call(rad[k], a + w[k], h), pt.call(rad[k + 1], a + w[k + 1], h), pt.call(rad[k + 1], a - w[k + 1], h), up)
			var edge := [a - w[0], a + w[0], a + step - w[0]]
			for k in 2:
				if inner > 0.0:
					B._quad(st, pt.call(inner, edge[k], h), pt.call(inner, edge[k + 1], h), pt.call(root, edge[k + 1], h), pt.call(root, edge[k], h), up)
				else:
					B._tri(st, pt.call(0.0, 0.0, h), pt.call(root, edge[k], h), pt.call(root, edge[k + 1], h), up, up, up)
		for s: float in [-1.0, 1.0]:
			for k in 2:
				var out := Vector3(-sin(a) * s, 0, cos(a) * s)
				B._quad(st, pt.call(rad[k], a + s * w[k], low), pt.call(rad[k], a + s * w[k], y), pt.call(rad[k + 1], a + s * w[k + 1], y), pt.call(rad[k + 1], a + s * w[k + 1], low), out)
		B._quad(st, pt.call(tip, a - w[2], low), pt.call(tip, a + w[2], low), pt.call(tip, a + w[2], y), pt.call(tip, a - w[2], y), Vector3(cos(a), 0, sin(a)))
		var b := a + step / 2.0
		B._quad(st, pt.call(root, a + w[0], low), pt.call(root, a + step - w[0], low), pt.call(root, a + step - w[0], y), pt.call(root, a + w[0], y), Vector3(cos(b), 0, sin(b)))
		if inner > 0.0:
			B._quad(st, pt.call(inner, a, low), pt.call(inner, a + step, low), pt.call(inner, a + step, y), pt.call(inner, a, y), -Vector3(cos(b), 0, sin(b)))
	if inner > 0.0:
		for i in spokes:
			var w := r * 0.075
			B._extrude(st, B._v2([-w, 0, w, 0, w * 0.75, -inner * 1.02, -w * 0.75, -inner * 1.02]), th, B._xf(Vector3(at.x, low, at.y)) * Transform3D(Basis(Vector3.UP, phase + TAU * i / spokes), Vector3.ZERO))
		B._cyl(st, r * 0.19, th * 1.3, B._xf(Vector3(at.x, y - th / 2.0, at.y)), 24)


static func _jewel(gold: SurfaceTool, ruby: SurfaceTool, at: Vector2, y: float, k := 1.0) -> void:
	B._rim(gold, B._v2([0.0007 * k, 0.0, 0.0008 * k, 0.00012, 0.0011 * k, 0.00012, 0.0012 * k, 0.0]), 22, _down(y, at))
	B._rim(ruby, B._v2([0.00018 * k, 0.00004, 0.0005 * k, 0.00010, 0.0008 * k, 0.0]), 20, _down(y, at))


## Tornillo azulado con su ranura.
static func _screw(st: SurfaceTool, slot: SurfaceTool, at: Vector2, y: float, r := 0.0007, up := false) -> void:
	var xf := B._xf(Vector3(at.x, y, at.y)) if up else _down(y, at)
	B._lathe(st, B._v2([r, 0.0, r, 0.00016, r * 0.82, 0.00026, 0.0, 0.00028]), 20, xf)
	B._box(slot, Vector3(r * 1.7, 0.00006, r * 0.28), xf * Transform3D(Basis(Vector3.UP, at.x * 400.0), Vector3(0, 0.00027, 0)))


static func _sector(from: float, to: float, r1: float, inner: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 21:
		out.append(Vector2.from_angle(deg_to_rad(lerpf(from, to, i / 20.0))) * r1)
	for p in inner:
		out.append(p)
	return out


## Ventana redonda abierta hacia el centro del movimiento.
static func _keyhole(at: Vector2, r: float, slot: float) -> PackedVector2Array:
	var d := -at.normalized()
	var s := Vector2(-d.y, d.x) * slot / 2.0
	var bar := PackedVector2Array([at - s, at + s, at + d * 0.02 + s, at + d * 0.02 - s])
	return Geometry2D.merge_polygons(B._circle(at, r, 40), bar)[0]


static func _color(part: PartInstance, c, metal := 1.0, rough := 0.18) -> StandardMaterial3D:
	return B.material_for(part.def, part.condition, c, metal, rough)


static func _logo(n: PartNode, part: PartInstance, family: String, r: float, h: float, xf: Transform3D, color, rough := 0.14) -> void:
	var st := B._st()
	for p in BrandLogo.scaled(family, r):
		B._bevel(st, p, h, minf(h * 0.4, r * 0.03), xf)
	n.add_mesh(st.commit(), _color(part, color, 1.0, rough))


## Letras grabadas en arco en una cara que mira al fondo; `mid`: ángulo del medio (0 = las 12).
static func _arc_text(n: PartNode, text: String, r: float, y: float, mid: float, size: float, color: Color) -> void:
	var step := size * 0.95 / r
	for i in text.length():
		if text[i] == " ":
			continue
		var a := mid + (i - (text.length() - 1) / 2.0) * step
		var out := Vector3(-sin(a), 0, -cos(a))
		B._label(n, text[i], out * r + Vector3(0, y, 0), Basis(Vector3(-cos(a), 0, sin(a)), out, Vector3(0, -1, 0)), size, color, true)


# --- Piezas -------------------------------------------------------------------

## La platina: el suelo del movimiento. En los esqueletos es un aro con brazos calados.
static func _plate(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	var st := B._st()
	var open: bool = look.get("open", false)
	if open:
		B._lathe(st, B._v2([0.0126, -0.0021, 0.0160, -0.0021, 0.0163, -0.0017, 0.0163, 0.0021, 0.0130, 0.0021, 0.0126, 0.0017, 0.0126, -0.0021]), 80)
		for a: float in [21.0, 95.0, 142.0, 229.0, 298.0, 332.0]:
			var d := Vector2.from_angle(deg_to_rad(a))
			var s := Vector2(-d.y, d.x)
			B._bevel(st, PackedVector2Array([d * 0.0018 - s * 0.0010, d * 0.0128 - s * 0.0006, d * 0.0128 + s * 0.0006, d * 0.0018 + s * 0.0010]), 0.0012, 0.0003, B._xf(Vector3(0, -0.0003, 0)))
		B._cyl(st, 0.0027, 0.0012, B._xf(Vector3(0, 0.0004, 0)), 32)
	else:
		B._lathe(st, B._v2([0.0, -0.0021, 0.0156, -0.0021, 0.0161, -0.0018, 0.0163, -0.0014, 0.0163, 0.0021, 0.0070, 0.0021, 0.0070, 0.0012, 0.0, 0.0012]), 80)  # con el hueco de la minutería
	var pm := B.material_for(part.def, part.condition)
	B._grain(pm, "perlage", 330.0, 0.5)
	n.add_mesh(st.commit(), pm)
	# Hacia la esfera: rubíes y tornillos (la minutería va aparte).
	var gold := B._st()
	var ruby := B._st()
	var screws := B._st()
	var slots := B._st()
	for p: Vector2 in ([] if open else [BALANCE, FOURTH * 1.02, ESCAPE]):
		B._lathe(ruby, B._v2([0.0007, 0.0, 0.0005, 0.0001, 0.0002, 0.00004]), 18, B._xf(Vector3(p.x, 0.0021, p.y)))
	for i in 3:
		_screw(screws, slots, Vector2.from_angle(TAU * i / 3.0 + 0.6) * 0.0146, 0.0021, 0.0007, true)
	# Hacia el fondo: los cojinetes donde apoyan los ejes.
	if not open:
		for p: Vector2 in [Vector2.ZERO, BARREL, THIRD, FOURTH] + ([] if look.get("quartz", false) else [ESCAPE, FORK, BALANCE]):
			_jewel(gold, ruby, p, FACE)
	if not open:
		# La mitad de arriba, que los puentes dejan a la vista: filete, marca y emblema de la casa.
		var tone: Color = part.def.proto_color
		B._rim(gold, B._v2([0.01495, 0.0, 0.01498, 0.00006, 0.01512, 0.00006, 0.01515, 0.0]), 72, _down(FACE))
		for p in BrandLogo.scaled(family, 0.0014, Vector2(0.0002, -0.0110)) if not look.get("quartz", false) else []:  # (el emblema se dibuja en espejo)
			B._bevel(gold, p, 0.00022, 0.00006, _down_logo(FACE))
		_arc_text(n, String(look["brand"]), 0.0138, FACE - 0.00004, -0.035, 0.00112, _ink(tone))
	if not open:
		n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	if not open:
		n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_cylinder_collider(0.0163, 0.0042)


## Barrilete: el tambor dentado con el muelle, y el emblema de la casa en la tapa.
static func _barrel(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var drum := B._st()
	_gear(drum, Vector2.ZERO, -0.0004, R_BARREL, GearTrain.TEETH[0], 0.00034, 0.0, 0.0054, 0)
	B._lathe(drum, B._v2([0.0055, 0.00040, 0.0055, 0.0011, 0.0052, 0.0013, 0.0044, 0.0013, 0.0043, 0.00115, 0.0, 0.00115]), 56, _down(0.0))
	moving.append([n.add_mesh(drum.commit(), _color(part, null)), WatchHands.DRUM, 0.0])
	var arbor := B._st()
	B._cyl(arbor, 0.0008, 0.0011, B._xf(Vector3(0, -0.0006, 0)), 20)
	B._rim(arbor, B._v2([0.0037, 0.0011, 0.0037, 0.0016, 0.0038, 0.0017, 0.0041, 0.0017, 0.0042, 0.0012]), 56, _down(0.0))
	n.add_mesh(arbor.commit(), _color(part, look.get("trim", B.STEEL), 1.0, 0.1))
	if AiPart.has("barrilete"):
		n.add_mesh(AiPart.disc("barrilete", 0.0044, -0.00136, 0.0003), AiPart.material("barrilete", part))
		arbor = B._st()
		B._lathe(arbor, B._v2([0.0034, 0.0011, 0.0034, 0.0014, 0.0, 0.0014]), 40, _down(0.0))
		n.add_mesh(arbor.commit(), _color(part, null))
	_logo(n, part, family, 0.0030, 0.00018, _down_logo(-0.00139 if AiPart.has("barrilete") else -0.00114), _over_brass(look))
	n.add_cylinder_collider(0.0064, 0.0013, Vector3(0, -0.00065, 0))


## Una rueda del tren con su eje y su piñón: 0 centro, 1 tercera, 2 cuarta. `joined`: las tres en una
## sola pieza (relojes antiguos), cada una en su sitio.
static func _train_wheel(n: PartNode, part: PartInstance, k: int, quartz: bool, joined := false) -> void:
	var moving: Array = n.get_meta("agujas", [])
	n.set_meta("agujas", moving)
	var spot: Vector2 = [Vector2.ZERO, THIRD, FOURTH][k]
	var at := Vector3(spot.x, 0, spot.y) if joined else Vector3.ZERO
	var brass := B._st()
	var steel := B._st()
	var kind: int = ([WatchHands.TICK_SLOW, WatchHands.TICK_THIRD, WatchHands.TICK] if quartz else [WatchHands.SLOW, WatchHands.THIRD, WatchHands.FOURTH])[k]
	const T := GearTrain.TEETH
	const P := GearTrain.PINION
	match k:
		0:
			_gear(brass, Vector2.ZERO, -0.00005, R_CENTER, T[1], 0.0002, 0.0, R_CENTER * 0.80)
			_gear(steel, Vector2.ZERO, -0.00038, 0.0008, P[1], 0.00038, _mesh_phase(0.0, T[0], (-BARREL).angle(), P[1]))
			B._cyl(steel, 0.00042, 0.0009, B._xf(Vector3(0, -0.00045, 0)), 16)
			# El segundero pasa por dentro de este eje: lo mueve la tercera rueda con otro piñón.
			var sweep := B._st()
			_gear(sweep, Vector2.ZERO, -0.00084, 0.00074, GearTrain.SWEEP_PINION, 0.00022, _mesh_phase(0.0, T[2], (-THIRD).angle(), GearTrain.SWEEP_PINION))
			B._cyl(sweep, 0.00024, 0.0006, B._xf(Vector3(0, -0.0011, 0)), 14)
			moving.append([n.add_mesh(sweep.commit(), _color(part, B.STEEL, 1.0, 0.12), at), WatchHands.SWEEP, 0.0])
		1:
			_gear(brass, Vector2.ZERO, -0.00085, R_THIRD, T[2], 0.0002, 0.0, R_THIRD * 0.80)
			_gear(steel, Vector2.ZERO, -0.00001, 0.0007, P[2], 0.00030, _mesh_phase(0.0, T[1], THIRD.angle(), P[2]))
			B._cyl(steel, 0.00030, 0.0014, B._xf(Vector3(0, -0.0007, 0)), 16)
		2:
			_gear(brass, Vector2.ZERO, -0.0005, R_FOURTH, T[3], 0.0002, 0.0, R_FOURTH * 0.78, 4)
			_gear(steel, Vector2.ZERO, -0.00080, 0.000741, P[3], 0.00030, _mesh_phase(0.0, T[2], (FOURTH - THIRD).angle(), P[3]))
			B._cyl(steel, 0.00028, 0.0014, B._xf(Vector3(0, -0.0007, 0)), 16)
	moving.append([n.add_mesh(brass.commit(), _color(part, GEAR if joined else null), at), kind, 0.0])
	moving.append([n.add_mesh(steel.commit(), _color(part, B.STEEL, 1.0, 0.12), at), kind, 0.0])
	n.add_cylinder_collider([R_CENTER, R_THIRD, R_FOURTH][k], 0.0004, at + Vector3(0, [-0.00015, -0.00095, -0.0006][k], 0))
	n.add_cylinder_collider(0.0008, 0.0012, at + Vector3(0, -0.0006, 0))


## Minutería, del lado de la esfera: el cañón que lleva el minutero, la rueda de minutos con su piñón
## y la rueda de horas. Doce vueltas del cañón son una de la rueda de horas.
static func _motion(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var way := MINUTES.angle()
	var cannon := B._st()
	_gear(cannon, Vector2.ZERO, 0.00050, 0.0009, GearTrain.CANNON, 0.00042)
	B._cyl(cannon, 0.00042, 0.0028, B._xf(Vector3(0, 0.0015, 0)), 18)
	moving.append([n.add_mesh(cannon.commit(), _color(part, B.STEEL, 1.0, 0.12)), WatchHands.CANNON, 0.0])
	var minute := B._st()
	_gear(minute, Vector2.ZERO, 0.00028, 0.0027, GearTrain.MINUTE_WHEEL, 0.0002, _mesh_phase(0.0, GearTrain.CANNON, way, GearTrain.MINUTE_WHEEL), 0.0027 * 0.62, 3)
	_gear(minute, Vector2.ZERO, 0.00072, 0.00072, GearTrain.MINUTE_PINION, 0.00036)
	B._cyl(minute, 0.0002, 0.0009, B._xf(Vector3(0, 0.00045, 0)), 12)
	moving.append([n.add_mesh(minute.commit(), _color(part, null), Vector3(MINUTES.x, 0, MINUTES.y)), WatchHands.MINUTE_WHEEL, 0.0])
	var hour := B._st()
	_gear(hour, Vector2.ZERO, 0.00066, 0.00288, GearTrain.HOUR_WHEEL, 0.0002, _mesh_phase(0.0, GearTrain.MINUTE_PINION, way + PI, GearTrain.HOUR_WHEEL), 0.00288 * 0.66, 3)
	B._cyl(hour, 0.00068, 0.0018, B._xf(Vector3(0, 0.0014, 0)), 22)
	moving.append([n.add_mesh(hour.commit(), _color(part, null)), WatchHands.HOUR_WHEEL, 0.0])
	n.add_cylinder_collider(0.0032, 0.0008, Vector3(0, 0.0004, 0))
	n.add_cylinder_collider(0.0027, 0.0006, Vector3(MINUTES.x, 0.0003, MINUTES.y))


## Tija: la varilla que une la corona con el movimiento, con el piñón corredizo que da cuerda.
static func _stem(n: PartNode, part: PartInstance) -> void:
	var st := B._st()
	var lie := Basis(Vector3.BACK, PI / 2.0)
	B._lathe(st, B._v2([0.0, -0.0044, 0.00036, -0.0043, 0.00036, -0.0012, 0.00052, -0.0011, 0.00052, -0.0004, 0.00036, -0.0003, 0.00036, 0.0016, 0.00024, 0.0017, 0.00024, 0.0021, 0.00036, 0.0022, 0.00036, 0.0040, 0.0, 0.0041]), 18, Transform3D(lie, Vector3.ZERO))
	var prof := B._v2([0.00036, 0.0018, 0.0009, 0.0018, 0.0009, 0.0036, 0.00036, 0.0036])
	B._lathe(st, prof, 24, Transform3D(lie, Vector3.ZERO))
	for i in 12:
		B._box(st, Vector3(0.0017, 0.0002, 0.00018), Transform3D(Basis(Vector3.RIGHT, TAU * i / 12.0), Vector3(-0.0027, 0, 0)) * B._xf(Vector3(0, 0.00092, 0)))
	n.add_mesh(st.commit(), _color(part, null, 1.0, 0.14))
	n.add_box_collider(Vector3(0.0088, 0.0020, 0.0020))


## Muelle real suelto: la cinta de acero enrollada con su gancho.
static func _mainspring(n: PartNode, part: PartInstance) -> void:
	var st := B._st()
	const COILS := 8.0
	const Y0 := -0.00044
	const Y1 := -0.00108
	var path: Array[Vector2] = []
	for i in 241:
		var t := i / 240.0
		path.append(Vector2.from_angle(TAU * COILS * t) * lerpf(0.0011, 0.0050, pow(t, 0.8)))
	path.append(path[-1] + Vector2(0.0002, 0.0006))
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var na := Vector3(a.x, 0, a.y).normalized()
		var nb := Vector3(b.x, 0, b.y).normalized()
		for s: float in [-1.0, 1.0]:
			var oa := a + a.normalized() * 0.00004 * s
			var ob := b + b.normalized() * 0.00004 * s
			var q := [Vector3(oa.x, Y0, oa.y), Vector3(ob.x, Y0, ob.y), Vector3(ob.x, Y1, ob.y), Vector3(oa.x, Y1, oa.y)]
			B._tri(st, q[0], q[1], q[2], na * s, nb * s, nb * s)
			B._tri(st, q[0], q[2], q[3], na * s, nb * s, na * s)
		var e := a.normalized() * 0.00004
		var f := b.normalized() * 0.00004
		B._quad(st, Vector3(a.x - e.x, Y1, a.y - e.y), Vector3(b.x - f.x, Y1, b.y - f.y), Vector3(b.x + f.x, Y1, b.y + f.y), Vector3(a.x + e.x, Y1, a.y + e.y), Vector3.DOWN)
	n.add_mesh(st.commit(), _color(part, null, 1.0, 0.16))
	n.add_cylinder_collider(0.0051, 0.0008, Vector3(0, -0.0007, 0))


## Un tornillo de puente, con su vástago.
static func _one_screw(n: PartNode, part: PartInstance) -> void:
	var st := B._st()
	var slot := B._st()
	_screw(st, slot, Vector2.ZERO, 0.0, 0.00075)
	B._lathe(st, B._v2([0.0, -0.0013, 0.00030, -0.0012, 0.00040, -0.0011, 0.00034, -0.0010, 0.00040, -0.0009, 0.00034, -0.0008, 0.00040, -0.0007, 0.00034, -0.0006, 0.00040, -0.0005, 0.00034, -0.0004, 0.00034, 0.0]), 14, _down(0.0))
	n.add_mesh(st.commit(), _color(part, null, 1.0, 0.16))
	n.add_mesh(slot.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	n.add_cylinder_collider(0.0010, 0.0014, Vector3(0, 0.0002, 0))


## Espiral del volante: seis vueltas de alambre azulado.
static func _hairspring(n: PartNode, part: PartInstance, y: float) -> void:
	var spiral := B._st()
	var turns: Array = []
	for k in 85:
		var a := TAU * 6.0 * k / 84.0
		turns.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.0005, 0.0031, k / 84.0) + Vector3(0, y, 0))
	B._tube(spiral, turns, 0.00006, 4)
	n.add_mesh(spiral.commit(), _color(part, Color(0.12, 0.25, 0.75), 1.0, 0.25))
	if part.def.category == PartDef.Category.HAIRSPRING:
		var ends := B._st()
		B._rim(ends, B._v2([0.00030, 0.0, 0.00030, 0.0002, 0.0006, 0.0002, 0.0006, 0.0]), 18, _down(y + 0.0001))
		B._box(ends, Vector3(0.0006, 0.0003, 0.0004), B._xf(Vector3(0.0032, y, 0)))
		n.add_mesh(ends.commit(), _color(part, GEAR))
		n.add_cylinder_collider(0.0032, 0.0004, Vector3(0, y, 0))


## Cuello de cisne: el muelle curvo que afina la marcha sin que se corra sola.
static func _regulator(n: PartNode, part: PartInstance) -> void:
	var st := B._st()
	var d := BALANCE.normalized()
	var s := Vector2(-d.y, d.x)
	const Y := -0.0026
	B._rim(st, B._v2([0.0013, 0.0, 0.0013, 0.00012, 0.0019, 0.00012, 0.0019, 0.0]), 32, _down(Y))
	var index := PackedVector2Array([d * 0.0017 - s * 0.0003, d * 0.0017 + s * 0.0003, d * 0.0044 + s * 0.0011, d * 0.0046 + s * 0.0009])
	B._bevel(st, index, 0.00014, 0.00004, _down(Y))
	var neck: Array = []
	for i in 25:
		var a := lerpf(-1.1, 2.5, i / 24.0)
		var p := d * 0.0035 + s * -0.0011 + (d * cos(a) + s * sin(a)) * 0.0017
		neck.append(Vector3(p.x, Y - 0.0001, p.y))
	B._tube(st, neck, 0.00016, 6)
	n.add_mesh(st.commit(), _color(part, null, 1.0, 0.1))
	var screws := B._st()
	var slots := B._st()
	_screw(screws, slots, d * 0.0043 - s * 0.0024, Y, 0.0005)
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	n.add_cylinder_collider(0.0030, 0.0004, Vector3(d.x * 0.0015, Y - 0.0002, d.y * 0.0015))


## Fuerza constante: una jaulita con su muelle sobre la cuarta rueda, que se rearma a cada rato y le
## da al escape siempre el mismo empujón.
static func _remontoir(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var st := B._st()
	const Y := -0.00112
	B._rim(st, B._v2([0.0020, 0.0, 0.0020, 0.0002, 0.0025, 0.0002, 0.0025, 0.0]), 36, _down(Y))
	for i in 3:
		B._bevel(st, B._v2([-0.0002, 0.0003, 0.0002, 0.0003, 0.00014, 0.0022, -0.00014, 0.0022]), 0.0002, 0.00005, _down(Y, Vector2.ZERO, TAU * i / 3.0))
	B._cyl(st, 0.0005, 0.00026, B._xf(Vector3(0, Y - 0.00012, 0)), 16)
	moving.append([n.add_mesh(st.commit(), _color(part, null, 1.0, 0.12)), WatchHands.FOURTH, 0.0])
	var coil := B._st()
	var turns: Array = []
	for k in 57:
		turns.append(Vector3(cos(TAU * 4.0 * k / 56.0), 0, sin(TAU * 4.0 * k / 56.0)) * lerpf(0.0005, 0.0019, k / 56.0) + Vector3(0, Y - 0.00005, 0))
	B._tube(coil, turns, 0.00005, 4)
	moving.append([n.add_mesh(coil.commit(), _color(part, Color(0.12, 0.25, 0.75), 1.0, 0.25)), WatchHands.FOURTH, 0.0])
	n.add_cylinder_collider(0.0025, 0.0003, Vector3(0, Y - 0.00012, 0))


## Aro que sujeta el movimiento dentro de la caja.
static func _ring(n: PartNode, part: PartInstance) -> void:
	var st := B._st()
	B._rim(st, B._v2([0.0164, -0.0010, 0.0164, 0.0010, 0.0166, 0.0012, 0.0174, 0.0012, 0.0176, 0.0010, 0.0176, -0.0010]), 80, _down(-0.0009))
	n.add_mesh(st.commit(), _color(part, null, 1.0, 0.2))
	var screws := B._st()
	var slots := B._st()
	for i in 3:
		_screw(screws, slots, Vector2.from_angle(TAU * i / 3.0 + 0.3) * 0.0170, -0.0021, 0.00042)
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	n.add_ring_collider(0.0164, 0.0178, 0.0024, Vector3(0, -0.0009, 0))


## Dedo del puente: sale del borde y sostiene el eje de una rueda sin taparla.
static func _finger(at: Vector2) -> PackedVector2Array:
	var d := at.normalized()
	var s := Vector2(-d.y, d.x)
	var bar := PackedVector2Array([at - s * 0.0007, at - s * 0.0007 + d * 0.003, at + d * 0.02 - s * 0.0030, at + d * 0.02 + s * 0.0030, at + s * 0.0007 + d * 0.003, at + s * 0.0007])
	return Geometry2D.merge_polygons(B._circle(at, 0.0013, 24), bar)[0]


## Tinta que se lee sobre un metal: oscura en los claros, crema en los oscuros.
static func _ink(tone: Color) -> Color:
	return Color(0.07, 0.07, 0.09) if tone.get_luminance() > 0.45 else Color(0.97, 0.88, 0.66)


## Los dos puentes que sujetan barrilete y ruedas: rayado, cantos pulidos, rubíes y tornillos.
static func _bridges(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	var st := B._st()
	var stripes := B._st()
	var gold := B._st()
	var ruby := B._st()
	const TH := 0.0007
	# El de las ruedas llega hasta el eje del centro; los otros dos ejes van en dos dedos sobre una ventana grande.
	var hub := B._circle(Vector2.ZERO, 0.0019, 28)
	var right: PackedVector2Array = Geometry2D.merge_polygons(_sector(-48, 90, 0.0157, [Vector2(0.0002, 0.0010), Vector2(0.0008, -0.0014)]), hub)[0]
	var window: PackedVector2Array = Geometry2D.merge_polygons(B._circle(THIRD, 0.0045, 48), B._circle(FOURTH, 0.0040, 40))[0]
	window = Geometry2D.clip_polygons(window, hub)[0]
	for p: Vector2 in [THIRD, FOURTH]:
		window = Geometry2D.clip_polygons(window, _finger(p))[0]
	for e in [[Geometry2D.clip_polygons(_sector(96, 186, 0.0157, [Vector2(-0.0015, -0.0014), Vector2(-0.0006, 0.0020)]), B._circle(Vector2.ZERO, 0.0023, 28))[0], _keyhole(BARREL, 0.0043, 0.0034)],
			[right, window]]:
		for poly: PackedVector2Array in Geometry2D.clip_polygons(e[0], e[1]):
			B._bevel(st, poly, TH, 0.00026, _down(0.0))
			var inner: Array = []  # el rayado deja libre la orilla, que es donde va grabado el calibre
			for f in Geometry2D.offset_polygon(poly, -0.0004):
				inner.append_array(Geometry2D.intersect_polygons(f, B._circle(Vector2.ZERO, 0.0127 if look.get("glass_back", false) else 0.0128, 64)))
			var x := -0.026
			while x < 0.026:
				for f: PackedVector2Array in inner:
					for q in Geometry2D.intersect_polygons(f, B._v2([x, -0.02, x + 0.0008, -0.02, x + 0.0088, 0.02, x + 0.008, 0.02])):
						var size := 0.0
						for i in q.size():
							size += q[i].cross(q[(i + 1) % q.size()]) / 2.0
						if absf(size) > 6e-7:  # sin astillas en los dedos ni en las puntas
							B._extrude(stripes, q, 0.00003, _down(-TH))
				x += 0.0016
		var hull := PackedVector3Array()
		for p in e[0]:
			hull.append(Vector3(p.x, 0, p.y))
			hull.append(Vector3(p.x, -TH, p.y))
		n.add_convex_collider(hull)
	for p: Vector2 in [Vector2.ZERO, THIRD, FOURTH]:
		_jewel(gold, ruby, p, -TH - 0.00002)
	var bm := _color(part, null, 1.0, 0.22)
	n.add_mesh(st.commit(), bm)
	var tone: Color = part.def.proto_color
	n.add_mesh(stripes.commit(), _color(part, tone.lightened(0.28), 1.0, 0.42))
	n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	var ink := _ink(tone)
	var small := 0.0011 if look.get("glass_back", false) else 0.0013
	var r := 0.0137 if look.get("glass_back", false) else 0.0140  # que no lo tape el aro del cristal
	_arc_text(n, "CAL. " + String(look.get("calibre", look.get("mark", ""))), r, -TH - 0.00006, PI + 0.70, small, ink)
	_arc_text(n, "%d RUBÍES" % int(look["rubies"]), r, -TH - 0.00006, PI - 0.82, small, ink)


## Rueda de escape: quince dientes en punta, el piñón de ocho que la mueve y su puentecito. En los
## relojes sencillos lleva también el áncora.
static func _escapement(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	const Y := -0.00103
	const TH := 0.00018
	var way := (FORK - ESCAPE).angle()
	var wheel := B._st()
	B._lathe(wheel, B._v2([R_ESCAPE * 0.62, 0, R_ESCAPE * 0.76, 0, R_ESCAPE * 0.76, TH, R_ESCAPE * 0.62, TH, R_ESCAPE * 0.62, 0]), 40, B._xf(Vector3(0, Y, 0)))
	for i in GearTrain.TEETH[4]:  # con las paletas a 30 grados de cada lado, un diente queda siempre apoyado
		var r := R_ESCAPE
		B._extrude(wheel, B._v2([-0.00022, -r * 0.72, 0.00024, -r * 0.72, 0.00005, -r, -0.00005, -r]), TH, Transform3D(Basis(Vector3.UP, -(way + deg_to_rad(30.0) + PI / 2.0 + TAU * i / 15.0)), Vector3(0, Y, 0)))
	for i in 4:
		B._box(wheel, Vector3(0.0002, TH, R_ESCAPE * 1.3), Transform3D(Basis(Vector3.UP, PI / 4 * i), Vector3(0, Y + TH / 2.0, 0)))
	moving.append([n.add_mesh(wheel.commit(), _color(part, null, 1.0, 0.12)), WatchHands.ESCAPE, 0.0])
	var pinion := B._st()
	_gear(pinion, Vector2.ZERO, -0.00046, 0.000418, GearTrain.PINION[4], 0.00028, _mesh_phase(0.0, GearTrain.TEETH[3], (ESCAPE - FOURTH).angle(), GearTrain.PINION[4]))
	B._cyl(pinion, 0.00018, 0.0012, B._xf(Vector3(0, -0.0007, 0)), 14)
	moving.append([n.add_mesh(pinion.commit(), _color(part, B.STEEL, 1.0, 0.1)), WatchHands.ESCAPE, 0.0])
	_cock(n, part, ESCAPE, -0.00128, 0.13, 0.0008)
	if not part.def.bare:
		_fork(n, part, FORK - ESCAPE)
	n.add_cylinder_collider(0.0026, 0.0012, Vector3(0, -0.0010, 0))


## Puentecito que nace en el borde de la platina y sostiene un eje.
static func _cock(n: PartNode, part: PartInstance, at: Vector2, y: float, half: float, r: float) -> void:
	var st := B._st()
	var d := at.normalized()
	var s := Vector2(-d.y, d.x)
	var poly := PackedVector2Array()
	for i in 9:
		var a := lerpf(-PI / 2, PI / 2, i / 8.0)
		poly.append(-d * cos(a) * r + s * sin(a) * r)
	for i in 7:
		poly.append(d.rotated(lerpf(half, -half, i / 6.0)) * 0.0154 - at)
	B._bevel(st, poly, 0.0004, 0.00012, _down(y))
	n.add_mesh(st.commit(), _color(part, B.STEEL, 1.0, 0.2))
	var gold := B._st()
	var ruby := B._st()
	_jewel(gold, ruby, Vector2.ZERO, y - 0.0004, 0.55)
	n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	var screws := B._st()
	var slots := B._st()
	_screw(screws, slots, d * (0.0140 - at.length()), y - 0.0004, 0.0006)
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))


## Áncora: dos paletas de rubí que frenan la rueda de escape y una horquilla larga que llega hasta la
## clavija del volante.
static func _fork(n: PartNode, part: PartInstance, at: Vector2) -> void:
	var moving: Array = n.get_meta("agujas", [])
	n.set_meta("agujas", moving)
	var turn := (BALANCE - FORK).angle()  # +x de la pieza mira al volante
	const Y := -0.00082
	var pin := Vector3(at.x, 0, at.y)
	var reach := (GearTrain.FORK_REACH - GearTrain.ROLLER) / 1000.0
	var back := FORK.distance_to(ESCAPE)
	var steel := B._st()
	var ruby := B._st()
	var hub := _down(Y, Vector2.ZERO) * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		var tip := Vector2(R_ESCAPE * cos(deg_to_rad(30.0)) - back, s * R_ESCAPE * 0.5)  # donde la paleta toca los dientes
		var arm := PackedVector2Array([Vector2(0.0002, 0.0), Vector2(0.0002, s * 0.0004), tip + Vector2(0.0006, s * 0.00034), tip + Vector2(0.0001, s * 0.00040), tip + Vector2(0.0002, s * 0.00006), Vector2(-0.0004, 0.0)])
		B._bevel(steel, arm, 0.00022, 0.00006, hub)
		B._box(ruby, Vector3(0.00034, 0.00024, 0.00060), hub * Transform3D(Basis(Vector3.UP, s * 0.5), Vector3(tip.x + 0.0001, 0.00013, tip.y + s * 0.0002)))
	B._bevel(steel, PackedVector2Array([Vector2(0, -0.00028), Vector2(reach * 0.86, -0.00014), Vector2(reach * 0.93, -0.00062), Vector2(reach + 0.0006, -0.00066), Vector2(reach + 0.0003, -0.00030), Vector2(reach - 0.0002, -0.00024),
		Vector2(reach - 0.0002, 0.00024), Vector2(reach + 0.0003, 0.00030), Vector2(reach + 0.0006, 0.00066), Vector2(reach * 0.93, 0.00062), Vector2(reach * 0.86, 0.00014), Vector2(0, 0.00028)]), 0.00022, 0.00006, hub)
	B._cyl(steel, 0.0005, 0.0003, B._xf(Vector3(0, Y - 0.0001, 0)), 18)
	B._cyl(steel, 0.0002, 0.0011, B._xf(Vector3(0, -0.0007, 0)), 12)
	moving.append([n.add_mesh(steel.commit(), _color(part, B.STEEL, 1.0, 0.1), pin), WatchHands.FORK, 0.0])
	moving.append([n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06), pin), WatchHands.FORK, 0.0])
	n.add_box_collider(Vector3(reach + 0.002, 0.0008, 0.0022), pin + Vector3(cos(turn), 0, sin(turn)) * (reach / 2.0 - 0.0006) + Vector3(0, -0.0009, 0), Vector3(0, -turn, 0))


## Volante con espiral, tornillos de oro y su puente con el amortiguador.
static func _balance(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var y := -0.0014
	var wheel := B._st()
	B._lathe(wheel, B._v2([0.0040, -0.0003, 0.0047, -0.0003, 0.0047, 0.0002, 0.0040, 0.0002, 0.0040, -0.0003]), 56)
	for k in 3:
		B._extrude(wheel, B._v2([-0.0003, 0, 0.0003, 0, 0.0002, -0.0042, -0.0002, -0.0042]), 0.00022, B._xf(Vector3(0, -0.00012, 0), Vector3(0, TAU * k / 3.0, 0)))
	for k in 10:
		var a := TAU * k / 10.0
		B._cyl(wheel, 0.00032, 0.0006, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, PI / 2), Vector3(cos(a), 0, sin(a)) * 0.0049), 12)
	B._cyl(wheel, 0.0004, 0.0024, B._xf(Vector3(0, 0.0004, 0)), 14)
	if AiPart.has("volante"):
		moving.append([n.add_mesh(AiPart.disc("volante", 0.0050, -0.0004, 0.0007), AiPart.material("volante", part), Vector3(0, y, 0)), WatchHands.BALANCE, 0.0])
	else:
		moving.append([n.add_mesh(wheel.commit(), _color(part, null, 1.0, 0.14), Vector3(0, y, 0)), WatchHands.BALANCE, 0.0])
	# El platillo con la clavija de rubí que mueve el áncora.
	var roller := B._st()
	B._cyl(roller, 0.0014, 0.00012, B._xf(Vector3(0, -0.00112, 0)), 28)
	moving.append([n.add_mesh(roller.commit(), _color(part, B.STEEL, 1.0, 0.15)), WatchHands.BALANCE, 0.0])
	var pin := B._st()
	var toward := (FORK - BALANCE).normalized() * GearTrain.ROLLER / 1000.0
	B._cyl(pin, 0.00018, 0.0004, B._xf(Vector3(toward.x, -0.0009, toward.y)), 12)
	moving.append([n.add_mesh(pin.commit(), _color(part, RUBY, 0.0, 0.06)), WatchHands.BALANCE, 0.0])
	if not part.def.bare:
		_hairspring(n, part, y - 0.0005)
	# Puente: nace en el borde de la platina y llega al centro del volante.
	var cock := B._st()
	var d := BALANCE.normalized()
	var s := Vector2(-d.y, d.x)
	var poly := PackedVector2Array()
	for i in 11:
		var a := lerpf(-PI / 2, PI / 2, i / 10.0)
		poly.append(-d * cos(a) * 0.0013 + s * sin(a) * 0.0013)
	# El brazo se abre en curva hasta el pie, que sigue el borde de la platina.
	for p in B._bezier(Vector2(0.0011, 0.0013), Vector2(0.0030, 0.0013), Vector2(0.0037, 0.0024), 6):
		poly.append(d * p.x + s * p.y)
	for i in 9:
		poly.append(d.rotated(lerpf(0.17, -0.17, i / 8.0)) * 0.0154 - BALANCE)
	for p in B._bezier(Vector2(0.0037, -0.0024), Vector2(0.0030, -0.0013), Vector2(0.0011, -0.0013), 6):
		poly.append(d * p.x + s * p.y)
	B._bevel(cock, poly, 0.0005, 0.0002, _down(y - 0.0007))
	n.add_mesh(cock.commit(), _color(part, B.STEEL, 1.0, 0.2))
	var gold := B._st()
	var ruby := B._st()
	var screws := B._st()
	var slots := B._st()
	_jewel(gold, ruby, Vector2.ZERO, y - 0.0012, 1.05)
	for k in 3:  # muelle del amortiguador
		B._box(gold, Vector3(0.0003, 0.00008, 0.0008), Transform3D(Basis(Vector3.UP, TAU * k / 3.0), Vector3(0, y - 0.00134, 0)) * B._xf(Vector3(0, 0, 0.0006)))
	_screw(screws, slots, d * 0.0042, y - 0.0012, 0.0006)
	n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	n.add_cylinder_collider(0.0052, 0.0016, Vector3(0, -0.0018, 0))


## Rotor: contrapeso pesado con el nombre de la casa y el emblema en el centro.
static func _rotor(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var metal := B._st()
	var rim := PackedVector2Array()
	for k in 33:
		rim.append(Vector2.from_angle(deg_to_rad(lerpf(-6.0, 186.0, k / 32.0))) * 0.0153)
	for k in 33:
		rim.append(Vector2.from_angle(deg_to_rad(lerpf(186.0, -6.0, k / 32.0))) * 0.0114)
	B._bevel(metal, rim, 0.0009, 0.00022, _down(-0.0001))
	var ai := "rotor_" + family
	for a: float in [15.0, 52.0, 90.0, 128.0, 165.0] if not AiPart.has(ai) else []:
		var d := Vector2.from_angle(deg_to_rad(a))
		var s := Vector2(-d.y, d.x)
		B._bevel(metal, PackedVector2Array([d * 0.0030 - s * 0.0009, d * 0.0118 - s * 0.0005, d * 0.0118 + s * 0.0005, d * 0.0030 + s * 0.0009]), 0.0005, 0.00015, _down(-0.0003))
	B._lathe(metal, B._v2([0.0046, 0.0, 0.0047, 0.0006, 0.0044, 0.0008, 0.0, 0.0008]), 48, _down(-0.0001))
	if AiPart.has(ai):  # el calado de Triverse; el centro liso de encima lleva el emblema
		metal = B._st()
		B._lathe(metal, B._v2([0.0047, 0.0, 0.0048, 0.0010, 0.0045, 0.0012, 0.0, 0.0012]), 48, _down(-0.0001))
		var body := AiPart.rotor(ai, 0.0153, -0.0001, 0.0009)
		moving.append([n.add_mesh(body, AiPart.material(ai, part)), WatchHands.ROTOR, 0.0])
	moving.append([n.add_mesh(metal.commit(), _color(part, null, 1.0, 0.18)), WatchHands.ROTOR, 0.0])
	var logo := B._st()
	for p in BrandLogo.scaled(family, 0.0034):
		B._bevel(logo, p, 0.00016, 0.00006, _down_logo(-0.0013 if AiPart.has(ai) else -0.0009))
	var tone: Color = part.def.proto_color
	moving.append([n.add_mesh(logo.commit(), _color(part, tone.darkened(0.72) if tone.get_luminance() > 0.35 else GEAR, 0.8, 0.3)), WatchHands.ROTOR, 0.0])
	var ink := Color(0.16, 0.12, 0.06) if tone.get_luminance() > 0.35 else Color(0.92, 0.8, 0.5)
	if not AiPart.has(ai):  # con el calado de Triverse la marca ya va en el centro y en el aro del fondo
		_arc_text(n, String(look["brand"]), 0.0133, -0.00104, PI, 0.0018, ink)
	for l in n.get_children():
		if l is Label3D:
			moving.append([_pivot(n, l), WatchHands.ROTOR, 0.0])
	var hull := PackedVector3Array()
	for p in rim.slice(0, 33):
		hull.append(Vector3(p.x, -0.0001, p.y))
		hull.append(Vector3(p.x, -0.0010, p.y))
	n.add_convex_collider(hull)


## Cuelga un rótulo de un eje en el centro, para que gire con su pieza.
static func _pivot(n: PartNode, l: Node3D) -> Node3D:
	var p := Node3D.new()
	n.remove_child(l)
	p.add_child(l)
	n.add_child(p)
	return p


## El módulo de la función, entre la platina y la esfera (mira hacia arriba; medio milímetro de alto).
static func _module(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	var kind: String = look["module"]
	var base := B._st()
	var wheels := B._st()
	var steel := B._st()
	var extra := B._st()
	var screws := B._st()
	var slots := B._st()
	var extra_color := Color(0.05, 0.1, 0.34)
	if kind != "repeater":
		B._lathe(base, B._v2([0.0014, 0.0, 0.0150, 0.0, 0.0153, 0.0001, 0.0153, 0.00025, 0.0150, 0.0003, 0.0014, 0.0003, 0.0014, 0.0]), 72)
		for i in 4:
			_screw(screws, slots, Vector2.from_angle(TAU * i / 4.0 + 0.4) * 0.0139, 0.0003, 0.0007, true)
	const Y := 0.00062
	match kind:
		"reserve":  # diferencial y cremallera
			for w in [[Vector2(-0.0062, 0.0020), 0.0042, 44], [Vector2(0.0024, 0.0062), 0.0034, 34], [Vector2(0.0072, -0.0020), 0.0028, 28]]:
				_wheel(wheels, w[0], Y, w[1], w[2])
			B._bevel(steel, _sector(200, 335, 0.0118, _arc_back(335, 200, 0.0102)), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"gmt":  # corona de 24 horas
			_wheel(wheels, Vector2.ZERO, Y, 0.0122, 96, 0.00025, 6)
			_wheel(wheels, Vector2(0.0030, 0.0060), 0.00034 + 0.0003, 0.0026, 26)
			for i in 24:
				B._box(extra, Vector3(0.0003, 0.00005, 0.0012 if i % 6 == 0 else 0.0007), Transform3D(Basis(Vector3.UP, TAU * i / 24.0), Vector3(0, Y + 0.00003, 0)) * B._xf(Vector3(0, 0, -0.0103)))
		"moon":  # disco de dos lunas, de 59 dientes
			_wheel(wheels, Vector2(0, 0.0074), 0.0005, 0.0062, 59, 0.0002)
			B._cyl(extra, 0.0052, 0.00012, B._xf(Vector3(0, 0.00056, 0.0074)), 48)
			for s: float in [-1.0, 1.0]:
				B._cyl(wheels, 0.0016, 0.00012, B._xf(Vector3(s * 0.0028, 0.00066, 0.0074)), 28)
			_wheel(wheels, Vector2(-0.0050, -0.0052), Y, 0.0036, 36)
			B._bevel(steel, B._v2([0.0030, -0.0100, 0.0040, -0.0100, 0.0072, -0.0020, 0.0060, 0.0010, 0.0062, -0.0022]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"chrono":  # rueda de pilares, corazones y palancas
			for i in 6:
				B._bevel(steel, B._v2([-0.0004, -0.0020, 0.0004, -0.0020, 0.0006, -0.0010, -0.0006, -0.0010]), 0.0006, 0.0001, Transform3D(Basis(Vector3.UP, TAU * i / 6.0), Vector3(0.0088, 0.0003, -0.0050)))
			_wheel(steel, Vector2(0.0088, -0.0050), 0.00045, 0.0023, 18)
			for p: Vector2 in [Vector2(0.0083, 0.0024), Vector2(0, 0.0083), Vector2(-0.0083, 0.0)]:
				_wheel(wheels, p, 0.0005, 0.0032, 36)
				B._bevel(steel, B._v2([p.x, p.y + 0.0016, p.x + 0.0014, p.y - 0.0002, p.x + 0.0009, p.y - 0.0013, p.x, p.y - 0.0007, p.x - 0.0009, p.y - 0.0013, p.x - 0.0014, p.y - 0.0002]), 0.0002, 0.00006, B._xf(Vector3(0, 0.00052, 0)))
			B._bevel(steel, B._v2([0.0070, -0.0082, 0.0078, -0.0090, -0.0050, -0.0110, -0.0110, -0.0060, -0.0100, -0.0054, -0.0044, -0.0098]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
			B._bevel(steel, B._v2([0.0066, -0.0040, 0.0068, -0.0050, -0.0040, -0.0052, -0.0060, -0.0026, -0.0050, -0.0022, -0.0034, -0.0042]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"world":  # corona día y noche
			_wheel(wheels, Vector2.ZERO, 0.0005, 0.0136, 96, 0.0002, 8)
			B._band(extra, 0.0098, 0.0122, 0.00054, PI / 2, PI * 1.5)
			_wheel(wheels, Vector2(0.0042, 0.0050), Y, 0.0030, 30)
		"perpetual":  # leva de cuatro años, ruedas de días, meses y fecha
			for w in [[Vector2(-0.0083, 0), 0.0036, 28], [Vector2(0.0083, 0), 0.0036, 48], [Vector2(0, 0.0082), 0.0044, 31]]:
				_wheel(wheels, w[0], 0.0005, w[1], w[2])
			var cam := PackedVector2Array()
			for i in 96:
				cam.append(Vector2(0.0083, 0) + Vector2.from_angle(TAU * i / 96.0) * (0.0026 - 0.0005 * float((i / 4) % 5 == 1) - 0.0002 * float((i / 4) % 3 == 0)))
			B._bevel(steel, cam, 0.00022, 0.00005, B._xf(Vector3(0, 0.00052, 0)))
			for poly in [B._v2([-0.0020, -0.0112, 0.0014, -0.0116, 0.0058, -0.0040, 0.0050, -0.0034, 0.0006, -0.0094, -0.0060, -0.0030, -0.0068, -0.0036]),
					B._v2([-0.0024, 0.0020, -0.0016, 0.0014, 0.0040, 0.0036, 0.0036, 0.0046])]:
				B._bevel(steel, poly, 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"jump":  # estrella de doce puntas, trinquete y el disco de las horas
			_wheel(wheels, Vector2.ZERO, 0.00055, 0.0124, 72, 0.0002, 6)
			B._bevel(steel, _star12(0.0058, 0.0040), 0.0003, 0.0001, B._xf(Vector3(0, 0.0004, 0)))
			_wheel(wheels, Vector2(0.0074, 0.0050), Y, 0.0028, 28)
			B._bevel(steel, B._v2([-0.0056, -0.0012, -0.0068, -0.0018, -0.0094, 0.0044, -0.0060, 0.0088, -0.0052, 0.0082, -0.0078, 0.0044]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
			_screw(screws, slots, Vector2(-0.0060, 0.0080), 0.0006, 0.0007, true)
		"regatta":  # aro de colores y su tren
			B._band(extra, 0.0110, 0.0146, 0.00056, deg_to_rad(-124.0), deg_to_rad(-40.0))
			extra_color = Color(0.05, 0.2, 0.62)
			B._rim(steel, B._v2([0.0106, 0.0003, 0.0106, 0.0005, 0.0148, 0.0005, 0.0148, 0.0003]), 72)
			for w in [[Vector2(0.0, 0.0), 0.0050, 60], [Vector2(0.0058, 0.0052), 0.0030, 30], [Vector2(-0.0064, 0.0044), 0.0026, 26]]:
				_wheel(wheels, w[0], Y, w[1], w[2])
		"retro":  # caracol de 31 días, cremallera y el muelle que la devuelve
			var snail := PackedVector2Array()
			for i in 62:
				snail.append(Vector2(-0.0058, -0.0030) + Vector2.from_angle(TAU * i / 62.0) * (0.0022 + 0.00006 * floorf(i / 2.0)))
			B._bevel(steel, snail, 0.0003, 0.00006, B._xf(Vector3(0, 0.0003, 0)))
			_wheel(wheels, Vector2(0, 0.0040), Y, 0.0030, 32)
			B._bevel(wheels, _sector(20, 160, 0.0128, _arc_back(160, 20, 0.0112)), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
			var coil: Array = []
			for i in 61:
				coil.append(Vector3(0.0062, 0.0005, -0.0050) + B._polar(0.0008 + 0.0026 * i / 60.0, TAU * 3.0 * i / 60.0, 0.0))
			B._tube(extra, coil, 0.0001, 4)
		"orbit":  # cuatro ruedas, una por planeta, con sus piñones
			for w in [[Vector2(0.0, 0.0), 0.0040, 40], [Vector2(0.0078, 0.0026), 0.0038, 48], [Vector2(-0.0062, 0.0056), 0.0040, 52], [Vector2(-0.0050, -0.0072), 0.0044, 58], [Vector2(0.0056, -0.0070), 0.0036, 36]]:
				_wheel(wheels, w[0], Y, w[1], w[2], 0.00022, 5)
				B._cyl(steel, w[1] * 0.3, 0.0003, B._xf(Vector3(w[0].x, Y, w[0].y)), 16)
		"twin":  # dos trenes iguales y el diferencial en el medio
			for s: float in [-1.0, 1.0]:
				_wheel(wheels, Vector2(0, s * 0.0082), Y, 0.0042, 48)
				_wheel(wheels, Vector2(s * 0.0078, s * 0.0020), Y, 0.0030, 30)
			_wheel(steel, Vector2.ZERO, Y, 0.0034, 36, 0.00022, 3)
			for i in 3:
				var p := Vector2.from_angle(TAU * i / 3.0) * 0.0019
				B._cyl(wheels, 0.0008, 0.0002, B._xf(Vector3(p.x, Y + 0.00005, p.y)), 14)
		"repeater":  # timbres y martillos
			for g in [[0.0149, 0.00028], [0.0141, 0.0007]]:
				var wire: Array = []
				for i in 65:
					var a := deg_to_rad(lerpf(250.0, 575.0, i / 64.0))
					wire.append(Vector3(cos(a) * g[0], g[1], sin(a) * g[0]))
				B._tube(extra, wire, 0.00022, 8)
			extra_color = Color(0.1, 0.24, 0.72)
			B._bevel(steel, B._v2([-0.0012, -0.0152, 0.0034, -0.0148, 0.0034, -0.0118, -0.0012, -0.0122]), 0.0009, 0.0002)
			for s: float in [-1.0, 1.0]:
				B._bevel(steel, B._v2([s * 0.0060, 0.0098, s * 0.0092, 0.0070, s * 0.0118, 0.0074, s * 0.0112, 0.0092, s * 0.0094, 0.0092, s * 0.0066, 0.0112]), 0.0007, 0.0002)
				_screw(screws, slots, Vector2(s * 0.0070, 0.0100), 0.0007, 0.0006, true)
			var snail := PackedVector2Array()
			for i in 48:
				snail.append(Vector2(-0.0072, -0.0006) + Vector2.from_angle(TAU * i / 48.0) * (0.0014 + 0.00012 * floorf(i / 4.0)))
			B._bevel(wheels, snail, 0.0003, 0.00005, B._xf(Vector3(0, 0.0003, 0)))
		"regulator":  # tres ruedas iguales en fila: horas, minutos y segundos por separado
			for z: float in [-0.0082, 0.0082]:
				_wheel(wheels, Vector2(0, z), Y, 0.0044, 48)
				B._cyl(steel, 0.0013, 0.0003, B._xf(Vector3(0, Y, z)), 16)
			_wheel(wheels, Vector2(0.0066, 0.0), Y, 0.0034, 36)
			_wheel(wheels, Vector2(-0.0066, 0.0), Y, 0.0034, 36)
			_wheel(steel, Vector2.ZERO, Y, 0.0030, 30, 0.00022, 3)
		"sun":  # dos levas de riñón, una por aguja, sobre la rueda del año
			_wheel(wheels, Vector2(0.0, 0.0072), 0.0005, 0.0060, 73, 0.0002)
			B._bevel(steel, _kidney(Vector2(0.0, 0.0072), 0.0032, 0.0), 0.00024, 0.00007, B._xf(Vector3(0, 0.00054, 0)))
			B._bevel(extra, _kidney(Vector2(0.0, 0.0072), 0.0021, PI), 0.00022, 0.00007, B._xf(Vector3(0, 0.00078, 0)))
			extra_color = Color(0.92, 0.62, 0.2)
			_wheel(wheels, Vector2(0.0062, -0.0046), Y, 0.0034, 36)
			for s: float in [-1.0, 1.0]:  # palpadores
				B._bevel(steel, B._v2([s * 0.0036, 0.0058, s * 0.0044, 0.0052, s * 0.0098, -0.0040, s * 0.0090, -0.0046]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"tide":  # rueda de la luna (59 dientes) y la leva de dos lomas, una por marea
			_wheel(wheels, Vector2(0, 0.0066), 0.0005, 0.0066, 59, 0.0002)
			var humps := PackedVector2Array()
			for i in 64:
				humps.append(Vector2(0, 0.0066) + Vector2.from_angle(TAU * i / 64.0) * (0.0030 + 0.0010 * cos(TAU * i / 32.0)))
			B._bevel(extra, humps, 0.00026, 0.00008, B._xf(Vector3(0, 0.00054, 0)))
			extra_color = Color(0.05, 0.5, 0.58)
			_wheel(wheels, Vector2(-0.0058, -0.0052), Y, 0.0038, 40)
			B._bevel(steel, B._v2([0.0038, 0.0052, 0.0046, 0.0046, 0.0104, -0.0050, 0.0070, -0.0100, 0.0062, -0.0094, 0.0090, -0.0048]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0003, 0)))
		"automaton":  # leva de seis dientes, palanca larga y el muelle que cierra la mandíbula
			var teeth := PackedVector2Array()
			for i in 12:
				teeth.append(Vector2.from_angle(TAU * i / 12.0) * (0.0046 if i % 2 == 0 else 0.0028))
			B._bevel(steel, teeth, 0.0003, 0.0001, B._xf(Vector3(0, 0.0004, 0)))
			_wheel(wheels, Vector2.ZERO, 0.0004, 0.0062, 60, 0.0002, 6)
			B._bevel(wheels, B._v2([0.0044, 0.0006, 0.0054, 0.0004, 0.0072, 0.0060, 0.0020, 0.0106, 0.0012, 0.0100, 0.0060, 0.0056]), 0.0003, 0.0001, B._xf(Vector3(0, 0.00062, 0)))
			_screw(screws, slots, Vector2(0.0064, 0.0058), 0.0009, 0.0008, true)
			_coil(extra, Vector3(-0.0050, 0.0005, 0.0082), 0.0030)
		"carousel":  # corona dentada por dentro y la jaula de tres pilares
			B._rim(steel, B._v2([0.0104, 0.0003, 0.0104, 0.0007, 0.0118, 0.0007, 0.0118, 0.0003]), 72)
			for i in 36:
				B._box(steel, Vector3(0.0006, 0.0003, 0.0005), Transform3D(Basis(Vector3.UP, -TAU * i / 36.0), B._polar(0.0102, TAU * i / 36.0, 0.0005)))
			for i in 3:
				var a := TAU * i / 3.0
				_wheel(wheels, Vector2.from_angle(a) * 0.0064, Y, 0.0033, 32)
				B._cyl(extra, 0.0007, 0.0009, B._xf(Vector3(cos(a + PI / 3.0) * 0.0058, 0.0006, sin(a + PI / 3.0) * 0.0058)), 14)
			extra_color = Color(0.85, 0.3, 0.08)
			_wheel(wheels, Vector2.ZERO, Y, 0.0030, 30)
		"sky":  # rueda sidérea: un diente más que la solar
			_wheel(wheels, Vector2(0.0, 0.0052), 0.0005, 0.0080, 96, 0.0002, 6)
			for i in 14:
				var p := Vector2(0.0, 0.0052) + Vector2.from_angle(i * 2.4) * (0.0018 + 0.0004 * i)
				B._extrude(extra, Complications._spark(p, 0.00055), 0.0001, B._xf(Vector3(0, 0.0007, 0)))
			extra_color = Color(0.25, 0.45, 0.95)
			_wheel(wheels, Vector2(-0.0058, -0.0068), Y, 0.0042, 48)
			_wheel(steel, Vector2(0.0052, -0.0074), Y, 0.0032, 34)
		"equation":  # la leva de riñón que da la vuelta en un año, y su palpador
			_wheel(wheels, Vector2(-0.0036, 0.0030), 0.0005, 0.0088, 73, 0.0002, 6)
			B._bevel(extra, _kidney(Vector2(-0.0036, 0.0030), 0.0050, 0.6), 0.0003, 0.0001, B._xf(Vector3(0, 0.00054, 0)))
			extra_color = Color(0.08, 0.42, 0.48)
			B._bevel(steel, B._v2([0.0030, 0.0028, 0.0038, 0.0022, 0.0098, -0.0060, 0.0088, -0.0096, 0.0080, -0.0092, 0.0086, -0.0060]), 0.0003, 0.0001, B._xf(Vector3(0, 0.0005, 0)))
			_wheel(wheels, Vector2(0.0050, -0.0084), 0.0005, 0.0026, 26)
		"eclipse":  # el disco de la luna pasa por delante del sol
			_wheel(wheels, Vector2(0.0, 0.0050), 0.0005, 0.0072, 67, 0.0002, 5)
			B._lathe(steel, B._v2([0.0050, 0.00066, 0.0048, 0.00080, 0.0, 0.0009]), 40, B._xf(Vector3(0.0, 0, 0.0050)))
			B._lathe(extra, B._v2([0.0042, 0.0010, 0.0040, 0.0012, 0.0, 0.0012]), 40, B._xf(Vector3(0.0016, 0, 0.0040)))
			extra_color = Color(0.015, 0.015, 0.02)
			_wheel(wheels, Vector2(0.0060, -0.0062), Y, 0.0036, 38)
			_wheel(wheels, Vector2(-0.0048, -0.0074), Y, 0.0032, 34)
		"secular":  # cadena de ruedas cada vez más lentas: año, década, siglo y cuatro siglos
			for w in [[Vector2(0.0066, 0.0058), 0.0052, 60], [Vector2(-0.0036, 0.0088), 0.0044, 50], [Vector2(-0.0092, 0.0010), 0.0038, 40], [Vector2(-0.0052, -0.0070), 0.0046, 52], [Vector2(0.0048, -0.0076), 0.0050, 56]]:
				_wheel(wheels, w[0], Y, w[1], w[2])
				B._cyl(steel, w[1] * 0.28, 0.0003, B._xf(Vector3(w[0].x, Y, w[0].y)), 16)
			for p in BrandLogo.scaled("aeternyx", 0.0030):
				B._bevel(extra, p, 0.0004, 0.00012, B._xf(Vector3(0, 0.0003, 0)))
			extra_color = Color(0.5, 0.34, 0.86)
	var pm := B.material_for(part.def, part.condition)
	B._grain(pm, "perlage", 330.0, 0.4)
	for e in [[base, pm], [wheels, _color(part, GEAR)], [steel, _color(part, B.STEEL, 1.0, 0.12)],
			[extra, _color(part, extra_color, 0.9 if kind == "repeater" else 0.2, 0.2)], [screws, _color(part, BLUED)], [slots, _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6)]]:
		var m: ArrayMesh = e[0].commit()
		if m.get_surface_count() > 0:
			n.add_mesh(m, e[1])
	n.add_cylinder_collider(0.0150, 0.0009, Vector3(0, 0.0004, 0))


## Leva de riñón: el contorno que sigue el palpador a lo largo del año.
static func _kidney(at: Vector2, r: float, turn: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 56:
		var a := TAU * i / 56.0
		out.append(at + Vector2.from_angle(a + turn) * r * (0.78 + 0.16 * cos(a) + 0.20 * cos(2.0 * a)))
	return out


static func _coil(st: SurfaceTool, at: Vector3, r: float) -> void:
	var path: Array = []
	for i in 61:
		path.append(at + B._polar(0.0006 + (r - 0.0006) * i / 60.0, TAU * 3.5 * i / 60.0, 0.0))
	B._tube(st, path, 0.0001, 4)


## Estrella de doce puntas del salto de hora.
static func _star12(r1: float, r0: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		out.append(Vector2.from_angle(TAU * i / 24.0) * (r1 if i % 2 == 0 else r0))
	return out


static func _arc_back(from: float, to: float, r: float) -> Array:
	return range(21).map(func(i: int) -> Vector2: return Vector2.from_angle(deg_to_rad(lerpf(from, to, i / 20.0))) * r)
