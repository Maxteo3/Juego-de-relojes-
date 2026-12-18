extends "res://scripts/world/furniture.gd"
## Vitrina de ocasión: relojes usados concretos (WatchInstance), cada uno con su precio.

const GLASS_H := 0.28

var capacity := 4
var slots: Array = []  # WatchInstance o null
var on_open: Callable = Callable()  ## abre la ventana de gestión
var _slot_nodes: Array = []


func _build_visual() -> void:
	add_to_group("used_cases")
	capacity = int(def.get("capacity", 4))
	slots.resize(capacity)
	var cab_h := size.y - GLASS_H
	Geo.box_mesh(self, Vector3(size.x, cab_h, size.z), Vector3(0, cab_h / 2, 0), Color(0.22, 0.14, 0.09))
	Geo.box_mesh(self, Vector3(size.x - 0.04, 0.01, size.z - 0.04), Vector3(0, cab_h + 0.005, 0), Color(0.1, 0.32, 0.2))
	Geo.box_mesh(self, Vector3(size.x, GLASS_H, size.z), Vector3(0, cab_h + GLASS_H / 2, 0), Color(0.75, 0.9, 1.0, 0.1))
	var sx := size.x / capacity
	for i in capacity:
		var n := Node3D.new()
		n.position = Vector3(-size.x / 2 + sx * (i + 0.5), cab_h + 0.03, 0)
		add_child(n)
		_slot_nodes.append(n)


func displayed() -> Array:
	return slots.filter(func(w): return w != null)


func free_slot() -> int:
	for i in capacity:
		if slots[i] == null:
			return i
	return -1


func place(w: WatchInstance, i: int) -> bool:
	if i < 0 or i >= capacity or slots[i] != null:
		return false
	slots[i] = w
	w.location = "case:%d:%d" % [uid, i]
	refresh()
	return true


func remove_at(i: int) -> WatchInstance:
	var w: WatchInstance = slots[i]
	slots[i] = null
	if w:
		w.location = "storage"
	refresh()
	return w


## Un cliente se lo lleva (aún sin pagar).
func take(w: WatchInstance) -> void:
	var i := slots.find(w)
	if i >= 0:
		slots[i] = null
		refresh()


func refresh() -> void:
	for i in capacity:
		var n: Node3D = _slot_nodes[i]
		for c in n.get_children():
			c.queue_free()
		if slots[i]:
			Geo.watch_model(n, slots[i].case_color()).scale = Vector3.ONE * 1.4


func get_prompt(player) -> String:
	if player.held_box:
		return ""
	return "Vitrina de ocasión (%d/%d) · E: gestionar · M: mover" % [displayed().size(), capacity]


func interact(_player) -> void:
	if on_open.is_valid():
		on_open.call(self)
