class_name AutoRig
extends RefCounted
## Esqueleto automático para los modelos realistas de una sola pieza (los de la IA vienen sin huesos).
## A partir de la forma del modelo coloca las articulaciones y calcula cuánto sigue cada vértice
## a cada hueso. El resultado se calcula una vez por modelo y se comparte entre todas las copias.
## Las animaciones van en person_rig.gd y plant_rig.gd.

static var _cache := {}


## Persona de pie, con los brazos caídos y mirando a +Z, escalada para caber en `fit`.
## Devuelve null si no hay modelo (el que llama usa entonces el modelo fijo o el de formas).
static func person(id: String, fit: Vector3) -> PersonRig:
	var data := _data_for(id, fit, "person")
	if data.is_empty():
		return null
	var rig := PersonRig.new()
	rig.setup(data)
	return rig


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
		var src := mesh_in_root(id, fit)
		var data := {}
		if not src.is_empty():
			data = _bake_person(src) if kind == "person" else _bake_plant(src)
		_cache[key] = data
	return _cache[key]


## Crea el Skeleton3D (con la malla deformable dentro) a partir de los datos calculados.
static func build_skeleton(data: Dictionary) -> Skeleton3D:
	var skel := Skeleton3D.new()
	skel.name = "Esqueleto"
	var bones: Array = data["bones"]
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
	mi.mesh = data["mesh"]
	mi.skin = data["skin"]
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
const B_COAT := 20    ## faldón del abrigo: delante izq., delante der., detrás izq., detrás der.
const ARM_STEP := 3
const LEG_STEP := 4
const PERSON_BONES := ["caderas", "cintura", "pecho", "cuello", "cabeza",
	"clavicula_i", "brazo_i", "antebrazo_i", "clavicula_d", "brazo_d", "antebrazo_d",
	"muslo_i", "pierna_i", "pie_i", "dedos_i", "muslo_d", "pierna_d", "pie_d", "dedos_d",
	"respiracion", "faldon_di", "faldon_dd", "faldon_ti", "faldon_td"]
const ARM_BANDS := 24


