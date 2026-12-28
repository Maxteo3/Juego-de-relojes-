class_name AutoRig
extends RefCounted
## Esqueleto automático para los modelos realistas de una sola pieza (los de la IA vienen sin huesos).
## A partir de la forma del modelo coloca las articulaciones y calcula cuánto sigue cada vértice
## a cada hueso. El resultado se calcula una vez por modelo y se comparte entre todas las copias.
## Las animaciones van en person_rig.gd y plant_rig.gd.

static var _cache := {}


## Planta en maceta: el tallo y la copa se mecen; la maceta queda quieta.
static func plant(id: String, fit: Vector3) -> PlantRig:
	var data := _data_for(id, fit, "plant")
	if data.is_empty():
		return null
	var rig := PlantRig.new()
	rig.setup(data)
	return rig


## Calcula los datos ahora (al cargar la tienda) para que no haya un tirón al entrar el primer cliente.
static func warm(id: String, fit: Vector3, kind: String) -> void:
	_data_for(id, fit, kind)


static func _data_for(id: String, fit: Vector3, kind: String) -> Dictionary:
	var key := "%s|%s|%s" % [id, fit, kind]
	if not _cache.has(key):
		var data := Prebaked.fetch("plant") if id == "mueble_plant" and fit.is_equal_approx(PLANT_FIT) else {}
		var src := mesh_in_root(id, fit) if data.is_empty() else {}
		if not src.is_empty():
			data = _bake_plant(src)
		_cache[key] = data
	return _cache[key]


## Crea el Skeleton3D (con la malla deformable dentro) a partir de los datos calculados.
static func build_skeleton(data) -> Skeleton3D:
	var skel := Skeleton3D.new()
	skel.name = "Esqueleto"
	var bones: Array = data.bones
	for b in bones:
		var i := skel.add_bone(b["name"])
		var local: Vector3 = b["pos"]
		if int(b["parent"]) >= 0:
			skel.set_bone_parent(i, int(b["parent"]))
			local -= bones[int(b["parent"])]["pos"]
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, local))
	skel.reset_bone_poses()
	var mi := MeshInstance3D.new()
	mi.name = "Malla"
	mi.mesh = data.mesh
	mi.skin = data.skin
	# Las versiones simplificadas (de lejos) pegan la mano al pantalón cuando el brazo se mueve:
	# solo se usan muy lejos.
	mi.lod_bias = 6.0
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	return skel


