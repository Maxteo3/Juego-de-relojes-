class_name PersonBake
extends RefCounted
## Pone esqueleto a un modelo de persona de una sola pieza (de pie, brazos caídos, mirando a +Z).
## Los brazos de la IA suelen venir pegados a trozos al costado, cada modelo en un sitio distinto:
## se separan con un corte mínimo sobre la malla (la frontera más corta entre lo que seguro es
## brazo y lo que seguro es cuerpo) y cada hueco se tapa con la tela de su lado.
## Es lento (segundos): lo usa tests/bake_people.gd, que guarda el resultado en un PersonData.

const CUT_TOP := 0.70   ## por debajo (en alturas), brazo y cuerpo van sueltos; por encima, mezclados
const R := 0.034        ## radio típico del brazo


## Retoques a mano para quien la regla general no alcanza: cuánto puede variar el tono de la piel (0 =
## no mirar el color, porque la ropa es de color piel), hasta qué altura buscarla y con cuánta fuerza.
## "only": por debajo de esa altura, lo que no es piel es ropa del cuerpo aunque roce la mano.
## "hide": los restos de mano que queden en la cadera (con esa tolerancia) se pintan de pantalón.
const TUNE := {
	"persona_mujer_02": {"slack": 0.075, "top": 0.49, "pull": 12, "only": 0.47, "hide": 0.15},
	"persona_mujer_07": {"slack": 0.08, "pull": 12, "only": 0.455},
	"persona_hombre_04": {"hide": 0.09, "hide_top": 0.425},
	"persona_mujer_08": {"slack": 0.0},
}
static var _tune := {}


static func bake(src: Dictionary, id := "") -> PersonData:
	_tune = TUNE.get(id, {})
	var arrays: Array = src["arrays"]
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var h: float = (src["aabb"] as AABB).end.y
	var zc: float = (src["aabb"] as AABB).get_center().z
	var canon := AutoRig._weld(v)
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var agree := 0
	for t in idx.size() / 3:
		agree += 1 if _normal(v, idx, t).dot(nrm[idx[t * 3]]) > 0.0 else -1
	_sign = signf(agree)
	var tone := _tones(arrays, src["material"])
	# Triángulos vecinos por cada arista (los que comparten sus dos esquinas).
	var edges := {}
	for t in idx.size() / 3:
		for e in 3:
			var a := canon[idx[t * 3 + e]]
			var b := canon[idx[t * 3 + (e + 1) % 3]]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if a == b:
				continue
			if not edges.has(key):
				edges[key] = PackedInt32Array([t])
			else:
				var l: PackedInt32Array = edges[key]
				l.append(t)
				edges[key] = l
	var label := PackedByteArray()  # por triángulo: 0 cuerpo, 1 brazo izquierdo (+X), 2 derecho
	label.resize(idx.size() / 3)
	var joints := []
	var armpit := []
	for k in 2:
		# Dos pasadas: con el brazo ya medido se sabe qué queda demasiado lejos para ser brazo
		# (un trozo de pantalón pegado a la mano, el vuelo de una túnica).
		_cut_arm(k, v, idx, h, edges, tone, label, [])
		var first := _arm_joints(k, v, idx, h, label)
		for t in label.size():
			if label[t] == k + 1:
				label[t] = 0
		_cut_arm(k, v, idx, h, edges, tone, label, first)
		joints.append(_arm_joints(k, v, idx, h, label))
		armpit.append(_armpit(k, v, h, edges, label, joints[k]))

	# Cada vértice es de un lado o, si está en la frontera por encima de CUT_TOP, de los dos.
	var used := PackedByteArray()  # por posición: 1 lo usa el cuerpo, 2 un brazo
	used.resize(v.size())
	for t in label.size():
		for c in 3:
			used[canon[idx[t * 3 + c]]] |= 2 if label[t] else 1
	var side := PackedFloat32Array()
	side.resize(v.size())
	for i in v.size():
		side[i] = [0.0, 0.0, 1.0, 0.5][used[canon[i]]]
	var extra := PackedInt32Array()  # vértices copiados al final
	var extra_side := PackedFloat32Array()
	var twin := {}
	for t in label.size():
		for c in 3:
			var i := idx[t * 3 + c]
			if side[i] == 0.5 and v[i].y < CUT_TOP * h:
				var key := Vector2i(i, label[t])
				if not twin.has(key):
					twin[key] = v.size() + extra.size()
					extra.append(i)
					extra_side.append(1.0 if label[t] else 0.0)
				idx[t * 3 + c] = twin[key]
	var dye := {}  # vértice nuevo -> vértice del que toma el color
	if _tune.has("hide"):
		_hide_leftovers(v, idx, h, label, tone, extra, extra_side, dye)
	var caps := _caps(v, idx, h, edges, label, tone, extra, extra_side)
	arrays[Mesh.ARRAY_INDEX] = idx
	AutoRig._append_copies(arrays, v.size(), extra)
	side.append_array(extra_side)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i: int in dye:
		uv[i] = uv[dye[i]]
	arrays[Mesh.ARRAY_TEX_UV] = uv
	v = arrays[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for q: Array in caps:  # [vértice, posición, normal] (el color ya lo trae la copia)
		v[q[0]] = q[1]
		nr[q[0]] = q[2]
		idx.append(q[0])
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nr
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_TANGENT] = null  # (no hay mapa de normales)

	var leg := _legs(v, h, zc, side)
	var feet := AutoRig._feet(v, h, leg)
	var bones := _bones(h, zc, joints, leg, feet)
	var ids := PackedInt32Array()
	var ws := PackedFloat32Array()
	_weights(v, h, zc, side, joints, armpit, feet, ids, ws)

	var d := PersonData.new()
	d.mesh = AutoRig._skinned_mesh(arrays, _material(src["material"]), ids, ws)
	d.skin = AutoRig._skin(bones)
	d.bones = bones
	d.feet = feet
	d.height = h
	d.hand_r = (joints[1][2] + joints[1][3]) / 2.0 - joints[1][1]
	for k in 2:
		var arm: Vector3 = joints[k][2] - joints[k][0]
		d.splay[k] = atan2(absf(arm.x), -arm.y)
	return d


