extends RefCounted
## Piezas de fachada que comparten las casas, los negocios y la tienda. Todas miran a +Z.

const MeshKit = preload("res://scripts/world/mesh_kit.gd")
const WHITE := Color(0.93, 0.92, 0.88)
const DARK_GLASS := Color(0.16, 0.22, 0.28)
## Qué vidrio toca a cada ventana: unas se encienden al anochecer, otras más tarde y otras no.
const GLASS := ["ventana", "vidrio", "ventana_tarde", "ventana", "vidrio", "ventana_tarde", "ventana"]
static var _count := 0


## Ventana con marco, cruceta y alféizar, apoyada en una pared con la cara en z = pos.z.
static func window(k: MeshKit, pos: Vector3, size: Vector2, frame := WHITE, shutters := Color.TRANSPARENT) -> void:
	var t := 0.08
	_count += 1
	k.box(GLASS[_count % GLASS.size()], Vector3(size.x, size.y, 0.03), pos, DARK_GLASS, Vector3.ZERO, "z-")
	# Cortinas claras detrás del cristal, para que no parezca un hueco negro.
	for s in [-1.0, 1.0]:
		k.box("liso", Vector3(size.x * 0.2, size.y * 0.94, 0.01), pos + Vector3(s * size.x * 0.36, 0, 0.016), Color(0.62, 0.64, 0.64), Vector3.ZERO, "z-")
		k.box("liso", Vector3(t, size.y + t * 2.0, 0.09), pos + Vector3(s * (size.x + t) / 2.0, 0, 0.03), frame, Vector3.ZERO, "z-")
		k.box("liso", Vector3(size.x, t, 0.09), pos + Vector3(0, s * (size.y + t) / 2.0, 0.03), frame, Vector3.ZERO, "z-")
		if shutters.a > 0.0:
			var x: float = s * (size.x * 0.75 + t + 0.02)
			k.box("liso", Vector3(size.x * 0.48, size.y + 0.1, 0.05), pos + Vector3(x, 0, 0.02), shutters, Vector3.ZERO, "z-")
			var y := -size.y / 2.0 + 0.1
			while y < size.y / 2.0 - 0.05:
				k.box("liso", Vector3(size.x * 0.38, 0.05, 0.03), pos + Vector3(x, y, 0.05), shutters.lightened(0.08), Vector3(0.5, 0, 0), "z-x-x+")
				y += 0.11
	k.box("liso", Vector3(0.04, size.y, 0.05), pos + Vector3(0, 0, 0.03), frame, Vector3.ZERO, "z-y-y+")
	k.box("liso", Vector3(size.x, 0.04, 0.05), pos + Vector3(0, size.y * 0.12, 0.03), frame, Vector3.ZERO, "z-x-x+")
	k.box("liso", Vector3(size.x + 0.36, 0.07, 0.2), pos + Vector3(0, -size.y / 2.0 - t - 0.03, 0.08), frame.darkened(0.06), Vector3.ZERO, "z-")


## Puerta de casa con marco, cuarterones y picaporte; `pos` es el centro de abajo.
static func door(k: MeshKit, pos: Vector3, size: Vector2, color: Color, glass := false) -> void:
	var c := pos + Vector3(0, size.y / 2.0, 0)
	k.box("liso", Vector3(size.x, size.y, 0.06), c, color, Vector3.ZERO, "z-y-")
	for s in [-1.0, 1.0]:
		k.box("liso", Vector3(0.12, size.y + 0.12, 0.12), c + Vector3(s * (size.x / 2.0 + 0.06), 0.06, 0.02), WHITE, Vector3.ZERO, "z-y-")
	k.box("liso", Vector3(size.x + 0.4, 0.14, 0.16), c + Vector3(0, size.y / 2.0 + 0.1, 0.03), WHITE, Vector3.ZERO, "z-")
	if glass:
		k.box("vidrio", Vector3(size.x - 0.24, size.y - 0.5, 0.02), c + Vector3(0, 0.1, 0.03), DARK_GLASS, Vector3.ZERO, "z-")
		k.tube("metal", c + Vector3(size.x * 0.4, -0.3, 0.1), c + Vector3(size.x * 0.4, 0.3, 0.1), 0.018, 0.018, Color(0.8, 0.76, 0.6), 8)
		return
	for sx in [-1.0, 1.0]:
		k.box("liso", Vector3(size.x * 0.34, size.y * 0.32, 0.03), c + Vector3(sx * size.x * 0.22, -size.y * 0.24, 0.03), color.lightened(0.1), Vector3.ZERO, "z-")
		k.box("vidrio", Vector3(size.x * 0.34, size.y * 0.36, 0.03), c + Vector3(sx * size.x * 0.22, size.y * 0.2, 0.03), DARK_GLASS, Vector3.ZERO, "z-")
	k.lathe("metal", [[0.0, 0.0], [0.035, 0.0], [0.04, 0.05], [0.0, 0.07]], c + Vector3(size.x * 0.42, -0.05, 0.03), Vector3.BACK, Color(0.85, 0.7, 0.35), 10)


