extends "res://scripts/world/furniture.gd"
## Lo que comparten las vitrinas (display_case.gd y used_case.gd): el cristal que se abre, un
## cojín por hueco y los relojes que entran y salen volando. Los expositores se balancean
## despacio y se vuelven hacia quien los mira.

const GLASS_H := 0.28
const GLASS := Color(0.75, 0.9, 1.0, 0.1)
const BRASS := Color(0.78, 0.64, 0.38)
const WATCH_SCALE := 1.4
const HAND_SCALE := 1.3
const OPEN_ANGLE := deg_to_rad(32.0)

var _holders: Array[Node3D] = []  ## un nodo por hueco (gira con su cojín)
var _shown: Array[String] = []    ## qué modelo se ve en cada hueco ("" = vacío)
var _watches: Array = []          ## el reloj de cada hueco (Node3D o null)
var _lid: Node3D                  ## urna con bisagra atrás...
var _panes: Array[Node3D] = []    ## ...o dos hojas correderas
var _pane_w := 0.0
var _glass_t := 0.0               ## 0 cerrado, 1 abierto
var _glass_open := 0.0            ## segundos que le quedan abierto
var _t := randf() * 100.0
var _viewer: Node3D
var _viewer_time := 0.0


## Urna de vidrio sobre el mueble; se levanta girando sobre su borde de atrás.
func _add_lid(y: float) -> void:
	_lid = Node3D.new()
	_lid.name = "Urna"
	_lid.position = Vector3(0, y, -size.z / 2.0)
	add_child(_lid)
	var w := size.x
	var d := size.z
	var k := ShapeKit.new()
	# Aristas de latón pulido, bisagras atrás y pomo delante.
	for x: float in [-1.0, 1.0]:
		for z: float in [0.0, 1.0]:
			k.rbox("metal", Vector3(0.011, GLASS_H, 0.011), Vector3(x * (w / 2.0 - 0.0055), GLASS_H / 2.0, absf(z * d - 0.0055)), BRASS, 0.0018)
		for hy: float in [0.0055, GLASS_H - 0.0055]:
			k.rbox("metal", Vector3(0.010, 0.010, d - 0.022), Vector3(x * (w / 2.0 - 0.0055), hy, d / 2.0), BRASS, 0.0018)
		k.turn("metal", [[0.0, -0.030], [0.008, -0.030], [0.009, -0.026], [0.009, 0.026], [0.008, 0.030], [0.0, 0.030]], Vector3(x * w * 0.3, 0.004, -0.004), Vector3.RIGHT, BRASS.darkened(0.2), 12)
	for z: float in [0.0055, d - 0.0055]:
		for hy: float in [0.0055, GLASS_H - 0.0055]:
			k.rbox("metal", Vector3(w - 0.022, 0.010, 0.010), Vector3(0, hy, z), BRASS, 0.0018)
	k.turn("metal", [[0.009, 0.0], [0.009, 0.002], [0.0045, 0.005], [0.0045, 0.010], [0.010, 0.016], [0.009, 0.022], [0.0, 0.025]], Vector3(0, 0.030, d - 0.002), Vector3.BACK, BRASS, 16)
	k.build(_lid)
	var g := ShapeKit.new()
	g.box("transparente", Vector3(w - 0.006, GLASS_H - 0.004, d - 0.006), Vector3(0, GLASS_H / 2.0, d / 2.0), GLASS, Vector3.ZERO, "y-")
	_shine(g, Vector3(0, GLASS_H / 2.0, d - 0.0025), Vector2(w - 0.05, GLASS_H - 0.03))
	g.build(_lid).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Dos hojas de cristal delante; la derecha se desliza sobre la izquierda.