## Sin brillo metálico ni textura de rugosidad: la piel no parece plástico y pesa la mitad en la GPU.
static func _material(from: Material) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = (from as BaseMaterial3D).albedo_texture
	m.roughness = 0.85
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _tones(arrays: Array, mat: Material) -> PackedVector3Array:
	var out := PackedVector3Array()
	var img := (mat as BaseMaterial3D).albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	out.resize(uv.size())
	var w := img.get_width()
	var hh := img.get_height()
	for i in uv.size():
		var c := img.get_pixel(clampi(int(uv[i].x * w), 0, w - 1), clampi(int(uv[i].y * hh), 0, hh - 1))
		out[i] = Vector3(c.r, c.g, c.b)
	return out


static func _mid(v: PackedVector3Array, idx: PackedInt32Array, t: int) -> Vector3:
	return (v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0


## Corte mínimo (Dinic) entre la cara exterior del brazo y el resto del cuerpo.
static func _cut_arm(k: int, v: PackedVector3Array, idx: PackedInt32Array, h: float, edges: Dictionary,
		tone: PackedVector3Array, label: PackedByteArray, axis: Array) -> void:
	var s := 1.0 if k == 0 else -1.0
	var bands := PackedFloat32Array()  # borde exterior por franjas de 1/50 de la altura
	bands.resize(51)
	for p in v:
		var b := clampi(int(p.y / h * 50.0), 0, 50)
		bands[b] = maxf(bands[b], s * p.x)
	var node := PackedInt32Array()
	node.resize(label.size())
	node.fill(-1)
	var tris := PackedInt32Array()
	for t in label.size():
		var m := _mid(v, idx, t)
		if s * m.x > 0.03 * h and m.y > 0.33 * h and m.y < 0.86 * h:
			node[t] = tris.size()
			tris.append(t)
	var hand := _hand_tone(s, v, tone, bands, h, 0.425, 0.465)
	# Un pantalón del color de la piel no deja distinguirlos: entonces decide solo la forma.
	var trousers := _hand_tone(s, v, tone, bands, h, 0.33, 0.37)
	var telling := not _alike(trousers, hand) and not (_alike(trousers, hand, 0.1) and trousers.length() > 0.9 * hand.length())
	var slack: float = _tune.get("slack", 0.055)
	telling = telling and slack > 0.0
	var skin_top: float = _tune.get("top", 0.53)
	var only: float = _tune.get("only", 0.0)
	var skin_pull: int = _tune.get("pull", 5)
	var skins := PackedByteArray()  # triángulos de piel junto al brazo
	skins.resize(label.size())
	var src := tris.size()
	var snk := src + 1
	var head := PackedInt32Array()
	head.resize(src + 2)
	head.fill(-1)
	var to := PackedInt32Array()
	var cap := PackedInt32Array()
	var nxt := PackedInt32Array()
	var link := func(a: int, b: int, c1: int, c2: int) -> void:
		to.append(b); cap.append(c1); nxt.append(head[a]); head[a] = to.size() - 1
		to.append(a); cap.append(c2); nxt.append(head[b]); head[b] = to.size() - 1
	const BIG := 1 << 28
	for n in tris.size():
		var t := tris[n]
		var m := _mid(v, idx, t)
		var ext := bands[clampi(int(m.y / h * 50.0), 0, 50)]
		var skin := telling and m.y < skin_top * h and _alike(tone[idx[t * 3]], hand, slack) and _alike(tone[idx[t * 3 + 1]], hand, slack)
		if m.y < 0.345 * h or m.y > 0.84 * h or s * m.x < 0.05 * h \
				or (not axis.is_empty() and not skin and m.y < 0.62 * h and _away(m, axis) > lerpf(1.35, 1.9, smoothstep(0.46 * h, 0.56 * h, m.y)) * R * h):
			link.call(n, snk, BIG, 0)
		elif not axis.is_empty() and not skin and m.y < only * h:
			var big := (v[idx[t * 3 + 1]] - v[idx[t * 3]]).cross(v[idx[t * 3 + 2]] - v[idx[t * 3]]).length()
			link.call(n, snk, int(6000.0 * sqrt(big) / h), 0)
		elif m.y > 0.44 * h and m.y < 0.76 * h and s * m.x > ext - 0.018 * h:
			link.call(src, n, BIG, 0)
		else:
			# Sin ser seguro: cerca del borde exterior tira a brazo, lejos a cuerpo.
			var d := (ext - s * m.x) / h
			var size := sqrt((v[idx[t * 3 + 1]] - v[idx[t * 3]]).cross(v[idx[t * 3 + 2]] - v[idx[t * 3]]).length()) / h
			var pull := int(1500.0 * size)
			if skin and not axis.is_empty() and _away(m, axis) < 2.6 * R * h:
				skins[t] = 1
				link.call(src, n, pull * skin_pull, 0)
			elif d > 2.6 * R:
				link.call(n, snk, pull, 0)
			elif d < 1.5 * R and m.y > 0.41 * h and m.y < 0.76 * h:
				link.call(src, n, pull, 0)
	for key: Vector2i in edges:
		var l: PackedInt32Array = edges[key]
		for i in range(1, l.size()):
			var a := node[l[i - 1]]
			var b := node[l[i]]
			if a < 0 or b < 0:
				continue
			# Cortar cuesta lo que mide la arista; mucho menos por un pliegue hacia dentro (la
			# axila, el hueco entre manga y costado) o donde cambia el color (piel y pantalón).
			var c := v[key.x].distance_to(v[key.y]) / h
			var ma := _mid(v, idx, l[i - 1])
			var na := _normal(v, idx, l[i - 1])
			var nb := _normal(v, idx, l[i])
			var bend := na.dot(nb)
			if (_mid(v, idx, l[i]) - ma).dot(na) * _sign > 0.0:
				c *= lerpf(0.15, 1.0, clampf((bend + 0.2) / 1.1, 0.0, 1.0))
			var ta := (tone[idx[l[i - 1] * 3]] + tone[idx[l[i - 1] * 3 + 1]] + tone[idx[l[i - 1] * 3 + 2]]) / 3.0
			var tb := (tone[idx[l[i] * 3]] + tone[idx[l[i] * 3 + 1]] + tone[idx[l[i] * 3 + 2]]) / 3.0
			c *= lerpf(1.0, 0.25, clampf(ta.distance_to(tb) * 2.5, 0.0, 1.0))
			var ci := maxi(1, int(c * 10000.0))
			link.call(a, b, ci, ci)
	var level := _max_flow(src, snk, head, to, cap, nxt)
	for n in tris.size():
		if level[n] >= 0:
			label[tris[n]] = k + 1
	_keep_biggest(k + 1, label, edges, skins)


## Color típico de la mano (o del pantalón): la mediana de lo que asoma por fuera entre dos alturas.
static func _hand_tone(s: float, v: PackedVector3Array, tone: PackedVector3Array, bands: PackedFloat32Array, h: float, from: float, to: float) -> Vector3:
	var c := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for i in v.size():
		var p := v[i]
		if p.y > from * h and p.y < to * h and s * p.x > bands[int(p.y / h * 50.0)] - 0.012 * h:
			for q in 3:
				c[q].append(tone[i][q])
	if c[0].is_empty():
		return Vector3.ONE
	for q in 3:
		c[q].sort()
	return Vector3(c[0][c[0].size() / 2], c[1][c[1].size() / 2], c[2][c[2].size() / 2])


## Trozos de mano que se quedaron pegados a la cadera: pasan a ser un pliegue más del pantalón.
static func _hide_leftovers(v: PackedVector3Array, idx: PackedInt32Array, h: float, label: PackedByteArray,
		tone: PackedVector3Array, extra: PackedInt32Array, extra_side: PackedFloat32Array, dye: Dictionary) -> void:
	var orig := func(i: int) -> int: return i if i < v.size() else extra[i - v.size()]
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var hand := _side_hand(s, v, tone, h)
		var cloth := []
		var found := PackedInt32Array()
		for t in label.size():
			var i: int = orig.call(idx[t * 3])
			if label[t] != 0 or s * v[i].x < 0.06 * h or v[i].y < 0.355 * h or v[i].y > float(_tune.get("hide_top", 0.5)) * h:
				continue
			var n := 0
			for c in 3:
				n += int(_alike(tone[orig.call(idx[t * 3 + c])], hand, _tune["hide"]))
			if n > 0:
				found.append(t)
			if v[i].y < 0.42 * h and not _alike(tone[i], hand, 0.095):
				cloth.append([tone[i].x + tone[i].y + tone[i].z, i])
		if cloth.is_empty():
			continue
		cloth.sort_custom(func(x, y): return x[0] < y[0])
		for t in found:
			for c in 3:
				var i := idx[t * 3 + c]
				idx[t * 3 + c] = v.size() + extra.size()
				dye[idx[t * 3 + c]] = cloth[cloth.size() / 2][1]
				extra.append(orig.call(i))
				extra_side.append(0.0)


static func _side_hand(s: float, v: PackedVector3Array, tone: PackedVector3Array, h: float) -> Vector3:
	var bands := PackedFloat32Array()
	bands.resize(51)
	for p in v:
		var b := clampi(int(p.y / h * 50.0), 0, 50)
		bands[b] = maxf(bands[b], s * p.x)
	return _hand_tone(s, v, tone, bands, h, 0.425, 0.465)


## ¿Es el mismo color, con más luz o más sombra?
static func _alike(a: Vector3, b: Vector3, slack := 0.055) -> bool:
	var la := a.x + a.y + a.z
	var lb := b.x + b.y + b.z
	return la > 0.22 * lb and la < 1.7 * lb and (a / maxf(la, 0.05)).distance_to(b / maxf(lb, 0.05)) < slack


## Distancia de un punto al eje del brazo (hombro, codo, muñeca, punta de la mano).
static func _away(p: Vector3, axis: Array) -> float:
	var d := INF
	for i in 3:
		d = minf(d, p.distance_to(Geometry3D.get_closest_point_to_segment(p, axis[i], axis[i + 1])))
	return d


## Las normales de cara, hacia fuera (el sentido de los triángulos cambia según el programa).
static var _sign := 1.0
static func _normal(v: PackedVector3Array, idx: PackedInt32Array, t: int) -> Vector3:
	return (v[idx[t * 3 + 1]] - v[idx[t * 3]]).cross(v[idx[t * 3 + 2]] - v[idx[t * 3]]).normalized()


## Devuelve el nivel de cada nodo desde la fuente al terminar: los que no son -1 son su lado.
static func _max_flow(src: int, snk: int, head: PackedInt32Array, to: PackedInt32Array,
		cap: PackedInt32Array, nxt: PackedInt32Array) -> PackedInt32Array:
	var level := PackedInt32Array()
	level.resize(head.size())
	while true:
		level.fill(-1)
		level[src] = 0
		var queue := PackedInt32Array([src])
		var qi := 0
		while qi < queue.size():
			var a := queue[qi]
			qi += 1
			var e := head[a]
			while e >= 0:
				if cap[e] > 0 and level[to[e]] < 0:
					level[to[e]] = level[a] + 1
					queue.append(to[e])
				e = nxt[e]
		if level[snk] < 0:
			return level
		var it := head.duplicate()
		var path := PackedInt32Array()
		var a := src
		while true:
			if a == snk:
				var f := 1 << 30
				for e in path:
					f = mini(f, cap[e])
				var cutat := -1
				for i in path.size():
					cap[path[i]] -= f
					cap[path[i] ^ 1] += f
					if cutat < 0 and cap[path[i]] == 0:
						cutat = i
				a = to[path[cutat] ^ 1]
				path.resize(cutat)
				continue
			while it[a] >= 0 and not (cap[it[a]] > 0 and level[to[it[a]]] == level[a] + 1):
				it[a] = nxt[it[a]]
			if it[a] >= 0:
				path.append(it[a])
				a = to[it[a]]
			elif path.is_empty():
				break
			else:
				var e := path[path.size() - 1]
				path.resize(path.size() - 1)
				a = to[e ^ 1]
				it[a] = nxt[it[a]]
	return level


## Los trozos sueltos marcados como brazo que no son el brazo vuelven al cuerpo, y las motas de
## cuerpo rodeadas de brazo pasan a brazo.
static func _keep_biggest(id: int, label: PackedByteArray, edges: Dictionary, skins: PackedByteArray) -> void:
	var parent := PackedInt32Array()
	parent.resize(label.size())
	for i in parent.size():
		parent[i] = i
	for l: PackedInt32Array in edges.values():
		for i in range(1, l.size()):
			if label[l[i - 1]] == label[l[i]]:
				parent[AutoRig._find(parent, l[i - 1])] = AutoRig._find(parent, l[i])
	var size := {}
	var skin := {}
	for t in label.size():
		var r := AutoRig._find(parent, t)
		size[r] = int(size.get(r, 0)) + 1
		skin[r] = int(skin.get(r, 0)) + skins[t]
	var arm := -1
	for r: int in size:
		if label[r] == id and (arm < 0 or size[r] > size[arm]):
			arm = r
	var touch := {}
	for l: PackedInt32Array in edges.values():
		for i in range(1, l.size()):
			if label[l[i - 1]] != label[l[i]]:
				for t in [l[i - 1], l[i]]:
					touch[AutoRig._find(parent, t)] = true
	var was := label.duplicate()
	for t in label.size():
		var r := AutoRig._find(parent, t)
		# Un dedo pegado al pantalón queda como isla suelta, pero sigue siendo de la mano.
		if was[t] == id and r != arm and touch.has(r) and int(skin[r]) * 2 < int(size[r]):
			label[t] = 0
		elif was[t] == 0 and int(size[r]) < 200 and touch.has(r):
			label[t] = id


## Hombro, codo, muñeca y punta de la mano, por el centro del brazo ya separado.
static func _arm_joints(k: int, v: PackedVector3Array, idx: PackedInt32Array, h: float, label: PackedByteArray) -> Array[Vector3]:
	var s := 1.0 if k == 0 else -1.0
	var tip := INF
	var xs := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var zs := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var ys := [0.70, 0.62, 0.485]
	for t in label.size():
		if label[t] != k + 1:
			continue
		for c in 3:
			var p := v[idx[t * 3 + c]]
			tip = minf(tip, p.y)
			for q in 3:
				if absf(p.y - ys[q] * h) < 0.012 * h:
					xs[q].append(p.x)
					zs[q].append(p.z)
	var c := []
	for q in 3:
		c.append(Vector3(_middle(xs[q]), ys[q] * h, _middle(zs[q])) if xs[q].size() > 8 else Vector3(s * 0.13 * h, ys[q] * h, 0))
	var up: Vector3 = c[0] + (c[0] - c[1]) * ((0.80 - 0.70) / (0.70 - 0.62))
	var shoulder := Vector3(s * clampf(s * up.x, 0.085 * h, 0.12 * h), 0.80 * h, lerpf(c[0].z, up.z, 0.4))
	return [shoulder, Vector3(c[1].x, 0.62 * h, c[1].z), Vector3(c[2].x, 0.485 * h, c[2].z),
		Vector3(c[2].x + (c[2].x - c[1].x) * 0.4, tip, c[2].z)]


## Centro entre los percentiles 10 y 90: un colgajo suelto no lo mueve.
static func _middle(a: PackedFloat32Array) -> float:
	a.sort()
	return (a[int(a.size() * 0.1)] + a[int(a.size() * 0.9)]) / 2.0


static func _armpit(k: int, v: PackedVector3Array, h: float, edges: Dictionary, label: PackedByteArray, j: Array) -> float:
	var sum := 0.0
	var n := 0
	for key: Vector2i in edges:
		var l: PackedInt32Array = edges[key]
		if l.size() == 2 and label[l[0]] != label[l[1]] and maxi(label[l[0]], label[l[1]]) == k + 1:
			var m := (v[key.x] + v[key.y]) / 2.0
			if m.y > 0.68 * h and m.y < 0.79 * h:
				sum += absf(m.x)
				n += 1
	return clampf(sum / n if n else absf(j[0].x) - R * h, absf(j[0].x) - 1.3 * R * h, absf(j[0].x))


## Tapas de los huecos que deja el corte: cada borde se une a la línea del medio a su misma altura
## y se pinta con la tela de su lado a esa altura (lo del propio borde está oscurecido).
static func _caps(v: PackedVector3Array, idx: PackedInt32Array, h: float, edges: Dictionary, label: PackedByteArray,
		tone: PackedVector3Array, extra: PackedInt32Array, extra_side: PackedFloat32Array) -> Array:
	const STEP := 0.02  # alto de cada franja
	var parent := PackedInt32Array()
	parent.resize(v.size())
	for i in parent.size():
		parent[i] = i
	var cut := []
	for key: Vector2i in edges:
		var l: PackedInt32Array = edges[key]
		for i in range(1, l.size()):
			if label[l[i - 1]] != label[l[i]] and minf(v[key.x].y, v[key.y].y) < CUT_TOP * h:
				cut.append([key, l[i - 1], l[i]])
				parent[AutoRig._find(parent, key.x)] = AutoRig._find(parent, key.y)
	var line := {}  # (hueco, franja) -> puntos del borde
	var box := {}
	for q in cut:
		var r := AutoRig._find(parent, q[0].x)
		for i: int in [q[0].x, q[0].y]:
			var key := Vector2i(r, int(v[i].y / h / STEP))
			if not line.has(key):
				line[key] = []
			line[key].append(v[i])
			box[r] = (box[r] as AABB).expand(v[i]) if box.has(r) else AABB(v[i], Vector3.ZERO)
	var middle := func(r: int, y: float) -> Vector3:
		var f := y / h / STEP - 0.5
		var sum := Vector3.ZERO
		var n := 0.0
		for b in range(int(f) - 1, int(f) + 3):
			var pts: Array = line.get(Vector2i(r, b), [])
			if pts.is_empty():
				continue
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for p: Vector3 in pts:
				lo = lo.min(p)
				hi = hi.max(p)
			var w := maxf(0.05, 1.5 - absf(b - f))
			sum += (lo + hi) / 2.0 * w
			n += w
		return Vector3(sum.x / n, y, sum.z / n)
	# Color por lado y franja: un vértice de brillo medio de esa tela.
	var deep := [Vector2(INF, -INF), Vector2(INF, -INF)]  # de atrás a delante, lo que ocupa cada corte
	for q in cut:
		var z := v[q[0].x].z
		var d: Vector2 = deep[0 if v[q[0].x].x > 0.0 else 1]
		deep[0 if v[q[0].x].x > 0.0 else 1] = Vector2(minf(d.x, z), maxf(d.y, z))
	var pool := {}
	var hands := [_side_hand(1.0, v, tone, h), _side_hand(-1.0, v, tone, h)]
	for t in label.size():
		for c in 3:
			var i := idx[t * 3 + c]
			i = i if i < v.size() else extra[i - v.size()]
			var ax := absf(v[i].x)
			if v[i].y < 0.36 * h or v[i].y > 0.74 * h or ax < 0.06 * h:
				continue
			# Solo la tela de alrededor del corte: no el pelo largo ni lo que cuelga por detrás.
			var d: Vector2 = deep[0 if v[i].x > 0.0 else 1]
			if v[i].z < d.x or v[i].z > d.y:
				continue
			if label[t] == 0 and v[i].y < 0.51 * h and _alike(tone[i], hands[0 if v[i].x > 0.0 else 1], 0.075):
				continue
			var key := Vector2i(label[t] if label[t] else (3 if v[i].x > 0.0 else 4), int(v[i].y / h / STEP))
			for near in [-1, 0, 1]:  # con las franjas vecinas, para que el color no salte
				var k2 := key + Vector2i(0, near)
				if not pool.has(k2):
					pool[k2] = []
				pool[k2].append([tone[i].x + tone[i].y + tone[i].z, i])
	for key in pool:
		pool[key].sort_custom(func(x, y): return x[0] < y[0])
		pool[key] = pool[key][pool[key].size() / 2][1]
	var out := []
	for q in cut:
		var key: Vector2i = q[0]
		var r := AutoRig._find(parent, key.x)
		if (box[r] as AABB).size.length() < 0.03 * h:
			continue
		var a := v[key.x]
		var b := v[key.y]
		# La mano no se tapa: se ve el revés de la propia malla, del mismo color.
		var low := minf(a.y, b.y) < 0.51 * h
		var ma: Vector3 = middle.call(r, a.y)
		var mb: Vector3 = middle.call(r, b.y)
		for t: int in [q[1], q[2]]:
			var arm := label[t] > 0
			if arm and low:
				continue
			var out_x := signf(a.x) * (-1.0 if arm else 1.0)
			var who := label[t] if arm else (3 if a.x > 0.0 else 4)
			var paint: int = pool.get(Vector2i(who, int((a.y + b.y) / 2.0 / h / STEP)), idx[t * 3] if idx[t * 3] < v.size() else extra[idx[t * 3] - v.size()])
			# Un brazo es fino: su tapa no puede ir más allá de su ancho.
			var pa := a + (ma - a).limit_length(0.045 * h) if arm else ma
			var pb := b + (mb - b).limit_length(0.045 * h) if arm else mb
			for tri: Array in [[a, b, pa], [b, pb, pa]]:
				var g := ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0])
				if g.x * out_x * _sign < 0.0:
					tri = [tri[1], tri[0], tri[2]]
				for p: Vector3 in tri:
					out.append([v.size() + extra.size(), p, Vector3(out_x, 0, 0)])
					extra.append(paint)
					extra_side.append((1.0 if arm else 0.0) if p.y < CUT_TOP * h else 0.5)
	return out


