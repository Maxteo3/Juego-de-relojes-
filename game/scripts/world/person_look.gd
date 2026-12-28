class_name PersonLook
extends RefCounted
## El aspecto de cada cliente: qué cuerpo usa, colores de ropa, pelo y piel, altura, contextura,
## barba y accesorios. `pick` evita que se repitan los de los últimos que entraron.

const SHADER := preload("res://scripts/world/person.gdshader")
const DIR := "res://assets/models/"
const REMEMBER := 6
const UNIFORMS := "res://assets/textures/uniformes/uniforme_%s.png"

## Medidas de cada modelo, en alturas del cuerpo (x a la derecha, z al frente), y el color medio de
## sus zonas (lo imprime tools/crear_mascaras_personas.py, aquí pasado a sRGB).
const BODY := {
	"persona_cliente": {"means": Vector4(0.105, 0.31, 0.224, 0.30), "skin": Vector3(0.744, 0.569, 0.522),
		"eyes": Vector3(0.014, 0.921, 0.066), "yaw": 9.0, "head": Vector3(0.002, 0.95, 0.012)},
	"persona_vendedor": {"means": Vector4(0.222, 0.16, 0.307, 0.205), "skin": Vector3(0.685, 0.471, 0.411),
		"eyes": Vector3(0.026, 0.921, 0.06), "yaw": 20.0, "head": Vector3(0.005, 0.95, 0.0)},
}

## Prendas del jersey (se ven lisas, a rayas o con franja) y de los abrigos.
const TOPS := [Color("1b2a5c"), Color("7a1f2b"), Color("2f5d46"), Color("c9b48a"), Color("8a8d93"), Color("26282d"),
	Color("b5562c"), Color("e0dccf"), Color("5b4a86"), Color("2d7f8c"), Color("c99a2e"), Color("b56d7f"), Color("5f6b3a"), Color("6f9bc4")]
const COATS := [Color("5d4632"), Color("23262e"), Color("2b3b57"), Color("8c7350"), Color("4a5240"), Color("6b6d72"), Color("5e2530"), Color("3b2c24")]
const PANTS := [Color("4c4e58"), Color("23304d"), Color("30496f"), Color("7a6a4c"), Color("26262a"), Color("5a4632"), Color("a3967c"), Color("454d3b")]
const HAIRS := [Color("171210"), Color("3a241a"), Color("5c3a24"), Color("7c3f1f"), Color("b08a4e"), Color("8d8b88"), Color("d2cfca")]
const HAIR_ODDS := [5, 6, 4, 1, 2, 3, 1]
const SKINS := [Color("cfa28f"), Color("c49378"), Color("b98263"), Color("a87150"), Color("83533a"), Color("5b3828")]
const SHOES := [Color("6b3d22"), Color("1d1b1b"), Color("8d8a84"), Color("4a3528"), Color("d6d2c8"), Color("2f3c55")]
const SHIRTS := [Color("17171a"), Color("d8d5cc"), Color("6d7f99"), Color("6b2430"), Color("5d6b52")]
const CAPS := [Color("6d6d6a"), Color("2a2c33"), Color("5a4434"), Color("3a4660"), Color("8a7a5e")]

static var _recent: Array = []
static var _extras := {}


## Un aspecto nuevo. `coat_chance`: probabilidad de que lleve abrigo y gorra.
static func pick(coat_chance := 0.4) -> Dictionary:
	var best := {}
	for i in 12:
		best = _roll(coat_chance)
		if not _recent.any(func(r: Dictionary) -> bool: return alike(r, best)):
			break
	_recent.append(best)
	if _recent.size() > REMEMBER:
		_recent.pop_front()
	return best


## Dos personas se confunden si llevan el mismo cuerpo y la misma prenda de arriba, o el mismo pelo y piel.
static func alike(a: Dictionary, b: Dictionary) -> bool:
	return a["body"] == b["body"] and (a["top"] == b["top"] or (a["hair"] == b["hair"] and a["skin"] == b["skin"]))


static func _roll(coat_chance: float) -> Dictionary:
	var coat := randf() < coat_chance
	var hair: int = _weighted(HAIR_ODDS)
	var skin := randi() % SKINS.size()
	if skin >= 3 and (hair == 3 or hair == 4):  # rubio o pelirrojo, solo con piel clara
		hair = randi() % 2
	var top: Color = (COATS if coat else TOPS).pick_random()
	var pants: Color = PANTS.pick_random()
	while absf(pants.get_luminance() - top.get_luminance()) < 0.06 and _hue_near(pants, top):
		pants = PANTS.pick_random()
	var l := {"body": "persona_vendedor" if coat else "persona_cliente", "top": top, "pants": pants, "hair": HAIRS[hair],
		"skin": SKINS[skin], "shoes": SHOES.pick_random(), "shirt": SHIRTS.pick_random(), "cap": CAPS.pick_random(),
		"stripe": Color.TRANSPARENT, "stripe_size": 0.0, "beard": 0.0,
		"height": randf_range(0.93, 1.05), "girth": randf_range(0.94, 1.1), "extras": []}
	if not coat:
		var r := randf()
		if r < 0.45:  # a rayas o con una franja en el pecho
			l["stripe"] = Color("ece7da") if top.get_luminance() < 0.45 else Color("2a2f45")
			l["stripe_size"] = 0.022 if r < 0.15 else (0.045 if r < 0.28 else -1.0)
		l["beard"] = [0.0, 0.0, 0.4, 0.85].pick_random()
		r = randf()
		if r < 0.16:
			l["extras"].append(["beanie", TOPS.pick_random()])
		elif r < 0.32:
			l["extras"].append(["visor", CAPS.pick_random()])
		if randf() < 0.22:
			l["extras"].append(["scarf", TOPS.pick_random()])
	if randf() < 0.35:
		l["extras"].append(["glasses", [Color("1a1a1c"), Color("6b4423"), Color("b8923f")].pick_random()])
	return l