static func _bake_person(src: Dictionary) -> Dictionary:
	var arrays: Array = src["arrays"]
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box: AABB = src["aabb"]
	var h := box.end.y
	var zc := box.get_center().z
	var r := 0.034 * h  # radio del brazo (manga incluida)
	# Lado exterior de cada brazo por franjas de altura (0: +X, 1: -X) y centro de cada pierna.
	var y0 := 0.38 * h
	var dy := (0.86 * h - y0) / ARM_BANDS
	var ext := [PackedFloat32Array(), PackedFloat32Array()]
	for k in 2:
		ext[k].resize(ARM_BANDS)
		ext[k].fill(0.0)
	var leg_sum := [Vector3.ZERO, Vector3.ZERO]
	var leg_n := [0, 0]
	for p in v:
		var k := 0 if p.x >= 0.0 else 1
		var sx := absf(p.x)
		var band := int((p.y - y0) / dy)
		if band >= 0 and band < ARM_BANDS and sx > ext[k][band]:
			ext[k][band] = sx
		if p.y > 0.12 * h and p.y < 0.38 * h and sx > 0.01 * h:
			leg_sum[k] += p
			leg_n[k] += 1
	# Centro (z) de cada brazo por franja: media de los vértices de su lado más exterior.
	var arm_z := [PackedFloat32Array(), PackedFloat32Array()]
	var arm_zn := [PackedInt32Array(), PackedInt32Array()]
	for k in 2:
		arm_z[k].resize(ARM_BANDS)
		arm_z[k].fill(0.0)
		arm_zn[k].resize(ARM_BANDS)
		arm_zn[k].fill(0)
	for p in v:
		var k := 0 if p.x >= 0.0 else 1
		var band := int((p.y - y0) / dy)
		if band >= 0 and band < ARM_BANDS and absf(p.x) > ext[k][band] - 2.0 * r:
			arm_z[k][band] += p.z
			arm_zn[k][band] += 1
	var joints := []  # por lado: [hombro, codo, muñeca, punta de la mano]
	var thigh_ext := [0.0, 0.0]  # borde exterior del muslo junto a la mano (0: sin medir)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var pts: Array[Vector3] = []
		for fy in [0.77, 0.615, 0.475]:
			var band := clampi(int((fy * h - y0) / dy), 0, ARM_BANDS - 1)
			var z: float = arm_z[k][band] / maxf(1.0, float(arm_zn[k][band]))
			pts.append(Vector3(s * (ext[k][band] - r), fy * h, z))
		pts[0].y = 0.80 * h
		var tip := _hand_tip(v, s, h)
		thigh_ext[k] = tip.y
		pts.append(Vector3(pts[2].x, tip.x, pts[2].z))
		joints.append(pts)
	var leg := []
	for k in 2:
		var c: Vector3 = leg_sum[k] / maxf(1.0, float(leg_n[k]))
		if leg_n[k] == 0:
			c = Vector3((0.06 if k == 0 else -0.06) * h, 0, zc)
		leg.append(c)
	var feet := _feet(v, h, leg)
	var chin := _chin_y(v, h, zc)
	var hip_y := 0.49 * h
	var bones := [
		{"pos": Vector3(0, 0.52 * h, zc), "parent": -1},
		{"pos": Vector3(0, 0.57 * h, zc), "parent": B_HIPS},
		{"pos": Vector3(0, 0.67 * h, zc), "parent": B_WAIST},
		{"pos": Vector3(0, 0.825 * h, zc), "parent": B_CHEST},
		{"pos": Vector3(0, 0.865 * h, zc), "parent": B_NECK},
	]
	for k in 2:
		var j: Array = joints[k]
		var first := bones.size()
		bones.append({"pos": Vector3(j[0].x * 0.25, 0.80 * h, j[0].z), "parent": B_CHEST})
		bones.append({"pos": j[0], "parent": first})
		bones.append({"pos": j[1], "parent": first + 1})
	for k in 2:
		var f: Dictionary = feet[k]
		var hip := Vector3(leg[k].x, hip_y, leg[k].z)
		var ankle: Vector3 = f["ankle"]
		# La rodilla, un poco por delante de la línea cadera-tobillo: así siempre dobla bien.
		var knee := hip.lerp(ankle, (hip_y - 0.28 * h) / (hip_y - ankle.y)) + Vector3(0, 0, 0.008 * h)
		var first := bones.size()
		bones.append({"pos": hip, "parent": B_HIPS})
		bones.append({"pos": knee, "parent": first})
		bones.append({"pos": ankle, "parent": first + 1})
		bones.append({"pos": Vector3(ankle.x, 0.012 * h, f["ball"]), "parent": first + 2})
	bones.append({"pos": Vector3(0, 0.72 * h, zc), "parent": B_CHEST})
	for q in 4:
		bones.append({"pos": Vector3(leg[q % 2].x, 0.50 * h, zc), "parent": B_HIPS})
	for i in bones.size():
		bones[i]["name"] = PERSON_BONES[i]
	# Pesos de cada vértice.
	var ids := PackedInt32Array()
	var ws := PackedFloat32Array()
	ids.resize(v.size() * 4)
	ws.resize(v.size() * 4)
	var w := PackedFloat32Array()
	w.resize(PERSON_BONES.size())
	var arm_w := PackedFloat32Array()  # cuánto sigue cada vértice al brazo
	arm_w.resize(v.size())
	var zone := PackedByteArray()  # junto al brazo y por debajo del codo: brazo o cuerpo sin mezcla
	zone.resize(v.size())
	var hard := PackedByteArray()  # cuerpo seguro (bajo los dedos o por dentro del muslo)
	hard.resize(v.size())
	# La IA funde la mano con el pantalón, pero el color no engaña: junto a la mano, es mano lo
	# que tiene color de piel. hand_top: hasta dónde sube la piel de cada mano (el puño empieza
	# ahí). Sin textura legible se usan solo las reglas de forma.
	var tone := PackedVector3Array()  # tono (color sin el brillo) de cada vértice
	var lum := PackedFloat32Array()  # brillo de cada vértice
	var skin := _skin_mask(arrays, src["material"], tone, lum)
	var cloth_idx := [PackedInt32Array(), PackedInt32Array()]  # tela de debajo de cada mano
	var hand_top := [0.0, 0.0]
	# Tono medio de cada mano y de la tela que tiene debajo (pantalón o abrigo). Si se parecen
	# demasiado (un abrigo marrón), el tono no sirve para separarlas en ese lado.
	var tone_hand := [Vector3.ZERO, Vector3.ZERO]
	var tone_cloth := [Vector3.ZERO, Vector3.ZERO]
	var use_tone := [false, false]
	if not skin.is_empty():
		var ys := [PackedFloat32Array(), PackedFloat32Array()]
		for vi in v.size():
			var p := v[vi]
			if skin[vi] == 1 and p.y > 0.34 * h and p.y < 0.58 * h and absf(p.x) > 0.04 * h:
				var k := 0 if p.x >= 0.0 else 1
				if p.distance_to(_closest_on(p, joints[k])) < 2.5 * r:
					ys[k].append(p.y)
		for k in 2:
			if ys[k].size() > 30:
				ys[k].sort()
				hand_top[k] = ys[k][int(ys[k].size() * 0.97)]
		var nh := [0, 0]
		var nc := [0, 0]
		for vi in v.size():
			var p := v[vi]
			var k := 0 if p.x >= 0.0 else 1
			var tip_y: float = joints[k][3].y
			if skin[vi] == 1 and p.y > tip_y and p.y < hand_top[k] and absf(p.x) > 0.04 * h:
				tone_hand[k] += tone[vi]
				nh[k] += 1
			elif p.y < tip_y - 0.015 * h and p.y > tip_y - 0.06 * h and absf(p.x) > thigh_ext[k] - 0.02 * h:
				tone_cloth[k] += tone[vi]
				nc[k] += 1
				cloth_idx[k].append(vi)
		for k in 2:
			if nh[k] > 30 and nc[k] > 30:
				tone_hand[k] /= nh[k]
				tone_cloth[k] /= nc[k]
				use_tone[k] = tone_hand[k].distance_to(tone_cloth[k]) > 0.05
	# ¿Lleva abrigo? (la tela de debajo de las manos no es la del pantalón)
	var shin_tone := Vector3.ZERO
	var shin_n := 0
	for vi in tone.size():
		if v[vi].y > 0.12 * h and v[vi].y < 0.22 * h:
			shin_tone += tone[vi]
			shin_n += 1
	var coat_like: bool = shin_n > 0 and use_tone[0] and (tone_cloth[0] as Vector3).distance_to(shin_tone / shin_n) > 0.06
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	for vi in v.size():
		var p := v[vi]
		# Brazo: cerca del eje hombro-codo-muñeca-mano de su lado...
		var k := 0 if p.x >= 0.0 else 1
		var arm := 0.0
		if absf(p.x) > 0.04 * h and p.y < 0.86 * h:
			var j: Array = joints[k]
			var q := _closest_on(p, j)
			var d := p.distance_to(q)
			# (más estricto a la altura de las caderas: ahí la mano roza el pantalón)
			var reach := 1.0 if p.y > 0.52 * h else 0.8
			arm = 1.0 - smoothstep(1.1 * r * reach, 1.8 * r * reach, d)
			# Por debajo de los dedos solo hay pantalón (o abrigo): no es mano aunque esté cerca.
			# Junto a la mano y el puño: lo que tiene color de piel es mano; lo que tiene el tono
			# de la tela de debajo es pantalón (o abrigo). Lo dudoso (la piel en sombra) lo decide
			# la forma, y por debajo de los dedos ya no hay mano.
			if p.y < 0.52 * h:
				var near_tone := false
				if use_tone[k]:
					near_tone = tone[vi].distance_to(tone_cloth[k]) < 0.6 * tone[vi].distance_to(tone_hand[k])
				if hand_top[k] > 0.0 and p.y <= hand_top[k] and skin[vi] == 1 and d < 2.5 * r:
					arm = 1.0
				elif (near_tone and (not coat_like or p.y < hand_top[k] - 0.02 * h or d > 1.2 * r)) or p.y < j[3].y - 0.008 * h:
					arm = 0.0
					hard[vi] = 1
			arm *= 1.0 - smoothstep(j[0].y, j[0].y + 0.04 * h, p.y)
			# ...y con la superficie mirando hacia fuera del eje. Lo que mira hacia el brazo
			# (el costado del torso, el muslo junto a la mano) es del cuerpo aunque esté cerca.
			if arm > 0.0 and not nrm.is_empty() and d > 0.0:
				var facing := smoothstep(-0.15, 0.35, nrm[vi].dot((p - q) / d))
				arm *= lerpf(1.0, facing, smoothstep(0.4 * r, 0.7 * r, d))
			# A la altura de la mano, que roza el pantalón: o es brazo o es cuerpo, sin mezcla
			# (una mezcla se estira como una sábana al levantar la mano).
			if p.y < 0.58 * h:
				arm = 1.0 if arm >= 0.5 else 0.0
				zone[vi] = 1 if d < 2.5 * r else 0
		arm_w[vi] = arm
	# La malla de la IA viene cortada en cientos de trozos por las costuras de la textura
	# (vértices repetidos en el mismo sitio). Para saber qué está unido de verdad, cada
	# vértice se identifica con el primero que hay en su misma posición, y los repetidos
	# reciben la misma decisión (si no, la malla se abriría por las costuras).
	var canon := _weld(v)
	for vi in v.size():
		arm_w[vi] = arm_w[canon[vi]]
		zone[vi] = zone[canon[vi]]
		hard[vi] = hard[canon[vi]]
	_clean_islands(arrays[Mesh.ARRAY_INDEX], arm_w, zone, v, canon, hard)
	var v0 := v  # posiciones y colores originales (la mano los conserva)
	var uv0 := PackedVector2Array()
	var skirt := PackedByteArray()  # 1: faldón del abrigo (cuelga de la cadera, no de cada pierna)
	skirt.resize(v.size())
	var has_coat := false
	var flat := PackedByteArray()  # 1: pliegue aplastado contra el costado
	flat.resize(v.size())
	if not skin.is_empty():
		v0 = v.duplicate()
		uv0 = (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
		_patch_under_hands(arrays, v, h, r, joints, hand_top, thigh_ext, arm_w, tone, lum, cloth_idx)
		has_coat = _find_skirt(v, h, r, joints, arm_w, tone, cloth_idx, canon, skirt)
		_flatten_under_hands(arrays, v, h, r, joints, hand_top, arm_w, tone, lum, cloth_idx, canon, has_coat, flat)
		var old := arm_w.size()
		if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > old:
			# Los paños nuevos del costado son vértices añadidos: del cuerpo (y del abrigo).
			v = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for a in [arm_w, zone, hard, skirt, flat, canon]:
				a.resize(v.size())
			uv0.append_array((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).slice(old))
			for i in range(old, v.size()):
				arm_w[i] = 0.0
				zone[i] = 0
				skirt[i] = 1 if has_coat else 0
				flat[i] = 0
				canon[i] = i
		# Un triángulo con solo una o dos esquinas repintadas barrería media textura (salían
		# manchas de otros colores): se repinta entero, con copias propias de sus vértices.
		var uv1: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var tri: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var from := PackedInt32Array()
		var paint := PackedVector2Array()
		for t in range(0, tri.size(), 3):
			var with := -1
			var plain := 0
			for c in 3:
				if uv1[tri[t + c]] != uv0[tri[t + c]]:
					with = tri[t + c]
				else:
					plain += 1
			if with < 0 or plain == 0 or arm_w[tri[t]] + arm_w[tri[t + 1]] + arm_w[tri[t + 2]] > 0.0:
				continue
			for c in 3:
				from.append(tri[t + c])
				paint.append(uv1[with])
				tri[t + c] = v.size() + from.size() - 1
		arrays[Mesh.ARRAY_INDEX] = tri
		var n0 := v.size()
		_append_copies(arrays, n0, from)
		uv1 = arrays[Mesh.ARRAY_TEX_UV]
		for i in from.size():
			uv1[n0 + i] = paint[i]
			arm_w.append(arm_w[from[i]])
			zone.append(zone[from[i]])
			hard.append(hard[from[i]])
			skirt.append(skirt[from[i]])
			flat.append(flat[from[i]])
			canon.append(canon[from[i]])
		arrays[Mesh.ARRAY_TEX_UV] = uv1
		v = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		ids.resize(v.size() * 4)
		ws.resize(v.size() * 4)
	for vi in v.size():
		var p := v[vi]
		var k := 0 if p.x >= 0.0 else 1
		var arm := arm_w[vi]
		w.fill(0.0)
		if arm > 0.0:
			var fore := smoothstep(joints[k][1].y + 0.03 * h, joints[k][1].y - 0.03 * h, p.y)
			w[B_ARM_L + ARM_STEP * k] += arm * (1.0 - fore)
			w[B_FORE_L + ARM_STEP * k] += arm * fore
		var body := 1.0 - arm
		var legs := smoothstep(0.50 * h, 0.43 * h, p.y)
		if skirt[vi] == 1:
			# Faldón: delante/detrás e izquierda/derecha se mezclan con suavidad, sin partirse.
			var hang := body * smoothstep(0.52 * h, 0.46 * h, p.y)
			var sl := smoothstep(-0.07 * h, 0.07 * h, p.x)
			var sf := smoothstep(-0.05 * h, 0.05 * h, p.z - zc)
			w[B_COAT] += hang * sf * sl
			w[B_COAT + 1] += hang * sf * (1.0 - sl)
			w[B_COAT + 2] += hang * (1.0 - sf) * sl
			w[B_COAT + 3] += hang * (1.0 - sf) * (1.0 - sl)
			body -= hang
			legs = 0.0
		# Tronco en cadena: caderas, cintura, pecho, cuello y cabeza, cada tramo mezclado con el
		# siguiente, para que la espalda se doble y se tuerza en vez de girar en bloque.
		var torso := body * (1.0 - legs)
		var up := [smoothstep(0.52 * h, 0.61 * h, p.y), smoothstep(0.61 * h, 0.73 * h, p.y),
			smoothstep(0.815 * h, 0.845 * h, p.y), _head_weight(p, h, zc, chin)]
		up[2] = maxf(up[2], up[3])
		w[B_HIPS] += torso * (1.0 - up[0])
		w[B_WAIST] += torso * up[0] * (1.0 - up[1])
		w[B_NECK] += torso * up[2] * (1.0 - up[3])
		w[B_HEAD] += torso * up[3]
		var chest: float = torso * up[1] * (1.0 - up[2])
		var sh := 0.8 * smoothstep(0.05 * h, 0.11 * h, absf(p.x)) * smoothstep(0.70 * h, 0.78 * h, p.y)
		w[B_CLAV_L + ARM_STEP * k] += chest * sh
		chest *= 1.0 - sh
		var puff := smoothstep(0.0, 0.05 * h, p.z - zc) * smoothstep(0.60 * h, 0.71 * h, p.y) \
			* smoothstep(0.82 * h, 0.75 * h, p.y) * smoothstep(0.12 * h, 0.05 * h, absf(p.x))
		w[B_BREATH] += chest * puff
		w[B_CHEST] += chest * (1.0 - puff)
		if legs > 0.0:
			var lw := body * legs
			var left := smoothstep(-0.012 * h, 0.012 * h, p.x)
			var shin := smoothstep(0.31 * h, 0.25 * h, p.y)
			for q in 2:
				var part := lw * (left if q == 0 else 1.0 - left)
				var f: Dictionary = feet[q]
				var ay: float = f["ankle"].y
				var foot := smoothstep(ay + 0.018 * h, ay - 0.004 * h, p.y)
				var toe := smoothstep(f["ball"] - 0.010 * h, f["ball"] + 0.010 * h, p.z)
				var b := B_THIGH_L + LEG_STEP * q
				w[b] += part * (1.0 - shin)
				w[b + 1] += part * shin * (1.0 - foot)
				w[b + 2] += part * shin * foot * (1.0 - toe)
				w[b + 3] += part * shin * foot * toe
		_top4(w, vi, ids, ws)
	# La IA funde la mano con el pantalón y el brazo con el costado: esos triángulos unen un
	# vértice del brazo con uno del cuerpo y se estirarían como una sábana. Cada uno recibe
	# copias propias de sus vértices que siguen a un solo lado: quieto se ve igual, y al mover
	# el brazo se separa limpio (lo que queda al aire se ve por dentro: material de dos caras).
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var dup_src := PackedInt32Array()
	var dup_lead := PackedInt32Array()
	var snap := {}  # copias que se pegan al costado: índice de copia -> vértice del cuerpo
	var orig := {}  # copias de la mano que conservan su sitio original
	var gone := {}  # triángulos que sobran (unían la mano con un pliegue ya aplastado)
	for t in range(0, idx.size(), 3):
		# Abrigo y pantalón se mueven por separado: el triángulo que los une va con uno solo.
		var n_sk := skirt[idx[t]] + skirt[idx[t + 1]] + skirt[idx[t + 2]]
		if n_sk == 1 or n_sk == 2:
			var want := 1 if n_sk == 2 else 0
			var lead_s := idx[t]
			for c in 3:
				if skirt[idx[t + c]] == want:
					lead_s = idx[t + c]
			if v[lead_s].y < 0.50 * h and maxf(arm_w[idx[t]], maxf(arm_w[idx[t + 1]], arm_w[idx[t + 2]])) < 0.5:
				for c in 3:
					dup_src.append(idx[t + c])
					dup_lead.append(lead_s)
					idx[t + c] = v.size() + dup_src.size() - 1
				continue
		var a0 := arm_w[idx[t]]
		var a1 := arm_w[idx[t + 1]]
		var a2 := arm_w[idx[t + 2]]
		if maxf(a0, maxf(a1, a2)) - minf(a0, minf(a1, a2)) < 0.6:
			continue
		# Manda el vértice más del lado que gana (brazo o cuerpo).
		var arm_side := a0 + a1 + a2 >= 1.5
		var lead := idx[t]
		for c in [1, 2]:
			var a := arm_w[idx[t + c]]
			if (a > arm_w[lead]) == arm_side and a != arm_w[lead]:
				lead = idx[t + c]
		if not arm_side and v[lead].y < 0.62 * h:
			# Del lado del cuerpo, la esquina que era de la mano quedaría como una púa.
			if has_coat:  # (detrás está el paño añadido)
				gone[t] = true
				continue
			for c in 3:
				if arm_w[idx[t + c]] >= 0.5:
					snap[dup_src.size() + c] = lead
		if arm_side and flat[idx[t]] + flat[idx[t + 1]] + flat[idx[t + 2]] > 0:
			for c in 3:
				if flat[idx[t + c]] == 1:
					orig[dup_src.size() + c] = idx[t + c]
		for c in 3:
			dup_src.append(idx[t + c])
			dup_lead.append(lead)
			idx[t + c] = v.size() + dup_src.size() - 1
	if not gone.is_empty():
		var kept := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if not gone.has(t):
				for c in 3:
					kept.append(idx[t + c])
		idx = kept
	arrays[Mesh.ARRAY_INDEX] = _drop_specks(idx, v, canon, dup_src, dup_lead, arm_w, zone)
	_append_copies(arrays, v.size(), dup_src)
	if not snap.is_empty() or not orig.is_empty():
		var sv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var su: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in snap:
			sv[v.size() + i].x = v[snap[i]].x
			su[v.size() + i] = su[snap[i]]
		for i in orig:
			sv[v.size() + i] = v0[orig[i]]
			su[v.size() + i] = uv0[orig[i]]
		arrays[Mesh.ARRAY_VERTEX] = sv
		arrays[Mesh.ARRAY_TEX_UV] = su
	for i in dup_src.size():
		for c in 4:
			ids.append(ids[dup_lead[i] * 4 + c])
			ws.append(ws[dup_lead[i] * 4 + c])
	if has_coat:
		_mirror_forearm(arrays, ids, ws, h)
	var mat: Material = src["material"]
	if mat is BaseMaterial3D:
		mat = mat.duplicate()
		(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	arrays[Mesh.ARRAY_TEX_UV2] = PersonLook.rest_uv2(arrays[Mesh.ARRAY_VERTEX], h, not has_coat, src["center"] / h)
	arrays[Mesh.ARRAY_CUSTOM0] = _rest_custom(arrays[Mesh.ARRAY_VERTEX], ids, ws, h)
	var mesh := _skinned_mesh(arrays, mat, ids, ws)
	var hand_r: Array = joints[1]
	return {"mesh": mesh, "skin": _skin(bones), "bones": bones, "height": h, "center": src["center"] / h, "feet": feet,
		"hand_r": (hand_r[2] + hand_r[3]) / 2.0 - hand_r[1]}


## Con abrigo, la IA fundió el puño izquierdo con el faldón y al levantar el brazo se veía roto.
## El brazo derecho sale limpio: el antebrazo y la mano izquierdos se cambian por su reflejo.
static func _mirror_forearm(arrays: Array, ids: PackedInt32Array, ws: PackedFloat32Array, h: float) -> void:
	var cut := 0.555 * h
	var lap := 0.012 * h  # el reflejo sube un poco más y tapa la unión
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# De qué brazo es cada vértice (0 ninguno, 1 izquierdo, 2 derecho).
	var side := PackedByteArray()
	side.resize(v.size())
	for vi in v.size():
		var w := [0.0, 0.0]
		for c in 4:
			var b := ids[vi * 4 + c]
			if b == B_ARM_L or b == B_FORE_L:
				w[0] += ws[vi * 4 + c]
			elif b == B_ARM_R or b == B_FORE_R:
				w[1] += ws[vi * 4 + c]
		side[vi] = 1 if w[0] > 0.5 else (2 if w[1] > 0.5 else 0)
	# Centro de cada manga a la altura del corte: ahí tienen que coincidir.
	var sum := [Vector3.ZERO, Vector3.ZERO]
	var n := [0, 0]
	for vi in v.size():
		if side[vi] > 0 and absf(v[vi].y - cut) < 0.012 * h:
			sum[side[vi] - 1] += v[vi]
			n[side[vi] - 1] += 1
	if n[0] < 8 or n[1] < 8:
		return
	var cl: Vector3 = sum[0] / n[0]
	var cr: Vector3 = sum[1] / n[1]
	var kept := PackedInt32Array()
	var add := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var y := (v[a].y + v[b].y + v[c].y) / 3.0
		if not (side[a] == 1 and side[b] == 1 and side[c] == 1 and y < cut):
			kept.append_array([a, b, c])
		if side[a] == 2 and side[b] == 2 and side[c] == 2 and y < cut + lap:
			add.append_array([a, c, b])
	var fresh := {}  # vértice del brazo derecho -> su copia
	var from := PackedInt32Array()
	for i in add:
		if not fresh.has(i):
			fresh[i] = v.size() + from.size()
			from.append(i)
		kept.append(fresh[i])
	var n0 := v.size()
	_append_copies(arrays, n0, from)
	arrays[Mesh.ARRAY_INDEX] = kept
	v = arrays[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var tg: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	for i in from.size():
		var o := v[from[i]] - cr
		# La boca de arriba, un pelo más ancha, para que abrace la manga que queda.
		var k := 1.0 + 0.05 * smoothstep(cut - 3.0 * lap, cut + lap, v[from[i]].y)
		v[n0 + i] = cl + Vector3(-o.x * k, o.y, o.z * k)
		if not nr.is_empty():
			nr[n0 + i].x *= -1.0
		if not tg.is_empty():
			tg[(n0 + i) * 4] *= -1.0
			tg[(n0 + i) * 4 + 3] *= -1.0
		for c in 4:
			var b := ids[from[i] * 4 + c]
			ids.append(b - ARM_STEP if b >= B_CLAV_R and b <= B_FORE_R else b)
			ws.append(ws[from[i] * 4 + c])
	arrays[Mesh.ARRAY_VERTEX] = v
	if not nr.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = nr
	if not tg.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = tg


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


## Faldón: por debajo de la cadera, lo que tiene el tono de la prenda que hay bajo la mano
## y no el del pantalón (medido en las pantorrillas). Con pantalón y jersey no marca nada.
## Devuelve si hay abrigo.
static func _find_skirt(v: PackedVector3Array, h: float, r: float, joints: Array, arm_w: PackedFloat32Array,
		tone: PackedVector3Array, cloth_idx: Array, canon: PackedInt32Array, skirt: PackedByteArray) -> bool:
	var coat := Vector3.ZERO
	var nc := 0
	for k in 2:
		for i in cloth_idx[k]:
			coat += tone[i]
			nc += 1
	var leg := Vector3.ZERO
	var nl := 0
	for i in v.size():
		if v[i].y > 0.12 * h and v[i].y < 0.22 * h:
			leg += tone[i]
			nl += 1
	if nc < 30 or nl < 30:
		return false
	coat /= nc
	leg /= nl
	if coat.distance_to(leg) < 0.06:
		return false
	for i in v.size():
		if v[i].y < 0.24 * h or v[i].y > 0.53 * h or arm_w[i] > 0.5:
			continue
		# (junto a la mano todo es abrigo, aunque esté en sombra y el color engañe)
		var side: Array = joints[0 if v[i].x >= 0.0 else 1]
		if tone[i].distance_to(coat) < tone[i].distance_to(leg) \
				or (v[i].y > 0.36 * h and v[i].distance_to(_closest_on(v[i], side)) < 2.6 * r):
			skirt[i] = 1
	for i in v.size():
		skirt[i] = skirt[canon[i]]
	return true


## Entre la mano y la ropa, la IA dejó pliegues que no son ni una cosa ni la otra: al mover el
## brazo quedaban colgando como jirones. Se aplastan contra el costado y toman el color de la
## tela. El costado se deduce de la silueta de la ropa justo debajo de la mano y (con abrigo)
## bajo la axila. Con abrigo, además, se añade un paño en ese costado: ahí la IA fundió manga y
## abrigo, y al separar el brazo quedaba un agujero por el que se veía el fondo.
static func _flatten_under_hands(arrays: Array, v: PackedVector3Array, h: float, r: float, joints: Array,
		hand_top: Array, arm_w: PackedFloat32Array, tone: PackedVector3Array, lum: PackedFloat32Array,
		cloth_idx: Array, canon: PackedInt32Array, coat: bool, flat: PackedByteArray) -> void:
	const ROWS := 16
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var moved := PackedVector3Array(v)
	var top_tone := _torso_tone(v, h, arm_w, tone)
	var panels := []  # por lado: [vértice de tela, puntos, normales]
	for k in 2:
		var ids: PackedInt32Array = cloth_idx[k]
		if hand_top[k] <= 0.0 or ids.size() < 30:
			continue
		var s := 1.0 if k == 0 else -1.0
		var j: Array = joints[k]
		var y0: float = j[3].y - 0.035 * h
		var y1: float = 0.68 * h if coat else hand_top[k] + 0.004 * h
		var low := _side_profile(v, ids, s)
		var high := low
		if coat:
			var up := PackedInt32Array()
			for i in v.size():
				if arm_w[i] < 0.05 and s * v[i].x > 0.03 * h and absf(v[i].y - y1) < 0.02 * h:
					up.append(i)
			if up.size() > 30:
				high = _side_profile(v, up, s)
		# Tela típica: el tono medio y el brillo del medio.
		var ls := PackedFloat32Array()
		var mean := Vector3.ZERO
		for i in ids:
			ls.append(lum[i])
			mean += tone[i] / ids.size()
		ls.sort()
		var cloth := ids[0]
		var bd := INF
		for i in ids:
			var d := tone[i].distance_to(mean) + absf(lum[i] - ls[ls.size() / 2])
			if d < bd:
				bd = d
				cloth = i
		var top: float = 0.60 * h if coat else hand_top[k] - 0.012 * h
		for i in v.size():
			var c := canon[i]
			var p := v[c]
			if arm_w[c] > 0.0 or s * p.x <= 0.04 * h or p.y < y0 or p.y > top:
				continue
			if p.distance_to(_closest_on(p, j)) > 2.4 * r:
				continue
			var lim := _side_at(low, high, (p.y - y0) / (y1 - y0), p.z)
			if lim > 0.0 and s * p.x > lim + 0.002 * h:
				moved[i] = Vector3(s * lim, p.y, p.z)
				if coat or tone[c].distance_to(mean) <= tone[c].distance_to(top_tone):
					uv[i] = uv[cloth]  # (el bajo del jersey conserva su color)
				nrm[i] = Vector3(s, 0, 0)
				flat[i] = 1
			elif coat and p.y < hand_top[k] + 0.04 * h and ((lim > 0.0 and s * p.x > lim - 0.03 * h) \
					or tone[c].distance_to(mean) > 0.035 or lum[c] < 0.5 * ls[ls.size() / 2]):
				uv[i] = uv[cloth]  # dedos pintados en el abrigo
		if y1 > y0:
			var pts := PackedVector3Array()
			var cols := SIDE_BINS + 1
			for a in ROWS + 1:
				var fy := float(a) / ROWS
				for b in cols:
					var z := lerpf(lerpf(low[1], high[1], fy), lerpf(low[2], high[2], fy), lerpf(0.04, 0.96, float(b) / SIDE_BINS))
					pts.append(Vector3(s * (_side_at(low, high, fy, z) - 0.004 * h), lerpf(y0, y1, fy), z))
			var ns := PackedVector3Array()
			for a in ROWS + 1:
				for b in cols:
					var du := pts[a * cols + mini(b + 1, cols - 1)] - pts[a * cols + maxi(b - 1, 0)]
					var dv := pts[mini(a + 1, ROWS) * cols + b] - pts[maxi(a - 1, 0) * cols + b]
					var nn := du.cross(dv).normalized()
					ns.append(nn if nn.x * s > 0.0 else -nn)
			panels.append([cloth, pts, ns])
	arrays[Mesh.ARRAY_VERTEX] = moved
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	for i in v.size():
		v[i] = moved[i]
	for p in panels:
		var base := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var src := PackedInt32Array()
		src.resize(p[1].size())
		src.fill(p[0])
		_append_copies(arrays, base, src)
		var pv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in src.size():
			pv[base + i] = p[1][i]
			pn[base + i] = p[2][i]
		arrays[Mesh.ARRAY_VERTEX] = pv
		arrays[Mesh.ARRAY_NORMAL] = pn
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var cols := SIDE_BINS + 1
		for a in ROWS:
			for b in SIDE_BINS:
				var q := base + a * cols + b
				var tri := [q, q + 1, q + cols + 1, q, q + cols + 1, q + cols]
				if p[2][0].x < 0.0:
					tri.reverse()
				idx.append_array(PackedInt32Array(tri))
		arrays[Mesh.ARRAY_INDEX] = idx


const SIDE_BINS := 16


## Silueta de un costado vista desde arriba: [distancia al centro por franja de z, z0, z1].
static func _side_profile(v: PackedVector3Array, ids: PackedInt32Array, s: float) -> Array:
	var z0 := INF
	var z1 := -INF
	for i in ids:
		z0 = minf(z0, v[i].z)
		z1 = maxf(z1, v[i].z)
	var raw := PackedFloat32Array()
	raw.resize(SIDE_BINS)
	raw.fill(0.0)
	for i in ids:
		var b := clampi(int((v[i].z - z0) / maxf(z1 - z0, 0.001) * SIDE_BINS), 0, SIDE_BINS - 1)
		raw[b] = maxf(raw[b], s * v[i].x)
	# Franjas sin medir: la vecina más cercana. Después se suaviza.
	var full := PackedFloat32Array(raw)
	for b in SIDE_BINS:
		var d := 1
		while full[b] <= 0.0 and d < SIDE_BINS:
			full[b] = maxf(raw[maxi(b - d, 0)], raw[mini(b + d, SIDE_BINS - 1)])
			d += 1
	var out := PackedFloat32Array(full)
	for b in SIDE_BINS:
		out[b] = (full[maxi(b - 1, 0)] + 2.0 * full[b] + full[mini(b + 1, SIDE_BINS - 1)]) / 4.0
	return [out, z0, z1]


## Distancia al centro del costado a la altura `fy` (0: bajo la mano, 1: axila) y en `z`.
## 0 si `z` cae fuera del costado.
static func _side_at(low: Array, high: Array, fy: float, z: float) -> float:
	var t := clampf(fy, 0.0, 1.0)
	var u := (z - lerpf(low[1], high[1], t)) / (lerpf(low[2], high[2], t) - lerpf(low[1], high[1], t))
	if u < 0.0 or u > 1.0:
		return 0.0
	var f := clampf(u * SIDE_BINS - 0.5, 0.0, SIDE_BINS - 1.0)
	var b0 := int(f)
	var b1 := mini(b0 + 1, SIDE_BINS - 1)
	return lerpf(lerpf(low[0][b0], low[0][b1], f - b0), lerpf(high[0][b0], high[0][b1], f - b0), t)


## Quita los triángulos sueltos junto a las manos (motas que quedaban flotando en el aire al
## separar el brazo): trozos pequeños que no están unidos al cuerpo ni al brazo.
static func _drop_specks(idx: PackedInt32Array, v: PackedVector3Array, canon: PackedInt32Array,
		dup_src: PackedInt32Array, dup_lead: PackedInt32Array, arm_w: PackedFloat32Array,
		zone: PackedByteArray) -> PackedInt32Array:
	# Cada vértice cuenta como (posición, lado): brazo y cuerpo ya están separados.
	var n := v.size()
	var parent := PackedInt32Array()
	parent.resize(n * 2)
	for i in parent.size():
		parent[i] = i
	var key := PackedInt32Array()
	key.resize(idx.size())
	for t in idx.size():
		var i := idx[t]
		var at := i if i < n else dup_src[i - n]
		var lead := i if i < n else dup_lead[i - n]
		key[t] = canon[at] * 2 + (1 if arm_w[lead] >= 0.5 else 0)
	for t in range(0, idx.size(), 3):
		for e in 2:
			var a := _find(parent, key[t + e])
			var b := _find(parent, key[t + e + 1])
			if a != b:
				parent[a] = b
	var tris := {}
	for t in range(0, idx.size(), 3):
		var c := _find(parent, key[t])
		tris[c] = int(tris.get(c, 0)) + 1
	var out := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		if int(tris[_find(parent, key[t])]) < 150:
			var near := false
			for e in 3:
				near = near or zone[key[t + e] / 2] == 1
			if near:
				continue
		for e in 3:
			out.append(idx[t + e])
	return out


# --- Plantas ---------------------------------------------------------------------------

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

## Junto a la mano quedan trocitos sueltos (puntas de dedos que parecían pantalón, motas del
## pantalón que parecían mano). Las islas pequeñas dentro de la zona pasan al otro lado.
## Punta de los dedos del lado `s` (+1: +X): x = altura, y = borde exterior del muslo justo
## debajo (0 si no se ve la mano). La mano sobresale del pantalón:
## el borde exterior del cuerpo cae de golpe justo debajo de los dedos. Se busca la mayor
## caída entre 0.37 h y 0.455 h, en lonchas de 0.005 h (con el máximo de cada loncha y sus
## vecinas, para que una loncha sin vértices en el borde no parezca una caída).
static func _hand_tip(v: PackedVector3Array, s: float, h: float) -> Vector2:
	var lo := 0.34 * h
	var step := 0.005 * h
	var n := 30
	var mx := PackedFloat32Array()
	mx.resize(n)
	mx.fill(0.0)
	for p in v:
		var i := int((p.y - lo) / step)
		if i >= 0 and i < n and s * p.x > mx[i]:
			mx[i] = s * p.x
	var ms := PackedFloat32Array()
	ms.resize(n)
	for i in n:
		ms[i] = maxf(mx[i], maxf(mx[maxi(i - 1, 0)], mx[mini(i + 1, n - 1)]))
	var best := 0.006 * h  # menos que esto no es la mano: se usa la altura típica
	var tip := 0.41 * h
	var at := -1
	for i in range(1, n - 1):
		var y := lo + (i + 0.5) * step
		if y < 0.37 * h or y > 0.455 * h:
			continue
		var drop := ms[i + 1] - ms[i - 1]
		if drop > best:
			best = drop
			tip = y
			at = i
	# Muslo: el borde exterior en las lonchas de 1 a 4 por debajo de los dedos.
	var thigh := 0.0
	if at >= 0:
		for i in range(maxi(at - 5, 0), maxi(at - 1, 0)):
			thigh = maxf(thigh, mx[i])
	return Vector2(tip, thigh)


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


## Trozos sueltos junto a la mano (un parche de pantalón que salió "brazo" o un dedo que
## salió "cuerpo") se pasan al otro lado. Se miran las piezas unidas de verdad (por posición).
static func _clean_islands(idx: PackedInt32Array, arm_w: PackedFloat32Array, zone: PackedByteArray,
		v: PackedVector3Array, canon: PackedInt32Array, hard: PackedByteArray) -> void:
	var parent := PackedInt32Array()
	parent.resize(arm_w.size())
	for i in parent.size():
		parent[i] = i
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := canon[idx[t + e]]
			var b := canon[idx[t + (e + 1) % 3]]
			if zone[a] == 1 and zone[b] == 1 and arm_w[a] == arm_w[b]:
				var ra := _find(parent, a)
				var rb := _find(parent, b)
				if ra != rb:
					parent[ra] = rb
	var size := {}
	for i in parent.size():
		if zone[i] == 1 and canon[i] == i:
			var root := _find(parent, i)
			size[root] = int(size.get(root, 0)) + 1
	# Se compara con la pieza más grande del mismo tipo (brazo o cuerpo) y del mismo lado:
	# la mano entera es una pieza grande; un trocito de dedo, no.
	var biggest := {}
	for root in size:
		var key := "%d%d" % [int(arm_w[root]), int(v[root].x >= 0.0)]
		biggest[key] = maxi(int(biggest.get(key, 0)), int(size[root]))
	# Una pieza con algo que seguro es cuerpo (un borde de abrigo que baja hasta la rodilla)
	# no pasa a ser mano aunque sea pequeña.
	var keep := {}
	for i in parent.size():
		if zone[i] == 1 and hard[i] == 1:
			keep[_find(parent, canon[i])] = true
	var flip := {}
	for root in size:
		if keep.has(root):
			continue
		var key := "%d%d" % [int(arm_w[root]), int(v[root].x >= 0.0)]
		if int(size[root]) < 0.2 * int(biggest[key]):
			flip[root] = true
	for i in parent.size():
		if zone[i] == 1 and flip.has(_find(parent, canon[i])):
			arm_w[i] = 1.0 - arm_w[i]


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


## Punto más cercano a `p` de la línea quebrada `pts`.
static func _closest_on(p: Vector3, pts: Array) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var ab: Vector3 = pts[i + 1] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_squared_to(q)
		if d < bd:
			bd = d
			best = q
	return best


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


## Por vértice, para los uniformes: x y z en reposo (en alturas del cuerpo) y cuánto es del brazo.
static func _rest_custom(v: PackedVector3Array, ids: PackedInt32Array, ws: PackedFloat32Array, h: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(v.size() * 3)
	for i in v.size():
		var arm := 0.0
		for c in 4:
			if ids[i * 4 + c] in [B_ARM_L, B_FORE_L, B_ARM_R, B_FORE_R]:
				arm += ws[i * 4 + c]
		out[i * 3] = v[i].x / h
		out[i * 3 + 1] = v[i].z / h
		out[i * 3 + 2] = arm
	return out


## Malla con huesos y pesos; con niveles de detalle para que de lejos pese menos (GPU modesta).
static func _skinned_mesh(arrays: Array, mat: Material, ids: PackedInt32Array, ws: PackedFloat32Array) -> ArrayMesh:
	arrays[Mesh.ARRAY_BONES] = ids
	arrays[Mesh.ARRAY_WEIGHTS] = ws
	var flags := 0
	if arrays[Mesh.ARRAY_CUSTOM0] != null:
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, "", flags)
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


## Por vértice, 1 si el color de la textura en su UV parece piel. Vacío si no se puede leer.
static func _skin_mask(arrays: Array, mat: Material, tone: PackedVector3Array, lum: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	if not mat is BaseMaterial3D or arrays[Mesh.ARRAY_TEX_UV] == null:
		return out
	var tex: Texture2D = (mat as BaseMaterial3D).albedo_texture
	if tex == null:
		return out
	var img := tex.get_image()
	if img == null or img.is_empty():
		return out
	if img.is_compressed() and img.decompress() != OK:
		return out
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var w := img.get_width()
	var hh := img.get_height()
	out.resize(uv.size())
	tone.resize(uv.size())
	lum.resize(uv.size())
	for i in uv.size():
		var c := img.get_pixel(clampi(int(fposmod(uv[i].x, 1.0) * w), 0, w - 1),
			clampi(int(fposmod(uv[i].y, 1.0) * hh), 0, hh - 1))
		out[i] = 1 if _is_skin(c) else 0
		tone[i] = Vector3(c.r, c.g, c.b) / maxf(c.r + c.g + c.b, 0.03)
		lum[i] = c.get_luminance()
	return out


## Debajo de la mano, la IA pintó el pantalón muy oscuro (la sombra de la mano): al balancear
## el brazo se vería una mancha. Esos vértices oscuros del cuerpo, en el hueco de la mano,
## toman el color de la tela de debajo (la UV de un punto típico de esa tela).
static func _patch_under_hands(arrays: Array, v: PackedVector3Array, h: float, r: float, joints: Array,
		hand_top: Array, thigh_ext: Array, arm_w: PackedFloat32Array, tone: PackedVector3Array,
		lum: PackedFloat32Array, cloth_idx: Array) -> void:
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for k in 2:
		var ids: PackedInt32Array = cloth_idx[k]
		if hand_top[k] <= 0.0 or ids.size() < 30:
			continue
		var ls := PackedFloat32Array()
		var mean := Vector3.ZERO
		for i in ids:
			ls.append(lum[i])
			mean += tone[i]
		ls.sort()
		var med := ls[ls.size() / 2]
		mean /= ids.size()
		var best := ids[0]
		var bd := INF
		for i in ids:
			var d := tone[i].distance_to(mean) + absf(lum[i] - med)
			if d < bd:
				bd = d
				best = i
		var s := 1.0 if k == 0 else -1.0
		var j: Array = joints[k]
		var top_tone := _torso_tone(v, h, arm_w, tone)
		for vi in v.size():
			var p := v[vi]
			if arm_w[vi] > 0.0 or s * p.x < thigh_ext[k] - 0.025 * h:
				continue
			# Lo muy oscuro (sombra) o con restos de piel; el bajo del jersey no se toca.
			if lum[vi] >= 0.75 * med and lum[vi] <= 1.35 * med and tone[vi].distance_to(mean) <= 0.035:
				continue
			if tone[vi].distance_to(top_tone) < tone[vi].distance_to(mean):
				continue
			if p.y < j[3].y - 0.01 * h or p.y > hand_top[k] - 0.012 * h:  # (el puño empieza en hand_top)
				continue
			if p.distance_to(_closest_on(p, j)) < 2.0 * r:
				uv[vi] = uv[best]
	arrays[Mesh.ARRAY_TEX_UV] = uv


## Tono medio de la prenda de arriba (jersey, camisa).
static func _torso_tone(v: PackedVector3Array, h: float, arm_w: PackedFloat32Array, tone: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	var cnt := 0
	for i in tone.size():
		if arm_w[i] == 0.0 and v[i].y > 0.60 * h and v[i].y < 0.74 * h:
			sum += tone[i]
			cnt += 1
	return sum / maxi(cnt, 1)


## ¿Este color de la textura parece piel? (tono entre rojo y amarillo, claro y poco gris)
static func _is_skin(c: Color) -> bool:
	return c.r > 0.35 and c.r > c.g and c.g > c.b and c.r - c.b > 0.12 and c.v > 0.4 \
		and c.s > 0.18 and c.s < 0.65