static func _legs(v: PackedVector3Array, h: float, zc: float, side: PackedFloat32Array) -> Array:
	var sum := [Vector3.ZERO, Vector3.ZERO]
	var n := [0, 0]
	for i in v.size():
		var p := v[i]
		if side[i] == 0.0 and p.y > 0.12 * h and p.y < 0.38 * h and absf(p.x) > 0.01 * h:
			var k := 0 if p.x > 0.0 else 1
			sum[k] += p
			n[k] += 1
	return [sum[0] / n[0] if n[0] else Vector3(0.06 * h, 0, zc), sum[1] / n[1] if n[1] else Vector3(-0.06 * h, 0, zc)]


static func _bones(h: float, zc: float, joints: Array, leg: Array, feet: Array) -> Array:
	var bones := [
		{"pos": Vector3(0, 0.52 * h, zc), "parent": -1},
		{"pos": Vector3(0, 0.57 * h, zc), "parent": AutoRig.B_HIPS},
		{"pos": Vector3(0, 0.67 * h, zc), "parent": AutoRig.B_WAIST},
		{"pos": Vector3(0, 0.825 * h, zc), "parent": AutoRig.B_CHEST},
		{"pos": Vector3(0, 0.865 * h, zc), "parent": AutoRig.B_NECK},
	]
	for k in 2:
		var j: Array = joints[k]
		var first := bones.size()
		bones.append({"pos": Vector3(j[0].x * 0.25, 0.80 * h, j[0].z), "parent": AutoRig.B_CHEST})
		bones.append({"pos": j[0], "parent": first})
		bones.append({"pos": j[1], "parent": first + 1})
	for k in 2:
		var f: Dictionary = feet[k]
		var hip := Vector3(leg[k].x, 0.49 * h, leg[k].z)
		var ankle: Vector3 = f["ankle"]
		# La rodilla, un poco por delante de la línea cadera-tobillo: así siempre dobla bien.
		var knee := hip.lerp(ankle, (hip.y - 0.28 * h) / (hip.y - ankle.y)) + Vector3(0, 0, 0.008 * h)
		var first := bones.size()
		bones.append({"pos": hip, "parent": AutoRig.B_HIPS})
		bones.append({"pos": knee, "parent": first})
		bones.append({"pos": ankle, "parent": first + 1})
		bones.append({"pos": Vector3(ankle.x, 0.012 * h, f["ball"]), "parent": first + 2})
	bones.append({"pos": Vector3(0, 0.72 * h, zc), "parent": AutoRig.B_CHEST})
	for i in bones.size():
		bones[i]["name"] = AutoRig.PERSON_BONES[i]
	return bones


