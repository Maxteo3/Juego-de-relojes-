class_name ShapeKit
extends "res://scripts/world/mesh_kit.gd"
## MeshKit con las formas que hacen falta para objetos pequeños vistos de cerca: cajas con
## cantos biselados, torneados suaves, chapas recortadas, varillas curvas y tornillos.
## (Cada pieza se añade a la misma malla; ver mesh_kit.gd.)

## Material "madera": veta sin juntas que sigue el largo de cada pieza (`grain`).
var grain := Vector3.RIGHT
var _piece := 0


func _init() -> void:
	if _mats.has("madera"):
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.5
	m.albedo_texture = load(DIR + "madera.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["madera"] = m


func _uvs(id: String, p: Array, out: Vector3) -> Array:
	if id != "madera":
		return super(id, p, out)
	var n := out.normalized()
	var u := grain - n * grain.dot(n)
	u = u.normalized() if u.length() > 0.2 else (_frame(n)[0] as Vector3)
	var v := u.cross(n)
	var off := Vector2(_piece * 0.37, _piece * 0.61)  # cada pieza, de otra parte del tronco
	return p.map(func(q: Vector3) -> Vector2: return Vector2(q.dot(u) / 0.8, q.dot(v) / 0.4) + off)


## Caja con los cantos biselados `bevel` metros: la luz marca las aristas.
func rbox(id: String, size: Vector3, pos: Vector3, color: Color, bevel := 0.002, rot := Vector3.ZERO) -> void:
	var h := size / 2.0
	var c := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.95)
	var b := Basis.from_euler(rot)
	var long := Vector3.ZERO
	long[size.max_axis_index()] = 1.0
	grain = b * long
	_piece += 1
	for a in 3:
		var a1 := (a + 1) % 3
		var a2 := (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[a] = s
			var p := []
			for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var q := Vector3.ZERO
				q[a] = s * h[a]
				q[a1] = e[0] * (h[a1] - c)
				q[a2] = e[1] * (h[a2] - c)
				p.append(pos + b * q)
			quad(id, p, b * n, color)
			# Bisel entre esta cara y la del eje siguiente.
			for t: float in [-1.0, 1.0]:
				var m := n
				m[a1] = t
				var r := []
				for e in [[0, -1], [0, 1], [1, 1], [1, -1]]:
					var q := Vector3.ZERO
					q[a] = s * (h[a] - (c if e[0] == 1 else 0.0))
					q[a1] = t * (h[a1] - (0.0 if e[0] == 1 else c))
					q[a2] = e[1] * (h[a2] - c)
					r.append(pos + b * q)
				quad(id, r, b * m, color)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var k := Vector3(sx, sy, sz)
				var o := k * h
				tri(id, pos + b * (o - Vector3(0, sy, sz) * c), pos + b * (o - Vector3(sx, 0, sz) * c),
					pos + b * (o - Vector3(sx, sy, 0) * c), b * k, color)


## Torneado con sombreado suave: perfil de [radio, avance] recorrido de abajo arriba por fuera
## (si vuelve hacia abajo es el interior de un hueco). Las esquinas marcadas quedan vivas.
func turn(id: String, profile: Array, pos: Vector3, axis: Vector3, color: Color, sides := 24) -> void:
	axis = axis.normalized()
	grain = axis
	_piece += 1
	var f := _frame(axis)
	var ns: Array[Vector2] = []
	for i in profile.size() - 1:
		ns.append(Vector2(profile[i + 1][1] - profile[i][1], profile[i][0] - profile[i + 1][0]).normalized())
	for i in ns.size():
		var na := ns[i]
		var nb := ns[i]
		if i > 0 and ns[i - 1].dot(ns[i]) > 0.75:
			na = (ns[i - 1] + ns[i]).normalized()
		if i < ns.size() - 1 and ns[i + 1].dot(ns[i]) > 0.75:
			nb = (ns[i + 1] + ns[i]).normalized()
		var p: Array = profile[i]
		var q: Array = profile[i + 1]
		for s in sides:
			var d := []
			for e in 2:
				var a := TAU * (s + e) / sides
				d.append(f[0] * cos(a) + f[1] * sin(a))
			var mid: Vector3 = (d[0] + d[1]) * ns[i].x + axis * ns[i].y * 2.0
			quad(id, [pos + d[0] * p[0] + axis * p[1], pos + d[1] * p[0] + axis * p[1],
				pos + d[1] * q[0] + axis * q[1], pos + d[0] * q[0] + axis * q[1]], mid, color, [],
				[d[0] * na.x + axis * na.y, d[1] * na.x + axis * na.y, d[1] * nb.x + axis * nb.y, d[0] * nb.x + axis * nb.y])


## Chapa: contorno en planta (x, z) con grosor `h` hacia arriba desde pos.y.
func slab(id: String, outline: PackedVector2Array, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var at := func(p: Vector2, y: float) -> Vector3: return pos + b * Vector3(p.x, y, p.y)
	var ids := Geometry2D.triangulate_polygon(outline)
	for i in range(0, ids.size(), 3):
		for y: float in [0.0, h]:
			tri(id, at.call(outline[ids[i]], y), at.call(outline[ids[i + 1]], y), at.call(outline[ids[i + 2]], y),
				b * (Vector3.UP if y > 0.0 else Vector3.DOWN), color)
	var turn_sign := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var n := Vector2(q.y - p.y, p.x - q.x) * turn_sign
		quad(id, [at.call(p, 0.0), at.call(q, 0.0), at.call(q, h), at.call(p, h)], b * Vector3(n.x, 0, n.y), color)


## Varilla que pasa por `pts` (alambre, muelle, cable); `r1`: radio al final.
func rod(id: String, pts: Array, r: float, color: Color, sides := 8, r1 := -1.0) -> void:
	if r1 < 0.0:
		r1 = r
	var n := pts.size()
	var up := Vector3.UP
	var rings := []
	for i in n:
		var d: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		# El marco se arrastra de un punto al siguiente para que la varilla no se retuerza.
		if i == 0:
			up = _frame(d)[0]
		up = (up - d * up.dot(d)).normalized()
		var w := d.cross(up)
		var ring := []
		for s in sides:
			ring.append(up * cos(TAU * s / sides) + w * sin(TAU * s / sides))
		rings.append(ring)
	for i in n - 1:
		var ra := lerpf(r, r1, float(i) / (n - 1))
		var rb := lerpf(r, r1, float(i + 1) / (n - 1))
		for s in sides:
			var t := (s + 1) % sides
			var a0: Vector3 = rings[i][s]
			var a1: Vector3 = rings[i][t]
			var b0: Vector3 = rings[i + 1][s]
			var b1: Vector3 = rings[i + 1][t]
			quad(id, [pts[i] + a0 * ra, pts[i] + a1 * ra, pts[i + 1] + b1 * rb, pts[i + 1] + b0 * rb],
				a0 + a1 + b0 + b1, color, [], [a0, a1, b1, b0])
	for e in 2:
		var i := 0 if e == 0 else n - 1
		var d: Vector3 = (pts[0] - pts[1]) if e == 0 else (pts[n - 1] - pts[n - 2])
		for s in sides:
			var rr := r if e == 0 else r1
			tri(id, pts[i], pts[i] + rings[i][s] * rr, pts[i] + rings[i][(s + 1) % sides] * rr, d, color)


## Muelle o rosca alrededor del segmento a-b.
func coil(id: String, a: Vector3, b: Vector3, radius: float, wire: float, turns: int, color: Color, steps := 10) -> void:
	var f := _frame((b - a).normalized())
	var pts := []
	for i in turns * steps + 1:
		var t := float(i) / steps * TAU
		pts.append(a.lerp(b, float(i) / (turns * steps)) + (f[0] * cos(t) + f[1] * sin(t)) * radius)
	rod(id, pts, wire, color, 5)


## Botón moleteado: cilindro con estrías.
func knurl(id: String, r: float, h: float, pos: Vector3, axis: Vector3, color: Color, teeth := 18) -> void:
	axis = axis.normalized()
	turn(id, [[0.0, 0.0], [r * 0.9, 0.0], [r * 0.93, h * 0.1], [r * 0.93, h * 0.9], [r * 0.9, h], [0.0, h]], pos, axis, color, teeth)
	var f := _frame(axis)
	for i in teeth:
		var d: Vector3 = f[0] * cos(TAU * i / teeth) + f[1] * sin(TAU * i / teeth)
		var side: Vector3 = axis.cross(d) * r * 0.1
		var lo := pos + axis * h * 0.1 + d * r * 0.88
		var hi := pos + axis * h * 0.9 + d * r * 0.88
		for s: float in [-1.0, 1.0]:
			quad(id, [lo + side * s, hi + side * s, hi + d * r * 0.12, lo + d * r * 0.12], d + side * s * 8.0 / r, color)


## Tornillo de cabeza ranurada mirando a `axis`.
func screw(r: float, pos: Vector3, axis: Vector3, color := Color(0.72, 0.73, 0.76)) -> void:
	axis = axis.normalized()
	turn("metal", [[r, 0.0], [r, r * 0.35], [r * 0.8, r * 0.6], [0.0, r * 0.65]], pos, axis, color, 12)
	var f := _frame(axis)
	var c := pos + axis * r * 0.68
	var u: Vector3 = f[0] * r * 0.8
	var w: Vector3 = f[1] * r * 0.13
	quad("liso", [c - u - w, c + u - w, c + u + w, c - u + w], axis, Color(0.05, 0.05, 0.06))


static func rounded(w: float, l: float, r: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in 4:
		var c := Vector2((w / 2.0 - r) * (1.0 if q in [0, 3] else -1.0), (l / 2.0 - r) * (1.0 if q < 2 else -1.0))
		for i in seg + 1:
			out.append(c + Vector2.from_angle(PI / 2.0 * (q + float(i) / seg)) * r)
	return out