## La malla del modelo `id` con vértices, normales y tangentes ya escalados y colocados
## como los deja ModelLibrary (pies en y = 0, centrado). Vacío si el modelo no es de una pieza.
static func mesh_in_root(id: String, fit: Vector3, stretch := false) -> Dictionary:
	var root := ModelLibrary.instance(id, fit, stretch)
	if root == null:
		return {}
	var found := root.find_children("*", "MeshInstance3D", true, false)
	if found.size() != 1 or (found[0] as MeshInstance3D).mesh.get_surface_count() != 1:
		root.free()
		return {}
	var mi: MeshInstance3D = found[0]
	var xf := Transform3D.IDENTITY
	var n: Node = mi
	while n != root:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var mat: Material = mi.get_active_material(0)
	root.free()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = xf * v[i]
	arrays[Mesh.ARRAY_VERTEX] = v
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var nb := xf.basis.inverse().transposed()
		var nr: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in nr.size():
			nr[i] = (nb * nr[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = nr
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tg: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, tg.size(), 4):
			var t := (xf.basis * Vector3(tg[i], tg[i + 1], tg[i + 2])).normalized()
			tg[i] = t.x
			tg[i + 1] = t.y
			tg[i + 2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = tg
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	# Lo que se movió el modelo para quedar centrado (metros, en X y Z).
	return {"arrays": arrays, "material": mat, "aabb": box, "center": -Vector2(xf.origin.x, xf.origin.z)}


# --- Personas -------------------------------------------------------------------------

const B_HIPS := 0
const B_WAIST := 1
const B_CHEST := 2
const B_NECK := 3
const B_HEAD := 4
const B_CLAV_L := 5   ## lado izquierdo = +X (la persona mira a +Z)
const B_ARM_L := 6
const B_FORE_L := 7
const B_CLAV_R := 8   ## lado derecho = -X; cada lado suma ARM_STEP / LEG_STEP
const B_ARM_R := 9
const B_FORE_R := 10
const B_THIGH_L := 11
const B_SHIN_L := 12
const B_FOOT_L := 13
const B_TOE_L := 14
const B_THIGH_R := 15
const B_SHIN_R := 16
const B_FOOT_R := 17
const B_TOE_R := 18
const B_BREATH := 19  ## la parte de delante del pecho: se hincha al respirar
const B_COAT := 20    ## faldón del abrigo (solo empleados): delante izq., delante der., detrás izq., detrás der.
const ARM_STEP := 3
const LEG_STEP := 4
const PERSON_BONES := ["caderas", "cintura", "pecho", "cuello", "cabeza",
	"clavicula_i", "brazo_i", "antebrazo_i", "clavicula_d", "brazo_d", "antebrazo_d",
	"muslo_i", "pierna_i", "pie_i", "dedos_i", "muslo_d", "pierna_d", "pie_d", "dedos_d",
	"respiracion"]


## Medidas de cada pie: tobillo, talón y bola (z donde se doblan los dedos).
static func _feet(v: PackedVector3Array, h: float, leg: Array) -> Array:
	var out := []
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var z0 := INF
		var z1 := -INF
		var sum := Vector3.ZERO
		var n := 0
		for p in v:
			if s * p.x <= 0.0:
				continue
			if p.y < 0.03 * h:
				z0 = minf(z0, p.z)
				z1 = maxf(z1, p.z)
			elif p.y > 0.055 * h and p.y < 0.085 * h:
				sum += p
				n += 1
		var c: Vector3 = sum / n if n > 0 else leg[k]
		if z0 == INF:
			z0 = c.z - 0.035 * h
			z1 = c.z + 0.11 * h
		var len := z1 - z0
		out.append({"ankle": Vector3(c.x, 0.05 * h, z0 + len * 0.27), "heel": z0 + len * 0.06,
			"ball": z0 + len * 0.70})
	return out


const SIDE_BINS := 16


# --- Plantas ---------------------------------------------------------------------------

const PLANT_FIT := Vector3(0.5, 1.3, 0.5)  ## la planta de la tienda
const PLANT_BANDS := 20


static func _bake_plant(src: Dictionary) -> Dictionary:
	var arrays: Array = src["arrays"]
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box: AABB = src["aabb"]
	var h := box.end.y
	var c := box.get_center()
	# La maceta es ancha; encima, el tronco es fino: la boca está donde se estrecha.
	var rad := PackedFloat32Array()
	rad.resize(PLANT_BANDS)
	rad.fill(0.0)
	for p in v:
		var band := clampi(int(p.y / h * PLANT_BANDS), 0, PLANT_BANDS - 1)
		rad[band] = maxf(rad[band], Vector2(p.x - c.x, p.z - c.z).length())
	var pot := rad[1]
	var pot_top := 0.2 * h
	for b in range(2, PLANT_BANDS / 2):
		if rad[b] < 0.6 * pot:
			pot_top = float(b) / PLANT_BANDS * h
			break
	var bones := [
		{"name": "maceta", "pos": Vector3(c.x, 0, c.z), "parent": -1},
		{"name": "tallo", "pos": Vector3(c.x, pot_top, c.z), "parent": 0},
		{"name": "copa", "pos": Vector3(c.x, lerpf(pot_top, h, 0.5), c.z), "parent": 1},
	]
	var ids := PackedInt32Array()
	var ws := PackedFloat32Array()
	ids.resize(v.size() * 4)
	ws.resize(v.size() * 4)
	var w := PackedFloat32Array()
	w.resize(3)
	var mid: float = bones[2]["pos"].y
	for vi in v.size():
		var y := v[vi].y
		w.fill(0.0)
		var stem := smoothstep(pot_top - 0.01 * h, pot_top + 0.04 * h, y)
		var top := smoothstep(mid - 0.1 * h, mid + 0.15 * h, y)
		w[0] = 1.0 - stem
		w[1] = stem * (1.0 - top)
		w[2] = stem * top
		_top4(w, vi, ids, ws)
	return {"mesh": _skinned_mesh(arrays, src["material"], ids, ws), "skin": _skin(bones),
		"bones": bones, "height": h}


# --- Utilidades ------------------------------------------------------------------------

## Para cada vértice, el primero que está en su misma posición (une las costuras).
static func _weld(v: PackedVector3Array) -> PackedInt32Array:
	var canon := PackedInt32Array()
	canon.resize(v.size())
	var seen := {}
	for i in v.size():
		var p := v[i]
		var key := Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))
		canon[i] = seen.get(key, i)
		if canon[i] == i:
			seen[key] = i
	return canon


## Altura de la punta del mentón: bajando por el perfil de la cara, donde se mete hacia el cuello.
static func _chin_y(v: PackedVector3Array, h: float, zc: float) -> float:
	const STEP := 0.004
	var front := PackedFloat32Array()
	front.resize(20)  # de 0.87 a 0.79 de la altura
	front.fill(-1.0)
	for p in v:
		var i := int((0.87 - p.y / h) / STEP)
		if i >= 0 and i < 20 and p.y <= 0.87 * h and absf(p.x) < 0.012 * h:
			front[i] = maxf(front[i], (p.z - zc) / h)
	for i in 19:
		if front[i] < 0.046 and front[i + 1] < 0.046:
			return (0.87 - i * STEP) * h
	return 0.845 * h