static func _weights(v: PackedVector3Array, h: float, zc: float, side: PackedFloat32Array, joints: Array,
		armpit: Array, feet: Array, ids: PackedInt32Array, ws: PackedFloat32Array) -> void:
	ids.resize(v.size() * 4)
	ws.resize(v.size() * 4)
	var chin := AutoRig._chin_y(v, h, zc)
	var w := PackedFloat32Array()
	w.resize(AutoRig.PERSON_BONES.size())
	for vi in v.size():
		var p := v[vi]
		var k := 0 if p.x >= 0.0 else 1
		var ax := absf(p.x)
		# Junto al hombro el brazo se mezcla con el pecho; de la axila para abajo va suelto.
		var soft := smoothstep(armpit[k] - 0.015 * h, armpit[k] + 0.04 * h, ax) * (1.0 - smoothstep(0.80 * h, 0.845 * h, p.y))
		var arm := lerpf(side[vi], soft, smoothstep(CUT_TOP * h, (CUT_TOP + 0.05) * h, p.y))
		w.fill(0.0)
		if arm > 0.0:
			var ey: float = joints[k][1].y
			var fore := smoothstep(ey + 0.03 * h, ey - 0.03 * h, p.y)
			w[AutoRig.B_ARM_L + AutoRig.ARM_STEP * k] += arm * (1.0 - fore)
			w[AutoRig.B_FORE_L + AutoRig.ARM_STEP * k] += arm * fore
		var body := 1.0 - arm
		var legs := smoothstep(0.50 * h, 0.43 * h, p.y)
		# Tronco en cadena: cada tramo mezclado con el siguiente, para que la espalda se doble.
		var torso := body * (1.0 - legs)
		var head := AutoRig._head_weight(p, h, zc, chin)
		var neck := maxf(smoothstep(0.815 * h, 0.845 * h, p.y), head)
		var up0 := smoothstep(0.52 * h, 0.61 * h, p.y)
		var up1 := smoothstep(0.61 * h, 0.73 * h, p.y)
		w[AutoRig.B_HIPS] += torso * (1.0 - up0)
		w[AutoRig.B_WAIST] += torso * up0 * (1.0 - up1)
		w[AutoRig.B_NECK] += torso * neck * (1.0 - head)
		w[AutoRig.B_HEAD] += torso * head
		var chest := torso * up1 * (1.0 - neck)
		var sh := 0.8 * smoothstep(0.05 * h, 0.11 * h, ax) * smoothstep(0.70 * h, 0.78 * h, p.y)
		w[AutoRig.B_CLAV_L + AutoRig.ARM_STEP * k] += chest * sh
		chest *= 1.0 - sh
		var puff := smoothstep(0.0, 0.05 * h, p.z - zc) * smoothstep(0.60 * h, 0.71 * h, p.y) \
			* smoothstep(0.82 * h, 0.75 * h, p.y) * smoothstep(0.12 * h, 0.05 * h, ax)
		w[AutoRig.B_BREATH] += chest * puff
		w[AutoRig.B_CHEST] += chest * (1.0 - puff)
		if legs > 0.0 and body > 0.0:
			var left := smoothstep(-0.012 * h, 0.012 * h, p.x)
			var shin := smoothstep(0.31 * h, 0.25 * h, p.y)
			for q in 2:
				var part := body * legs * (left if q == 0 else 1.0 - left)
				var f: Dictionary = feet[q]
				var ay: float = f["ankle"].y
				var foot := smoothstep(ay + 0.018 * h, ay - 0.004 * h, p.y)
				var toe := smoothstep(f["ball"] - 0.010 * h, f["ball"] + 0.010 * h, p.z)
				var b := AutoRig.B_THIGH_L + AutoRig.LEG_STEP * q
				w[b] += part * (1.0 - shin)
				w[b + 1] += part * shin * (1.0 - foot)
				w[b + 2] += part * shin * foot * (1.0 - toe)
				w[b + 3] += part * shin * foot * toe
		AutoRig._top4(w, vi, ids, ws)