## Toldo de tela a rayas, inclinado, con el borde en ondas. `pos`: centro del borde de arriba.
static func awning(k: MeshKit, pos: Vector3, width: float, depth: float, drop: float, a: Color, b: Color) -> void:
	var n := int(width / 0.4)
	var w := width / n
	var up := Vector3(0, depth, drop).normalized()
	for i in n:
		var x := pos.x - width / 2.0 + w * i
		var col := a if i % 2 == 0 else b
		var p := [Vector3(x, pos.y, pos.z), Vector3(x + w, pos.y, pos.z),
			Vector3(x + w, pos.y - drop, pos.z + depth), Vector3(x, pos.y - drop, pos.z + depth)]
		k.quad("liso", p, up, col)
		k.quad("liso", p, -up, col.darkened(0.35))
		# Caída con la punta redondeada.
		var prev := Vector3(x, pos.y - drop - 0.12, pos.z + depth)
		var top := Vector3(x + w / 2.0, pos.y - drop, pos.z + depth)
		for side in [Vector3.BACK, Vector3.FORWARD]:
			var sc := col if side == Vector3.BACK else col.darkened(0.35)
			k.quad("liso", [p[3], p[2], p[2] - Vector3(0, 0.12, 0), p[3] - Vector3(0, 0.12, 0)], side, sc)
			prev = Vector3(x, pos.y - drop - 0.12, pos.z + depth)
			for j in range(1, 6):
				var ang := PI * j / 5.0
				var q := Vector3(top.x - cos(ang) * w / 2.0, pos.y - drop - 0.12 - sin(ang) * 0.08, pos.z + depth)
				k.tri("liso", Vector3(top.x, pos.y - drop - 0.12, pos.z + depth), prev, q, side, sc)
				prev = q
	for s in [-1.0, 1.0]:
		k.tube("metal", Vector3(pos.x + s * (width / 2.0 - 0.03), pos.y - drop - 0.05, pos.z), Vector3(pos.x + s * (width / 2.0 - 0.03), pos.y - drop, pos.z + depth), 0.015, 0.015, Color(0.5, 0.5, 0.52), 6, false)


## Pared plana de cara a `out` con un hueco rectangular (todo en el plano XY; z = `z`).
static func wall_with_hole(k: MeshKit, id: String, x: Vector2, y: Vector2, hx: Vector2, hy: Vector2, z: float, out: Vector3, color: Color) -> void:
	for r in [[x.x, hx.x, y.x, y.y], [hx.y, x.y, y.x, y.y], [hx.x, hx.y, y.x, hy.x], [hx.x, hx.y, hy.y, y.y]]:
		if r[1] - r[0] > 0.001 and r[3] - r[2] > 0.001:
			k.quad(id, [Vector3(r[0], r[2], z), Vector3(r[1], r[2], z), Vector3(r[1], r[3], z), Vector3(r[0], r[3], z)], out, color)


## Los cuatro cantos de un hueco, de z0 a z1.
static func reveal(k: MeshKit, id: String, hx: Vector2, hy: Vector2, z0: float, z1: float, color: Color) -> void:
	for s in [0, 1]:
		var xx := hx[s]
		var yy := hy[s]
		k.quad(id, [Vector3(xx, hy.x, z0), Vector3(xx, hy.y, z0), Vector3(xx, hy.y, z1), Vector3(xx, hy.x, z1)], Vector3(1 - 2 * s, 0, 0), color)
		k.quad(id, [Vector3(hx.x, yy, z0), Vector3(hx.y, yy, z0), Vector3(hx.y, yy, z1), Vector3(hx.x, yy, z1)], Vector3(0, 1 - 2 * s, 0), color)