## Cuánto sigue un punto a la cabeza (0: al cuello). El corte va por debajo de la mandíbula: bajo
## por delante y alto en la nuca. Cortar a una sola altura dejaba el mentón pegado al cuello, y
## la barba se estiraba al girar la cabeza. A los lados (solapas, hombros) manda la altura.
static func _head_weight(p: Vector3, h: float, zc: float, chin: float) -> float:
	var flat := smoothstep(0.85 * h, 0.875 * h, p.y)
	var mid := smoothstep(0.062 * h, 0.048 * h, absf(p.x))
	if mid <= 0.0:
		return flat
	var z := p.z - zc
	var front := chin + 0.012 * h
	var jaw := front + (0.04 * h - z) * maxf(0.0, 0.875 * h - front) / (0.085 * h)
	var head := smoothstep(jaw - 0.026 * h, jaw, p.y)
	head = maxf(head, smoothstep(0.040 * h, 0.054 * h, z) * smoothstep(chin - 0.012 * h, chin - 0.002 * h, p.y))
	return lerpf(flat, maxf(flat, head), mid)


static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


## Añade al final de cada atributo de la malla una copia de los vértices de `src`.
static func _append_copies(arrays: Array, count: int, src: PackedInt32Array) -> void:
	for a in Mesh.ARRAY_MAX:
		if a == Mesh.ARRAY_INDEX or a == Mesh.ARRAY_BONES or a == Mesh.ARRAY_WEIGHTS or arrays[a] == null:
			continue
		var arr = arrays[a]
		var stride: int = arr.size() / count
		for i in src:
			for c in stride:
				arr.append(arr[i * stride + c])
		arrays[a] = arr


## Guarda los 4 huesos con más peso del vértice `vi` (normalizados).
static func _top4(w: PackedFloat32Array, vi: int, ids: PackedInt32Array, ws: PackedFloat32Array) -> void:
	var best := [-1, -1, -1, -1]
	var bw := [0.0, 0.0, 0.0, 0.0]
	for b in w.size():
		var x := w[b]
		if x <= 0.0:
			continue
		for s in 4:
			if x > bw[s]:
				for m in range(3, s, -1):
					best[m] = best[m - 1]
					bw[m] = bw[m - 1]
				best[s] = b
				bw[s] = x
				break
	var total: float = bw[0] + bw[1] + bw[2] + bw[3]
	if total <= 0.0:
		best[0] = 0
		bw[0] = 1.0
		total = 1.0
	for s in 4:
		ids[vi * 4 + s] = maxi(best[s], 0)
		ws[vi * 4 + s] = bw[s] / total


static func _skin(bones: Array) -> Skin:
	var skin := Skin.new()
	for i in bones.size():
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -(bones[i]["pos"] as Vector3)))
	return skin


## Malla con huesos y pesos; con niveles de detalle para que de lejos pese menos (GPU modesta).
static func _skinned_mesh(arrays: Array, mat: Material, ids: PackedInt32Array, ws: PackedFloat32Array) -> ArrayMesh:
	arrays[Mesh.ARRAY_BONES] = ids
	arrays[Mesh.ARRAY_WEIGHTS] = ws
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## Parte una malla por triángulos: `part[t]` dice a qué pieza va el triángulo `t`. Cada pieza
## sale con sus propios vértices, movidos a su pivote (`origins[p]` queda en el origen).
static func split_mesh(arrays: Array, mat: Material, part: PackedByteArray, origins: Array,
		lods: Array = []) -> Array:
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	var remap := PackedInt32Array()
	remap.resize(count)
	for p in origins.size():
		remap.fill(-1)
		var src := PackedInt32Array()
		var nidx := PackedInt32Array()
		for t in part.size():
			if part[t] != p:
				continue
			for e in 3:
				var o := idx[t * 3 + e]
				if remap[o] < 0:
					remap[o] = src.size()
					src.append(o)
				nidx.append(remap[o])
		if nidx.is_empty():
			out.append(null)
			continue
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		for a in Mesh.ARRAY_MAX:
			if a == Mesh.ARRAY_INDEX or arrays[a] == null:
				continue
			var arr = arrays[a]
			var stride: int = arr.size() / count
			var dst = arr.slice(0, 0)
			dst.resize(src.size() * stride)
			var j := 0
			for i in src:
				for c in stride:
					dst[j] = arr[i * stride + c]
					j += 1
			na[a] = dst
		var vv: PackedVector3Array = na[Mesh.ARRAY_VERTEX]
		var shift: Vector3 = origins[p]
		for i in vv.size():
			vv[i] -= shift
		na[Mesh.ARRAY_VERTEX] = vv
		na[Mesh.ARRAY_INDEX] = nidx
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, na, [], {}, mat)
		if p in lods:
			im.generate_lods(25.0, 60.0, [])
		out.append(im.get_mesh())
	return out