func _add_panes(y0: float, y1: float) -> void:
	_pane_w = (size.x - 0.08) / 2.0
	for i in 2:
		var p := Node3D.new()
		p.name = "Hoja%d" % i
		p.position = Vector3((i - 0.5) * _pane_w, (y0 + y1) / 2.0, size.z / 2.0 - 0.02 + 0.014 * i)
		add_child(p)
		var h := y1 - y0
		var k := ShapeKit.new()
		for s: float in [-1.0, 1.0]:
			k.rbox("metal", Vector3(0.012, h, 0.012), Vector3(s * (_pane_w / 2.0 - 0.006), 0, 0), BRASS, 0.002)
			k.rbox("metal", Vector3(_pane_w - 0.024, 0.014, 0.012), Vector3(0, s * (h / 2.0 - 0.007), 0), BRASS, 0.002)
		# Uñero para empujar la hoja, en el lado por el que se abre.
		var gx := (0.5 - i) * -2.0 * (_pane_w / 2.0 - 0.045)
		k.turn("metal", [[0.017, 0.0], [0.017, 0.002], [0.013, 0.003], [0.011, 0.0008], [0.0, 0.0004]], Vector3(gx, 0, 0.004), Vector3.BACK, BRASS, 20)
		k.build(p)
		var g := ShapeKit.new()
		g.box("transparente", Vector3(_pane_w - 0.02, h - 0.02, 0.006), Vector3.ZERO, GLASS, Vector3.ZERO, "x-x+y-y+z-")
		_shine(g, Vector3(0, 0, 0.004), Vector2(_pane_w - 0.06, h - 0.06))
		g.build(p).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_panes.append(p)


## Dos reflejos en diagonal, muy suaves: hacen que se note el vidrio.
func _shine(g: ShapeKit, at: Vector3, area: Vector2) -> void:
	var slant := area.y * 0.45
	for e in [[-0.32, 0.10], [-0.16, 0.035]]:
		var x: float = e[0] * area.x
		var w: float = e[1] * area.x
		var h := area.y / 2.0
		g.quad("transparente", [at + Vector3(x, -h, 0), at + Vector3(x + w, -h, 0), at + Vector3(x + w + slant, h, 0), at + Vector3(x + slant, h, 0)],
			Vector3.BACK, Color(1, 1, 1, 0.07))


## Dónde está ahora el reloj del hueco `i`, en el mundo.
func watch_xf(i: int) -> Transform3D:
	return _watches[i].global_transform if _watches[i] else _holders[i].global_transform


## El hueco al que apunta `player` entre los que cumplen `ok` (-1 si ninguno).
func aimed(player, ok: Callable) -> int:
	var eye: Vector3 = to_local(player.camera.global_position)
	var dir := (to_local(player.camera.to_global(Vector3.FORWARD)) - eye).normalized()
	var best := -1
	var best_d := INF
	for i in _holders.size():
		if ok.call(i):
			var to: Vector3 = _holders[i].position + Vector3(0, 0.07, 0) - eye
			var d := (to - dir * to.dot(dir)).length()
			if d < best_d:
				best_d = d
				best = i
	return best


func _add_holder(pos: Vector3) -> void:
	var h := Node3D.new()
	h.position = pos
	add_child(h)
	var c := WatchDisplay.cushion()
	c.name = "Cojin"
	c.scale = Vector3.ONE * WATCH_SCALE
	h.add_child(c)
	_holders.append(h)
	_shown.append("")
	_watches.append(null)


## Abre el cristal un momento; se cierra solo.
func open_glass(seconds := 0.9) -> void:
	_glass_open = maxf(_glass_open, seconds)


## Alguien está mirando la vitrina: los relojes se vuelven hacia él (se llama a cada rato).
func attend(who: Node3D) -> void:
	_viewer = who
	_viewer_time = 0.3