static func _hue_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.25


static func _weighted(odds: Array) -> int:
	var n := randi() % int(odds.reduce(func(a, b): return a + b))
	for i in odds.size():
		n -= int(odds[i])
		if n < 0:
			return i
	return 0


## Crea la persona con ese aspecto (null si falta el modelo).
static func create(look: Dictionary, fit: Vector3) -> PersonRig:
	var rig := AutoRig.person(look["body"], fit)
	if rig == null:
		return null
	var mi: MeshInstance3D = rig.skel.get_node("Malla")
	var base := mi.mesh.surface_get_material(0) as BaseMaterial3D
	var zones := DIR + str(look["body"]) + "_zonas.png"
	if base and ResourceLoader.exists(zones):
		mi.material_override = _material(look, base, load(zones))
	rig.scale = Vector3(look["girth"], look["height"], look["girth"])
	if look.has("head"):
		rig.skel.set_bone_pose_scale(AutoRig.B_HEAD, look["head"])
	for e in look["extras"]:
		_wear(rig, look["body"], e[0], e[1])
	return rig


static func _material(l: Dictionary, base: BaseMaterial3D, zones: Texture2D) -> ShaderMaterial:
	var b: Dictionary = BODY[l["body"]]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", base.albedo_texture)
	m.set_shader_parameter("orm_tex", base.roughness_texture)
	m.set_shader_parameter("zones", zones)
	m.set_shader_parameter("means", b["means"])
	for k in ["top", "pants", "hair", "shoes", "stripe"]:
		m.set_shader_parameter(k, l[k])
	if l["body"] == "persona_vendedor":
		m.set_shader_parameter("cap", l["cap"])
		m.set_shader_parameter("shirt", l["shirt"])
	else:
		m.set_shader_parameter("top_detail", 0.28)  # el jersey original es muy oscuro: aclarado se ven manchas
	if l["extras"].any(func(e: Array) -> bool: return e[0] == "beanie" or e[0] == "visor"):
		m.set_shader_parameter("hat_line", 0.956)
	m.set_shader_parameter("stripe_size", l["stripe_size"])
	m.set_shader_parameter("beard", l["beard"])
	var s: Color = l["skin"]
	var from: Vector3 = b["skin"]
	var uni := UNIFORMS % str(l.get("uniform", ""))
	if l.has("uniform") and ResourceLoader.exists(uni):
		m.set_shader_parameter("uniform_tex", load(uni))
		m.set_shader_parameter("uniform_on", 1.0)
	m.set_shader_parameter("skin", Vector3(s.r / from.x, s.g / from.y, s.b / from.z))
	return m


