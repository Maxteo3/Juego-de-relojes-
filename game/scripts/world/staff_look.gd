class_name StaffLook
extends RefCounted
## Los empleados: dos cuerpos propios (no son los de los clientes, ver person_look.gd) que se tiñen con
## el pelo, la piel y el uniforme de cada uno. Los esqueletos ya están hechos en assets/people.

const SHADER := preload("res://scripts/world/person.gdshader")
const DIR := "res://assets/models/"
const DATA := "res://assets/people/"
const UNIFORMS := "res://assets/textures/uniformes/uniforme_%s.png"

## Medidas de cada modelo, en alturas del cuerpo (x a la derecha, z al frente), y el color medio de
## sus zonas (aquí pasado a sRGB).
const BODY := {
	"persona_cliente": {"means": Vector4(0.105, 0.31, 0.224, 0.30), "skin": Vector3(0.744, 0.569, 0.522),
		"eyes": Vector3(0.014, 0.921, 0.066), "yaw": 9.0, "head": Vector3(0.002, 0.95, 0.012)},
	"persona_vendedor": {"means": Vector4(0.222, 0.16, 0.307, 0.205), "skin": Vector3(0.685, 0.471, 0.411),
		"eyes": Vector3(0.026, 0.921, 0.06), "yaw": 20.0, "head": Vector3(0.005, 0.95, 0.0)},
}

const SKINS := [Color("cfa28f"), Color("c49378"), Color("b98263"), Color("a87150"), Color("83533a"), Color("5b3828")]

static var _extras := {}
static var _data := {}


static func data(body: String) -> PersonData:
	if not _data.has(body):
		var p := DATA + body + ".res"
		_data[body] = load(p) if ResourceLoader.exists(p) else null
	return _data[body]


## Crea al empleado con ese aspecto (null si falta el modelo).
static func create(look: Dictionary) -> PersonRig:
	var d := data(look["body"])
	if d == null:
		return null
	var rig := PersonRig.new()
	rig.setup(d)
	var mi: MeshInstance3D = rig.skel.get_node("Malla")
	mi.material_override = _material(look)
	rig.scale = Vector3(look["girth"], look["height"], look["girth"])
	if look.has("head"):
		rig.skel.set_bone_pose_scale(AutoRig.B_HEAD, look["head"])
	for e in look["extras"]:
		_wear(rig, look["body"], e[0], e[1])
	return rig


static func _material(l: Dictionary) -> ShaderMaterial:
	var b: Dictionary = BODY[l["body"]]
	var tex := DIR + str(l["body"])
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", load(tex + "_albedo.webp"))
	m.set_shader_parameter("orm_tex", load(tex + "_metallic_roughness.webp"))
	m.set_shader_parameter("zones", load(tex + "_zonas.png"))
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


# --- Accesorios ------------------------------------------------------------------------

## Prepara mallas y máscaras al cargar la tienda, para que no haya un tirón con cada estreno.
static func warm() -> void:
	for kind in ["glasses", "beanie", "visor", "scarf"]:
		_extra_mesh(kind)
	for id: String in BODY:
		data(id)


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
	var c: Vector2 = data(body).get_meta("center", Vector2.ZERO)
	at -= Vector3(c.x, 0, c.y)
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
