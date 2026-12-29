extends "res://scripts/world/case_base.gd"
## Vitrina de ocasión: relojes usados concretos (WatchInstance), cada uno con su precio.

var capacity := 4
var slots: Array = []  # WatchInstance o null
var on_open: Callable = Callable()  ## abre la ventana de gestión


func _build_visual() -> void:
	add_to_group("used_cases")
	capacity = int(def.get("capacity", 4))
	slots.resize(capacity)
	var cab_h := size.y - GLASS_H
	Geo.box_mesh(self, Vector3(size.x, cab_h, size.z), Vector3(0, cab_h / 2, 0), Color(0.22, 0.14, 0.09))
	Geo.box_mesh(self, Vector3(size.x - 0.04, 0.01, size.z - 0.04), Vector3(0, cab_h + 0.005, 0), Color(0.1, 0.32, 0.2))
	_add_lid(cab_h)
	var sx := size.x / capacity
	for i in capacity:
		_add_holder(Vector3(-size.x / 2 + sx * (i + 0.5), cab_h + 0.012, 0))


## El mueble realista ocupa el cuerpo (su paño verde queda al 96 % del alto); arriba, el vidrio.
func _model_fit() -> Vector3:
	return Vector3(size.x, (size.y - GLASS_H) / 0.96, size.z)


func displayed() -> Array:
	return slots.filter(func(w): return w != null)


func free_slot() -> int:
	for i in capacity:
		if slots[i] == null:
			return i
	return -1


func place(w: WatchInstance, i: int, from := Vector3.INF) -> bool:
	if i < 0 or i >= capacity or slots[i] != null:
		return false
	slots[i] = w
	w.location = "case:%d:%d" % [uid, i]
	_show(i, w.model_key(), w.case_color(), from)
	return true


func remove_at(i: int) -> WatchInstance:
	var w: WatchInstance = slots[i]
	slots[i] = null
	if w:
		w.location = "storage"
	refresh()
	return w


## Un cliente se lo lleva (aún sin pagar). `to`: su mano.
func take(w: WatchInstance, to: Node3D = null) -> void:
	var i := slots.find(w)
	if i >= 0:
		slots[i] = null
		_fly_out(i, to)


func refresh() -> void:
	for i in capacity:
		if slots[i]:
			_show(i, slots[i].model_key(), slots[i].case_color())
		else:
			_show(i, "")


func take_watch(player) -> void:
	player.carry.take_used(self, aimed(player, func(i): return slots[i] != null))


func place_watch(player) -> void:
	player.carry.put_used(self, aimed(player, func(i): return slots[i] == null))


func get_prompt(player) -> String:
	attend(player)
	if player.held_box:
		return ""
	if player.held_watch:
		var err: String = player.carry.used_case_error(self)
		return "Clic: Colocar" if err == "" else err
	var i := aimed(player, func(k): return slots[k] != null)
	if i < 0:
		return "E: Gestionar · M: Mover · B: Guardar · 0/%d" % capacity
	return "Clic: Agarrar · E: Gestionar · M: Mover · B: Guardar · %s · %d/%d" % [slots[i].display_name(), displayed().size(), capacity]


func interact(player) -> void:
	if player.held_watch == null and on_open.is_valid():
		on_open.call(self)
