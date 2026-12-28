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
## Centro de cada pieza sobre la platina, visto desde la esfera (x, z).
const BARREL := Vector2(-0.0070, 0.0055)
const TRAIN := Vector2(0.0040, 0.0012)
const ESCAPE := Vector2(0.0022, -0.0076)
const BALANCE := Vector2(-0.0068, -0.0078)
const THIRD := Vector2(0.0064, 0.0052)
const FOURTH := Vector2(0.0086, -0.0018)
const FACE := -0.0021  ## cara de la platina que mira al fondo


static func build(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	match part.def.category:
		PartDef.Category.MOVEMENT: _plate(n, part, look)
		PartDef.Category.BARREL: _barrel(n, part, look, family)
		PartDef.Category.GEARS: _gears(n, part)
		PartDef.Category.BRIDGE: _bridges(n, part, look)
		PartDef.Category.ESCAPEMENT: _escapement(n, part)
		PartDef.Category.BALANCE: _balance(n, part)
		PartDef.Category.ROTOR: _rotor(n, part, look, family)
		PartDef.Category.MODULE: _module(n, part, look)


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
static func _plate(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	var st := B._st()
	var open: bool = look.get("open", false)
	if open:
		B._lathe(st, B._v2([0.0126, -0.0021, 0.0160, -0.0021, 0.0163, -0.0017, 0.0163, 0.0021, 0.0130, 0.0021, 0.0126, 0.0017, 0.0126, -0.0021]), 80)
		for a: float in [20.0, 95.0, 165.0, 235.0, 305.0]:
			var d := Vector2.from_angle(deg_to_rad(a))
			var s := Vector2(-d.y, d.x)
			B._bevel(st, PackedVector2Array([d * 0.0018 - s * 0.0010, d * 0.0128 - s * 0.0006, d * 0.0128 + s * 0.0006, d * 0.0018 + s * 0.0010]), 0.0012, 0.0003, B._xf(Vector3(0, 0.0006, 0)))
		B._cyl(st, 0.0027, 0.0014, B._xf(Vector3(0, 0.0011, 0)), 32)
	else:
		B._lathe(st, B._v2([0.0, -0.0021, 0.0156, -0.0021, 0.0161, -0.0018, 0.0163, -0.0014, 0.0163, 0.0021, 0.0, 0.0021]), 80)
	var pm := B.material_for(part.def, part.condition)
	B._grain(pm, "perlage", 330.0, 0.5)
	n.add_mesh(st.commit(), pm)
	# Hacia la esfera: minutería, rubíes y tornillos.
	var wheels := B._st()
	var gold := B._st()
	var ruby := B._st()
	var screws := B._st()
	var slots := B._st()
	_wheel(wheels, Vector2.ZERO, 0.0025, 0.0030, 30)
	_wheel(wheels, Vector2(0.0050, 0.0016), 0.0024, 0.0024, 24)
	B._cyl(wheels, 0.0006, 0.0012, B._xf(Vector3(0, 0.0026, 0)), 16)
	for p: Vector2 in ([Vector2(0.0050, 0.0016), Vector2(-0.0055, -0.0062)] if open else [Vector2(0.0050, 0.0016), Vector2(-0.0055, -0.0062), Vector2(-0.0062, 0.0050), Vector2(0.0072, -0.0070)]):
		if not (open and p.y < 0.0):
			B._lathe(ruby, B._v2([0.0007, 0.0, 0.0005, 0.0001, 0.0002, 0.00004]), 18, B._xf(Vector3(p.x, 0.0024 if p.x == 0.0050 else 0.0021, p.y)))
	for i in 3:
		_screw(screws, slots, Vector2.from_angle(TAU * i / 3.0 + 0.6) * 0.0146, 0.0021, 0.0007, true)
	# Hacia el fondo: los cojinetes donde apoyan los ejes.
	if not open:
		for p: Vector2 in [Vector2.ZERO, BARREL, THIRD, FOURTH, ESCAPE + Vector2(0.0014, 0.0008), BALANCE]:
			_jewel(gold, ruby, p, FACE)
	n.add_mesh(wheels.commit(), _color(part, GEAR))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	if not open:
		n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_cylinder_collider(0.0163, 0.0042)


## Barrilete: el tambor dentado con el muelle, y el emblema de la casa en la tapa.
static func _barrel(n: PartNode, part: PartInstance, look: Dictionary, family: String) -> void:
	var drum := B._st()
	_wheel(drum, Vector2.ZERO, -0.0001, 0.0064, 60, 0.0004, 3)
	B._lathe(drum, B._v2([0.0055, 0.0, 0.0055, 0.0011, 0.0052, 0.0013, 0.0044, 0.0013, 0.0043, 0.00115, 0.0, 0.00115]), 56, _down(0.0))
	n.add_mesh(drum.commit(), _color(part, null))
	var arbor := B._st()
	B._rim(arbor, B._v2([0.0037, 0.0011, 0.0037, 0.0016, 0.0038, 0.0017, 0.0041, 0.0017, 0.0042, 0.0012]), 56, _down(0.0))
	n.add_mesh(arbor.commit(), _color(part, look.get("trim", B.STEEL), 1.0, 0.1))
	if AiPart.has("barrilete"):
		n.add_mesh(AiPart.disc("barrilete", 0.0044, -0.00136, 0.0003), AiPart.material("barrilete", part))
		arbor = B._st()
		B._lathe(arbor, B._v2([0.0034, 0.0011, 0.0034, 0.0014, 0.0, 0.0014]), 40, _down(0.0))
		n.add_mesh(arbor.commit(), _color(part, null))
	_logo(n, part, family, 0.0030, 0.00018, _down_logo(-0.00139 if AiPart.has("barrilete") else -0.00114), look.get("trim", B.STEEL))
	n.add_cylinder_collider(0.0064, 0.0013, Vector3(0, -0.00065, 0))


## Tren de ruedas: centro, tercera y cuarta. Giran cuando el reloj anda.
static func _gears(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	for w in [[Vector2.ZERO, -0.0002, 0.0040, 40, WatchHands.SLOW], [THIRD, -0.0006, 0.0037, 36, WatchHands.SLOW], [FOURTH, -0.0003, 0.0031, 32, WatchHands.FOURTH]]:
		var st := B._st()
		_wheel(st, Vector2.ZERO, 0.0, w[2], w[3], 0.00022, 5)
		B._cyl(st, 0.0005, 0.0013, B._xf(Vector3(0, -0.0003, 0)), 14)
		var at: Vector2 = w[0] - TRAIN
		moving.append([n.add_mesh(st.commit(), _color(part, null), Vector3(at.x, w[1], at.y)), w[4], 0.0])
		n.add_cylinder_collider(w[2], 0.0009, Vector3(at.x, -0.0005, at.y))


## Los dos puentes que sujetan barrilete y ruedas: rayado, cantos pulidos, rubíes y tornillos.
static func _bridges(n: PartNode, part: PartInstance, look: Dictionary) -> void:
	var st := B._st()
	var stripes := B._st()
	var gold := B._st()
	var ruby := B._st()
	var screws := B._st()
	var slots := B._st()
	const TH := 0.0007
	for e in [[_sector(96, 186, 0.0157, [Vector2(-0.0015, -0.0014), Vector2(-0.0006, 0.0020)]), _keyhole(BARREL, 0.0043, 0.0034)],
			[_sector(-24, 90, 0.0157, [Vector2(0.0006, 0.0020), Vector2(0.0026, -0.0024)]), _keyhole(THIRD, 0.0028, 0.0022)]]:
		for poly: PackedVector2Array in Geometry2D.clip_polygons(e[0], e[1]):
			B._bevel(st, poly, TH, 0.00026, _down(0.0))
			var inner: Array = Geometry2D.offset_polygon(poly, -0.0004)
			var x := -0.026
			while x < 0.026:
				for f: PackedVector2Array in inner:
					for q in Geometry2D.intersect_polygons(f, B._v2([x, -0.02, x + 0.0008, -0.02, x + 0.0088, 0.02, x + 0.008, 0.02])):
						B._extrude(stripes, q, 0.00003, _down(-TH))
				x += 0.0016
		var hull := PackedVector3Array()
		for p in e[0]:
			hull.append(Vector3(p.x, 0, p.y))
			hull.append(Vector3(p.x, -TH, p.y))
		n.add_convex_collider(hull)
	for p: Vector2 in [Vector2(0.0011, 0.0012), Vector2(0.0105, 0.0010), Vector2(0.0096, 0.0086)]:
		_jewel(gold, ruby, p, -TH - 0.00002)
	for p: Vector2 in [Vector2.from_angle(deg_to_rad(104)) * 0.0142, Vector2.from_angle(deg_to_rad(178)) * 0.0140, Vector2.from_angle(deg_to_rad(82)) * 0.0142, Vector2.from_angle(deg_to_rad(-16)) * 0.0142]:
		_screw(screws, slots, p, -TH)
	var bm := _color(part, null, 1.0, 0.22)
	n.add_mesh(st.commit(), bm)
	var tone: Color = part.def.proto_color
	n.add_mesh(stripes.commit(), _color(part, tone.lightened(0.28), 1.0, 0.42))
	n.add_mesh(gold.commit(), _color(part, GEAR))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	n.add_mesh(screws.commit(), _color(part, BLUED))
	n.add_mesh(slots.commit(), _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6))
	var ink := Color(0.12, 0.12, 0.14) if tone.get_luminance() > 0.3 else Color(0.9, 0.78, 0.5)
	_arc_text(n, "CAL. " + String(look["calibre"]), 0.0140, -TH - 0.00006, PI + 0.72, 0.0010, ink)
	_arc_text(n, "%d RUBÍES" % int(look["rubies"]), 0.0140, -TH - 0.00006, PI - 0.86, 0.0010, ink)


## Escape: la rueda de quince dientes y el áncora con sus dos paletas de rubí.
static func _escapement(n: PartNode, part: PartInstance) -> void:
	var moving: Array = []
	n.set_meta("agujas", moving)
	var at := Vector2(0.0014, 0.0008)
	var wheel := B._st()
	B._lathe(wheel, B._v2([0.0015, 0, 0.0018, 0, 0.0018, 0.00018, 0.0015, 0.00018, 0.0015, 0]), 40)
	for i in 15:
		B._extrude(wheel, B._v2([-0.0002, -0.0017, 0.00022, -0.0017, 0.00042, -0.0025, 0.00026, -0.0025]), 0.00018, Transform3D(Basis(Vector3.UP, -TAU * i / 15.0), Vector3.ZERO))
	for i in 4:
		B._box(wheel, Vector3(0.0002, 0.00018, 0.0032), Transform3D(Basis(Vector3.UP, PI / 4 * i), Vector3(0, 0.00009, 0)))
	B._cyl(wheel, 0.00035, 0.0012, B._xf(Vector3(0, 0.0001, 0)), 14)
	moving.append([n.add_mesh(wheel.commit(), _color(part, null, 1.0, 0.12), Vector3(at.x, -0.0008, at.y)), WatchHands.ESCAPE, 0.0])
	var fork := B._st()
	var piv := Vector2(-0.0022, -0.0008)
	for poly in [B._v2([-0.0003, -0.0002, 0.0014, -0.0017, 0.0017, -0.0014, 0.0003, 0.0004]), B._v2([-0.0002, 0.0002, 0.0002, -0.0003, 0.0016, 0.0013, 0.0013, 0.0017]),
			B._v2([0.0002, -0.0002, 0.0002, 0.0002, -0.0024, 0.0004, -0.0030, 0.0008, -0.0028, 0.00015, -0.0024, 0.0, -0.0028, -0.00015, -0.0030, -0.0008, -0.0024, -0.0004])]:
		B._bevel(fork, poly, 0.00026, 0.00008, _down(-0.0007, piv))
	B._cyl(fork, 0.0003, 0.0011, B._xf(Vector3(piv.x, -0.0007, piv.y)), 14)
	n.add_mesh(fork.commit(), _color(part, B.STEEL, 1.0, 0.1))
	var ruby := B._st()
	for p: Vector2 in [Vector2(0.0016, -0.0015), Vector2(0.0015, 0.0014)]:
		B._box(ruby, Vector3(0.0009, 0.0003, 0.0003), Transform3D(Basis(Vector3.UP, 0.6 if p.y < 0 else -0.6), Vector3(piv.x + p.x, -0.00088, piv.y + p.y)))
	n.add_mesh(ruby.commit(), _color(part, RUBY, 0.0, 0.06))
	n.add_cylinder_collider(0.0040, 0.0012, Vector3(-0.0004, -0.0006, 0))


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
	var spiral := B._st()
	var turns: Array = []
	for k in 85:
		var a := TAU * 6.0 * k / 84.0
		turns.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.0005, 0.0031, k / 84.0) + Vector3(0, y - 0.0005, 0))
	B._tube(spiral, turns, 0.00006, 4)
	n.add_mesh(spiral.commit(), _color(part, Color(0.12, 0.25, 0.75), 1.0, 0.25))
	# Puente: nace en el borde de la platina y llega al centro del volante.
	var cock := B._st()
	var d := BALANCE.normalized()
	var s := Vector2(-d.y, d.x)
	var poly := PackedVector2Array()
	for i in 11:
		var a := lerpf(-PI / 2, PI / 2, i / 10.0)
		poly.append(-d * cos(a) * 0.0013 + s * sin(a) * 0.0013)
	# El brazo se abre en curva hasta el pie, que sigue el borde de la platina.
	for p in B._bezier(Vector2(0.0011, 0.0013), Vector2(0.0036, 0.0010), Vector2(0.0047, 0.0033), 7):
		poly.append(d * p.x + s * p.y)
	poly.append(d * 0.0052)
	for p in B._bezier(Vector2(0.0047, -0.0033), Vector2(0.0036, -0.0010), Vector2(0.0011, -0.0013), 7):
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
	var pm := B.material_for(part.def, part.condition)
	B._grain(pm, "perlage", 330.0, 0.4)
	for e in [[base, pm], [wheels, _color(part, GEAR)], [steel, _color(part, B.STEEL, 1.0, 0.12)],
			[extra, _color(part, extra_color, 0.9 if kind == "repeater" else 0.2, 0.2)], [screws, _color(part, BLUED)], [slots, _color(part, Color(0.02, 0.02, 0.05), 0.3, 0.6)]]:
		var m: ArrayMesh = e[0].commit()
		if m.get_surface_count() > 0:
			n.add_mesh(m, e[1])
	n.add_cylinder_collider(0.0150, 0.0009, Vector3(0, 0.0004, 0))


static func _arc_back(from: float, to: float, r: float) -> Array:
	return range(21).map(func(i: int) -> Vector2: return Vector2.from_angle(deg_to_rad(lerpf(from, to, i / 20.0))) * r)