func _process(delta: float) -> void:
	_t += delta
	_glass_open = maxf(0.0, _glass_open - delta)
	var goal := 1.0 if _glass_open > 0.0 else 0.0
	if _glass_t != goal:
		_glass_t = move_toward(_glass_t, goal, delta * (3.2 if goal > 0.0 else 2.2))
		var e := smoothstep(0.0, 1.0, _glass_t)
		if _lid:
			_lid.rotation.x = -OPEN_ANGLE * e
		elif _panes.size() == 2:
			_panes[1].position.x = (0.5 - 0.94 * e) * _pane_w
	_viewer_time -= delta
	var seen := _viewer_time > 0.0 and is_instance_valid(_viewer) and _viewer.is_inside_tree()
	var eye := to_local(_viewer.global_position) if seen else Vector3.ZERO
	var k := 1.0 - exp(-delta * 4.0)
	for i in _holders.size():
		var h := _holders[i]
		var want := 0.22 * sin(_t * 0.5 + i * 1.3)
		if seen:
			want = clampf(atan2(eye.x - h.position.x, eye.z - h.position.z), -0.8, 0.8)
		h.rotation.y = lerp_angle(h.rotation.y, want, k)


## Deja el hueco `i` con el modelo `id` ("" = vacío). Con `from` (posición global) el reloj
## llega volando desde ahí.
func _show(i: int, id: String, color := Color.WHITE, from := Vector3.INF) -> void:
	if _shown[i] == id:
		return
	if _watches[i]:
		_watches[i].queue_free()
		_watches[i] = null
	_shown[i] = id
	var h := _holders[i]
	var own := true
	if id != "":
		var w := Geo.watch_model(h, color, id, true)
		w.scale = Vector3.ONE * WATCH_SCALE
		_watches[i] = w
		own = w.has_meta("cojin")
		if from.is_finite():
			open_glass(0.8)
			_fly_in(w, from)
	h.get_node("Cojin").visible = own  # (los modelos GLB van tumbados, sin cojín)


func _fly_in(w: Node3D, from: Vector3) -> void:
	var a := w.get_parent_node_3d().to_local(from) if w.is_inside_tree() else Vector3(0, 0.4, 0.4)
	w.position = a
	var arc := func(t: float) -> void:
		var e := 1.0 - pow(1.0 - t, 2.0)
		# Sube, pasa por encima del cristal y baja sobre el cojín.
		w.position = Vector3(a.x * (1.0 - e), a.y * (1.0 - e) + 0.30 * sin(PI * minf(t * 1.02, 1.0)), a.z * (1.0 - e))
		w.scale = Vector3.ONE * lerpf(HAND_SCALE * 0.8, WATCH_SCALE, t)
		w.rotation = Vector3(0, (1.0 - e) * 2.4, 0)
	var tw := w.create_tween()
	tw.tween_method(arc, 0.0, 1.0, 0.5)
	# Se asienta: se hunde un poco en el cojín y vuelve.
	tw.tween_property(w, "position:y", -0.008, 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## El reloj del hueco `i` sale: espera a que la mano llegue y va hacia `to` (la mano).
func _fly_out(i: int, to: Node3D, wait := 0.45) -> void:
	var w: Node3D = _watches[i]
	_watches[i] = null
	_shown[i] = ""
	if w == null:
		return
	if to == null or not is_inside_tree():
		w.queue_free()
		return
	open_glass(wait + 0.5)
	var goal: WeakRef = weakref(to)
	w.reparent(self, true)
	var start := w.position
	var rot := w.rotation
	var move := func(t: float) -> void:
		var hand = goal.get_ref()
		var end := start + Vector3(0, 0.25, 0.3)
		if hand and hand.is_inside_tree():
			end = to_local(hand.global_position)
		w.position = start.lerp(end, t) + Vector3(0, 0.12 * sin(PI * t), 0)
		w.rotation = rot + Vector3(t * 0.6, 0, 0)
		w.scale = Vector3.ONE * lerpf(WATCH_SCALE, HAND_SCALE, t)
	var tw := w.create_tween()
	tw.tween_interval(wait)
	tw.tween_method(move, 0.0, 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(w.queue_free)
	if _holders[i].has_node("Cojin"):
		_holders[i].get_node("Cojin").visible = true