## Por vértice: altura en reposo (0 pies, 1 coronilla) y cuánto le toca la barba. Lo guarda AutoRig en UV2.
static func rest_uv2(v: PackedVector3Array, h: float, bearded: bool, center: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(v.size())
	for i in v.size():
		var p := v[i] / h
		var b := 0.0
		if bearded and p.y > 0.84 and p.y < 0.93:
			var x := p.x + center.x
			var z := p.z + center.y
			# Línea de la barba: baja en el centro (bigote) y sube hacia la oreja.
			var side := smoothstep(0.02, 0.05, absf(x - 0.012))
			var upper := lerpf(0.8925, 0.899, side) + 0.018 * smoothstep(0.045, 0.005, z)
			b = smoothstep(upper + 0.003, upper - 0.004, p.y) * smoothstep(0.850, 0.858, p.y) * smoothstep(-0.004, 0.012, z)
			var mouth := Vector2((x - 0.015) / 0.016, (p.y - 0.8815) / 0.0045).length()
			b *= smoothstep(0.8, 1.3, mouth)
		out[i] = Vector2(p.y, b)
	return out


# --- Accesorios ------------------------------------------------------------------------

## Prepara mallas y máscaras al cargar la tienda, para que no haya un tirón con cada estreno.
static func warm() -> void:
	for kind in ["glasses", "beanie", "visor", "scarf"]:
		_extra_mesh(kind)
	for id: String in BODY:
		var zones := DIR + id + "_zonas.png"
		if ResourceLoader.exists(zones):
			_extras[id] = load(zones)


## Cada accesorio se hace una vez, en blanco; el color lo pone el material de quien lo lleva.
static func _extra_mesh(kind: String) -> ArrayMesh:
	if not _extras.has(kind):
		_extras[kind] = _build(kind, Color.WHITE)
	return _extras[kind]


static func _wear(rig: PersonRig, body: String, kind: String, color: Color) -> void:
	var b: Dictionary = BODY[body]
	var bone := AutoRig.B_NECK if kind == "scarf" else AutoRig.B_HEAD
	var att := BoneAttachment3D.new()
	att.bone_name = rig.skel.get_bone_name(bone)
	rig.skel.add_child(att)
	var mi := MeshInstance3D.new()
	mi.name = kind
	mi.mesh = _extra_mesh(kind)
	for i in mi.mesh.get_surface_count():
		var m: StandardMaterial3D = mi.mesh.surface_get_material(i).duplicate()
		m.albedo_color = color
		mi.set_surface_override_material(i, m)
	var h := rig.height()
	var at: Vector3 = b["eyes"] if kind == "glasses" else (Vector3(0.004, 0.853, 0.0) if kind == "scarf" else b["head"])
	at -= Vector3(rig.center.x, 0, rig.center.y)
	mi.position = at * h - rig.rest(bone)
	mi.rotation_degrees.y = 0.0 if kind == "scarf" else float(b["yaw"])
	att.add_child(mi)


## Mallas en metros, mirando a +Z. Origen: entre los ojos, el centro de la cabeza o el cuello.
static func _build(kind: String, color: Color) -> ArrayMesh:
	var k := ShapeKit.new()
	match kind:
		"glasses":
			for s: float in [-1.0, 1.0]:
				var ring := []
				for i in 21:
					var a := TAU * i / 20.0
					ring.append(Vector3(s * 0.032 + cos(a) * 0.024, sin(a) * 0.019, 0.014 - 0.004 * absf(cos(a))))
				k.rod("pintura", ring, 0.0016, color, 6)
				k.rod("pintura", [Vector3(s * 0.056, 0.006, 0.01), Vector3(s * 0.078, 0.007, -0.03), Vector3(s * 0.088, 0.004, -0.115)], 0.0015, color, 6)
			k.rod("pintura", [Vector3(-0.009, 0.004, 0.013), Vector3(0, 0.007, 0.017), Vector3(0.009, 0.004, 0.013)], 0.0015, color, 6)
		"beanie":
			_dome(k, color, 0.112, 0.121, -0.028, 0.118, 0.012)
			_band(k, color.darkened(0.12), 0.116, 0.125, -0.036, 0.012)
		"visor":
			_dome(k, color, 0.110, 0.119, -0.012, 0.102, 0.004)
			var rings := []
			for i in 7:  # visera curvada
				var t := i / 6.0
				var ring := PackedVector3Array()
				for j in 13:
					var a := lerpf(-1.0, 1.0, j / 12.0)
					ring.append(Vector3(sin(a) * 0.106, -0.004 - 0.022 * a * a - 0.016 * t, cos(a) * 0.112 + t * 0.075 * cos(a * 1.35)))
				for j in range(12, -1, -1):
					ring.append(ring[j] - Vector3(0, 0.004, 0))
				rings.append(ring)
			k.loft("liso", rings, color.darkened(0.15))
			k.lathe("liso", [[0.0, 0.004], [0.009, 0.002], [0.01, -0.003]], Vector3(0, 0.102, 0), Vector3.UP, color.darkened(0.2), 10)
		"scarf":
			for turn in 2:
				var pts := []
				for i in 25:
					var a := TAU * i / 24.0 + turn
					pts.append(Vector3(sin(a) * (0.088 + 0.006 * turn), -0.034 * cos(a) - 0.012 + 0.026 * turn + 0.004 * sin(a * 3.0), cos(a) * (0.088 - 0.004 * turn) - 0.004))
				k.rod("liso", pts, 0.021, color.darkened(0.1 * turn), 10)
	return k.mesh()


static func _dome(k: ShapeKit, color: Color, rx: float, rz: float, y0: float, y1: float, tilt: float) -> void:
	var rings := []
	for i in 11:
		var t := i / 10.0
		var r := pow(maxf(1.0 - pow(t, 2.6), 0.0), 0.5)
		var ring := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28.0
			ring.append(Vector3(sin(a) * rx * maxf(r, 0.02), lerpf(y0, y1, t) + tilt * cos(a) * (1.0 - t), cos(a) * rz * maxf(r, 0.02)))
		rings.append(ring)
	k.loft("liso", rings, color)


static func _band(k: ShapeKit, color: Color, rx: float, rz: float, y0: float, tilt: float) -> void:
	var rings := []
	for p: Array in [[0.95, 0.0], [1.0, 0.004], [1.015, 0.02], [1.0, 0.038], [0.94, 0.043]]:
		var ring := PackedVector3Array()
		for j in 28:
			var a := TAU * j / 28.0
			ring.append(Vector3(sin(a) * rx * p[0], y0 + p[1] + tilt * cos(a), cos(a) * rz * p[0]))
		rings.append(ring)
	k.loft("liso", rings, color, false)
